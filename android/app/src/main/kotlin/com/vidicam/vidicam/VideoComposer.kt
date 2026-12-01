package com.vidicam.vidicam

import android.graphics.SurfaceTexture
import android.media.MediaCodec
import android.media.MediaCodecInfo
import android.media.MediaExtractor
import android.media.MediaFormat
import android.media.MediaMetadataRetriever
import android.media.MediaMuxer
import android.opengl.EGL14
import android.opengl.EGLConfig
import android.opengl.EGLContext
import android.opengl.EGLDisplay
import android.opengl.EGLExt
import android.opengl.EGLSurface
import android.opengl.GLES11Ext
import android.opengl.GLES20
import android.opengl.Matrix
import android.util.Log
import android.view.Surface
import java.io.File
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.nio.FloatBuffer
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit
import kotlin.math.max

/**
 * Hardware-accelerated OpenGL/MediaCodec video composer for:
 * 1) Merging front/rear segments from Live Flip-in-One-Take recordings.
 * 2) Compositing two recordings into a single PiP or Split-Screen MP4.
 */
class VideoComposer {

    companion object {
        private const val TAG = "VideoComposer"
        private const val MIME_AVC = "video/avc"
        private const val BITRATE = 4_000_000
        private const val FPS = 30
        private const val TIMEOUT_US = 10_000L
    }

