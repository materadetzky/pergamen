package app.pergamen.students.shizuku

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.net.Uri
import android.os.BatteryManager
import android.os.Binder
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.Parcel
import android.util.Log
import androidx.core.app.ActivityCompat
import androidx.work.Constraints
import androidx.work.ExistingPeriodicWorkPolicy
import androidx.work.NetworkType
import androidx.work.PeriodicWorkRequestBuilder
import androidx.work.WorkManager
import androidx.work.Worker
import androidx.work.WorkerParameters
import app.pergamen.students.notifications.AlertNotificationManager
import moe.shizuku.api.BinderContainer
import org.json.JSONObject
import rikka.shizuku.Shizuku
import rikka.shizuku.ShizukuProvider
import java.io.File
import java.io.FileOutputStream
import java.net.HttpURLConnection
import java.net.URL
import java.util.Calendar
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit
import kotlin.concurrent.thread

object ShizukuUpdateManager {
    private const val TAG = "Pergamen.Privileged"
    private const val PREFS_NAME = "pergamen_shizuku_prefs"
    private const val WORK_NAME = "pergamen_shizuku_auto_update"
    const val SHIZUKU_REQ_CODE = 4242

    const val BACKEND_SHIZUKU = "shizuku"
    const val BACKEND_PORTER = "porter"
    const val BACKEND_DHIZUKU = "dhizuku"
    const val BACKEND_SHEVERY = "shevery"
    const val BACKEND_MANUAL_ADB = "manual_adb"

    const val MANUAL_ADB_COMMAND =
        "adb shell \"sh -c 'while true; do P=\\\$(pm path app.pergamen.students | head -n 1 | cut -d: -f2); [ -z \\\"\\\$P\\\" ] && exit 0; CLASSPATH=\\\$P app_process /system/bin --nice-name=pergamen_bg_service app.pergamen.students.shizuku.PergamenAdbDaemon; sleep 3; done >/dev/null 2>&1 &'\""

    @Volatile
    private var initialized = false

    private var activePermListener: Shizuku.OnRequestPermissionResultListener? = null
    private var pendingRuntimePermCallback: ((Boolean) -> Unit)? = null

    fun init(context: Context) {
        val appCtx = context.applicationContext ?: context
        if (!initialized) {
            initialized = true
            try {
                ShizukuProvider.enableMultiProcessSupport(true)
            } catch (_: Throwable) {
            }
            try {
                Shizuku.addBinderReceivedListenerSticky {
                    Log.d(TAG, "Shizuku binder received (uid=${try { Shizuku.getUid() } catch (_: Throwable) { -1 }})")
                }
            } catch (_: Throwable) {
            }
        }

        // Write optional start.sh helper script in external files dir
        thread {
            try {
                writeManualStartScript(appCtx)
            } catch (_: Throwable) {
            }
            try {
                ensureShizukuBinder(appCtx, waitMs = 250)
                PorterBridge.tryPullFromProvider(appCtx)
                SheveryBridge.connectFast(appCtx)
                DhizukuBridge.isRunning(appCtx)
            } catch (_: Throwable) {
            }
        }
    }

    private fun writeManualStartScript(context: Context) {
        val extDir = context.getExternalFilesDir(null) ?: return
        if (!extDir.exists()) extDir.mkdirs()
        val scriptFile = File(extDir, "start.sh")
        val script = """
            #!/system/bin/sh
            (
              while true; do
                APK_PATH=${'$'}(pm path app.pergamen.students | head -n 1 | cut -d: -f2)
                if [ -z "${'$'}APK_PATH" ]; then
                  exit 0
                fi
                CLASSPATH="${'$'}APK_PATH" app_process /system/bin --nice-name=pergamen_bg_service app.pergamen.students.shizuku.PergamenAdbDaemon
                sleep 3
              done
            ) >/dev/null 2>&1 &
            echo "Pergamen background service started!"
        """.trimIndent() + "\n"
        scriptFile.writeText(script, Charsets.UTF_8)
        scriptFile.setReadable(true, false)
    }

    fun isPackageInstalled(context: Context, pkg: String): Boolean {
        return try {
            context.packageManager.getPackageInfo(pkg, 0)
            true
        } catch (_: Throwable) {
            false
        }
    }

    fun isShizukuInstalled(context: Context): Boolean {
        return isPackageInstalled(context, "moe.shizuku.privileged.api") ||
            isPackageInstalled(context, "af.shizuku.plus.api")
    }

