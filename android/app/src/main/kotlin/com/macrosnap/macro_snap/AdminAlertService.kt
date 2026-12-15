package com.macrosnap.macro_snap

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import com.google.firebase.auth.FirebaseAuth
import com.google.firebase.messaging.FirebaseMessagingService
import com.google.firebase.messaging.RemoteMessage

class AdminAlertService : FirebaseMessagingService() {
    companion object {
        const val CHANNEL_ID = "macrosnap_admin_alerts"
        const val EXTRA_DESTINATION = "macrosnap.notification_destination"
        const val TARGET_ADMIN_DASHBOARD = "admin_dashboard"

        fun notificationsEnabled(context: Context): Boolean {
            val manager = context.getSystemService(NotificationManager::class.java)
            return manager.areNotificationsEnabled() &&
                manager.getNotificationChannel(CHANNEL_ID)?.importance != NotificationManager.IMPORTANCE_NONE
        }
    }

    override fun onMessageReceived(message: RemoteMessage) {
        val ownerUid = message.data["ownerUid"] ?: return
        val eventId = message.data["eventId"] ?: return
        if (FirebaseAuth.getInstance().currentUser?.uid != ownerUid) return
        val (title, body) = when (message.data["type"]) {
            "play_install" -> "New Google Play install" to "MacroSnap opened from a new Google Play install."
            "new_subscription" -> "New MacroSnap Pro subscription" to "The first subscription payment was captured."
            else -> return
        }
        val manager = getSystemService(NotificationManager::class.java)
        if (!notificationsEnabled(this)) return
        manager.createNotificationChannel(
            NotificationChannel(CHANNEL_ID, "Admin alerts", NotificationManager.IMPORTANCE_HIGH),
        )
        val openApp = PendingIntent.getActivity(
            this, 0,
            Intent(this, MainActivity::class.java)
                .putExtra(EXTRA_DESTINATION, TARGET_ADMIN_DASHBOARD)
                .addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        val notification = Notification.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_notification)
            .setContentTitle(title)
            .setContentText(body)
            .setVisibility(Notification.VISIBILITY_PRIVATE)
            .setOnlyAlertOnce(true)
            .setAutoCancel(true)
            .setContentIntent(openApp)
            .build()
        manager.notify(eventId, 0, notification)
    }
}