    fun mergeSegments(
        segmentPaths: List<String>,
        outputPath: String,
        onComplete: (Boolean, String?) -> Unit
    ) {
        Thread {
            try {
                if (segmentPaths.isEmpty()) {
                    onComplete(false, "No segments to merge.")
                    return@Thread
                }
                if (segmentPaths.size == 1) {
                    File(segmentPaths[0]).copyTo(File(outputPath), overwrite = true)
                    onComplete(true, null)
                    return@Thread
                }

                val (outW, outH) = resolveOutputSize(segmentPaths.first())
                val outFile = File(outputPath)
                outFile.parentFile?.mkdirs()

                val encoderFormat = MediaFormat.createVideoFormat(MIME_AVC, outW, outH).apply {
                    setInteger(MediaFormat.KEY_COLOR_FORMAT, MediaCodecInfo.CodecCapabilities.COLOR_FormatSurface)
                    setInteger(MediaFormat.KEY_BIT_RATE, BITRATE)
                    setInteger(MediaFormat.KEY_FRAME_RATE, FPS)
                    setInteger(MediaFormat.KEY_I_FRAME_INTERVAL, 1)
                }

                val encoder = MediaCodec.createEncoderByType(MIME_AVC)
                encoder.configure(encoderFormat, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
                val inputSurface = encoder.createInputSurface()
                encoder.start()

                val egl = EglSurfaceHelper(inputSurface)
                val renderer = GlTextureRenderer()
                val muxer = MediaMuxer(outputPath, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)

                var videoTrackIdx = -1
                var audioTrackIdx = -1
                var muxerStarted = false

                // Configure audio track from first segment that has audio
                val audioFormat = findAudioFormat(segmentPaths)
                if (audioFormat != null) {
                    audioTrackIdx = muxer.addTrack(audioFormat)
                }

                val encInfo = MediaCodec.BufferInfo()
                var ptsOffsetUs = 0L

                fun drainEncoder(endOfStream: Boolean) {
                    if (endOfStream) encoder.signalEndOfInputStream()
                    while (true) {
                        val outIdx = encoder.dequeueOutputBuffer(encInfo, TIMEOUT_US)
                        if (outIdx == MediaCodec.INFO_TRY_AGAIN_LATER) {
                            if (!endOfStream) break
                        } else if (outIdx == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) {
                            if (!muxerStarted) {
                                videoTrackIdx = muxer.addTrack(encoder.outputFormat)
                                muxer.start()
                                muxerStarted = true
                            }
                        } else if (outIdx >= 0) {
                            val buf = encoder.getOutputBuffer(outIdx)
                            if (buf != null && (encInfo.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG) == 0 && encInfo.size > 0 && muxerStarted) {
                                buf.position(encInfo.offset)
                                buf.limit(encInfo.offset + encInfo.size)
                                muxer.writeSampleData(videoTrackIdx, buf, encInfo)
                            }
                            encoder.releaseOutputBuffer(outIdx, false)
                            if ((encInfo.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0) break
                        }
                    }
                }

                val audioSegments = mutableListOf<Pair<String, Long>>()

                for (segPath in segmentPaths) {
                    val segDurationUs = renderSegmentFrames(
                        path = segPath,
                        outW = outW,
                        outH = outH,
                        ptsOffsetUs = ptsOffsetUs,
                        egl = egl,
                        renderer = renderer,
                        onFrameDrawn = { drainEncoder(false) }
                    )
                    audioSegments.add(segPath to ptsOffsetUs)
                    ptsOffsetUs += max(segDurationUs, 33_333L)
                }

                drainEncoder(true)

                // Copy audio samples sequentially if audio track exists
                if (audioTrackIdx >= 0 && muxerStarted) {
                    for ((segPath, offsetUs) in audioSegments) {
                        copyAudioTrack(segPath, muxer, audioTrackIdx, offsetUs)
                    }
                }

                renderer.release()
                egl.release()
                encoder.stop()
                encoder.release()
                if (muxerStarted) muxer.stop()
                muxer.release()

                onComplete(true, null)
            } catch (e: Exception) {
                Log.e(TAG, "mergeSegments failed", e)
                onComplete(false, e.localizedMessage ?: e.message ?: "Merge failed")
            }
        }.start()
    }

    fun composeDualVideo(
        mainPath: String,
        reactionPath: String,
        outputPath: String,
        layout: String,
        onComplete: (Boolean, String?) -> Unit
    ) {
        Thread {
            try {
                val (outW, outH) = resolveOutputSize(mainPath)
                val outFile = File(outputPath)
                outFile.parentFile?.mkdirs()

                val encoderFormat = MediaFormat.createVideoFormat(MIME_AVC, outW, outH).apply {
                    setInteger(MediaFormat.KEY_COLOR_FORMAT, MediaCodecInfo.CodecCapabilities.COLOR_FormatSurface)
                    setInteger(MediaFormat.KEY_BIT_RATE, BITRATE)
                    setInteger(MediaFormat.KEY_FRAME_RATE, FPS)
                    setInteger(MediaFormat.KEY_I_FRAME_INTERVAL, 1)
                }

                val encoder = MediaCodec.createEncoderByType(MIME_AVC)
                encoder.configure(encoderFormat, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
                val inputSurface = encoder.createInputSurface()
                encoder.start()

                val egl = EglSurfaceHelper(inputSurface)
                val renderer = GlTextureRenderer()
                val muxer = MediaMuxer(outputPath, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)

                var videoTrackIdx = -1
                var audioTrackIdx = -1
                var muxerStarted = false

                val audioSourcePath = if (findAudioFormat(listOf(mainPath)) != null) mainPath else reactionPath
                val audioFormat = findAudioFormat(listOf(audioSourcePath))
                if (audioFormat != null) {
                    audioTrackIdx = muxer.addTrack(audioFormat)
                }

                val encInfo = MediaCodec.BufferInfo()
                fun drainEncoder(endOfStream: Boolean) {
                    if (endOfStream) encoder.signalEndOfInputStream()
                    while (true) {
                        val outIdx = encoder.dequeueOutputBuffer(encInfo, TIMEOUT_US)
                        if (outIdx == MediaCodec.INFO_TRY_AGAIN_LATER) {
                            if (!endOfStream) break
                        } else if (outIdx == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) {
                            if (!muxerStarted) {
                                videoTrackIdx = muxer.addTrack(encoder.outputFormat)
                                muxer.start()
                                muxerStarted = true
                            }
                        } else if (outIdx >= 0) {
                            val buf = encoder.getOutputBuffer(outIdx)
                            if (buf != null && (encInfo.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG) == 0 && encInfo.size > 0 && muxerStarted) {
                                buf.position(encInfo.offset)
                                buf.limit(encInfo.offset + encInfo.size)
                                muxer.writeSampleData(videoTrackIdx, buf, encInfo)
                            }
                            encoder.releaseOutputBuffer(outIdx, false)
                            if ((encInfo.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0) break
                        }
                    }
                }

                val mainDecoder = VideoFrameDecoder(mainPath)
                val reactionDecoder = VideoFrameDecoder(reactionPath)

                val frameStepUs = 1_000_000L / FPS
                val totalDurUs = max(mainDecoder.durationUs, reactionDecoder.durationUs).coerceAtLeast(frameStepUs)
                var currentPtsUs = 0L

                while (currentPtsUs <= totalDurUs) {
                    mainDecoder.advanceTo(currentPtsUs)
                    reactionDecoder.advanceTo(currentPtsUs)

                    GLES20.glViewport(0, 0, outW, outH)
                    GLES20.glClearColor(0f, 0f, 0f, 1f)
                    GLES20.glClear(GLES20.GL_COLOR_BUFFER_BIT)

                    if (layout == "split") {
                        // Top half: Main
                        GLES20.glViewport(0, outH / 2, outW, outH / 2)
                        renderer.draw(
                            mainDecoder.textureId,
                            mainDecoder.stMatrix,
                            mainDecoder.aspectRatio,
                            outW.toFloat() / (outH / 2f)
                        )
                        // Bottom half: Reaction
                        GLES20.glViewport(0, 0, outW, outH / 2)
                        renderer.draw(
                            reactionDecoder.textureId,
                            reactionDecoder.stMatrix,
                            reactionDecoder.aspectRatio,
                            outW.toFloat() / (outH / 2f)
                        )
                    } else {
                        // PiP: Full screen Main + Bottom-Right Reaction overlay
                        GLES20.glViewport(0, 0, outW, outH)
                        renderer.draw(
                            mainDecoder.textureId,
                            mainDecoder.stMatrix,
                            mainDecoder.aspectRatio,
                            outW.toFloat() / outH.toFloat()
                        )
                        val pipW = (outW * 0.30f).toInt()
                        val pipH = (outH * 0.28f).toInt()
                        val margin = (outW * 0.04f).toInt()
                        GLES20.glViewport(outW - pipW - margin, margin + (outH * 0.14f).toInt(), pipW, pipH)
                        renderer.draw(
                            reactionDecoder.textureId,
                            reactionDecoder.stMatrix,
                            reactionDecoder.aspectRatio,
                            pipW.toFloat() / pipH.toFloat()
                        )
                    }

                    egl.setPresentationTime(currentPtsUs * 1000L)
                    egl.swapBuffers()
                    drainEncoder(false)
                    currentPtsUs += frameStepUs
                }

                drainEncoder(true)

                if (audioTrackIdx >= 0 && muxerStarted) {
                    copyAudioTrack(audioSourcePath, muxer, audioTrackIdx, 0L)
                }

                mainDecoder.release()
                reactionDecoder.release()
                renderer.release()
                egl.release()
                encoder.stop()
                encoder.release()
                if (muxerStarted) muxer.stop()
                muxer.release()

                onComplete(true, null)
            } catch (e: Exception) {
                Log.e(TAG, "composeDualVideo failed", e)
                onComplete(false, e.localizedMessage ?: e.message ?: "Dual composition failed")
            }
        }.start()
    }

    private fun resolveOutputSize(samplePath: String): Pair<Int, Int> {
        val retriever = MediaMetadataRetriever()
        return try {
            retriever.setDataSource(samplePath)
            val w = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_VIDEO_WIDTH)?.toIntOrNull() ?: 720
            val h = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_VIDEO_HEIGHT)?.toIntOrNull() ?: 1280
            val rot = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_VIDEO_ROTATION)?.toIntOrNull() ?: 0
            val portrait = if (rot == 90 || rot == 270) w > h else h >= w
            if (portrait) 720 to 1280 else 1280 to 720
        } catch (_: Exception) {
            720 to 1280
        } finally {
            retriever.release()
        }
    }

    private fun findAudioFormat(paths: List<String>): MediaFormat? {
        for (p in paths) {
            val extractor = MediaExtractor()
            try {
                extractor.setDataSource(p)
                for (i in 0 until extractor.trackCount) {
                    val fmt = extractor.getTrackFormat(i)
                    if (fmt.getString(MediaFormat.KEY_MIME)?.startsWith("audio/") == true) {
                        return fmt
                    }
                }
            } catch (_: Exception) {
            } finally {
                extractor.release()
            }
        }
        return null
    }

    private fun copyAudioTrack(path: String, muxer: MediaMuxer, trackIndex: Int, ptsOffsetUs: Long) {
        val extractor = MediaExtractor()
        try {
            extractor.setDataSource(path)
            var audioIdx = -1
            for (i in 0 until extractor.trackCount) {
                if (extractor.getTrackFormat(i).getString(MediaFormat.KEY_MIME)?.startsWith("audio/") == true) {
                    audioIdx = i
                    break
                }
            }
            if (audioIdx < 0) return
            extractor.selectTrack(audioIdx)
            val buffer = ByteBuffer.allocate(256 * 1024)
            val info = MediaCodec.BufferInfo()
            while (true) {
                val size = extractor.readSampleData(buffer, 0)
                if (size < 0) break
                info.offset = 0
                info.size = size
                info.presentationTimeUs = extractor.sampleTime + ptsOffsetUs
                info.flags = if ((extractor.sampleFlags and MediaExtractor.SAMPLE_FLAG_SYNC) != 0) MediaCodec.BUFFER_FLAG_KEY_FRAME else 0
                muxer.writeSampleData(trackIndex, buffer, info)
                extractor.advance()
            }
        } catch (e: Exception) {
            Log.w(TAG, "Skipping audio copy for $path: ${e.message}")
        } finally {
            extractor.release()
        }
    }

    private fun renderSegmentFrames(
        path: String,
        outW: Int,
        outH: Int,
        ptsOffsetUs: Long,
        egl: EglSurfaceHelper,
        renderer: GlTextureRenderer,
        onFrameDrawn: () -> Unit
    ): Long {
        val decoder = VideoFrameDecoder(path)
        var lastPtsUs = 0L
        while (decoder.decodeNextFrame()) {
            lastPtsUs = decoder.currentPtsUs
            GLES20.glViewport(0, 0, outW, outH)
            GLES20.glClearColor(0f, 0f, 0f, 1f)
            GLES20.glClear(GLES20.GL_COLOR_BUFFER_BIT)
            renderer.draw(
                decoder.textureId,
                decoder.stMatrix,
                decoder.aspectRatio,
                outW.toFloat() / outH.toFloat()
            )
            egl.setPresentationTime((ptsOffsetUs + lastPtsUs) * 1000L)
            egl.swapBuffers()
            onFrameDrawn()
        }
        decoder.release()
        return lastPtsUs
    }
}

private class VideoFrameDecoder(path: String) : SurfaceTexture.OnFrameAvailableListener {
    private val extractor = MediaExtractor()
    private val decoder: MediaCodec
    private val surfaceTexture: SurfaceTexture
    private val surface: Surface
    private val info = MediaCodec.BufferInfo()

