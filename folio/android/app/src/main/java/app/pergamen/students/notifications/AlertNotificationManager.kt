package app.pergamen.students.notifications

import android.app.Activity
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import androidx.core.app.ActivityCompat
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat
import app.pergamen.students.MainActivity
import app.pergamen.students.R

class AlertNotificationManager(private val context: Context) {

    companion object {
        const val CHANNEL_GRADES = "pergamen_grades"
        const val CHANNEL_ABSENCES = "pergamen_absences"
        const val CHANNEL_MESSAGES = "pergamen_messages"
        const val CHANNEL_LESSONS = "pergamen_lessons"
        const val CHANNEL_UPDATES = "pergamen_updates"
        private const val REQ_POST_NOTIFICATIONS = 9901
    }

    init {
        ensureChannels()
    }

    fun ensureChannels() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val nm = notificationManager()
        val defs = listOf(
            Triple(CHANNEL_GRADES, "Új jegyek", "Értesítés új osztályzatokról és értékelésekről"),
            Triple(CHANNEL_ABSENCES, "Hiányzások és késések", "Értesítés új hiányzásról vagy késésről"),
            Triple(CHANNEL_MESSAGES, "Üzenetek", "Értesítés új e-KRÉTA üzenetekről"),
            Triple(CHANNEL_LESSONS, "Órarend változások", "Értesítés elmaradó vagy helyettesített órákról"),
            Triple(CHANNEL_UPDATES, "Frissítések", "Automatikus Pergamen frissítési értesítések")
        )
        for ((id, name, desc) in defs) {
            val ch = NotificationChannel(id, name, NotificationManager.IMPORTANCE_HIGH).apply {
                description = desc
                enableVibration(true)
                setShowBadge(true)
            }
            nm.createNotificationChannel(ch)
        }
    }

    fun hasPermission(): Boolean {
        return if (Build.VERSION.SDK_INT >= 33) {
            ContextCompat.checkSelfPermission(
                context,
                "android.permission.POST_NOTIFICATIONS"
            ) == PackageManager.PERMISSION_GRANTED
        } else {
            true
        }
    }

    fun requestPermissionIfNeeded(activity: Activity?) {
        if (activity == null) return
        if (Build.VERSION.SDK_INT >= 33 && !hasPermission()) {
            ActivityCompat.requestPermissions(
                activity,
                arrayOf("android.permission.POST_NOTIFICATIONS"),
                REQ_POST_NOTIFICATIONS
            )
        }
    }

    fun showNotification(id: Int, channelId: String?, title: String, body: String) {
        ensureChannels()
        val resolvedChannel = when (channelId) {
            CHANNEL_GRADES, CHANNEL_ABSENCES, CHANNEL_MESSAGES, CHANNEL_LESSONS, CHANNEL_UPDATES -> channelId
            else -> CHANNEL_GRADES
        }

        val pendingIntent = PendingIntent.getActivity(
            context,
            id,
            Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
            },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val notification = NotificationCompat.Builder(context, resolvedChannel)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(NotificationCompat.BigTextStyle().bigText(body))
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setDefaults(NotificationCompat.DEFAULT_ALL)
            .setAutoCancel(true)
            .setContentIntent(pendingIntent)
            .build()

        try {
            notificationManager().notify(id, notification)
        } catch (_: SecurityException) {
            // Permission not granted on Android 13+
        }
    }

    private fun notificationManager(): NotificationManager =
        context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
}
