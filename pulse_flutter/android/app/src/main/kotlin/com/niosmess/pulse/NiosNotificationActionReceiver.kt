package com.niosmess.pulse

import android.app.NotificationManager
import android.app.RemoteInput
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import java.util.concurrent.ConcurrentLinkedQueue

/**
 * Receives native Android notification actions ("Inline Reply" via [RemoteInput]
 * and "Mark as Read") posted by [NiosFirebaseMessagingService].
 *
 * Cancels the notification immediately for crisp feedback and queues the action
 * for delivery to Flutter's `MainShellScreen` via `app.niosmess/daemon`.
 */
class NiosNotificationActionReceiver : BroadcastReceiver() {
    companion object {
        const val ACTION_INLINE_REPLY = "com.niosmess.pulse.ACTION_INLINE_REPLY"
        const val ACTION_MARK_READ = "com.niosmess.pulse.ACTION_MARK_READ"
        const val KEY_TEXT_REPLY = "key_text_reply"
        const val EXTRA_CHAT_ID = "extra_chat_id"
        const val EXTRA_NOTIFICATION_ID = "extra_notification_id"

        private val pendingActions = ConcurrentLinkedQueue<Map<String, Any>>()

        fun drainPendingActions(): List<Map<String, Any>> {
            val out = mutableListOf<Map<String, Any>>()
            while (true) {
                val item = pendingActions.poll() ?: break
                out.add(item)
            }
            return out
        }

        fun clearPendingActions() {
            pendingActions.clear()
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        val chatId = intent.getLongExtra(EXTRA_CHAT_ID, 0L)
        val notificationId = intent.getIntExtra(EXTRA_NOTIFICATION_ID, 0)
        if (chatId <= 0L) return

        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
        if (notificationId != 0) {
            manager?.cancel(notificationId)
        }

        when (intent.action) {
            ACTION_INLINE_REPLY -> {
                val replyText = RemoteInput.getResultsFromIntent(intent)
                    ?.getCharSequence(KEY_TEXT_REPLY)
                    ?.toString()
                    ?.trim()
                    .orEmpty()
                if (replyText.isNotEmpty()) {
                    pendingActions.add(
                        mapOf(
                            "type" to "reply",
                            "chat_id" to chatId,
                            "text" to replyText,
                        )
                    )
                }
            }
            ACTION_MARK_READ -> {
                pendingActions.add(
                    mapOf(
                        "type" to "mark_read",
                        "chat_id" to chatId,
                    )
                )
            }
        }
    }
}