    val textureId: Int
    val stMatrix = FloatArray(16)
    val durationUs: Long
    val aspectRatio: Float
    var currentPtsUs: Long = 0L
        private set

    private var inputDone = false
    private var outputDone = false
    private var frameSyncLock = Object()
    private var frameAvailable = false

    init {
        val texIds = IntArray(1)
        GLES20.glGenTextures(1, texIds, 0)
        textureId = texIds[0]
        GLES20.glBindTexture(GLES11Ext.GL_TEXTURE_EXTERNAL_OES, textureId)
        GLES20.glTexParameteri(GLES11Ext.GL_TEXTURE_EXTERNAL_OES, GLES20.GL_TEXTURE_MIN_FILTER, GLES20.GL_LINEAR)
        GLES20.glTexParameteri(GLES11Ext.GL_TEXTURE_EXTERNAL_OES, GLES20.GL_TEXTURE_MAG_FILTER, GLES20.GL_LINEAR)

        surfaceTexture = SurfaceTexture(textureId)
        surfaceTexture.setOnFrameAvailableListener(this)
        surface = Surface(surfaceTexture)

        extractor.setDataSource(path)
        var videoTrack = -1
        var format: MediaFormat? = null
        for (i in 0 until extractor.trackCount) {
            val fmt = extractor.getTrackFormat(i)
            if (fmt.getString(MediaFormat.KEY_MIME)?.startsWith("video/") == true) {
                videoTrack = i
                format = fmt
                break
            }
        }
        require(videoTrack >= 0 && format != null) { "No video track found in $path" }
        extractor.selectTrack(videoTrack)

        durationUs = if (format.containsKey(MediaFormat.KEY_DURATION)) format.getLong(MediaFormat.KEY_DURATION) else 0L
        val rawW = format.getInteger(MediaFormat.KEY_WIDTH)
        val rawH = format.getInteger(MediaFormat.KEY_HEIGHT)
        val rot = if (format.containsKey(MediaFormat.KEY_ROTATION)) format.getInteger(MediaFormat.KEY_ROTATION) else 0
        aspectRatio = if (rot == 90 || rot == 270) rawH.toFloat() / rawW.toFloat() else rawW.toFloat() / rawH.toFloat()

        decoder = MediaCodec.createDecoderByType(format.getString(MediaFormat.KEY_MIME)!!)
        decoder.configure(format, surface, null, 0)
        decoder.start()
    }

