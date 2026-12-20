package com.niosmess.pulse

import android.app.ActivityManager
import android.app.LocaleManager
import android.content.Intent
import android.content.pm.ActivityInfo
import android.graphics.ImageFormat
import android.hardware.camera2.CameraCharacteristics
import android.hardware.camera2.CameraManager
import android.hardware.display.DisplayManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Environment
import android.os.Handler
import android.os.LocaleList
import android.os.Looper
import android.os.PowerManager
import android.os.StatFs
import android.provider.Settings
import android.view.Display
import android.view.HapticFeedbackConstants
import android.view.Surface
import android.view.SurfaceView
import android.view.View
import android.view.ViewGroup
import android.view.WindowInsets
import android.view.WindowInsetsAnimation
import android.view.WindowManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    private var bluetoothMesh: BluetoothMeshPlugin? = null
    private var directBridge: DirectBridgePlugin? = null
    private var displayListener: DisplayManager.DisplayListener? = null
    private var systemMethodChannel: MethodChannel? = null
    private var screenCaptureCallback: Any? = null
    private var explicitSecureFlag: Boolean = false
    private var privacyBlurInRecents: Boolean = false
    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        bluetoothMesh?.onPermissionsResult(requestCode)
        directBridge?.onPermissionsResult(requestCode)
    }
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        bluetoothMesh?.onActivityResult(requestCode)
    }
    override fun onDestroy() {
        unregisterDisplayListener()
        bluetoothMesh?.dispose(); bluetoothMesh = null
        directBridge?.dispose(); directBridge = null
        super.onDestroy()
    }
    private val SECURITY_CHANNEL = "com.niosmess.pulse/security"
    private val SYSTEM_CHANNEL = "app.niosmess/system"
    private val DAEMON_CHANNEL = "app.niosmess/daemon"
    private var daemonMethodChannel: MethodChannel? = null
    private var pendingDaemonRoute: String? = null

    private fun captureDaemonRoute(intent: Intent?) {
        val route = intent?.getStringExtra("nios_route")
        if (!route.isNullOrBlank() && route.startsWith("/")) {
            pendingDaemonRoute = route
            intent.removeExtra("nios_route")
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        captureDaemonRoute(intent)
        val route = pendingDaemonRoute ?: return
        val channel = daemonMethodChannel ?: return
        Handler(Looper.getMainLooper()).post {
            channel.invokeMethod(
                "onPendingRoute",
                route,
                object : MethodChannel.Result {
                    override fun success(result: Any?) {
                        if (pendingDaemonRoute == route) {
                            pendingDaemonRoute = null
                        }
                    }

                    override fun error(errorCode: String, errorMessage: String?, errorDetails: Any?) {}

                    override fun notImplemented() {}
                },
            )
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        bluetoothMesh = BluetoothMeshPlugin(this, flutterEngine.dartExecutor.binaryMessenger)
        directBridge = DirectBridgePlugin(this, flutterEngine.dartExecutor.binaryMessenger)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, SECURITY_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "setSecureFlag" -> {
                    val enabled = call.arguments as? Boolean ?: false
                    explicitSecureFlag = enabled
                    if (enabled) {
                        window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                    } else {
                        window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                    }
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }

        val sysChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, SYSTEM_CHANNEL)
        systemMethodChannel = sysChannel
        sysChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "getPurchaseDeviceHash" -> {
                    val id = Settings.Secure.getString(contentResolver, Settings.Secure.ANDROID_ID)
                    if (id.isNullOrBlank()) {
                        result.error("DEVICE_ID_UNAVAILABLE", "Device identifier unavailable", null)
                    } else {
                        val raw = "niosmess-purchase-v1\u0000android\u0000$id"
                        val hash = java.security.MessageDigest.getInstance("SHA-256")
                            .digest(raw.toByteArray(Charsets.UTF_8))
                            .joinToString("") { "%02x".format(it.toInt() and 0xff) }
                        result.success(hash)
                    }
                }
                "minimizeApp" -> {
                    moveTaskToBack(true)
                    result.success(null)
                }
                "requestIgnoreBatteryOptimizations" -> {
                    try {
                        val pm = getSystemService(POWER_SERVICE) as PowerManager
                        if (!pm.isIgnoringBatteryOptimizations(packageName)) {
                            val intent = Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS).apply {
                                data = Uri.parse("package:$packageName")
                            }
                            startActivity(intent)
                        }
                        result.success(null)
                    } catch (e: Exception) {
                        result.error("BATTERY_OPT_ERROR", e.message, null)
                    }
                }
                "getHardwareSpecs" -> {
                    try {
                        val specs = mutableMapOf<String, Any?>()

                        // 1. Manufacturer & Model
                        specs["manufacturer"] = Build.MANUFACTURER
                        specs["brand"] = Build.BRAND
                        specs["model"] = Build.MODEL
                        specs["device"] = Build.DEVICE
                        specs["board"] = Build.BOARD
                        specs["hardware"] = Build.HARDWARE

                        // 1.1 Read OEM system properties for real commercial marketing name
                        var marketName = ""
                        val propertyKeys = arrayOf(
                            "ro.display.series",
                            "ro.oplus.display.series",
                            "ro.product.marketname",
                            "ro.product.brand.marketname",
                            "ro.product.model.marketname",
                            "ro.vendor.product.marketname",
                            "ro.vendor.oplus.market.name",
                            "ro.oplus.market.name",
                            "ro.oppo.market.name",
                            "ro.realme.market.name",
                            "ro.vivo.market.name",
                            "ro.honor.market.name",
                            "ro.huawei.market.name",
                            "ro.transsion.market.name",
                            "ro.product.odm.marketname",
                            "ro.product.system.marketname",
                            "ro.common.soft.market.name",
                            "ro.config.marketing_name",
                            "ro.sem.market.name"
                        )
                        for (key in propertyKeys) {
                            val prop = getSystemProp(key)
                            if (prop.isNotEmpty()) {
                                marketName = prop
                                break
                            }
                        }
                        specs["marketName"] = marketName

                        // 2. SoC / Processor
                        var socModel = ""
                        var socManufacturer = ""
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                            try {
                                socModel = Build.SOC_MODEL
                                socManufacturer = Build.SOC_MANUFACTURER
                            } catch (_: Exception) {}
                        }
                        if (socModel.isEmpty()) {
                            try {
                                val cpuInfo = java.io.File("/proc/cpuinfo").readLines()
                                for (line in cpuInfo) {
                                    if (line.startsWith("Hardware") || line.startsWith("model name")) {
                                        val parts = line.split(":")
                                        if (parts.size > 1) {
                                            socModel = parts[1].trim()
                                            break
                                        }
                                    }
                                }
                            } catch (_: Exception) {}
                        }
                        if (socModel.isEmpty()) {
                            socModel = Build.HARDWARE
                        }
                        specs["socModel"] = socModel
                        specs["socManufacturer"] = socManufacturer
                        specs["cpuCores"] = Runtime.getRuntime().availableProcessors()
                        specs["supportedAbis"] = Build.SUPPORTED_ABIS.toList()

                        // 3. Display
                        val wm = getSystemService(WINDOW_SERVICE) as WindowManager
                        val displayMetrics = resources.displayMetrics
                        val widthPx: Int
                        val heightPx: Int
                        val refreshRate: Float
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                            val windowMetrics = wm.currentWindowMetrics
                            val bounds = windowMetrics.bounds
                            widthPx = bounds.width()
                            heightPx = bounds.height()
                            refreshRate = display?.refreshRate ?: 60f
                        } else {
                            widthPx = displayMetrics.widthPixels
                            heightPx = displayMetrics.heightPixels
                            @Suppress("DEPRECATION")
                            refreshRate = wm.defaultDisplay.refreshRate
                        }
                        specs["screenWidthPx"] = widthPx
                        specs["screenHeightPx"] = heightPx
                        specs["densityDpi"] = displayMetrics.densityDpi
                        specs["density"] = displayMetrics.density
                        specs["refreshRate"] = refreshRate

                        // 4. Memory (RAM)
                        val actManager = getSystemService(ACTIVITY_SERVICE) as ActivityManager
                        val memInfo = ActivityManager.MemoryInfo()
                        actManager.getMemoryInfo(memInfo)
                        var totalRam = memInfo.totalMem
                        try {
                            val memInfoLines = java.io.File("/proc/meminfo").readLines()
                            for (line in memInfoLines) {
                                if (line.startsWith("MemTotal:")) {
                                    val parts = line.split("\\s+".toRegex())
                                    if (parts.size >= 2) {
                                        val kb = parts[1].toLongOrNull()
                                        if (kb != null && kb > 0) {
                                            totalRam = kb * 1024L
                                            break
                                        }
                                    }
                                }
                            }
                        } catch (_: Exception) {}
                        specs["totalRamBytes"] = totalRam
                        specs["availRamBytes"] = memInfo.availMem
                        specs["lowMemory"] = memInfo.lowMemory

                        // 5. Storage (Internal)
                        try {
                            val dataDir = Environment.getDataDirectory()
                            val statFs = StatFs(dataDir.path)
                            val blockSize = statFs.blockSizeLong
                            specs["totalStorageBytes"] = statFs.blockCountLong * blockSize
                            specs["freeStorageBytes"] = statFs.availableBlocksLong * blockSize
                        } catch (_: Exception) {}

                        // 6. Cameras (Enhanced with true sensor array megapixels for Quad-Bayer / 50MP+ sensors)
                        try {
                            val cameraManager = getSystemService(CAMERA_SERVICE) as? CameraManager
                            if (cameraManager != null) {
                                val cameraList = mutableListOf<Map<String, Any?>>()
                                for (id in cameraManager.cameraIdList) {
                                    try {
                                        val chars = cameraManager.getCameraCharacteristics(id)
                                        val facing = chars.get(CameraCharacteristics.LENS_FACING)

                                        // Physical silicon sensor pixel array (true physical resolution before binning)
                                        var sensorMp = 0f
                                        val pixelArraySize = chars.get(CameraCharacteristics.SENSOR_INFO_PIXEL_ARRAY_SIZE)
                                        if (pixelArraySize != null && pixelArraySize.width > 0 && pixelArraySize.height > 0) {
                                            sensorMp = (pixelArraySize.width.toLong() * pixelArraySize.height.toLong()) / 1_000_000f
                                        }

                                        // Active array size
                                        val activeArray = chars.get(CameraCharacteristics.SENSOR_INFO_ACTIVE_ARRAY_SIZE)
                                        if (activeArray != null && activeArray.width() > 0 && activeArray.height() > 0) {
                                            val activeMp = (activeArray.width().toLong() * activeArray.height().toLong()) / 1_000_000f
                                            if (activeMp > sensorMp) {
                                                sensorMp = activeMp
                                            }
                                        }

                                        // Android 12+ Maximum resolution configuration map
                                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                                            try {
                                                val maxResMap = chars.get(CameraCharacteristics.SCALER_STREAM_CONFIGURATION_MAP_MAXIMUM_RESOLUTION)
                                                val maxSizes = maxResMap?.getOutputSizes(ImageFormat.JPEG)
                                                if (maxSizes != null && maxSizes.isNotEmpty()) {
                                                    val largestMax = maxSizes.maxByOrNull { it.width.toLong() * it.height.toLong() }
                                                    if (largestMax != null) {
                                                        val mp = (largestMax.width.toLong() * largestMax.height.toLong()) / 1_000_000f
                                                        if (mp > sensorMp) sensorMp = mp
                                                    }
                                                }
                                            } catch (_: Exception) {}
                                        }

                                        // Standard stream configuration map (often 4-in-1 binned e.g. 12.5 MP)
                                        var streamMp = 0f
                                        val map = chars.get(CameraCharacteristics.SCALER_STREAM_CONFIGURATION_MAP)
                                        val sizes = map?.getOutputSizes(ImageFormat.JPEG)
                                        if (sizes != null && sizes.isNotEmpty()) {
                                            val largest = sizes.maxByOrNull { it.width.toLong() * it.height.toLong() }
                                            if (largest != null) {
                                                streamMp = (largest.width.toLong() * largest.height.toLong()) / 1_000_000f
                                            }
                                        }

                                        // The real sensor megapixel is the highest physical resolution
                                        val effectiveMp = if (sensorMp > 0f) sensorMp else streamMp

                                        cameraList.add(mapOf(
                                            "id" to id,
                                            "facing" to if (facing == CameraCharacteristics.LENS_FACING_FRONT) "front" else "back",
                                            "maxMegapixels" to effectiveMp,
                                            "sensorMegapixels" to sensorMp,
                                            "streamMegapixels" to streamMp
                                        ))
                                    } catch (_: Exception) {}
                                }
                                specs["cameras"] = cameraList
                            }
                        } catch (_: Exception) {}

                        // 7. OS & System
                        specs["osVersion"] = Build.VERSION.RELEASE
                        specs["sdkInt"] = Build.VERSION.SDK_INT
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                            specs["securityPatch"] = Build.VERSION.SECURITY_PATCH
                        }
                        specs["buildId"] = Build.DISPLAY

                        result.success(specs)
                    } catch (e: Exception) {
                        result.error("HARDWARE_ERROR", e.message, null)
                    }
                }
                "enableHighRefreshRate" -> {
                    result.success(enableHighRefreshRate())
                }
                "getDisplayRefreshInfo" -> {
                    result.success(getDisplayRefreshInfo())
                }
                "performHaptic" -> {
                    val args = call.arguments as? Map<*, *>
                    val type = args?.get("type") as? String ?: "tap"
                    result.success(performNativeHaptic(type))
                }
                "updateChatShortcuts" -> {
                    val args = call.arguments as? Map<*, *>
                    val rawChats = args?.get("chats") as? List<*>
                    val chats = rawChats?.mapNotNull { it as? Map<*, *> }.orEmpty()
                    NiosShortcutsManager.updateChatShortcuts(applicationContext, chats)
                    result.success(true)
                }
                "clearChatShortcuts" -> {
                    NiosShortcutsManager.clearShortcuts(applicationContext)
                    result.success(true)
                }
                "setAppLocale" -> {
                    val args = call.arguments as? Map<*, *>
                    val localeCode = args?.get("localeCode") as? String
                    result.success(setPerAppLocale(localeCode))
                }
                "getAppLocale" -> {
                    result.success(getPerAppLocale())
                }
                "setRecentsPrivacyBlur" -> {
                    val args = call.arguments as? Map<*, *>
                    val enabled = args?.get("enabled") as? Boolean ?: false
                    applyRecentsPrivacyBlur(enabled)
                    result.success(true)
                }
                "updateHomeWidgets" -> {
                    val args = call.arguments as? Map<*, *>
                    val rawChats = args?.get("chats") as? List<*>
                    val chats = rawChats?.mapNotNull { it as? Map<*, *> }.orEmpty()
                    val totalUnread = (args?.get("totalUnread") as? Number)?.toInt() ?: 0
                    val useSystemColors = args?.get("useSystemColors") as? Boolean ?: true
                    val customAccent = (args?.get("customAccentArgb") as? Number)?.toInt()
                    NiosWidgetStore.saveAndRefresh(
                        context = applicationContext,
                        chats = chats,
                        totalUnread = totalUnread,
                        useSystemColors = useSystemColors,
                        customAccentArgb = customAccent,
                    )
                    result.success(true)
                }
                "clearHomeWidgets" -> {
                    NiosWidgetStore.clearAndRefresh(applicationContext)
                    result.success(true)
                }
                "telecomIncomingCall" -> {
                    val args = call.arguments as? Map<*, *>
                    val roomId = args?.get("roomId") as? String ?: ""
                    val callerName = args?.get("callerName") as? String ?: "NiosMess"
                    val isVideo = args?.get("isVideo") as? Boolean ?: false
                    NiosTelecomConnectionService.reportIncomingCall(
                        applicationContext,
                        roomId,
                        callerName,
                        isVideo,
                    )
                    result.success(true)
                }
                "telecomOutgoingCall" -> {
                    val args = call.arguments as? Map<*, *>
                    val roomId = args?.get("roomId") as? String ?: ""
                    val calleeName = args?.get("calleeName") as? String ?: "NiosMess"
                    val isVideo = args?.get("isVideo") as? Boolean ?: false
                    NiosTelecomConnectionService.reportOutgoingCall(
                        applicationContext,
                        roomId,
                        calleeName,
                        isVideo,
                    )
                    result.success(true)
                }
                "telecomCallActive" -> {
                    val args = call.arguments as? Map<*, *>
                    val roomId = args?.get("roomId") as? String ?: ""
                    NiosTelecomConnectionService.setCallActive(roomId)
                    result.success(true)
                }
                "telecomEndCall" -> {
                    val args = call.arguments as? Map<*, *>
                    val roomId = args?.get("roomId") as? String
                    if (roomId.isNullOrBlank()) {
                        NiosTelecomConnectionService.endAllCalls()
                    } else {
                        NiosTelecomConnectionService.endCall(roomId)
                    }
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }

        val daemonChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, DAEMON_CHANNEL)
        daemonMethodChannel = daemonChannel
        daemonChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "isRunningService" -> {
                    val running = NiosBackgroundDaemonService.isRunning ||
                        (NiosCoreJni.ensureLoaded() && runCatching { NiosCoreJni.nativeDaemonIsRunning() }.getOrDefault(false))
                    result.success(running)
                }
                "startService" -> {
                    val args = call.arguments as? Map<*, *>
                    val allowWakeLock = args?.get("allowWakeLock") as? Boolean ?: false
                    val title = args?.get("notificationTitle") as? String ?: "NiosMess"
                    val text = args?.get("notificationText") as? String ?: "Поддерживает соединение в фоне"
                    val economyLabel = args?.get("economyLabel") as? String ?: "Экономия"
                    NiosBackgroundDaemonService.start(
                        context = applicationContext,
                        allowWakeLock = allowWakeLock,
                        title = title,
                        text = text,
                        economyLabel = economyLabel,
                    )
                    result.success(true)
                }
                "updateService" -> {
                    val args = call.arguments as? Map<*, *>
                    val allowWakeLock = args?.get("allowWakeLock") as? Boolean ?: false
                    NiosBackgroundDaemonService.update(applicationContext, allowWakeLock)
                    result.success(true)
                }
                "stopService" -> {
                    NiosBackgroundDaemonService.stop(applicationContext)
                    result.success(true)
                }
                "consumePendingAction" -> {
                    val action = NiosBackgroundDaemonService.pendingAction
                    NiosBackgroundDaemonService.pendingAction = null
                    result.success(action)
                }
                "consumePendingRoute" -> {
                    val route = pendingDaemonRoute
                    pendingDaemonRoute = null
                    result.success(route)
                }
                "consumePendingNotificationActions" -> {
                    result.success(NiosNotificationActionReceiver.drainPendingActions())
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun getSystemProp(key: String): String {
        try {
            val systemPropertiesClass = Class.forName("android.os.SystemProperties")
            val getMethod = systemPropertiesClass.getMethod("get", String::class.java)
            val value = getMethod.invoke(null, key) as? String
            if (!value.isNullOrBlank()) return value.trim()
        } catch (_: Exception) {}
        return ""
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdgeAndHdr()
        captureDaemonRoute(intent)
        registerDisplayListener()
        enableHighRefreshRate()
    }

    override fun onStart() {
        super.onStart()
        registerScreenCaptureDetection()
    }

    override fun onStop() {
        unregisterScreenCaptureDetection()
        super.onStop()
    }

    override fun onPause() {
        if (privacyBlurInRecents && Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
            window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        }
        super.onPause()
    }

    private fun enableEdgeToEdgeAndHdr() {
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                window.setDecorFitsSystemWindows(false)
                // Synchronizes Flutter's MediaQuery.viewInsets.bottom frame-by-frame
                // with the system IME keyboard slide animation at 60-120Hz+.
                window.decorView.setWindowInsetsAnimationCallback(
                    object : WindowInsetsAnimation.Callback(DISPATCH_MODE_CONTINUE_ON_SUBTREE) {
                        override fun onProgress(
                            insets: WindowInsets,
                            runningAnimations: MutableList<WindowInsetsAnimation>,
                        ): WindowInsets {
                            return insets
                        }
                    },
                )
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                window.isNavigationBarContrastEnforced = false
                window.isStatusBarContrastEnforced = false
            }
            window.statusBarColor = android.graphics.Color.TRANSPARENT
            window.navigationBarColor = android.graphics.Color.TRANSPARENT

            // Ultra HDR (Android 14+) with Wide Color Gamut (DCI-P3) fallback
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                val hdrSupported = resolveActiveDisplay()?.isHdr == true
                window.colorMode = if (hdrSupported) {
                    ActivityInfo.COLOR_MODE_HDR
                } else {
                    ActivityInfo.COLOR_MODE_WIDE_COLOR_GAMUT
                }
            } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                window.colorMode = ActivityInfo.COLOR_MODE_WIDE_COLOR_GAMUT
            }
        } catch (_: Throwable) {}
    }

    private fun applyRecentsPrivacyBlur(enabled: Boolean) {
        privacyBlurInRecents = enabled
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            try {
                setRecentsScreenshotEnabled(!enabled)
            } catch (_: Throwable) {}
        } else if (!enabled && !explicitSecureFlag) {
            window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
        }
    }

    private fun registerScreenCaptureDetection() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.UPSIDE_DOWN_CAKE) return
        if (screenCaptureCallback != null) return
        try {
            val cb = android.app.Activity.ScreenCaptureCallback {
                runOnUiThread {
                    systemMethodChannel?.invokeMethod(
                        "onScreenshotDetected",
                        mapOf("timestamp" to System.currentTimeMillis()),
                    )
                }
            }
            registerScreenCaptureCallback(mainExecutor, cb)
            screenCaptureCallback = cb
        } catch (_: Throwable) {}
    }

    private fun unregisterScreenCaptureDetection() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.UPSIDE_DOWN_CAKE) return
        val cb = screenCaptureCallback as? android.app.Activity.ScreenCaptureCallback ?: return
        screenCaptureCallback = null
        try {
            unregisterScreenCaptureCallback(cb)
        } catch (_: Throwable) {}
    }

    private fun performNativeHaptic(type: String): Boolean {
        val view = window?.decorView ?: return false
        val constant = when (type) {
            "confirm" -> if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                HapticFeedbackConstants.CONFIRM
            } else {
                HapticFeedbackConstants.VIRTUAL_KEY
            }
            "reject", "destructive" -> if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                HapticFeedbackConstants.REJECT
            } else {
                HapticFeedbackConstants.LONG_PRESS
            }
            "gestureStart" -> if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                HapticFeedbackConstants.GESTURE_START
            } else {
                HapticFeedbackConstants.KEYBOARD_TAP
            }
            "gestureThreshold" -> if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                HapticFeedbackConstants.GESTURE_THRESHOLD_ACTIVATE
            } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                HapticFeedbackConstants.GESTURE_START
            } else {
                HapticFeedbackConstants.VIRTUAL_KEY
            }
            "segmentTick" -> if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                HapticFeedbackConstants.SEGMENT_FREQUENT_TICK
            } else {
                HapticFeedbackConstants.CLOCK_TICK
            }
            "reaction", "light" -> if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
                HapticFeedbackConstants.TEXT_HANDLE_MOVE
            } else {
                HapticFeedbackConstants.CLOCK_TICK
            }
            "medium", "notification" -> if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                HapticFeedbackConstants.CONTEXT_CLICK
            } else {
                HapticFeedbackConstants.VIRTUAL_KEY
            }
            else -> HapticFeedbackConstants.CLOCK_TICK
        }
        return try {
            view.performHapticFeedback(constant)
        } catch (_: Throwable) {
            false
        }
    }

    private fun setPerAppLocale(localeCode: String?): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return false
        return try {
            val lm = getSystemService(LocaleManager::class.java) ?: return false
            val normalized = localeCode?.trim()?.lowercase()
            lm.applicationLocales = if (normalized.isNullOrEmpty()) {
                LocaleList.getEmptyLocaleList()
            } else {
                LocaleList.forLanguageTags(normalized)
            }
            true
        } catch (_: Throwable) {
            false
        }
    }

    private fun getPerAppLocale(): String? {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return null
        return try {
            val lm = getSystemService(LocaleManager::class.java) ?: return null
            val locales = lm.applicationLocales
            if (locales.isEmpty) null else locales.get(0)?.language
        } catch (_: Throwable) {
            null
        }
    }

    override fun onAttachedToWindow() {
        super.onAttachedToWindow()
        enableHighRefreshRate()
    }

    override fun onResume() {
        super.onResume()
        if (privacyBlurInRecents && !explicitSecureFlag && Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
            window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
        }
        enableHighRefreshRate()
    }

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        if (hasFocus) {
            enableHighRefreshRate()
        }
    }

    private fun resolveActiveDisplay(): Display? {
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                display ?: (getSystemService(DISPLAY_SERVICE) as? DisplayManager)
                    ?.getDisplay(Display.DEFAULT_DISPLAY)
            } else {
                @Suppress("DEPRECATION")
                windowManager.defaultDisplay
            }
        } catch (_: Throwable) {
            null
        }
    }

    private fun registerDisplayListener() {
        if (displayListener != null) return
        val dm = getSystemService(DISPLAY_SERVICE) as? DisplayManager ?: return
        val listener = object : DisplayManager.DisplayListener {
            override fun onDisplayAdded(displayId: Int) {}
            override fun onDisplayRemoved(displayId: Int) {}
            override fun onDisplayChanged(displayId: Int) {
                val activeId = resolveActiveDisplay()?.displayId ?: Display.DEFAULT_DISPLAY
                if (displayId == activeId) {
                    enableHighRefreshRate()
                }
            }
        }
        dm.registerDisplayListener(listener, Handler(Looper.getMainLooper()))
        displayListener = listener
    }

    private fun unregisterDisplayListener() {
        val listener = displayListener ?: return
        displayListener = null
        try {
            (getSystemService(DISPLAY_SERVICE) as? DisplayManager)?.unregisterDisplayListener(listener)
        } catch (_: Throwable) {}
    }

    private fun findBestRefreshMode(activeDisplay: Display): Display.Mode? {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return null
        val current = activeDisplay.mode ?: return null
        val modes = activeDisplay.supportedModes
        if (modes.isNullOrEmpty()) return current
        val sameResolution = modes.filter {
            it.physicalWidth == current.physicalWidth && it.physicalHeight == current.physicalHeight
        }
        val pool = if (sameResolution.isNotEmpty()) sameResolution else modes.toList()
        return pool.maxByOrNull { it.refreshRate } ?: current
    }

    private fun applySurfaceFrameRate(root: View?, refreshRate: Float) {
        if (root == null || Build.VERSION.SDK_INT < Build.VERSION_CODES.R || refreshRate <= 0f) return
        if (root is SurfaceView) {
            val surface = root.holder?.surface
            if (surface != null && surface.isValid) {
                try {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                        surface.setFrameRate(
                            refreshRate,
                            Surface.FRAME_RATE_COMPATIBILITY_DEFAULT,
                            Surface.CHANGE_FRAME_RATE_ONLY_IF_SEAMLESS,
                        )
                    } else {
                        surface.setFrameRate(
                            refreshRate,
                            Surface.FRAME_RATE_COMPATIBILITY_DEFAULT,
                        )
                    }
                } catch (_: Throwable) {}
            }
        }
        if (root is ViewGroup) {
            for (i in 0 until root.childCount) {
                applySurfaceFrameRate(root.getChildAt(i), refreshRate)
            }
        }
    }

    private fun getDisplayRefreshInfo(): Map<String, Any> {
        val activeDisplay = resolveActiveDisplay()
        if (activeDisplay == null) {
            return mapOf(
                "activeHz" to 60.0,
                "maxHz" to 60.0,
                "modeId" to 0,
                "supportedRates" to listOf(60.0),
            )
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            val current = activeDisplay.mode
            val best = findBestRefreshMode(activeDisplay) ?: current
            val rates = activeDisplay.supportedModes
                ?.filter {
                    current == null ||
                        (it.physicalWidth == current.physicalWidth && it.physicalHeight == current.physicalHeight)
                }
                ?.map { it.refreshRate.toDouble() }
                ?.distinct()
                ?.sorted()
                ?: listOf(activeDisplay.refreshRate.toDouble())
            return mapOf(
                "activeHz" to (current?.refreshRate?.toDouble() ?: activeDisplay.refreshRate.toDouble()),
                "maxHz" to (best?.refreshRate?.toDouble() ?: activeDisplay.refreshRate.toDouble()),
                "modeId" to (best?.modeId ?: 0),
                "supportedRates" to rates,
            )
        }
        val hz = activeDisplay.refreshRate.toDouble()
        return mapOf(
            "activeHz" to hz,
            "maxHz" to hz,
            "modeId" to 0,
            "supportedRates" to listOf(hz),
        )
    }

    private fun enableHighRefreshRate(): Map<String, Any> {
        try {
            window.setFlags(
                WindowManager.LayoutParams.FLAG_HARDWARE_ACCELERATED,
                WindowManager.LayoutParams.FLAG_HARDWARE_ACCELERATED,
            )
            val activeDisplay = resolveActiveDisplay()
            if (activeDisplay != null && Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                val bestMode = findBestRefreshMode(activeDisplay)
                if (bestMode != null) {
                    val params = window.attributes
                    var changed = false
                    if (params.preferredDisplayModeId != bestMode.modeId) {
                        params.preferredDisplayModeId = bestMode.modeId
                        changed = true
                    }
                    if (params.preferredRefreshRate != bestMode.refreshRate) {
                        params.preferredRefreshRate = bestMode.refreshRate
                        changed = true
                    }
                    if (changed) {
                        window.attributes = params
                    }
                    applySurfaceFrameRate(window.decorView, bestMode.refreshRate)
                }
            }
        } catch (_: Throwable) {}
        return getDisplayRefreshInfo()
    }
}
