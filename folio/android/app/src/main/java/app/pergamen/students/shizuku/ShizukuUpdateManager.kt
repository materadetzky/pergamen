package app.pergamen.students.shizuku

import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.os.BatteryManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.util.Log
import androidx.work.Constraints
import androidx.work.ExistingPeriodicWorkPolicy
import androidx.work.NetworkType
import androidx.work.PeriodicWorkRequestBuilder
import androidx.work.WorkManager
import androidx.work.Worker
import androidx.work.WorkerParameters
import app.pergamen.students.notifications.AlertNotificationManager
import org.json.JSONObject
import rikka.shizuku.Shizuku
import java.io.File
import java.io.FileOutputStream
import java.net.HttpURLConnection
import java.net.URL
import java.util.Calendar
import java.util.concurrent.TimeUnit

object ShizukuUpdateManager {
    private const val TAG = "Pergamen.Shizuku"
    private const val PREFS_NAME = "pergamen_shizuku_prefs"
    private const val WORK_NAME = "pergamen_shizuku_auto_update"
    private const val SHIZUKU_REQ_CODE = 4242

    private var activePermListener: Shizuku.OnRequestPermissionResultListener? = null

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

    fun getStatusMap(context: Context): Map<String, Any> {
        val running = isShizukuRunning()
        val granted = if (running) isPermissionGranted() else false
        val uid = try {
            if (running) Shizuku.getUid() else -1
        } catch (_: Throwable) {
            -1
        }
        val (batteryPct, charging) = getBatteryInfo(context)
        val wifi = isOnWifi(context)
        return mapOf(
            "running" to running,
            "granted" to granted,
            "uid" to uid,
            "wifi" to wifi,
            "batteryLevel" to batteryPct,
            "charging" to charging
        )
    }

    fun requestPermission(onResult: (Boolean) -> Unit) {
        if (!isShizukuRunning()) {
            onResult(false)
            return
        }
        if (isPermissionGranted()) {
            onResult(true)
            return
        }

        try {
            activePermListener?.let {
                try {
                    Shizuku.removeRequestPermissionResultListener(it)
                } catch (_: Throwable) {}
            }

            val listener = object : Shizuku.OnRequestPermissionResultListener {
                override fun onRequestPermissionResult(requestCode: Int, grantResult: Int) {
                    if (requestCode == SHIZUKU_REQ_CODE) {
                        try {
                            Shizuku.removeRequestPermissionResultListener(this)
                        } catch (_: Throwable) {}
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
            Log.e(TAG, "requestPermission failed", e)
            onResult(false)
        }
    }

    fun installApkSilently(apkFile: File): Pair<Boolean, String> {
        if (!apkFile.exists()) {
            return Pair(false, "APK file does not exist: ${apkFile.absolutePath}")
        }
        if (!isPermissionGranted()) {
            return Pair(false, "Shizuku permission is not granted or Shizuku is not running.")
        }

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
            Log.e(TAG, "installApkSilently failed", e)
            Pair(false, e.message ?: "Unknown Shizuku install error")
        }
    }

    fun syncSchedule(context: Context, enabled: Boolean, startHour: Int, endHour: Int) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        prefs.edit()
            .putBoolean("enabled", enabled)
            .putInt("start_hour", startHour.coerceIn(0, 23))
            .putInt("end_hour", endHour.coerceIn(0, 23))
            .apply()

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
            // Overnight window, e.g. 22:00 -> 06:00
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

            if (!ShizukuUpdateManager.isPermissionGranted()) {
                return Result.success()
            }

            val installedVer = ctx.packageManager.getPackageInfo(ctx.packageName, 0).versionName ?: "0.0.0"

            // Fetch latest release from GitHub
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

            // Prevent re-installing the exact same tag repeatedly if already attempted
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

            // Download APK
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
                "Pergamen automatikus frissítés ($tagName)",
                "Az új verzió háttérbeli telepítése folyamatban Shizuku segítségével..."
            )

            val (ok, msg) = ShizukuUpdateManager.installApkSilently(apkFile)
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