    override fun onFrameAvailable(st: SurfaceTexture?) {
        synchronized(frameSyncLock) {
            frameAvailable = true
            frameSyncLock.notifyAll()
        }
    }

    fun advanceTo(targetPtsUs: Long) {
        while (!outputDone && currentPtsUs < targetPtsUs) {
            if (!decodeNextFrame()) break
        }
    }

    fun decodeNextFrame(): Boolean {
        if (outputDone) return false
        while (!outputDone) {
            if (!inputDone) {
                val inIdx = decoder.dequeueInputBuffer(10_000L)
                if (inIdx >= 0) {
                    val buf = decoder.getInputBuffer(inIdx)!!
                    val size = extractor.readSampleData(buf, 0)
                    if (size < 0) {
                        decoder.queueInputBuffer(inIdx, 0, 0, 0L, MediaCodec.BUFFER_FLAG_END_OF_STREAM)
                        inputDone = true
                    } else {
                        decoder.queueInputBuffer(inIdx, 0, size, extractor.sampleTime, 0)
                        extractor.advance()
                    }
                }
            }

            val outIdx = decoder.dequeueOutputBuffer(info, 10_000L)
            if (outIdx >= 0) {
                if ((info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0) {
                    outputDone = true
                }
                val doRender = info.size > 0
                if (doRender) {
                    currentPtsUs = info.presentationTimeUs
                }
                decoder.releaseOutputBuffer(outIdx, doRender)
                if (doRender) {
                    awaitNewImage()
                    return true
                }
            }
        }
        return false
    }

    private fun awaitNewImage() {
        synchronized(frameSyncLock) {
            while (!frameAvailable) {
                frameSyncLock.wait(500)
                if (!frameAvailable) break
            }
            frameAvailable = false
        }
        surfaceTexture.updateTexImage()
        surfaceTexture.getTransformMatrix(stMatrix)
    }

    fun release() {
        try {
            decoder.stop()
            decoder.release()
        } catch (_: Exception) {}
        surface.release()
        surfaceTexture.release()
        extractor.release()
        GLES20.glDeleteTextures(1, intArrayOf(textureId), 0)
    }
}

private class EglSurfaceHelper(surface: Surface) {
    private val display: EGLDisplay
    private val context: EGLContext
    private val eglSurface: EGLSurface

