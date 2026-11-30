package com.macrosnap.macro_snap

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Intent
import com.google.firebase.auth.FirebaseAuth
import com.google.firebase.messaging.FirebaseMessagingService
import com.google.firebase.messaging.RemoteMessage

class AdminAlertService : FirebaseMessagingService() {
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
        if (!manager.areNotificationsEnabled()) return
        val channelId = "macrosnap_admin_alerts"
        manager.createNotificationChannel(
            NotificationChannel(channelId, "Admin alerts", NotificationManager.IMPORTANCE_HIGH),
        )
        val openApp = PendingIntent.getActivity(
            this, 0,
            Intent(this, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP),
            PendingIntent.FLAG_IMMUTABLE,
        )
        val notification = Notification.Builder(this, channelId)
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