    /**
     * Actively pulls the Shizuku binder if Shizuku is running on the device
     * but hasn't pushed its binder to our ContentProvider yet (e.g. right after
     * installing/updating Pergamen or before Pergamen was authorized in Shizuku).
     */
    fun ensureShizukuBinder(context: Context, waitMs: Long = 650): Boolean {
        if (isShizukuRunning()) return true

        val appCtx = context.applicationContext ?: context
        val pkg = appCtx.packageName

        // 1. Ask our own ShizukuProvider process in case it already holds the binder
        try {
            ShizukuProvider.requestBinderForNonProviderProcess(appCtx)
            val reply = appCtx.contentResolver.call(
                Uri.parse("content://$pkg.shizuku"),
                "getBinder",
                null,
                Bundle()
            )
            if (reply != null) {
                reply.classLoader = BinderContainer::class.java.classLoader
                val container = reply.getParcelable<BinderContainer>("moe.shizuku.privileged.api.intent.extra.BINDER")
                val b = container?.binder
                if (b != null && b.pingBinder()) {
                    Shizuku.onBinderReceived(b, pkg)
                    if (isShizukuRunning()) return true
                }
            }
        } catch (_: Throwable) {
        }

        // 2. Active REQUEST_BINDER broadcast to Shizuku Manager's exported ShizukuReceiver
        val latch = CountDownLatch(1)
        val callbackBinder = object : Binder() {
            override fun onTransact(code: Int, data: Parcel, reply: Parcel?, flags: Int): Boolean {
                if (code == 1) {
                    try {
                        val received = data.readStrongBinder()
                        if (received != null && received.pingBinder()) {
                            Shizuku.onBinderReceived(received, pkg)
                            latch.countDown()
                            return true
                        }
                    } catch (e: Throwable) {
                        Log.w(TAG, "REQUEST_BINDER callback parse error", e)
                    }
                    latch.countDown()
                    return true
                }
                return super.onTransact(code, data, reply, flags)
            }
        }

        val targetPackages = listOf("moe.shizuku.privileged.api", "af.shizuku.plus.api")
        for (managerPkg in targetPackages) {
            try {
                val dataBundle = Bundle().apply {
                    putBinder("binder", callbackBinder)
                }
                val intent = Intent("rikka.shizuku.intent.action.REQUEST_BINDER")
                    .setPackage(managerPkg)
                    .addFlags(Intent.FLAG_INCLUDE_STOPPED_PACKAGES)
                    .putExtra("data", dataBundle)
                appCtx.sendBroadcast(intent)
            } catch (_: Throwable) {
            }
        }

        // 3. Also check Shevery's Shizuku-compat provider if present
        try {
            val reply = appCtx.contentResolver.call(
                Uri.parse("content://com.hamondev.shevery.shizuku"),
                "requestBinder",
                null,
                Bundle().apply { putString("shizuku:attach-package-name", pkg) }
            )
            if (reply != null) {
                reply.classLoader = BinderContainer::class.java.classLoader
                val c = reply.getParcelable<BinderContainer>("moe.shizuku.privileged.api.intent.extra.BINDER")
                val b = c?.binder
                if (b != null && b.pingBinder()) {
                    Shizuku.onBinderReceived(b, pkg)
                    latch.countDown()
                }
            }
        } catch (_: Throwable) {
        }

        if (waitMs > 0 && !isShizukuRunning()) {
            try {
                latch.await(waitMs, TimeUnit.MILLISECONDS)
            } catch (_: Throwable) {
            }
        }

        return isShizukuRunning()
    }

    fun isShizukuRunning(): Boolean {
        return try {
            Shizuku.pingBinder()
        } catch (_: Throwable) {
            false
        }
    }

    fun isPermissionGranted(): Boolean {
        return try {
            Shizuku.pingBinder() &&
                Shizuku.checkSelfPermission() == PackageManager.PERMISSION_GRANTED
        } catch (_: Throwable) {
            false
        }
    }

    fun onActivityRequestPermissionsResult(
        requestCode: Int,
        grantResults: IntArray
    ): Boolean {
        if (requestCode == SHIZUKU_REQ_CODE) {
            val cb = pendingRuntimePermCallback
            pendingRuntimePermCallback = null
            val granted = grantResults.isNotEmpty() &&
                grantResults[0] == PackageManager.PERMISSION_GRANTED
            cb?.invoke(granted)
            return true
        }
        return false
    }

