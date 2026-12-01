package com.vidicam.vidicam

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val CHANNEL = "com.vidicam/dual_camera"
    private val EVENT_CHANNEL = "com.vidicam/dual_camera_events"
    private val COMPOSER_CHANNEL = "com.vidicam/video_composer"

    private var dualCameraManager: DualCameraManager? = null
    private val videoComposer = VideoComposer()

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        val manager = DualCameraManager(applicationContext)
        dualCameraManager = manager

        // EventChannel for lifecycle & stream events
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, EVENT_CHANNEL).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    manager.eventSink = events
                }

                override fun onCancel(arguments: Any?) {
                    manager.eventSink = null
                }
            }
        )

        // MethodChannel for commands
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call: MethodCall, result: MethodChannel.Result ->
            when (call.method) {
                "checkDualCameraCapability" -> {
                    val capability = manager.checkCapability()
                    result.success(capability)
                }

                "initializeDualCamera" -> {
                    val layout = call.argument<String>("layout") ?: "pip"
                    val primaryCamera = call.argument<String>("primaryCamera") ?: "back"
                    val quality = call.argument<String>("quality") ?: "720p"
                    val enableAudio = call.argument<Boolean>("enableAudio") ?: true

                    manager.initializeDualCamera(
                        flutterEngine.renderer,
                        layout,
                        primaryCamera,
                        quality,
                        enableAudio
                    ) { response ->
                        runOnUiThread {
                            result.success(response)
                        }
                    }
                }

                "setLayout" -> {
                    val layout = call.argument<String>("layout") ?: "pip"
                    val primaryCamera = call.argument<String>("primaryCamera") ?: "back"
                    manager.setLayout(layout, primaryCamera)
                    result.success(true)
                }

                "startRecording" -> {
                    val outputPath = call.argument<String>("outputPath")
                    if (outputPath == null) {
                        result.error("INVALID_PATH", "outputPath is required", null)
                        return@setMethodCallHandler
                    }
                    manager.startRecording(outputPath) { success, error ->
                        runOnUiThread {
                            if (success) {
                                result.success(true)
                            } else {
                                result.error("RECORDING_START_FAILED", error, null)
                            }
                        }
                    }
                }

                "stopRecording" -> {
                    manager.stopRecording { response ->
                        runOnUiThread {
                            result.success(response)
                        }
                    }
                }

                "disposeDualCamera" -> {
                    manager.dispose()
                    result.success(true)
                }

                else -> {
                    result.notImplemented()
                }
            }
        }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, COMPOSER_CHANNEL).setMethodCallHandler { call: MethodCall, result: MethodChannel.Result ->
            when (call.method) {
                "mergeSegments" -> {
                    val paths = call.argument<List<String>>("segmentPaths") ?: emptyList()
                    val outputPath = call.argument<String>("outputPath")
                    if (outputPath == null) {
                        result.error("INVALID_PATH", "outputPath is required", null)
                        return@setMethodCallHandler
                    }
                    videoComposer.mergeSegments(paths, outputPath) { success, error ->
                        runOnUiThread {
                            if (success) result.success(outputPath)
                            else result.error("MERGE_FAILED", error, null)
                        }
                    }
                }
                "composeDualVideo" -> {
                    val mainPath = call.argument<String>("mainPath")
                    val reactionPath = call.argument<String>("reactionPath")
                    val outputPath = call.argument<String>("outputPath")
                    val layout = call.argument<String>("layout") ?: "pip"
                    if (mainPath == null || reactionPath == null || outputPath == null) {
                        result.error("INVALID_ARGS", "mainPath, reactionPath, and outputPath are required", null)
                        return@setMethodCallHandler
                    }
                    videoComposer.composeDualVideo(mainPath, reactionPath, outputPath, layout) { success, error ->
                        runOnUiThread {
                            if (success) result.success(outputPath)
                            else result.error("COMPOSE_FAILED", error, null)
                        }
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onDestroy() {
        dualCameraManager?.dispose()
        dualCameraManager = null
        super.onDestroy()
    }
}
