package com.niosmess.pulse

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Intent
import android.os.Build
import android.util.Log
import com.google.firebase.messaging.RemoteMessage
import io.flutter.plugins.firebase.messaging.FlutterFirebaseMessagingService
import org.json.JSONObject

/**
 * Native FCM receiver that handles background data-only pushes directly inside
 * `libnios_core.so` via [NiosCoreJni] without starting a Dart VM.
 *
 * When the Flutter UI is attached in foreground (or `libnios_core.so` cannot be
 * loaded), delegates seamlessly to [FlutterFirebaseMessagingService].
 */
class NiosFirebaseMessagingService : FlutterFirebaseMessagingService() {
    companion object {
        private const val TAG = "NiosFcmNative"
    }

    override fun onMessageReceived(remoteMessage: RemoteMessage) {
        if (remoteMessage.notification != null || remoteMessage.data.isEmpty()) {
            super.onMessageReceived(remoteMessage)
            return
        }

        if (!NiosCoreJni.ensureLoaded()) {
            super.onMessageReceived(remoteMessage)
            return
        }

        try {
            val payload = JSONObject()
            for ((k, v) in remoteMessage.data) {
                payload.put(k, v)
            }
            val rawDecision = NiosCoreJni.nativeDaemonIngestFcm(payload.toString())
            val decision = JSONObject(rawDecision)
            val show = decision.optBoolean("show", false)
            val reason = decision.optString("suppressed_reason", "")

            if (show) {
                showNativeNotification(
                    channelId = decision.optString("channel_id", "niosmess_messages"),
                    notificationId = decision.optInt("notification_id", 1001),
                    title = decision.optString("title", "NiosMess"),
                    body = decision.optString("body", ""),
                    route = decision.optString("route", "/main/chats"),
                    isCall = decision.optBoolean("is_call", false),
                )
                return
            }

            if (reason == "ui_attached") {
                super.onMessageReceived(remoteMessage)
                return
            }
            // Suppressed by account_mismatch / duplicate / silent_control:
            // intentionally do NOT wake up the Dart VM.
        } catch (t: Throwable) {
            Log.w(TAG, "Native FCM handling failed, falling back to Flutter: ${t.message}")
            super.onMessageReceived(remoteMessage)
        }
    }

    private fun showNativeNotification(
        channelId: String,
        notificationId: Int,
        title: String,
        body: String,
        route: String,
        isCall: Boolean,
    ) {
        val manager = getSystemService(NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val importance = if (isCall) {
                NotificationManager.IMPORTANCE_HIGH
            } else {
                NotificationManager.IMPORTANCE_DEFAULT
            }
            val channelName = if (isCall) "NiosMess Calls" else "NiosMess Messages"
            manager.createNotificationChannel(NotificationChannel(channelId, channelName, importance))
        }

        val launchIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra("nios_route", route)
        }
        val pending = PendingIntent.getActivity(
            this,
            notificationId,
            launchIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, channelId)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }

        val notification = builder
            .setSmallIcon(R.drawable.ic_notification)
            .setContentTitle(title)
            .setContentText(body)
            .setContentIntent(pending)
            .setAutoCancel(true)
            .setCategory(if (isCall) Notification.CATEGORY_CALL else Notification.CATEGORY_MESSAGE)
            .build()

        manager.notify(notificationId, notification)
    }
}
