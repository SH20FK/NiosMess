package com.niosmess.pulse

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.wifi.WifiManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Platform bridge for `MethodChannel("niosmess/direct_bridge")`.
 * Handles Android 13+ `NEARBY_WIFI_DEVICES`, scoped `MulticastLock`, and
 * [DirectBridgeService] foreground lifecycle.
 */
class DirectBridgePlugin(
    private val activity: Activity,
    messenger: BinaryMessenger,
) : MethodChannel.MethodCallHandler {
    companion object {
        const val CHANNEL = "niosmess/direct_bridge"
        private const val REQ_NEARBY_WIFI = 49102
    }

    private val channel = MethodChannel(messenger, CHANNEL)
    private var multicastLock: WifiManager.MulticastLock? = null
    private var pendingPermissionResult: MethodChannel.Result? = null

    init {
        channel.setMethodCallHandler(this)
        DirectBridgeService.onCancelRequested = { transferId ->
            Handler(Looper.getMainLooper()).post {
                channel.invokeMethod("onTransferCancelled", mapOf("transferId" to transferId))
            }
        }
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "hasNearbyWifiPermission" -> result.success(hasNearbyWifiPermission())
            "requestNearbyWifiPermission" -> requestNearbyWifiPermission(result)
            "acquireMulticastLock" -> {
                acquireMulticastLock()
                result.success(true)
            }
            "releaseMulticastLock" -> {
                releaseMulticastLock()
                result.success(true)
            }
            "startTransferService" -> {
                val transferId = call.argument<String>("transferId").orEmpty()
                val title = call.argument<String>("title")
                val text = call.argument<String>("text")
                val progress = call.argument<Int>("progress") ?: -1
                startOrUpdateService(transferId, title, text, progress)
                result.success(true)
            }
            "updateTransferProgress" -> {
                val transferId = call.argument<String>("transferId").orEmpty()
                val title = call.argument<String>("title")
                val text = call.argument<String>("text")
                val progress = call.argument<Int>("progress") ?: -1
                startOrUpdateService(transferId, title, text, progress)
                result.success(true)
            }
            "stopTransferService" -> {
                stopService()
                result.success(true)
            }
            else -> result.notImplemented()
        }
    }

    private fun hasNearbyWifiPermission(): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            activity.checkSelfPermission(Manifest.permission.NEARBY_WIFI_DEVICES) ==
                PackageManager.PERMISSION_GRANTED
        } else {
            true
        }
    }

    private fun requestNearbyWifiPermission(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU || hasNearbyWifiPermission()) {
            result.success(true)
            return
        }
        pendingPermissionResult?.success(false)
        pendingPermissionResult = result
        activity.requestPermissions(arrayOf(Manifest.permission.NEARBY_WIFI_DEVICES), REQ_NEARBY_WIFI)
    }

    fun onPermissionsResult(requestCode: Int) {
        if (requestCode != REQ_NEARBY_WIFI) return
        val pending = pendingPermissionResult ?: return
        pendingPermissionResult = null
        pending.success(hasNearbyWifiPermission())
    }

    private fun acquireMulticastLock() {
        try {
            if (multicastLock?.isHeld == true) return
            val wifiManager = activity.applicationContext
                .getSystemService(Context.WIFI_SERVICE) as? WifiManager ?: return
            val lock = wifiManager.createMulticastLock("niosmess_direct_bridge")
            lock.setReferenceCounted(false)
            lock.acquire()
            multicastLock = lock
        } catch (_: Throwable) {
            // Soft fallback to Direct/Relay if OEM denies MulticastLock.
        }
    }

    private fun releaseMulticastLock() {
        try {
            if (multicastLock?.isHeld == true) {
                multicastLock?.release()
            }
        } catch (_: Throwable) {
        } finally {
            multicastLock = null
        }
    }

    private fun startOrUpdateService(
        transferId: String,
        title: String?,
        text: String?,
        progress: Int,
    ) {
        try {
            val intent = Intent(activity, DirectBridgeService::class.java).apply {
                putExtra(DirectBridgeService.EXTRA_TRANSFER_ID, transferId)
                if (title != null) putExtra(DirectBridgeService.EXTRA_TITLE, title)
                if (text != null) putExtra(DirectBridgeService.EXTRA_TEXT, text)
                putExtra(DirectBridgeService.EXTRA_PROGRESS, progress)
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                activity.startForegroundService(intent)
            } else {
                activity.startService(intent)
            }
        } catch (_: Throwable) {
            // Do not crash if background execution restriction prevents starting FGS.
        }
    }

    private fun stopService() {
        try {
            activity.stopService(Intent(activity, DirectBridgeService::class.java))
        } catch (_: Throwable) {
        }
    }

    fun dispose() {
        DirectBridgeService.onCancelRequested = null
        pendingPermissionResult?.success(false)
        pendingPermissionResult = null
        releaseMulticastLock()
        channel.setMethodCallHandler(null)
    }
}
