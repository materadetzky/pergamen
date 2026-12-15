package app.pergamen.students.shizuku

import android.content.ContentProvider
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ProviderInfo
import android.database.Cursor
import android.net.Uri
import android.os.Binder
import android.os.Bundle
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.Parcel
import android.os.ParcelFileDescriptor
import android.os.Process
import android.os.ResultReceiver
import android.util.Log
import androidx.annotation.Keep
import com.rosan.dhizuku.api.Dhizuku
import com.rosan.dhizuku.api.DhizukuRequestPermissionListener
import moe.shizuku.api.BinderContainer
import moe.shizuku.server.IShizukuApplication
import moe.shizuku.server.IShizukuService
import java.io.File

// ─────────────────────────────────────────────────────────────────────────────
// 1. PORTER NATIVE PROVIDER & WIRE BRIDGE (eu.darken.porter)
// ─────────────────────────────────────────────────────────────────────────────

@Keep
class PergamenPorterProvider : ContentProvider() {
    override fun attachInfo(context: Context, info: ProviderInfo) {
        super.attachInfo(context, info)
    }

    override fun onCreate(): Boolean = true

    override fun call(method: String, arg: String?, extras: Bundle?): Bundle? {
        val ctx = context ?: return null
        return when (method) {
            "sendBinder" -> {
                val binder = extras?.getBinder("eu.darken.porter.server.extra.BINDER")
                if (binder != null && binder.pingBinder()) {
                    PorterBridge.onBinderReceived(ctx, binder)
                }
                Bundle()
            }
            "getBinder" -> {
                val b = PorterBridge.rawBinder
                if (b != null && b.pingBinder()) {
                    Bundle().apply {
                        putBinder("eu.darken.porter.server.extra.BINDER", b)
                    }
                } else {
                    null
                }
            }
            else -> Bundle()
        }
    }

    override fun query(
        uri: Uri,
        projection: Array<out String>?,
        selection: String?,
        selectionArgs: Array<out String>?,
        sortOrder: String?
    ): Cursor? = null

    override fun getType(uri: Uri): String? = null
    override fun insert(uri: Uri, values: ContentValues?): Uri? = null
    override fun delete(uri: Uri, selection: String?, selectionArgs: Array<out String>?): Int = 0
    override fun update(
        uri: Uri,
        values: ContentValues?,
        selection: String?,
        selectionArgs: Array<out String>?
    ): Int = 0
}

object PorterBridge {
    private const val TAG = "Pergamen.Porter"
    private const val DESCRIPTOR_SERVICE = "eu.darken.porter.server.IPorterService"
    private const val DESCRIPTOR_APP = "eu.darken.porter.server.IPorterApplication"
    private const val PROTOCOL_VERSION = 4
    private const val REQ_CODE = 4243

    @Volatile
    var rawBinder: IBinder? = null
        private set

    @Volatile
    private var serverUid: Int = -1

    @Volatile
    private var permissionGranted: Boolean = false

    private var pendingPermCallback: ((Boolean) -> Unit)? = null

    private val appCallbackBinder = object : Binder() {
        override fun onTransact(code: Int, data: Parcel, reply: Parcel?, flags: Int): Boolean {
            return try {
                when (code) {
                    1 -> { // dispatchRequestPermissionResult(int requestCode, in Bundle data)
                        data.enforceInterface(DESCRIPTOR_APP)
                        val reqCode = data.readInt()
                        val bundle = if (data.readInt() != 0) {
                            Bundle.CREATOR.createFromParcel(data)
                        } else null
                        val allowed = bundle?.getBoolean("porter:permission-result-allowed", false) == true
                        permissionGranted = allowed
                        if (reqCode == REQ_CODE) {
                            val cb = pendingPermCallback
                            pendingPermCallback = null
                            Handler(Looper.getMainLooper()).post { cb?.invoke(allowed) }
                        }
                        true
                    }
                    2 -> { // dispatchPermissionStateChanged(in Bundle state)
                        data.enforceInterface(DESCRIPTOR_APP)
                        val bundle = if (data.readInt() != 0) {
                            Bundle.CREATOR.createFromParcel(data)
                        } else null
                        if (bundle != null) {
                            permissionGranted = bundle.getBoolean("porter:reply-permission-granted", false)
                        }
                        true
                    }
                    INTERFACE_TRANSACTION -> {
                        reply?.writeString(DESCRIPTOR_APP)
                        true
                    }
                    else -> super.onTransact(code, data, reply, flags)
                }
            } catch (e: Throwable) {
                Log.w(TAG, "Porter callback error", e)
                false
            }
        }
    }

