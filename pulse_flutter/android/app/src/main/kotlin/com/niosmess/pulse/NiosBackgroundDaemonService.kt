package com.niosmess.pulse

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import android.os.PowerManager
import android.util.Log

/**
 * Thin Android `dataSync` foreground service backed exclusively by `libnios_core.so`
 * via [NiosCoreJni] — zero Dart VM boot in background.
 */
class NiosBackgroundDaemonService : Service() {
    companion object {
        private const val TAG = "NiosBgDaemon"
        private const val CHANNEL_ID = "niosmess_background"
        private const val NOTIFICATION_ID = 17490

        const val ACTION_START = "com.niosmess.pulse.action.DAEMON_START"
        const val ACTION_UPDATE = "com.niosmess.pulse.action.DAEMON_UPDATE"
        const val ACTION_STOP = "com.niosmess.pulse.action.DAEMON_STOP"
        const val ACTION_SWITCH_ECONOMY = "com.niosmess.pulse.action.SWITCH_ECONOMY"

        const val EXTRA_WAKE_LOCK = "allowWakeLock"
        const val EXTRA_TITLE = "notificationTitle"
        const val EXTRA_TEXT = "notificationText"
        const val EXTRA_ECONOMY_LABEL = "economyLabel"

        @Volatile
        var isRunning: Boolean = false
            private set

        @Volatile
        var pendingAction: String? = null

        fun start(
            context: Context,
            allowWakeLock: Boolean,
            title: String,
            text: String,
            economyLabel: String,
        ) {
            val intent = Intent(context, NiosBackgroundDaemonService::class.java).apply {
                action = ACTION_START
                putExtra(EXTRA_WAKE_LOCK, allowWakeLock)
                putExtra(EXTRA_TITLE, title)
                putExtra(EXTRA_TEXT, text)
                putExtra(EXTRA_ECONOMY_LABEL, economyLabel)
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(intent)
            } else {
                context.startService(intent)
            }
        }

        fun update(context: Context, allowWakeLock: Boolean) {
            if (!isRunning) return
            val intent = Intent(context, NiosBackgroundDaemonService::class.java).apply {
                action = ACTION_UPDATE
                putExtra(EXTRA_WAKE_LOCK, allowWakeLock)
            }
            context.startService(intent)
        }

        fun stop(context: Context) {
            isRunning = false
            if (NiosCoreJni.ensureLoaded()) {
                try {
                    NiosCoreJni.nativeDaemonStop()
                } catch (t: Throwable) {
                    Log.w(TAG, "nativeDaemonStop failed: ${t.message}")
                }
            }
            context.stopService(Intent(context, NiosBackgroundDaemonService::class.java))
        }
    }

    private var wakeLock: PowerManager.WakeLock? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val action = intent?.action ?: ACTION_START
        when (action) {
            ACTION_STOP -> {
                releaseWakeLock()
                stopNativeDaemon()
                isRunning = false
                stopForeground(STOP_FOREGROUND_REMOVE)
                stopSelf()
                return START_NOT_STICKY
            }
            ACTION_SWITCH_ECONOMY -> {
                pendingAction = "stop"
                releaseWakeLock()
                stopNativeDaemon()
                isRunning = false
                stopForeground(STOP_FOREGROUND_REMOVE)
                stopSelf()
                return START_NOT_STICKY
            }
            ACTION_UPDATE -> {
                val wantWake = intent?.getBooleanExtra(EXTRA_WAKE_LOCK, false) ?: false
                syncWakeLock(wantWake)
                if (NiosCoreJni.ensureLoaded()) {
                    try {
                        NiosCoreJni.nativeDaemonUpdate(wantWake)
                    } catch (t: Throwable) {
                        Log.w(TAG, "nativeDaemonUpdate failed: ${t.message}")
                    }
                }
                return START_NOT_STICKY
            }
            else -> {
                val wantWake = intent?.getBooleanExtra(EXTRA_WAKE_LOCK, false) ?: false
                val title = intent?.getStringExtra(EXTRA_TITLE)?.takeIf { it.isNotBlank() } ?: "NiosMess"
                val text = intent?.getStringExtra(EXTRA_TEXT)?.takeIf { it.isNotBlank() }
                    ?: "Поддерживает соединение в фоне"
                val economyLabel = intent?.getStringExtra(EXTRA_ECONOMY_LABEL)?.takeIf { it.isNotBlank() }
                    ?: "Экономия"

                val notification = buildNotification(title, text, economyLabel)
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    startForeground(
                        NOTIFICATION_ID,
                        notification,
                        ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC,
                    )
                } else {
                    startForeground(NOTIFICATION_ID, notification)
                }
                syncWakeLock(wantWake)
                if (NiosCoreJni.ensureLoaded()) {
                    try {
                        NiosCoreJni.nativeDaemonStart(wantWake)
                    } catch (t: Throwable) {
                        Log.w(TAG, "nativeDaemonStart failed: ${t.message}")
                    }
                }
                isRunning = true
                return START_NOT_STICKY
            }
        }
    }

    override fun onDestroy() {
        releaseWakeLock()
        stopNativeDaemon()
        isRunning = false
        super.onDestroy()
    }

    private fun stopNativeDaemon() {
        if (NiosCoreJni.ensureLoaded()) {
            try {
                NiosCoreJni.nativeDaemonStop()
            } catch (t: Throwable) {
                Log.w(TAG, "nativeDaemonStop error: ${t.message}")
            }
        }
    }

    private fun syncWakeLock(wantWake: Boolean) {
        if (wantWake) {
            if (wakeLock == null) {
                val pm = getSystemService(POWER_SERVICE) as PowerManager
                wakeLock = pm.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "NiosMess::DaemonWakeLock").apply {
                    setReferenceCounted(false)
                }
            }
            if (wakeLock?.isHeld != true) {
                wakeLock?.acquire(10 * 60 * 1000L)
            }
        } else {
            releaseWakeLock()
        }
    }

    private fun releaseWakeLock() {
        try {
            if (wakeLock?.isHeld == true) {
                wakeLock?.release()
            }
        } catch (_: Throwable) {
        } finally {
            wakeLock = null
        }
    }

    private fun buildNotification(title: String, text: String, economyLabel: String): Notification {
        val manager = getSystemService(NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "NiosMess Background",
                NotificationManager.IMPORTANCE_LOW,
            ).apply {
                description = "Keeps NiosMess alive in background"
                enableVibration(false)
                setSound(null, null)
                setShowBadge(false)
            }
            manager.createNotificationChannel(channel)
        }

        val openIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val openPending = PendingIntent.getActivity(
            this,
            0,
            openIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val economyIntent = Intent(this, NiosBackgroundDaemonService::class.java).apply {
            action = ACTION_SWITCH_ECONOMY
        }
        val economyPending = PendingIntent.getService(
            this,
            1,
            economyIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }

        val action = Notification.Action.Builder(null, economyLabel, economyPending).build()
        return builder
            .setSmallIcon(R.drawable.ic_notification)
            .setContentTitle(title)
            .setContentText(text)
            .setContentIntent(openPending)
            .setOngoing(true)
            .addAction(action)
            .build()
    }
}