    fun isOnWifi(context: Context): Boolean {
        return try {
            val cm = context.getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                val net = cm.activeNetwork ?: return false
                val caps = cm.getNetworkCapabilities(net) ?: return false
                caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI)
            } else {
                @Suppress("DEPRECATION")
                cm.activeNetworkInfo?.type == ConnectivityManager.TYPE_WIFI &&
                    cm.activeNetworkInfo?.isConnected == true
            }
        } catch (_: Throwable) {
            false
        }
    }

    fun getBatteryInfo(context: Context): Pair<Int, Boolean> {
        return try {
            val intent = context.registerReceiver(null, IntentFilter(Intent.ACTION_BATTERY_CHANGED))
            val level = intent?.getIntExtra(BatteryManager.EXTRA_LEVEL, -1) ?: -1
            val scale = intent?.getIntExtra(BatteryManager.EXTRA_SCALE, -1) ?: -1
            val status = intent?.getIntExtra(BatteryManager.EXTRA_STATUS, -1) ?: -1
            val pct = if (level >= 0 && scale > 0) (level * 100) / scale else 100
            val charging = status == BatteryManager.BATTERY_STATUS_CHARGING ||
                status == BatteryManager.BATTERY_STATUS_FULL
            Pair(pct, charging)
        } catch (_: Throwable) {
            Pair(100, false)
        }
    }

    /**
     * Collects status for ALL 5 privileged backends. Must be run off the UI thread
     * when probing the localhost Manual ADB socket / active binder pull.
     */
    fun getStatusMap(context: Context, requestedBackend: String? = null): Map<String, Any> {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val activeBackend = requestedBackend ?: prefs.getString("backend", BACKEND_SHIZUKU) ?: BACKEND_SHIZUKU

        // Actively probe binders so freshly started managers are detected immediately
        ensureShizukuBinder(context, waitMs = 350)
        PorterBridge.tryPullFromProvider(context)
        SheveryBridge.connectFast(context)

        val shizukuRunning = isShizukuRunning()
        val shizukuGranted = if (shizukuRunning) isPermissionGranted() else false
        val shizukuUid = try {
            if (shizukuRunning) Shizuku.getUid() else -1
        } catch (_: Throwable) {
            -1
        }

        val porterRunning = PorterBridge.isRunning()
        val porterGranted = if (porterRunning) PorterBridge.isGranted() else false
        val porterUid = PorterBridge.getUid()

        val dhizukuRunning = DhizukuBridge.isRunning(context)
        val dhizukuGranted = if (dhizukuRunning) DhizukuBridge.isGranted(context) else false

        val sheveryRunning = SheveryBridge.isRunning()
        val sheveryGranted = if (sheveryRunning) SheveryBridge.isGranted(context) else false
        val sheveryUid = SheveryBridge.getUid()

        val (manualRunning, manualUid) = PergamenAdbDaemon.queryStatus()

        val backends = mapOf(
            BACKEND_SHIZUKU to mapOf(
                "installed" to isShizukuInstalled(context),
                "running" to shizukuRunning,
                "granted" to shizukuGranted,
                "uid" to shizukuUid
            ),
            BACKEND_PORTER to mapOf(
                "installed" to PorterBridge.isInstalled(context),
                "running" to porterRunning,
                "granted" to porterGranted,
                "uid" to porterUid
            ),
            BACKEND_DHIZUKU to mapOf(
                "installed" to DhizukuBridge.isInstalled(context),
                "running" to dhizukuRunning,
                "granted" to dhizukuGranted,
                "uid" to if (dhizukuRunning) 1000 else -1
            ),
            BACKEND_SHEVERY to mapOf(
                "installed" to SheveryBridge.isInstalled(context),
                "running" to sheveryRunning,
                "granted" to sheveryGranted,
                "uid" to sheveryUid
            ),
            BACKEND_MANUAL_ADB to mapOf(
                "installed" to true,
                "running" to manualRunning,
                "granted" to manualRunning,
                "uid" to manualUid
            )
        )

        val selectedMap = backends[activeBackend] ?: backends[BACKEND_SHIZUKU]!!
        val (batteryPct, charging) = getBatteryInfo(context)
        val wifi = isOnWifi(context)

        return mapOf(
            "running" to (selectedMap["running"] == true),
            "granted" to (selectedMap["granted"] == true),
            "installed" to (selectedMap["installed"] == true),
            "uid" to ((selectedMap["uid"] as? Int) ?: -1),
            "backend" to activeBackend,
            "backends" to backends,
            "adbCommand" to MANUAL_ADB_COMMAND,
            "wifi" to wifi,
            "batteryLevel" to batteryPct,
            "charging" to charging
        )
    }

    fun requestPermission(
        context: Context,
        activity: Activity?,
        backend: String,
        onResult: (Boolean) -> Unit
    ) {
        when (backend) {
            BACKEND_PORTER -> {
                thread {
                    PorterBridge.tryPullFromProvider(context)
                    Handler(Looper.getMainLooper()).post {
                        PorterBridge.requestPermission(context, onResult)
                    }
                }
            }
            BACKEND_DHIZUKU -> {
                Handler(Looper.getMainLooper()).post {
                    DhizukuBridge.requestPermission(context, onResult)
                }
            }
            BACKEND_SHEVERY -> {
                thread {
                    SheveryBridge.connectFast(context)
                    Handler(Looper.getMainLooper()).post {
                        SheveryBridge.requestPermission(context, onResult)
                    }
                }
            }
            BACKEND_MANUAL_ADB -> {
                thread {
                    val (running, _) = PergamenAdbDaemon.queryStatus()
                    Handler(Looper.getMainLooper()).post {
                        onResult(running)
                    }
                }
            }
            else -> {
                // Shizuku: ensure binder on worker thread first, then trigger native dialog on UI thread!
                thread {
                    val running = ensureShizukuBinder(context, waitMs = 750)
                    Handler(Looper.getMainLooper()).post {
                        if (!running) {
                            onResult(false)
                            return@post
                        }
                        if (isPermissionGranted()) {
                            onResult(true)
                            return@post
                        }
                        requestShizukuPermissionOnMain(context, activity, onResult)
                    }
                }
            }
        }
    }

    private fun requestShizukuPermissionOnMain(
        context: Context,
        activity: Activity?,
        onResult: (Boolean) -> Unit
    ) {
        try {
            if (Shizuku.isPreV11()) {
                if (activity != null) {
                    pendingRuntimePermCallback = onResult
                    ActivityCompat.requestPermissions(
                        activity,
                        arrayOf("moe.shizuku.manager.permission.API_V23"),
                        SHIZUKU_REQ_CODE
                    )
                } else {
                    onResult(false)
                }
                return
            }

            if (Shizuku.shouldShowRequestPermissionRationale()) {
                // User previously checked "Deny and don't ask again" in Shizuku — open Shizuku app for them
                try {
                    val launchIntent = context.packageManager
                        .getLaunchIntentForPackage("moe.shizuku.privileged.api")
                        ?.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    if (launchIntent != null) {
                        context.startActivity(launchIntent)
                    }
                } catch (_: Throwable) {
                }
                onResult(false)
                return
            }

            activePermListener?.let {
                try {
                    Shizuku.removeRequestPermissionResultListener(it)
                } catch (_: Throwable) {
                }
            }

            val listener = object : Shizuku.OnRequestPermissionResultListener {
                override fun onRequestPermissionResult(requestCode: Int, grantResult: Int) {
                    if (requestCode == SHIZUKU_REQ_CODE) {
                        try {
                            Shizuku.removeRequestPermissionResultListener(this)
                        } catch (_: Throwable) {
                        }
                        if (activePermListener === this) {
                            activePermListener = null
                        }
                        Handler(Looper.getMainLooper()).post {
                            onResult(grantResult == PackageManager.PERMISSION_GRANTED)
                        }
                    }
                }
            }
            activePermListener = listener
            Shizuku.addRequestPermissionResultListener(listener)
            Shizuku.requestPermission(SHIZUKU_REQ_CODE)
        } catch (e: Throwable) {
            Log.e(TAG, "requestShizukuPermissionOnMain failed", e)
            onResult(false)
        }
    }

    fun installApkWithBackend(context: Context, apkFile: File, preferredBackend: String? = null): Pair<Boolean, String> {
        if (!apkFile.exists()) {
            return Pair(false, "APK file does not exist: ${apkFile.absolutePath}")
        }
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val primary = preferredBackend ?: prefs.getString("backend", BACKEND_SHIZUKU) ?: BACKEND_SHIZUKU

        // Try preferred backend first, then gracefully fall back to any active/granted backend
        val order = listOf(
            primary,
            BACKEND_SHIZUKU,
            BACKEND_PORTER,
            BACKEND_SHEVERY,
            BACKEND_DHIZUKU,
            BACKEND_MANUAL_ADB
        ).distinct()

        var lastError = "No privileged backend is active and authorized."
        for (b in order) {
            when (b) {
                BACKEND_SHIZUKU -> {
                    ensureShizukuBinder(context, waitMs = 400)
                    if (isPermissionGranted()) {
                        val res = installApkViaShizuku(apkFile)
                        if (res.first) return res
                        lastError = res.second
                    }
                }
                BACKEND_PORTER -> {
                    PorterBridge.tryPullFromProvider(context)
                    if (PorterBridge.isGranted()) {
                        val res = PorterBridge.installApkSilently(apkFile)
                        if (res.first) return res
                        lastError = res.second
                    }
                }
                BACKEND_DHIZUKU -> {
                    if (DhizukuBridge.isGranted(context)) {
                        val res = DhizukuBridge.installApkSilently(context, apkFile)
                        if (res.first) return res
                        lastError = res.second
                    }
                }
                BACKEND_SHEVERY -> {
                    if (SheveryBridge.isGranted(context)) {
                        val res = SheveryBridge.installApkSilently(context, apkFile)
                        if (res.first) return res
                        lastError = res.second
                    }
                }
                BACKEND_MANUAL_ADB -> {
                    val (running, _) = PergamenAdbDaemon.queryStatus()
                    if (running) {
                        val res = PergamenAdbDaemon.installApkViaDaemon(apkFile)
                        if (res.first) return res
                        lastError = res.second
                    }
                }
            }
        }
        return Pair(false, lastError)
    }

    private fun installApkViaShizuku(apkFile: File): Pair<Boolean, String> {
        return try {
            val newProcessMethod = Shizuku::class.java.getDeclaredMethod(
                "newProcess",
                Array<String>::class.java,
                Array<String>::class.java,
                String::class.java
            ).apply { isAccessible = true }

            val tmpPath = "/data/local/tmp/pergamen_shizuku_update.apk"
            val cmd = "cat > $tmpPath && pm install -r $tmpPath; code=\$?; rm -f $tmpPath; exit \$code"
            val process = newProcessMethod.invoke(
                null,
                arrayOf("sh", "-c", cmd),
                null,
                null
            ) as Process

            apkFile.inputStream().use { input ->
                process.outputStream.use { output ->
                    input.copyTo(output)
                }
            }

            val stdOut = process.inputStream.bufferedReader().readText().trim()
            val stdErr = process.errorStream.bufferedReader().readText().trim()
            val exitCode = process.waitFor()

            if (exitCode == 0 || stdOut.contains("Success", ignoreCase = true)) {
                Pair(true, stdOut.ifEmpty { "Success" })
            } else {
                Pair(false, "Exit $exitCode: $stdOut $stdErr".trim())
            }
        } catch (e: Throwable) {
            Log.e(TAG, "installApkViaShizuku failed", e)
            Pair(false, e.message ?: "Unknown Shizuku install error")
        }
    }

    fun syncSchedule(
        context: Context,
        enabled: Boolean,
        startHour: Int,
        endHour: Int,
        backend: String? = null
    ) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val edit = prefs.edit()
            .putBoolean("enabled", enabled)
            .putInt("start_hour", startHour.coerceIn(0, 23))
            .putInt("end_hour", endHour.coerceIn(0, 23))
        if (!backend.isNullOrEmpty()) {
            edit.putString("backend", backend)
        }
        edit.apply()

        val wm = WorkManager.getInstance(context)
        if (!enabled) {
            wm.cancelUniqueWork(WORK_NAME)
            return
        }

        val constraints = Constraints.Builder()
            .setRequiredNetworkType(NetworkType.UNMETERED)
            .build()

        val workRequest = PeriodicWorkRequestBuilder<ShizukuAutoUpdateWorker>(
            1, TimeUnit.HOURS
        )
            .setConstraints(constraints)
            .build()

        wm.enqueueUniquePeriodicWork(
            WORK_NAME,
            ExistingPeriodicWorkPolicy.UPDATE,
            workRequest
        )
    }

    fun isHourInWindow(currentHour: Int, startHour: Int, endHour: Int): Boolean {
        if (startHour == endHour) return true
        return if (startHour < endHour) {
            currentHour >= startHour && currentHour < endHour
        } else {
            currentHour >= startHour || currentHour < endHour
        }
    }

    fun isRemoteNewer(currentVersion: String, remoteTag: String): Boolean {
        val curParts = currentVersion.trim().removePrefix("v").split("+")[0].split(".")
            .map { it.toIntOrNull() ?: 0 }
        val remParts = remoteTag.trim().removePrefix("v").split("+")[0].split(".")
            .map { it.toIntOrNull() ?: 0 }
        val maxLen = maxOf(curParts.size, remParts.size)
        for (i in 0 until maxLen) {
            val c = curParts.getOrElse(i) { 0 }
            val r = remParts.getOrElse(i) { 0 }
            if (r > c) return true
            if (r < c) return false
        }
        return false
    }
}