    fun tryPullFromProvider(context: Context) {
        if (isRunning()) return
        try {
            val uri = Uri.parse("content://${context.packageName}.porter.api")
            val reply = context.contentResolver.call(uri, "getBinder", null, Bundle())
            val b = reply?.getBinder("eu.darken.porter.server.extra.BINDER")
            if (b != null && b.pingBinder()) {
                onBinderReceived(context, b)
            }
        } catch (_: Throwable) {
        }
    }

    fun onBinderReceived(context: Context, binder: IBinder) {
        if (rawBinder === binder && binder.pingBinder()) return
        rawBinder = binder
        try {
            binder.linkToDeath({
                rawBinder = null
                serverUid = -1
                permissionGranted = false
            }, 0)
        } catch (_: Throwable) {
        }

        val data = Parcel.obtain()
        val reply = Parcel.obtain()
        try {
            val args = Bundle().apply {
                putString("porter:attach-package-name", context.packageName)
                putInt("porter:attach-protocol-version", PROTOCOL_VERSION)
            }
            data.writeInterfaceToken(DESCRIPTOR_SERVICE)
            data.writeStrongBinder(appCallbackBinder)
            data.writeInt(1)
            args.writeToParcel(data, 0)
            binder.transact(1 /* attach */, data, reply, 0)
            reply.readException()
            val replyBundle = if (reply.readInt() != 0) {
                Bundle.CREATOR.createFromParcel(reply)
            } else null
            if (replyBundle != null && !replyBundle.getBoolean("porter:reply-unsupported", false)) {
                serverUid = replyBundle.getInt("porter:reply-server-uid", 2000)
                permissionGranted = replyBundle.getBoolean("porter:reply-permission-granted", false)
            }
        } catch (e: Throwable) {
            Log.w(TAG, "Porter attach failed", e)
        } finally {
            reply.recycle()
            data.recycle()
        }
    }

    fun isInstalled(context: Context): Boolean {
        return try {
            context.packageManager.getPackageInfo("eu.darken.porter", 0)
            true
        } catch (_: Throwable) {
            false
        }
    }

    fun isRunning(): Boolean {
        val b = rawBinder
        return b != null && b.pingBinder()
    }

    fun isGranted(): Boolean {
        val b = rawBinder ?: return false
        if (!b.pingBinder()) return false
        if (permissionGranted) return true
        val data = Parcel.obtain()
        val reply = Parcel.obtain()
        return try {
            data.writeInterfaceToken(DESCRIPTOR_SERVICE)
            b.transact(11 /* checkSelfPermission */, data, reply, 0)
            reply.readException()
            val ok = reply.readInt() != 0
            permissionGranted = ok
            ok
        } catch (_: Throwable) {
            false
        } finally {
            reply.recycle()
            data.recycle()
        }
    }

    fun getUid(): Int = if (isRunning()) serverUid else -1

