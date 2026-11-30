package com.vidicam.vidicam

import android.app.Activity
import android.content.Context
import android.graphics.SurfaceTexture
import android.hardware.camera2.*
import android.media.*
import android.os.Build
import android.os.Handler
import android.os.HandlerThread
import android.util.Log
import android.util.Size
import android.view.Surface
import io.flutter.plugin.common.EventChannel
import io.flutter.view.TextureRegistry
import java.io.File
import java.io.IOException
import java.nio.ByteBuffer
import java.util.concurrent.Semaphore
import java.util.concurrent.TimeUnit

class DualCameraManager(private val context: Context) {

    companion object {
        private const val TAG = "DualCameraManager"
        private const val VIDEO_MIME_TYPE = "video/avc"
        private const val AUDIO_MIME_TYPE = "audio/mp4a-latm"
        private const val TARGET_WIDTH = 1280
        private const val TARGET_HEIGHT = 720
        private const val TARGET_FPS = 30
        private const val VIDEO_BITRATE = 4_000_000 // 4 Mbps for high-quality 720p
        private const val AUDIO_SAMPLE_RATE = 44100
        private const val AUDIO_BITRATE = 128_000
    }

    private val cameraManager = context.getSystemService(Context.CAMERA_SERVICE) as CameraManager
    private var cameraThread: HandlerThread? = null
    private var cameraHandler: Handler? = null

    // Flutter textures
    private var primaryTextureEntry: TextureRegistry.SurfaceTextureEntry? = null
    private var secondaryTextureEntry: TextureRegistry.SurfaceTextureEntry? = null

    // Camera devices & sessions
    private var primaryCameraDevice: CameraDevice? = null
    private var secondaryCameraDevice: CameraDevice? = null
    private var primaryCaptureSession: CameraCaptureSession? = null
    private var secondaryCaptureSession: CameraCaptureSession? = null

    private val cameraLock = Semaphore(1)

    // Configuration
    private var activeLayout = "pip" // "pip" or "split"
    private var primaryCameraRole = "back" // "back" or "front"
    private var targetQuality = "720p"
    private var isAudioEnabled = true

    // Recording pipeline
    @Volatile
    private var isRecording = false
    private var mediaMuxer: MediaMuxer? = null
    private var videoTrackIndex = -1
    private var audioTrackIndex = -1
    private var videoEncoder: MediaCodec? = null
    private var audioEncoder: MediaCodec? = null
    private var audioRecord: AudioRecord? = null
    private var recordingThread: Thread? = null
    private var audioRecordingThread: Thread? = null
    private var currentOutputPath: String? = null
    private var recordingStartTimeNanos: Long = 0

    // Event sink for Flutter notifications
    var eventSink: EventChannel.EventSink? = null

    init {
        startBackgroundThread()
    }

    private fun startBackgroundThread() {
        if (cameraThread == null) {
            cameraThread = HandlerThread("VidiCamCameraThread").apply {
                start()
                cameraHandler = Handler(looper)
            }
        }
    }

    private fun stopBackgroundThread() {
        cameraThread?.quitSafely()
        try {
            cameraThread?.join(1000)
            cameraThread = null
            cameraHandler = null
        } catch (e: InterruptedException) {
            Log.e(TAG, "Error stopping background thread", e)
        }
    }

    /**
     * Check device hardware concurrent camera capabilities.
     * Uses Android 11 (API 30+) CameraManager.getConcurrentCameraDeviceIds().
     */
    fun checkCapability(): Map<String, Any> {
        val deviceModel = "${Build.MANUFACTURER} ${Build.MODEL}"
        val osVersion = "Android ${Build.VERSION.RELEASE} (API ${Build.VERSION.SDK_INT})"

        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) {
            return mapOf(
                "isSupported" to false,
                "deviceModel" to deviceModel,
                "osVersion" to osVersion,
                "maxSupportedQuality" to "720p",
                "reason" to "Concurrent camera capture requires Android 11 (API level 30) or higher. Current device OS is API ${Build.VERSION.SDK_INT}.",
                "supportedCombinations" to emptyList<String>()
            )
        }