    init {
        display = EGL14.eglGetDisplay(EGL14.EGL_DEFAULT_DISPLAY)
        val version = IntArray(2)
        EGL14.eglInitialize(display, version, 0, version, 1)

        val attribList = intArrayOf(
            EGL14.EGL_RED_SIZE, 8,
            EGL14.EGL_GREEN_SIZE, 8,
            EGL14.EGL_BLUE_SIZE, 8,
            EGL14.EGL_ALPHA_SIZE, 8,
            EGL14.EGL_RENDERABLE_TYPE, EGL14.EGL_OPENGL_ES2_BIT,
            0x3142, 1, // EGL_RECORDABLE_ANDROID
            EGL14.EGL_NONE
        )
        val configs = arrayOfNulls<EGLConfig>(1)
        val numConfigs = IntArray(1)
        EGL14.eglChooseConfig(display, attribList, 0, configs, 0, 1, numConfigs, 0)

        context = EGL14.eglCreateContext(
            display,
            configs[0],
            EGL14.EGL_NO_CONTEXT,
            intArrayOf(EGL14.EGL_CONTEXT_CLIENT_VERSION, 2, EGL14.EGL_NONE),
            0
        )
        eglSurface = EGL14.eglCreateWindowSurface(display, configs[0], surface, intArrayOf(EGL14.EGL_NONE), 0)
        EGL14.eglMakeCurrent(display, eglSurface, eglSurface, context)
    }

    fun setPresentationTime(nsecs: Long) {
        EGLExt.eglPresentationTimeANDROID(display, eglSurface, nsecs)
    }

