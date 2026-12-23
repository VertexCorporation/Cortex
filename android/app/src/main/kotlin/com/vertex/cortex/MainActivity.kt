package com.vertex.cortex

import android.annotation.SuppressLint
import android.app.ActivityManager
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.os.Build
import android.os.Environment
import android.os.StatFs
import android.provider.Settings
import android.util.Log
import android.view.WindowInsets
import android.view.WindowInsetsAnimation
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import android.os.Bundle
import androidx.core.view.ViewCompat
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsAnimationCompat
import androidx.core.view.WindowInsetsCompat

class MainActivity : FlutterFragmentActivity() {
    companion object {
        private var voiceBackgroundChannel: MethodChannel? = null
        private var widgetChannel: MethodChannel? = null
        private var pendingWidgetQa: Map<String, String>? = null
        private var widgetFlutterReady = false

        fun notifyVoiceStopRequested() {
            voiceBackgroundChannel?.invokeMethod("stopRequested", null)
        }
    }

    private var voiceRoute: VoiceRoute? = null
    private var maskPreview = false
    private var addedSecureFlag = false

    private var previewCover: android.view.View? = null

    private fun fadePreview(hide: Boolean) {
        val root = window.decorView as android.view.ViewGroup
        val cover = previewCover ?: if (hide) {
            android.view.View(this).apply {
                alpha = 0f
                setBackgroundColor(Color.BLACK)
                importantForAccessibility = android.view.View.IMPORTANT_FOR_ACCESSIBILITY_NO
                root.addView(this, -1, -1)
                previewCover = this
            }
        } else return
        cover.animate().cancel()
        cover.animate().alpha(if (hide) 1f else 0f).setDuration(165L)
            .withEndAction {
                if (!hide && previewCover === cover) {
                    root.removeView(cover)
                    previewCover = null
                }
            }.start()
    }

    override fun onStop() {
        previewCover?.apply {
            animate().cancel()
            alpha = 1f
        }
        super.onStop()
    }

    override fun onPause() {
        if (maskPreview && Build.VERSION.SDK_INT < 33) {
            val flag = android.view.WindowManager.LayoutParams.FLAG_SECURE
            if ((window.attributes.flags and flag) == 0) {
                window.addFlags(flag)
                addedSecureFlag = true
            }
        }
        if (maskPreview) fadePreview(true)
        super.onPause()
    }

    override fun onResume() {
        super.onResume()
        fadePreview(false)
        if (addedSecureFlag) {
            window.clearFlags(android.view.WindowManager.LayoutParams.FLAG_SECURE)
            addedSecureFlag = false
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        voiceRoute?.dispose()
        voiceRoute = null
        SystemInbox.unbind(flutterEngine.dartExecutor.binaryMessenger)
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        handleWidgetLaunchIntent(intent)
    }

    private fun handleWidgetLaunchIntent(intent: Intent?) {
        if (intent?.action == "com.vertex.cortex.ASK") {
            intent.action = null
            SystemInbox.offer()
            return
        }
        val prompt = intent?.getStringExtra(CortexWidgetAskActivity.EXTRA_WIDGET_PROMPT)
        val answer = intent?.getStringExtra(CortexWidgetAskActivity.EXTRA_WIDGET_ANSWER)
        if (!prompt.isNullOrBlank()) {
            intent.removeExtra(CortexWidgetAskActivity.EXTRA_WIDGET_PROMPT)
            intent.removeExtra(CortexWidgetAskActivity.EXTRA_WIDGET_ANSWER)
            val payload = mapOf("prompt" to prompt, "answer" to (answer ?: ""))
            if (widgetFlutterReady && widgetChannel != null) {
                widgetChannel?.invokeMethod("onWidgetContinue", payload)
            } else {
                pendingWidgetQa = payload
            }
        }
    }
    
    override fun onCreate(savedInstanceState: Bundle?) {
        // Disable contrast enforcement to prevent MIUI/HyperOS from forcing
        // heavy layout animations on the system bars during keyboard transitions.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            window.isNavigationBarContrastEnforced = false
            window.isStatusBarContrastEnforced = false
        }

        super.onCreate(savedInstanceState)

        // ── HyperOS/MIUI Keyboard Animation Fix ──────────────────────
        // NUCLEAR OPTION: Block the native InsetsController animation entirely.
        //
        // Problem: HyperOS runs a ~1 second WindowInsetsAnimation when the keyboard
        // opens/closes. This feeds ~40 intermediate `viewInsets.bottom` values to
        // Flutter (0.01, 0.04, 0.09, ... 1.0), causing the UI to animate in slow
        // motion over 1 second regardless of our AnimatedPadding duration.
        //
        // Fix: Set DISPATCH_MODE_STOP on the decor view. This prevents Flutter's
        // internal WindowInsetsAnimation.Callback from receiving ANY intermediate
        // animation frames. Flutter will only see the FINAL keyboard height via
        // onApplyWindowInsets (which fires at animation start with the target value).
        // Result: viewInsets.bottom jumps instantly from 0→985 (or 985→0).
        // Our AnimatedPadding then smoothly animates this snap over 100ms.
        // ──────────────────────────────────────────────────────────────
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            window.decorView.setWindowInsetsAnimationCallback(
                object : WindowInsetsAnimation.Callback(DISPATCH_MODE_STOP) {
                    override fun onProgress(
                        insets: WindowInsets,
                        runningAnimations: MutableList<WindowInsetsAnimation>
                    ): WindowInsets {
                        return insets
                    }
                }
            )
        }

