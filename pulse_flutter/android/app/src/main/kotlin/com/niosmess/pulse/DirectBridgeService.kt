package com.niosmess.pulse

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder

/**
 * Foreground service keeping an active Direct Bridge P2P/LAN transfer alive
 * under Android Doze Mode, with a Cancel notification action and clean API 35
 * `onTimeout` handling.
 */
class DirectBridgeService : Service() {
    companion object {
        const val CHANNEL_ID = "direct_bridge"
        const val NOTIFICATION_ID = 17490
        const val ACTION_CANCEL = "com.niosmess.pulse.DIRECT_BRIDGE_CANCEL"
        const val EXTRA_TRANSFER_ID = "transfer_id"
        const val EXTRA_TITLE = "title"
        const val EXTRA_TEXT = "text"
        const val EXTRA_PROGRESS = "progress"

        @Volatile
        var onCancelRequested: ((String) -> Unit)? = null
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_CANCEL) {
            val transferId = intent.getStringExtra(EXTRA_TRANSFER_ID).orEmpty()
            onCancelRequested?.invoke(transferId)
            stopSelf()
            return START_NOT_STICKY
        }

        val transferId = intent?.getStringExtra(EXTRA_TRANSFER_ID).orEmpty()
        val title = intent?.getStringExtra(EXTRA_TITLE) ?: "NiosMess · Direct Bridge"
        val text = intent?.getStringExtra(EXTRA_TEXT) ?: "Transferring file over local network"
        val progress = intent?.getIntExtra(EXTRA_PROGRESS, -1) ?: -1

        val manager = getSystemService(NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "Direct Bridge",
                NotificationManager.IMPORTANCE_LOW,
            )
            manager.createNotificationChannel(channel)
        }

        val openIntent = PendingIntent.getActivity(
            this,
            0,
            Intent(this, MainActivity::class.java),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val cancelIntent = PendingIntent.getService(
            this,
            1,
            Intent(this, DirectBridgeService::class.java).apply {
                action = ACTION_CANCEL
                putExtra(EXTRA_TRANSFER_ID, transferId)
            },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }

        builder
            .setSmallIcon(android.R.drawable.stat_sys_upload)
            .setContentTitle(title)
            .setContentText(text)
            .setContentIntent(openIntent)
            .setOngoing(true)
            .addAction(
                Notification.Action.Builder(
                    null,
                    "Cancel",
                    cancelIntent,
                ).build()
            )

        if (progress in 0..100) {
            builder.setProgress(100, progress, false)
        } else {
            builder.setProgress(100, 0, true)
        }

        val notification = builder.build()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            val hasNearby = checkSelfPermission(Manifest.permission.NEARBY_WIFI_DEVICES) ==
                PackageManager.PERMISSION_GRANTED
            val serviceType = if (hasNearby) {
                ServiceInfo.FOREGROUND_SERVICE_TYPE_CONNECTED_DEVICE
            } else {
                ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC
            }
            startForeground(NOTIFICATION_ID, notification, serviceType)
        } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(
                NOTIFICATION_ID,
                notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC,
            )
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }
        return START_NOT_STICKY
    }

    override fun onTimeout(startId: Int, fgsType: Int) {
        // Android 15 (API 35) enforces a 6-hour/24h dataSync budget.
        // Stop cleanly so the client keeps resumable BLAKE3/Range state.
        onCancelRequested?.invoke("")
        stopSelf(startId)
    }

    override fun onDestroy() {
        stopForeground(STOP_FOREGROUND_REMOVE)
        super.onDestroy()
    }
}