class ShizukuAutoUpdateWorker(
    private val ctx: Context,
    params: WorkerParameters
) : Worker(ctx, params) {

    override fun doWork(): Result {
        return try {
            val prefs = ctx.getSharedPreferences("pergamen_shizuku_prefs", Context.MODE_PRIVATE)
            if (!prefs.getBoolean("enabled", false)) return Result.success()

            val startHour = prefs.getInt("start_hour", 2)
            val endHour = prefs.getInt("end_hour", 6)
            val preferredBackend = prefs.getString("backend", ShizukuUpdateManager.BACKEND_SHIZUKU)
            val currentHour = Calendar.getInstance().get(Calendar.HOUR_OF_DAY)

            if (!ShizukuUpdateManager.isHourInWindow(currentHour, startHour, endHour)) {
                return Result.success()
            }

            // Require Wi-Fi AND (charging OR battery > 20%)
            if (!ShizukuUpdateManager.isOnWifi(ctx)) {
                return Result.success()
            }
            val (batteryPct, isCharging) = ShizukuUpdateManager.getBatteryInfo(ctx)
            if (!isCharging && batteryPct <= 20) {
                return Result.success()
            }

            val status = ShizukuUpdateManager.getStatusMap(ctx, preferredBackend)
            val backends = status["backends"] as? Map<*, *>
            val anyReady = backends?.values?.any {
                (it as? Map<*, *>)?.get("granted") == true
            } == true
            if (!anyReady) {
                return Result.success()
            }

            val installedVer = ctx.packageManager.getPackageInfo(ctx.packageName, 0).versionName ?: "0.0.0"

            val apiConn = (URL("https://api.github.com/repos/materadetzky/pergamen/releases/latest")
                .openConnection() as HttpURLConnection).apply {
                connectTimeout = 10000
                readTimeout = 15000
                setRequestProperty("Accept", "application/vnd.github+json")
                setRequestProperty("User-Agent", "Pergamen-AutoUpdater")
            }

            if (apiConn.responseCode != 200) return Result.success()
            val body = apiConn.inputStream.bufferedReader().use { it.readText() }
            val json = JSONObject(body)
            val tagName = json.optString("tag_name", "")
            if (tagName.isEmpty() || !ShizukuUpdateManager.isRemoteNewer(installedVer, tagName)) {
                return Result.success()
            }

            val lastInstalledTag = prefs.getString("last_auto_installed_tag", "") ?: ""
            if (lastInstalledTag == tagName) return Result.success()

            val assets = json.optJSONArray("assets") ?: return Result.success()
            var apkUrl: String? = null
            for (i in 0 until assets.length()) {
                val asset = assets.getJSONObject(i)
                val dl = asset.optString("browser_download_url", "")
                if (dl.lowercase().endsWith(".apk")) {
                    apkUrl = dl
                    break
                }
            }
            if (apkUrl.isNullOrEmpty()) return Result.success()

            val apkFile = File(ctx.cacheDir, "pergamen_auto_${tagName}.apk")
            val dlConn = (URL(apkUrl).openConnection() as HttpURLConnection).apply {
                instanceFollowRedirects = true
                connectTimeout = 15000
                readTimeout = 60000
                setRequestProperty("User-Agent", "Pergamen-AutoUpdater")
            }
            if (dlConn.responseCode !in 200..299) return Result.retry()

            dlConn.inputStream.use { input ->
                FileOutputStream(apkFile).use { output ->
                    input.copyTo(output)
                }
            }

            val notifier = AlertNotificationManager(ctx)
            notifier.showNotification(
                7701,
                AlertNotificationManager.CHANNEL_UPDATES,
                "Pergamen ($tagName)",
                "Background silent update in progress..."
            )

            val (ok, msg) = ShizukuUpdateManager.installApkWithBackend(ctx, apkFile, preferredBackend)
            apkFile.delete()

            if (ok) {
                prefs.edit().putString("last_auto_installed_tag", tagName).apply()
            } else {
                Log.w("ShizukuAutoUpdateWorker", "Silent install failed: $msg")
            }
            Result.success()
        } catch (e: Throwable) {
            Log.e("ShizukuAutoUpdateWorker", "Auto-update worker error", e)
            Result.success()
        }
    }
}