        // Enable edge-to-edge rendering. The screen won't shrink when the keyboard
        // opens, preventing HyperOS BarFollowAnimation from crashing/lagging.
        WindowCompat.setDecorFitsSystemWindows(window, false)

        // Transparent system bars for proper Edge-to-Edge rendering.
        window.statusBarColor = Color.TRANSPARENT
        window.navigationBarColor = Color.TRANSPARENT
        handleWidgetLaunchIntent(intent)
    }

    /* ────────────────  CONSTANTS  ──────────────── */
    private val STORAGE_CH = "com.vertex.cortex/storage"
    private val LLAMA_CH   = "com.vertex.cortex/llama"
    private val MEMORY_CH  = "com.vertex.cortex/memory"
    private val DEVICE_CH  = "com.vertex.cortex/device"
    private val TAG        = "CortexMainActivity"

    /* ───────────    FLUTTER BRIDGE   ─────────── */
    @SuppressLint("HardwareIds", "ObsoleteSdkInt")
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        voiceRoute = VoiceRoute(this, flutterEngine.dartExecutor.binaryMessenger)
        SystemInbox.bind(flutterEngine.dartExecutor.binaryMessenger)

        val messenger = flutterEngine.dartExecutor.binaryMessenger
        MethodChannel(messenger, "com.vertex.cortex/preferences")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "maskPreview" -> {
                        maskPreview = call.arguments == true
                        if (!maskPreview) fadePreview(false)
                        if (Build.VERSION.SDK_INT >= 33) setRecentsScreenshotEnabled(!maskPreview)
                        result.success(null)
                    }
                    "wifi" -> {
                        val cm = getSystemService(Context.CONNECTIVITY_SERVICE) as android.net.ConnectivityManager
                        val caps = cm.getNetworkCapabilities(cm.activeNetwork)
                        result.success(caps?.hasTransport(android.net.NetworkCapabilities.TRANSPORT_WIFI) == true)
                    }
                    else -> result.notImplemented()
                }
            }
        SpaceDocuments.register(applicationContext, messenger)

        widgetChannel = MethodChannel(messenger, "com.vertex.cortex/widget")
        widgetChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "consumeInitialWidgetQa" -> {
                    widgetFlutterReady = true
                    val data = pendingWidgetQa
                    pendingWidgetQa = null
                    result.success(data)
                }
                "refreshWidgets" -> {
                    CortexAppWidgetProvider.updateAllWidgets(this)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }

        voiceBackgroundChannel = MethodChannel(
            messenger,
            "com.vertex.cortex/voice_background",
        )
        voiceBackgroundChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "start" -> {
                    if (!lifecycle.currentState.isAtLeast(androidx.lifecycle.Lifecycle.State.STARTED) ||
                        checkSelfPermission(android.Manifest.permission.RECORD_AUDIO) !=
                            android.content.pm.PackageManager.PERMISSION_GRANTED
                    ) {
                        result.error("VOICE_SERVICE_START_FAILED", "Microphone unavailable", null)
                        return@setMethodCallHandler
                    }
                    val intent = Intent(this, VoiceForegroundService::class.java)
                    try {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            startForegroundService(intent)
                        } else {
                            startService(intent)
                        }
                        result.success(null)
                    } catch (error: SecurityException) {
                        Log.e(TAG, "Could not start Voice foreground service", error)
                        result.error("VOICE_SERVICE_START_FAILED", "Permission denied", null)
                    } catch (error: IllegalStateException) {
                        // Also covers ForegroundServiceStartNotAllowedException on Android 12+.
                        result.error("VOICE_SERVICE_START_FAILED", "App no longer eligible", null)
                    }
                }
                "stop" -> {
                    stopService(Intent(this, VoiceForegroundService::class.java))
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }

        LlamaService.setMethodChannel(MethodChannel(messenger, LLAMA_CH))

        /* ---- MEMORY CHANNEL ---- */
        MethodChannel(messenger, MEMORY_CH)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getDeviceMemory" -> result.success(getTotalRamMB())
                    "getUsedMemory"   -> result.success(getUsedRamMB())
                    else              -> result.notImplemented()
                }
            }

        /* ---- DEVICE CHANNEL ---- */
        MethodChannel(messenger, DEVICE_CH)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getScopedAndroidId" -> result.success(getScopedAndroidId())
                    else                 -> result.notImplemented()
                }
            }

        /* ---- STORAGE CHANNEL ---- */
        MethodChannel(messenger, STORAGE_CH)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getFreeStorage"  -> result.success(getFreeStorageMB())
                    "getTotalStorage" -> result.success(getTotalStorageMB())
                    else              -> result.notImplemented()
                }
            }

        /* ---- LLAMA CHANNEL ---- */
        MethodChannel(messenger, LLAMA_CH)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "cacheModel"    -> {
                        val path = call.argument<String>("path")
                        val nCtx = call.argument<Int>("nCtx") ?: 2048
                        val nGpu = call.argument<Int>("nGpu") ?: 99
                        val nThreads = call.argument<Int>("nThreads") ?: 4

                        if (path.isNullOrBlank()) {
                            result.error("INVALID_PATH", "Model path is null or empty", null)
                            return@setMethodCallHandler
                        }
                        
                        val intent = Intent(this, LlamaService::class.java).apply {
                            putExtra("action", "cacheModel")
                            putExtra("modelPath", path)
                            putExtra("nCtx", nCtx)
                            putExtra("nGpu", nGpu)
                            putExtra("nThreads", nThreads)
                        }
                        startServiceSafe(intent)
                        
                        result.success("Model loading started: $path")
                    }

                    "sendMessage"  -> {
                        val msg = call.argument<String>("message")
                        val photoPath = call.argument<String>("photoPath")
                        // Flutter passes doubles for floats
                        val temp = call.argument<Double>("temp")?.toFloat() ?: 0.7f
                        val topP = call.argument<Double>("topP")?.toFloat() ?: 0.95f
                        val topK = call.argument<Int>("topK") ?: 40

                        if (msg.isNullOrBlank()) {
                            result.error("INVALID_MSG", "Message is null or empty", null)
                            return@setMethodCallHandler
                        }

                        val intent = Intent(this, LlamaService::class.java).apply {
                            putExtra("action", "sendMessage")
                            putExtra("message", msg)
                            putExtra("photoPath", photoPath ?: "")
                            putExtra("temp", temp)
                            putExtra("topP", topP)
                            putExtra("topK", topK)
                            // The full sampler chain — parity with iOS. Without
                            // these extras LlamaService would silently fall
                            // back to the defaults (repeatPenalty=1.0, no
                            // penalties, no mirostat), degrading generation
                            // quality (repetition loops) on Android only.
                            putExtra("repeatPenalty", call.argument<Double>("repeatPenalty")?.toFloat() ?: 1.0f)
                            putExtra("frequencyPenalty", call.argument<Double>("frequencyPenalty")?.toFloat() ?: 0.0f)
                            putExtra("presencePenalty", call.argument<Double>("presencePenalty")?.toFloat() ?: 0.0f)
                            putExtra("mirostatMode", call.argument<Int>("mirostatMode") ?: 0)
                            putExtra("mirostatTau", call.argument<Double>("mirostatTau")?.toFloat() ?: 5.0f)
                            putExtra("mirostatEta", call.argument<Double>("mirostatEta")?.toFloat() ?: 0.1f)
                        }
                        startServiceSafe(intent)
                        
                        result.success("Message sent: $msg")
                    }

                    "stopGeneration" -> {
                        startServiceSafe(Intent(this, LlamaService::class.java).apply {
                            putExtra("action", "stopGeneration")
                        })
                        result.success("Stop generation request sent.")
                    }

                    "releaseModel" -> {
                        startServiceSafe(Intent(this, LlamaService::class.java).apply {
                            putExtra("action", "releaseModel")
                        })
                        result.success("Unload model request sent.")
                    }

                    "resetKv" -> {
                         startServiceSafe(Intent(this, LlamaService::class.java).apply {
                            putExtra("action", "resetKv")
                        })
                        result.success("KV reset request sent.")
                    }

                    else -> result.notImplemented()
                }
            }
    }

    /* ─────────────   AIRBAG   ───────────── */
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        try {
            super.onActivityResult(requestCode, resultCode, data)
        } catch (e: Exception) {
            Log.e(TAG, "FATAL ERROR CAUGHT IN onActivityResult: ${e.message}")
        }
    }

    /* ─────────────   NATIVE HELPERS   ───────────── */

    /** Total RAM in **MB**. */
    private fun getTotalRamMB(): Long {
        val am       = getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
        val info     = ActivityManager.MemoryInfo()
        am.getMemoryInfo(info)
        return info.totalMem / (1024L * 1024L)
    }

    /** Used RAM in **MB** (total - available). */
    private fun getUsedRamMB(): Long {
        val am       = getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
        val info     = ActivityManager.MemoryInfo()
        am.getMemoryInfo(info)
        return (info.totalMem - info.availMem) / (1024L * 1024L)
    }

    /** Free internal storage in **MB**. */
    private fun getFreeStorageMB(): Long {
        val stat     = StatFs(Environment.getExternalStorageDirectory().path)
        return stat.blockSizeLong * stat.availableBlocksLong / (1024L * 1024L)
    }

    /** Total internal storage in **MB**. */
    private fun getTotalStorageMB(): Long {
        val stat     = StatFs(Environment.getExternalStorageDirectory().path)
        return stat.blockSizeLong * stat.blockCountLong / (1024L * 1024L)
    }

    private fun getScopedAndroidId(): String? {
        val androidId = Settings.Secure.getString(
            contentResolver,
            Settings.Secure.ANDROID_ID
        )?.trim()

        if (androidId.isNullOrBlank() || androidId == "9774d56d682e549c") {
            return null
        }

        return androidId
    }

    /** Helper to start the background service safely. */
    private fun startServiceSafe(intent: Intent) {
        try {
            startService(intent)
        } catch (e: IllegalStateException) {
            Log.w(TAG, "⚠️ App is in background, service start ignored.")
        } catch (e: Exception) {
            Log.e(TAG, "Failed to start LlamaService: ${e.message}")
        }
    }
}
