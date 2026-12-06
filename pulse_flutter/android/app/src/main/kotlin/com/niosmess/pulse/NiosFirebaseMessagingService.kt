package com.niosmess.pulse

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Person
import android.app.RemoteInput
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Color
import android.graphics.drawable.Icon
import android.os.Build
import android.util.Log
import com.google.firebase.messaging.RemoteMessage
import io.flutter.plugins.firebase.messaging.FlutterFirebaseMessagingService
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL
import java.util.Locale

/**
 * Native FCM receiver that handles background data-only pushes directly inside
 * `libnios_core.so` via [NiosCoreJni] without starting a Dart VM.
 *
 * Supports:
 * - Ordinary E2EE local decryption (while Double Ratchet stays redacted)
 * - Android 12-16 `Notification.CallStyle` with native status-bar chip & actions
 * - Android 11+ Bubbles API (`BubbleMetadata`)
 * - Native Inline Reply (`RemoteInput`) + Mark as Read
 * - Inline photo thumbnail preview in the notification shade for ordinary chats
 */
class NiosFirebaseMessagingService : FlutterFirebaseMessagingService() {
    companion object {
        private const val TAG = "NiosFcmNative"
        private const val BRAND_FOREST_HEX = "#1D4D3E"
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
                val chatId = remoteMessage.data["chat_id"]?.toLongOrNull()
                    ?: remoteMessage.data["chatId"]?.toLongOrNull()
                    ?: 0L
                val isSecret = decision.optBoolean("is_secret", false)
                val isCall = decision.optBoolean("is_call", false)
                val imageUrl = if (!isCall && !isSecret) {
                    remoteMessage.data["thumbnail_url"]
                        ?: remoteMessage.data["image_url"]
                        ?: remoteMessage.data["media_preview_url"]
                } else {
                    null
                }
                showNativeNotification(
                    channelId = decision.optString("channel_id", "niosmess_messages"),
                    notificationId = decision.optInt("notification_id", 1001),
                    title = decision.optString("title", "NiosMess"),
                    body = decision.optString("body", ""),
                    route = decision.optString("route", "/main/chats"),
                    chatId = chatId,
                    isCall = isCall,
                    isSecret = isSecret,
                    imageUrl = imageUrl,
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

    private fun fetchThumbnailBitmap(urlString: String?): Bitmap? {
        if (urlString.isNullOrBlank()) return null
        if (!urlString.startsWith("https://", ignoreCase = true)) return null
        return try {
            val conn = (URL(urlString).openConnection() as HttpURLConnection).apply {
                connectTimeout = 2000
                readTimeout = 2500
                instanceFollowRedirects = true
            }
            conn.inputStream.use { stream ->
                val raw = BitmapFactory.decodeStream(stream) ?: return null
                val maxSide = 512
                if (raw.width <= maxSide && raw.height <= maxSide) {
                    raw
                } else {
                    val scale = maxSide.toFloat() / maxOf(raw.width, raw.height).toFloat()
                    val scaled = Bitmap.createScaledBitmap(
                        raw,
                        (raw.width * scale).toInt().coerceAtLeast(1),
                        (raw.height * scale).toInt().coerceAtLeast(1),
                        true,
                    )
                    raw.recycle()
                    scaled
                }
            }
        } catch (_: Throwable) {
            null
        }
    }

    private fun showNativeNotification(
        channelId: String,
        notificationId: Int,
        title: String,
        body: String,
        route: String,
        chatId: Long,
        isCall: Boolean,
        isSecret: Boolean,
        imageUrl: String?,
    ) {
        val manager = getSystemService(NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channelName = if (isCall) "NiosMess Calls" else "NiosMess Messages"
            manager.createNotificationChannel(
                NotificationChannel(channelId, channelName, NotificationManager.IMPORTANCE_HIGH),
            )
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

        builder
            .setSmallIcon(R.drawable.ic_notification)
            .setColor(Color.parseColor(BRAND_FOREST_HEX))
            .setContentTitle(title)
            .setContentText(body)
            .setContentIntent(pending)
            .setAutoCancel(true)
            .setCategory(if (isCall) Notification.CATEGORY_CALL else Notification.CATEGORY_MESSAGE)

        // Android 12-16 native CallStyle (renders system call chip in status bar + colored Accept/Decline pills)
        if (isCall && Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val caller = Person.Builder()
                .setName(title)
                .setImportant(true)
                .build()
            val answerIntent = Intent(this, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
                putExtra("nios_route", route)
                putExtra("nios_call_action", "accept")
            }
            val answerPending = PendingIntent.getActivity(
                this,
                notificationId xor 0x4001,
                answerIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
            val declineIntent = Intent(this, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
                putExtra("nios_route", route)
                putExtra("nios_call_action", "decline")
            }
            val declinePending = PendingIntent.getActivity(
                this,
                notificationId xor 0x4002,
                declineIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
            builder
                .setStyle(Notification.CallStyle.forIncomingCall(caller, declinePending, answerPending))
                .setOngoing(true)
                .setFullScreenIntent(pending, true)
                .setTimeoutAfter(60_000L)
        } else if (!isCall) {
            val previewBitmap = fetchThumbnailBitmap(imageUrl)
            if (previewBitmap != null) {
                builder
                    .setLargeIcon(previewBitmap)
                    .setStyle(
                        Notification.BigPictureStyle()
                            .bigPicture(previewBitmap)
                            .bigLargeIcon(null as Bitmap?)
                            .setSummaryText(body),
                    )
            } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                val me = Person.Builder().setName("NiosMess").build()
                val sender = Person.Builder().setName(title).build()
                val style = Notification.MessagingStyle(me)
                    .setConversationTitle(title)
                    .addMessage(body, System.currentTimeMillis(), sender)
                builder.setStyle(style)
            }
        }

        // Android 11+ Bubbles API for ordinary conversations (links to ShortcutManager chat_$chatId)
        if (!isCall && !isSecret && chatId > 0L && Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            try {
                val bubbleIntent = Intent(this, MainActivity::class.java).apply {
                    action = Intent.ACTION_VIEW
                    flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
                    putExtra("nios_route", "/chat/$chatId")
                }
                val bubbleFlags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_MUTABLE
                } else {
                    PendingIntent.FLAG_UPDATE_CURRENT
                }
                val bubblePending = PendingIntent.getActivity(
                    this,
                    notificationId xor 0x3003,
                    bubbleIntent,
                    bubbleFlags,
                )
                val bubbleMeta = Notification.BubbleMetadata.Builder(
                    bubblePending,
                    Icon.createWithResource(this, R.drawable.ic_notification),
                )
                    .setDesiredHeight(600)
                    .setAutoExpandBubble(false)
                    .setSuppressNotification(false)
                    .build()
                builder.setShortcutId("chat_$chatId")
                builder.setBubbleMetadata(bubbleMeta)
            } catch (_: Throwable) {}
        }

        // Native Inline Reply (RemoteInput) + Mark as Read for ordinary chat messages
        if (!isCall && !isSecret && chatId > 0L && Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            val isRu = Locale.getDefault().language.startsWith("ru", ignoreCase = true)
            val replyLabel = if (isRu) "Ответить" else "Reply"
            val readLabel = if (isRu) "Прочитано" else "Mark as read"

            val remoteInput = RemoteInput.Builder(NiosNotificationActionReceiver.KEY_TEXT_REPLY)
                .setLabel(replyLabel)
                .build()

            val replyIntent = Intent(this, NiosNotificationActionReceiver::class.java).apply {
                action = NiosNotificationActionReceiver.ACTION_INLINE_REPLY
                putExtra(NiosNotificationActionReceiver.EXTRA_CHAT_ID, chatId)
                putExtra(NiosNotificationActionReceiver.EXTRA_NOTIFICATION_ID, notificationId)
            }
            val replyFlags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_MUTABLE
            } else {
                PendingIntent.FLAG_UPDATE_CURRENT
            }
            val replyPendingIntent = PendingIntent.getBroadcast(
                this,
                notificationId xor 0x1001,
                replyIntent,
                replyFlags,
            )
            val replyAction = Notification.Action.Builder(
                Icon.createWithResource(this, R.drawable.ic_notification),
                replyLabel,
                replyPendingIntent,
            )
                .addRemoteInput(remoteInput)
                .setAllowGeneratedReplies(true)
                .build()
            builder.addAction(replyAction)

            val readIntent = Intent(this, NiosNotificationActionReceiver::class.java).apply {
                action = NiosNotificationActionReceiver.ACTION_MARK_READ
                putExtra(NiosNotificationActionReceiver.EXTRA_CHAT_ID, chatId)
                putExtra(NiosNotificationActionReceiver.EXTRA_NOTIFICATION_ID, notificationId)
            }
            val readPendingIntent = PendingIntent.getBroadcast(
                this,
                notificationId xor 0x2002,
                readIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
            val readAction = Notification.Action.Builder(
                Icon.createWithResource(this, R.drawable.ic_notification),
                readLabel,
                readPendingIntent,
            ).build()
            builder.addAction(readAction)
        }

        manager.notify(notificationId, builder.build())
    }
}