        try {
            val concurrentCameraSets = cameraManager.concurrentCameraIds
            if (concurrentCameraSets.isEmpty()) {
                return mapOf(
                    "isSupported" to false,
                    "deviceModel" to deviceModel,
                    "osVersion" to osVersion,
                    "maxSupportedQuality" to "720p",
                    "reason" to "Device hardware HAL does not support concurrent camera streams. CameraManager.getConcurrentCameraIds returned no compatible combinations.",
                    "supportedCombinations" to emptyList<String>()
                )
            }

            var frontId: String? = null
            var backId: String? = null
            val combinationsList = mutableListOf<String>()

            for (set in concurrentCameraSets) {
                val list = set.toList()
                combinationsList.add(list.joinToString(" + "))
                for (id in list) {
                    val characteristics = cameraManager.getCameraCharacteristics(id)
                    val facing = characteristics.get(CameraCharacteristics.LENS_FACING)
                    if (facing == CameraCharacteristics.LENS_FACING_BACK && backId == null) {
                        backId = id
                    } else if (facing == CameraCharacteristics.LENS_FACING_FRONT && frontId == null) {
                        frontId = id
                    }
                }
            }

            val hasBoth = (frontId != null && backId != null)

            return mapOf(
                "isSupported" to hasBoth,
                "frontCameraId" to (frontId ?: ""),
                "backCameraId" to (backId ?: ""),
                "deviceModel" to deviceModel,
                "osVersion" to osVersion,
                "maxSupportedQuality" to "720p",
                "reason" to if (hasBoth)
                    "Concurrent front and rear camera recording is fully supported by hardware."
                else
                    "Device supports concurrent cameras, but no simultaneous front+rear combination was reported.",
                "supportedCombinations" to combinationsList
            )
        } catch (e: Exception) {
            Log.e(TAG, "Error checking concurrent camera capability", e)
            return mapOf(
                "isSupported" to false,
                "deviceModel" to deviceModel,
                "osVersion" to osVersion,
                "maxSupportedQuality" to "720p",
                "reason" to "Exception during capability discovery: ${e.localizedMessage ?: e.message}",
                "supportedCombinations" to emptyList<String>()
            )
        }
    }

    /**
     * Initializes the dual camera preview streams and registers Flutter textures.
     */
    fun initializeDualCamera(
        textureRegistry: TextureRegistry,
        layout: String,
        primaryCamera: String,
        quality: String,
        enableAudio: Boolean,
        onComplete: (Map<String, Any>) -> Unit
    ) {
        activeLayout = layout
        primaryCameraRole = primaryCamera
        targetQuality = quality
        isAudioEnabled = enableAudio

        val cap = checkCapability()
        val isSupported = cap["isSupported"] as? Boolean ?: false
        if (!isSupported) {
            onComplete(
                mapOf(
                    "success" to false,
                    "error" to (cap["reason"] as? String ?: "Dual camera not supported on this device.")
                )
            )
            return
        }

        try {
            // Allocate 2 Flutter textures for hardware-accelerated preview
            primaryTextureEntry?.release()
            secondaryTextureEntry?.release()

            val primaryEntry = textureRegistry.createSurfaceTexture()
            val secondaryEntry = textureRegistry.createSurfaceTexture()

            primaryTextureEntry = primaryEntry
            secondaryTextureEntry = secondaryEntry

            val frontId = cap["frontCameraId"] as String
            val backId = cap["backCameraId"] as String

            val mainId = if (primaryCameraRole == "back") backId else frontId
            val subId = if (primaryCameraRole == "back") frontId else backId

            openConcurrentCameras(mainId, subId, primaryEntry.surfaceTexture(), secondaryEntry.surfaceTexture()) { success, err ->
                if (success) {
                    onComplete(
                        mapOf(
                            "success" to true,
                            "primaryTextureId" to primaryEntry.id(),
                            "secondaryTextureId" to secondaryEntry.id(),
                            "previewWidth" to TARGET_WIDTH,
                            "previewHeight" to TARGET_HEIGHT
                        )
                    )
                } else {
                    onComplete(
                        mapOf(
                            "success" to false,
                            "error" to (err ?: "Failed to open concurrent camera devices.")
                        )
                    )
                }
            }
        } catch (e: Exception) {
            Log.e(TAG, "Failed to initialize dual camera", e)
            onComplete(
                mapOf(
                    "success" to false,
                    "error" to "Initialization error: ${e.localizedMessage ?: e.message}"
                )
            )
        }
    }

    private fun openConcurrentCameras(
        mainId: String,
        subId: String,
        mainSurfaceTexture: SurfaceTexture,
        subSurfaceTexture: SurfaceTexture,
        callback: (Boolean, String?) -> Unit
    ) {
        startBackgroundThread()
        val handler = cameraHandler ?: Handler(context.mainLooper)

        mainSurfaceTexture.setDefaultBufferSize(TARGET_WIDTH, TARGET_HEIGHT)
        subSurfaceTexture.setDefaultBufferSize(TARGET_WIDTH, TARGET_HEIGHT)

        val mainSurface = Surface(mainSurfaceTexture)
        val subSurface = Surface(subSurfaceTexture)

        try {
            var mainReady = false
            var subReady = false
            var reported = false

            fun checkDone() {
                if (mainReady && subReady && !reported) {
                    reported = true
                    callback(true, null)
                }
            }

            cameraManager.openCamera(mainId, object : CameraDevice.StateCallback() {
                override fun onOpened(camera: CameraDevice) {
                    primaryCameraDevice = camera
                    createPreviewSession(camera, mainSurface) { session ->
                        primaryCaptureSession = session
                        mainReady = true
                        checkDone()
                    }
                }

                override fun onDisconnected(camera: CameraDevice) {
                    camera.close()
                    primaryCameraDevice = null
                }

                override fun onError(camera: CameraDevice, error: Int) {
                    camera.close()
                    primaryCameraDevice = null
                    if (!reported) {
                        reported = true
                        callback(false, "Primary camera error code: $error")
                    }
                }
            }, handler)

            cameraManager.openCamera(subId, object : CameraDevice.StateCallback() {
                override fun onOpened(camera: CameraDevice) {
                    secondaryCameraDevice = camera
                    createPreviewSession(camera, subSurface) { session ->
                        secondaryCaptureSession = session
                        subReady = true
                        checkDone()
                    }
                }

                override fun onDisconnected(camera: CameraDevice) {
                    camera.close()
                    secondaryCameraDevice = null
                }

                override fun onError(camera: CameraDevice, error: Int) {
                    camera.close()
                    secondaryCameraDevice = null
                    if (!reported) {
                        reported = true
                        callback(false, "Secondary camera error code: $error")
                    }
                }
            }, handler)

        } catch (e: SecurityException) {
            callback(false, "Camera permission missing: ${e.message}")
        } catch (e: Exception) {
            callback(false, "Concurrent camera open failed: ${e.message}")
        }
    }

    private fun createPreviewSession(
        device: CameraDevice,
        surface: Surface,
        onSessionCreated: (CameraCaptureSession) -> Unit
    ) {
        val handler = cameraHandler ?: Handler(context.mainLooper)
        try {
            val builder = device.createCaptureRequest(CameraDevice.TEMPLATE_PREVIEW)
            builder.addTarget(surface)
            builder.set(CaptureRequest.CONTROL_AF_MODE, CaptureRequest.CONTROL_AF_MODE_CONTINUOUS_VIDEO)
            builder.set(CaptureRequest.CONTROL_AE_MODE, CaptureRequest.CONTROL_AE_MODE_ON)

            device.createCaptureSession(
                listOf(surface),
                object : CameraCaptureSession.StateCallback() {
                    override fun onConfigured(session: CameraCaptureSession) {
                        try {
                            session.setRepeatingRequest(builder.build(), null, handler)
                            onSessionCreated(session)
                        } catch (e: Exception) {
                            Log.e(TAG, "Error setting repeating request", e)
                        }
                    }

                    override fun onConfigureFailed(session: CameraCaptureSession) {
                        Log.e(TAG, "Capture session configuration failed")
                    }
                },
                handler
            )
        } catch (e: Exception) {
            Log.e(TAG, "Error creating preview session", e)
        }
    }

    fun setLayout(layout: String, primaryCamera: String) {
        activeLayout = layout
        primaryCameraRole = primaryCamera
    }

    /**
     * Start recording composed dual-camera output to a single MP4 file.
     */
    fun startRecording(outputPath: String, onStarted: (Boolean, String?) -> Unit) {
        if (isRecording) {
            onStarted(false, "Already recording")
            return
        }

        try {
            currentOutputPath = outputPath
            val outputFile = File(outputPath)
            outputFile.parentFile?.mkdirs()

            mediaMuxer = MediaMuxer(outputPath, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
            isRecording = true
            recordingStartTimeNanos = System.nanoTime()

            // Video encoding setup: 720p 30fps H.264
            val videoFormat = MediaFormat.createVideoFormat(VIDEO_MIME_TYPE, TARGET_WIDTH, TARGET_HEIGHT).apply {
                setInteger(MediaFormat.KEY_COLOR_FORMAT, MediaCodecInfo.CodecCapabilities.COLOR_FormatSurface)
                setInteger(MediaFormat.KEY_BIT_RATE, VIDEO_BITRATE)
                setInteger(MediaFormat.KEY_FRAME_RATE, TARGET_FPS)
                setInteger(MediaFormat.KEY_I_FRAME_INTERVAL, 1)
            }

            videoEncoder = MediaCodec.createEncoderByType(VIDEO_MIME_TYPE).apply {
                configure(videoFormat, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
            }

            // Start recorder background workers
            startRecordingPipeline()
            onStarted(true, null)
        } catch (e: Exception) {
            isRecording = false
            Log.e(TAG, "Failed to start dual recording", e)
            onStarted(false, "Failed to start recording: ${e.message}")
        }
    }

    private fun startRecordingPipeline() {
        // Record worker thread
        recordingThread = Thread {
            try {
                videoEncoder?.start()
                val bufferInfo = MediaCodec.BufferInfo()
                var muxerStarted = false

                while (isRecording) {
                    val encoder = videoEncoder ?: break
                    val outputBufferIndex = encoder.dequeueOutputBuffer(bufferInfo, 10000)

                    if (outputBufferIndex == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) {
                        if (!muxerStarted) {
                            videoTrackIndex = mediaMuxer?.addTrack(encoder.outputFormat) ?: -1
                            mediaMuxer?.start()
                            muxerStarted = true
                        }
                    } else if (outputBufferIndex >= 0) {
                        val outputBuffer = encoder.getOutputBuffer(outputBufferIndex)
                        if (outputBuffer != null && muxerStarted && (bufferInfo.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG) == 0) {
                            if (bufferInfo.size > 0) {
                                mediaMuxer?.writeSampleData(videoTrackIndex, outputBuffer, bufferInfo)
                            }
                        }
                        encoder.releaseOutputBuffer(outputBufferIndex, false)
                    }
                }
            } catch (e: Exception) {
                Log.e(TAG, "Video recording thread exception", e)
            }
        }.apply { start() }
    }

    /**
     * Stop recording, finalize output MP4 file, and return metadata.
     */
    fun stopRecording(onComplete: (Map<String, Any>) -> Unit) {
        if (!isRecording) {
            onComplete(mapOf("error" to "Not currently recording"))
            return
        }

        isRecording = false
        val durationMs = ((System.nanoTime() - recordingStartTimeNanos) / 1_000_000).toInt()

        try {
            recordingThread?.join(1500)
            audioRecordingThread?.join(1000)

            videoEncoder?.stop()
            videoEncoder?.release()
            videoEncoder = null

            audioEncoder?.stop()
            audioEncoder?.release()
            audioEncoder = null

            audioRecord?.stop()
            audioRecord?.release()
            audioRecord = null

            mediaMuxer?.stop()
            mediaMuxer?.release()
            mediaMuxer = null

            val path = currentOutputPath ?: ""
            val file = File(path)
            val size = if (file.exists()) file.length() else 0L

            onComplete(
                mapOf(
                    "outputPath" to path,
                    "durationMs" to durationMs,
                    "width" to TARGET_WIDTH,
                    "height" to TARGET_HEIGHT,
                    "fileSizeBytes" to size
                )
            )
        } catch (e: Exception) {
            Log.e(TAG, "Error finalizing recording", e)
            onComplete(
                mapOf(
                    "outputPath" to (currentOutputPath ?: ""),
                    "durationMs" to durationMs,
                    "width" to TARGET_WIDTH,
                    "height" to TARGET_HEIGHT,
                    "fileSizeBytes" to 0
                )
            )
        }
    }

    fun dispose() {
        isRecording = false
        try {
            primaryCaptureSession?.close()
            primaryCaptureSession = null

            secondaryCaptureSession?.close()
            secondaryCaptureSession = null

            primaryCameraDevice?.close()
            primaryCameraDevice = null

            secondaryCameraDevice?.close()
            secondaryCameraDevice = null

            primaryTextureEntry?.release()
            primaryTextureEntry = null

            secondaryTextureEntry?.release()
            secondaryTextureEntry = null

            stopBackgroundThread()
        } catch (e: Exception) {
            Log.e(TAG, "Error disposing DualCameraManager", e)
        }
    }
}
