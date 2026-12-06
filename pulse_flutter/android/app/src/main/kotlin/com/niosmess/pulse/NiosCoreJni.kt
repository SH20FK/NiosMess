package com.niosmess.pulse

import android.util.Log

/**
 * Direct JNI bridge to `libnios_core.so` for Android background services.
 *
 * Loads ONLY the native Rust library without starting a FlutterEngine or
 * Dart VM, keeping background RSS minimal (<25 MB).
 */
object NiosCoreJni {
    private const val TAG = "NiosCoreJni"

    @Volatile
    private var loaded: Boolean = false

    fun ensureLoaded(): Boolean {
        if (loaded) return true
        synchronized(this) {
            if (loaded) return true
            return try {
                System.loadLibrary("nios_core")
                loaded = true
                true
            } catch (t: Throwable) {
                Log.w(TAG, "libnios_core.so unavailable: ${t.message}")
                false
            }
        }
    }

    @JvmStatic
    external fun nativeDaemonStart(wakeLock: Boolean): Boolean

    @JvmStatic
    external fun nativeDaemonUpdate(wakeLock: Boolean): Boolean

    @JvmStatic
    external fun nativeDaemonStop(): Boolean

    @JvmStatic
    external fun nativeDaemonIsRunning(): Boolean

    @JvmStatic
    external fun nativeDaemonIngestFcm(payloadJson: String): String

    @JvmStatic
    external fun nativeDaemonStatusJson(): String
}