    fun swapBuffers() {
        EGL14.eglSwapBuffers(display, eglSurface)
    }

    fun release() {
        EGL14.eglMakeCurrent(display, EGL14.EGL_NO_SURFACE, EGL14.EGL_NO_SURFACE, EGL14.EGL_NO_CONTEXT)
        EGL14.eglDestroySurface(display, eglSurface)
        EGL14.eglDestroyContext(display, context)
        EGL14.eglTerminate(display)
    }
}

private class GlTextureRenderer {
    private val vertexData = floatArrayOf(
        -1f, -1f, 0f, 0f,
         1f, -1f, 1f, 0f,
        -1f,  1f, 0f, 1f,
         1f,  1f, 1f, 1f
    )
    private val vertexBuffer: FloatBuffer = ByteBuffer.allocateDirect(vertexData.size * 4)
        .order(ByteOrder.nativeOrder())
        .asFloatBuffer()
        .put(vertexData)
        .apply { position(0) }

    private val program: Int
    private val posHandle: Int
    private val texCoordHandle: Int
    private val mvpMatrixHandle: Int
    private val stMatrixHandle: Int

    init {
        val vs = compileShader(
            GLES20.GL_VERTEX_SHADER,
            """
            uniform mat4 uMVPMatrix;
            uniform mat4 uSTMatrix;
            attribute vec4 aPosition;
            attribute vec4 aTextureCoord;
            varying vec2 vTextureCoord;
            void main() {
              gl_Position = uMVPMatrix * aPosition;
              vTextureCoord = (uSTMatrix * aTextureCoord).xy;
            }
            """.trimIndent()
        )
        val fs = compileShader(
            GLES20.GL_FRAGMENT_SHADER,
            """
            #extension GL_OES_EGL_image_external : require
            precision mediump float;
            varying vec2 vTextureCoord;
            uniform samplerExternalOES sTexture;
            void main() {
              gl_FragColor = texture2D(sTexture, vTextureCoord);
            }
            """.trimIndent()
        )
        program = GLES20.glCreateProgram()
        GLES20.glAttachShader(program, vs)
        GLES20.glAttachShader(program, fs)
        GLES20.glLinkProgram(program)
        posHandle = GLES20.glGetAttribLocation(program, "aPosition")
        texCoordHandle = GLES20.glGetAttribLocation(program, "aTextureCoord")
        mvpMatrixHandle = GLES20.glGetUniformLocation(program, "uMVPMatrix")
        stMatrixHandle = GLES20.glGetUniformLocation(program, "uSTMatrix")
    }

    fun draw(textureId: Int, stMatrix: FloatArray, srcAspect: Float, dstAspect: Float) {
        GLES20.glUseProgram(program)
        GLES20.glActiveTexture(GLES20.GL_TEXTURE0)
        GLES20.glBindTexture(GLES11Ext.GL_TEXTURE_EXTERNAL_OES, textureId)

        val mvp = FloatArray(16)
        Matrix.setIdentityM(mvp, 0)
        // Center-crop (cover) scaling
        if (srcAspect > dstAspect) {
            Matrix.scaleM(mvp, 0, srcAspect / dstAspect, 1f, 1f)
        } else {
            Matrix.scaleM(mvp, 0, 1f, dstAspect / srcAspect, 1f)
        }

        vertexBuffer.position(0)
        GLES20.glVertexAttribPointer(posHandle, 2, GLES20.GL_FLOAT, false, 16, vertexBuffer)
        GLES20.glEnableVertexAttribArray(posHandle)

        vertexBuffer.position(2)
        GLES20.glVertexAttribPointer(texCoordHandle, 2, GLES20.GL_FLOAT, false, 16, vertexBuffer)
        GLES20.glEnableVertexAttribArray(texCoordHandle)

        GLES20.glUniformMatrix4fv(mvpMatrixHandle, 1, false, mvp, 0)
        GLES20.glUniformMatrix4fv(stMatrixHandle, 1, false, stMatrix, 0)

        GLES20.glDrawArrays(GLES20.GL_TRIANGLE_STRIP, 0, 4)
    }

    fun release() {
        GLES20.glDeleteProgram(program)
    }

    private fun compileShader(type: Int, src: String): Int {
        val shader = GLES20.glCreateShader(type)
        GLES20.glShaderSource(shader, src)
        GLES20.glCompileShader(shader)
        return shader
    }
}