    fun requestPermission(context: Context, onResult: (Boolean) -> Unit) {
        tryPullFromProvider(context)
        val b = rawBinder
        if (b == null || !b.pingBinder()) {
            onResult(false)
            return
        }
        if (isGranted()) {
            onResult(true)
            return
        }
        pendingPermCallback = onResult
        val data = Parcel.obtain()
        val reply = Parcel.obtain()
        try {
            data.writeInterfaceToken(DESCRIPTOR_SERVICE)
            data.writeInt(REQ_CODE)
            b.transact(10 /* requestPermission */, data, reply, 0)
            reply.readException()
        } catch (e: Throwable) {
            Log.e(TAG, "Porter requestPermission failed", e)
            pendingPermCallback = null
            onResult(false)
        } finally {
            reply.recycle()
            data.recycle()
        }
    }

    fun installApkSilently(apkFile: File): Pair<Boolean, String> {
        val b = rawBinder ?: return Pair(false, "Porter is not connected.")
        if (!isGranted()) return Pair(false, "Porter permission is not granted.")
        return installViaRemotePackageShellCommand(apkFile) { target, code, data, reply, flags ->
            val wrapped = Parcel.obtain()
            try {
                wrapped.writeInterfaceToken(DESCRIPTOR_SERVICE)
                wrapped.writeStrongBinder(target)
                wrapped.writeInt(code)
                wrapped.writeInt(flags)
                wrapped.appendFrom(data, 0, data.dataSize())
                b.transact(100 /* TRANSACTION_transactRemote */, wrapped, reply, 0)
            } finally {
                wrapped.recycle()
            }
        }
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// 2. SHEVERY / SHIVERY NATIVE PROVIDER & BRIDGE (com.hamondev.shevery)
// ─────────────────────────────────────────────────────────────────────────────

@Keep
class PergamenSheveryProvider : ContentProvider() {
    override fun attachInfo(context: Context, info: ProviderInfo) {
        super.attachInfo(context, info)
    }

    override fun onCreate(): Boolean {
        context?.let { SheveryBridge.connectFast(it) }
        return true
    }

    override fun call(method: String, arg: String?, extras: Bundle?): Bundle? {
        val ctx = context ?: return null
        return when (method) {
            "sendBinder" -> {
                val callingUid = Binder.getCallingUid()
                if (callingUid != 0 && callingUid != 2000 && callingUid != Process.myUid()) {
                    return null
                }
                extras?.classLoader = BinderContainer::class.java.classLoader
                val container = extras?.getParcelable<BinderContainer>("com.hamondev.shevery.intent.extra.BINDER")
                    ?: extras?.getParcelable("moe.shizuku.privileged.api.intent.extra.BINDER")
                val b = container?.binder
                if (b != null && b.pingBinder()) {
                    SheveryBridge.onBinderReceived(ctx, b)
                }
                Bundle()
            }
            "getBinder", "requestBinder" -> {
                val b = SheveryBridge.rawBinder
                if (b != null && b.pingBinder()) {
                    val c = BinderContainer(b)
                    Bundle().apply {
                        putParcelable("com.hamondev.shevery.intent.extra.BINDER", c)
                        putParcelable("moe.shizuku.privileged.api.intent.extra.BINDER", c)
                    }
                } else null
            }
            else -> null
        }
    }

    override fun query(
        uri: Uri,
        projection: Array<out String>?,
        selection: String?,
        selectionArgs: Array<out String>?,
        sortOrder: String?
    ): Cursor? = null

    override fun getType(uri: Uri): String? = null
    override fun insert(uri: Uri, values: ContentValues?): Uri? = null
    override fun delete(uri: Uri, selection: String?, selectionArgs: Array<out String>?): Int = 0
    override fun update(
        uri: Uri,
        values: ContentValues?,
        selection: String?,
        selectionArgs: Array<out String>?
    ): Int = 0
}

object SheveryBridge {
    private const val TAG = "Pergamen.Shevery"
    private const val REQ_CODE = 4244

    @Volatile
    var rawBinder: IBinder? = null
        private set

    @Volatile
    private var service: IShizukuService? = null

    @Volatile
    private var serverUid: Int = -1

    @Volatile
    private var permissionGranted: Boolean = false

    private var pendingPermCallback: ((Boolean) -> Unit)? = null

    private val appStub = object : IShizukuApplication.Stub() {
        override fun bindApplication(data: Bundle?) {
            if (data == null) return
            serverUid = data.getInt("shizuku:attach-reply-uid", 2000)
            permissionGranted = data.getBoolean("shizuku:attach-reply-permission-granted", false)
        }

        override fun dispatchRequestPermissionResult(requestCode: Int, data: Bundle?) {
            val allowed = data?.getBoolean("shizuku:request-permission-reply-allowed", false) == true
            permissionGranted = allowed
            if (requestCode == REQ_CODE) {
                val cb = pendingPermCallback
                pendingPermCallback = null
                Handler(Looper.getMainLooper()).post { cb?.invoke(allowed) }
            }
        }

        override fun showPermissionConfirmation(
            requestUid: Int,
            requestPid: Int,
            requestPackageName: String?,
            requestCode: Int
        ) {
        }
    }

    fun isInstalled(context: Context): Boolean {
        return try {
            context.packageManager.getPackageInfo("com.hamondev.shevery", 0)
            true
        } catch (_: Throwable) {
            false
        }
    }

    fun isRunning(): Boolean {
        val b = rawBinder
        return b != null && b.pingBinder()
    }

    fun getUid(): Int = if (isRunning()) serverUid else -1

    fun connectFast(context: Context): Boolean {
        if (isRunning()) return true
        val pkg = context.packageName
        val authorities = listOf(
            "com.hamondev.shevery.shevery",
            "com.hamondev.shevery.shizuku",
            "$pkg.shevery"
        )
        for (auth in authorities) {
            try {
                val args = Bundle().apply {
                    putString("shizuku:attach-package-name", pkg)
                    putString("shevery:attach-client-channel", "shevery_native")
                }
                val reply = context.contentResolver.call(
                    Uri.parse("content://$auth"),
                    "requestBinder",
                    null,
                    args
                ) ?: context.contentResolver.call(
                    Uri.parse("content://$auth"),
                    "getBinder",
                    null,
                    args
                )
                if (reply != null) {
                    reply.classLoader = BinderContainer::class.java.classLoader
                    val c = reply.getParcelable<BinderContainer>("com.hamondev.shevery.intent.extra.BINDER")
                        ?: reply.getParcelable("moe.shizuku.privileged.api.intent.extra.BINDER")
                    val b = c?.binder
                    if (b != null && b.pingBinder()) {
                        onBinderReceived(context, b)
                        return true
                    }
                }
            } catch (_: Throwable) {
            }
        }
        return isRunning()
    }

    fun onBinderReceived(context: Context, binder: IBinder) {
        if (rawBinder === binder && binder.pingBinder()) return
        rawBinder = binder
        service = IShizukuService.Stub.asInterface(binder)
        try {
            binder.linkToDeath({
                rawBinder = null
                service = null
                serverUid = -1
                permissionGranted = false
            }, 0)
        } catch (_: Throwable) {
        }

        val data = Parcel.obtain()
        val reply = Parcel.obtain()
        try {
            val args = Bundle().apply {
                putInt("shizuku:attach-api-version", 14)
                putString("shizuku:attach-package-name", context.packageName)
                putString("shevery:attach-client-channel", "shevery_native")
            }
            data.writeInterfaceToken("moe.shizuku.server.IShizukuService")
            data.writeStrongBinder(appStub.asBinder())
            data.writeInt(1)
            args.writeToParcel(data, 0)
            binder.transact(18 /* attachApplicationV13 */, data, reply, 0)
            reply.readException()
        } catch (e: Throwable) {
            Log.w(TAG, "Shevery attach failed", e)
        } finally {
            reply.recycle()
            data.recycle()
        }
    }

    fun isGranted(context: Context): Boolean {
        connectFast(context)
        val svc = service ?: return false
        if (!isRunning()) return false
        if (permissionGranted) return true
        return try {
            val ok = svc.checkSelfPermission()
            permissionGranted = ok
            ok
        } catch (_: Throwable) {
            false
        }
    }

    fun requestPermission(context: Context, onResult: (Boolean) -> Unit) {
        connectFast(context)
        val svc = service
        if (svc == null || !isRunning()) {
            onResult(false)
            return
        }
        if (isGranted(context)) {
            onResult(true)
            return
        }
        pendingPermCallback = onResult
        try {
            svc.requestPermission(REQ_CODE)
        } catch (e: Throwable) {
            Log.e(TAG, "Shevery requestPermission failed", e)
            pendingPermCallback = null
            onResult(false)
        }
    }

    fun installApkSilently(context: Context, apkFile: File): Pair<Boolean, String> {
        if (!isGranted(context)) return Pair(false, "Shevery permission is not granted.")
        val b = rawBinder ?: return Pair(false, "Shevery binder is not available.")
        return installViaRemotePackageShellCommand(apkFile) { target, code, data, reply, flags ->
            val wrapped = Parcel.obtain()
            try {
                wrapped.writeInterfaceToken("moe.shizuku.server.IShizukuService")
                wrapped.writeStrongBinder(target)
                wrapped.writeInt(code)
                data.setDataPosition(0)
                wrapped.appendFrom(data, 0, data.dataSize())
                b.transact(1 /* BINDER_TRANSACTION_transact */, wrapped, reply, flags)
            } finally {
                wrapped.recycle()
            }
        }
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// 3. DHIZUKU DEVICE-OWNER BRIDGE (com.rosan.dhizuku)
// ─────────────────────────────────────────────────────────────────────────────

object DhizukuBridge {
    private const val TAG = "Pergamen.Dhizuku"

    fun isInstalled(context: Context): Boolean {
        return try {
            context.packageManager.getPackageInfo("com.rosan.dhizuku", 0)
            true
        } catch (_: Throwable) {
            false
        }
    }

    fun isRunning(context: Context): Boolean {
        return try {
            Dhizuku.init(context)
            Dhizuku.isAvailable()
        } catch (_: Throwable) {
            false
        }
    }

    fun isGranted(context: Context): Boolean {
        return try {
            Dhizuku.init(context) && Dhizuku.isAvailable() && Dhizuku.isPermissionGranted()
        } catch (_: Throwable) {
            false
        }
    }

    fun requestPermission(context: Context, onResult: (Boolean) -> Unit) {
        try {
            if (!Dhizuku.init(context) || !Dhizuku.isAvailable()) {
                onResult(false)
                return
            }
            if (Dhizuku.isPermissionGranted()) {
                onResult(true)
                return
            }
            Dhizuku.requestPermission(object : DhizukuRequestPermissionListener() {
                override fun onRequestPermission(grantResult: Int) {
                    Handler(Looper.getMainLooper()).post {
                        onResult(grantResult == PackageManager.PERMISSION_GRANTED)
                    }
                }
            })
        } catch (e: Throwable) {
            Log.e(TAG, "Dhizuku requestPermission failed", e)
            onResult(false)
        }
    }

    fun installApkSilently(context: Context, apkFile: File): Pair<Boolean, String> {
        if (!apkFile.exists()) return Pair(false, "APK file missing")
        if (!isGranted(context)) return Pair(false, "Dhizuku permission is not granted.")
        return try {
            val tmpPath = "/data/local/tmp/pergamen_dhizuku_update.apk"
            val cmd = "cat > $tmpPath && pm install -r $tmpPath; code=\$?; rm -f $tmpPath; exit \$code"
            val proc = Dhizuku.newProcess(arrayOf("sh", "-c", cmd), null, null)
            apkFile.inputStream().use { input ->
                proc.outputStream.use { output ->
                    input.copyTo(output)
                }
            }
            val out = proc.inputStream.bufferedReader().readText().trim()
            val err = proc.errorStream.bufferedReader().readText().trim()
            val code = proc.waitFor()
            if (code == 0 || out.contains("Success", ignoreCase = true)) {
                Pair(true, out.ifEmpty { "Success" })
            } else {
                // Fallback via remote package SHELL_COMMAND_TRANSACTION wrapped by Dhizuku.binderWrapper
                installViaRemotePackageShellCommand(apkFile) { target, txCode, data, reply, flags ->
                    Dhizuku.binderWrapper(target).transact(txCode, data, reply, flags)
                }
            }
        } catch (e: Throwable) {
            installViaRemotePackageShellCommand(apkFile) { target, txCode, data, reply, flags ->
                Dhizuku.binderWrapper(target).transact(txCode, data, reply, flags)
            }
        }
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// SHARED HELPER: Stream `pm install -r -S <bytes>` directly to system `package`
// service over IBinder.SHELL_COMMAND_TRANSACTION without temp files!
// ─────────────────────────────────────────────────────────────────────────────

internal fun installViaRemotePackageShellCommand(
    apkFile: File,
    forwardTransact: (target: IBinder, code: Int, data: Parcel, reply: Parcel, flags: Int) -> Unit
): Pair<Boolean, String> {
    if (!apkFile.exists()) {
        return Pair(false, "APK file does not exist: ${apkFile.absolutePath}")
    }
    return try {
        val smClass = Class.forName("android.os.ServiceManager")
        val getService = smClass.getMethod("getService", String::class.java)
        val pkgBinder = getService.invoke(null, "package") as? IBinder
            ?: return Pair(false, "System package service binder not found")

        val inPipes = ParcelFileDescriptor.createPipe()
        val outPipes = ParcelFileDescriptor.createPipe()
        val errPipes = ParcelFileDescriptor.createPipe()

        val shellTxCode = ('_'.code shl 24) or ('C'.code shl 16) or ('M'.code shl 8) or 'D'.code

        // Stream APK bytes into stdin pipe on a background thread
        val writerThread = Thread {
            try {
                ParcelFileDescriptor.AutoCloseOutputStream(inPipes[1]).use { outStream ->
                    apkFile.inputStream().use { fis ->
                        fis.copyTo(outStream, 65536)
                    }
                    outStream.flush()
                }
            } catch (_: Throwable) {
            }
        }.apply { start() }

        val data = Parcel.obtain()
        val reply = Parcel.obtain()
        try {
            inPipes[0].fileDescriptor?.let { data.writeFileDescriptor(it) }
            outPipes[1].fileDescriptor?.let { data.writeFileDescriptor(it) }
            errPipes[1].fileDescriptor?.let { data.writeFileDescriptor(it) }
            data.writeStringArray(arrayOf("install", "-r", "-S", apkFile.length().toString()))
            data.writeStrongBinder(null) // ShellCallback
            ResultReceiver(null).writeToParcel(data, 0)

            forwardTransact(pkgBinder, shellTxCode, data, reply, 0)
            try {
                reply.readException()
            } catch (_: Throwable) {
            }
        } finally {
            try {
                inPipes[0].close()
            } catch (_: Throwable) {}
            try {
                outPipes[1].close()
            } catch (_: Throwable) {}
            try {
                errPipes[1].close()
            } catch (_: Throwable) {}
            reply.recycle()
            data.recycle()
        }

        writerThread.join(60_000)
        val stdOut = ParcelFileDescriptor.AutoCloseInputStream(outPipes[0]).bufferedReader().use { it.readText().trim() }
        val stdErr = ParcelFileDescriptor.AutoCloseInputStream(errPipes[0]).bufferedReader().use { it.readText().trim() }

        if (stdOut.contains("Success", ignoreCase = true)) {
            Pair(true, stdOut)
        } else {
            Pair(false, "$stdOut $stdErr".trim().ifEmpty { "Remote package install failed" })
        }
    } catch (e: Throwable) {
        Pair(false, e.message ?: "Remote binder install error")
    }
}
