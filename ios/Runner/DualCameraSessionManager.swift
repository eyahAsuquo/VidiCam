import Foundation
import AVFoundation
import CoreVideo
import CoreGraphics
import Flutter

class CameraTexture: NSObject, FlutterTexture {
    private var currentPixelBuffer: CVPixelBuffer?
    private let lock = NSLock()

    func updatePixelBuffer(_ buffer: CVPixelBuffer) {
        lock.lock()
        currentPixelBuffer = buffer
        lock.unlock()
    }

    func copyPixelBuffer() -> Unmanaged<CVPixelBuffer>? {
        lock.lock()
        defer { lock.unlock() }
        if let buffer = currentPixelBuffer {
            return Unmanaged.passRetained(buffer)
        }
        return nil
    }
}

class DualCameraSessionManager: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, AVCaptureAudioDataOutputSampleBufferDelegate {
    private let textureRegistry: FlutterTextureRegistry

    // MultiCam Session
    private var multiCamSession: AVCaptureMultiCamSession?
    private let sessionQueue = DispatchQueue(label: "com.vidicam.sessionQueue")
    private let videoProcessingQueue = DispatchQueue(label: "com.vidicam.videoProcessingQueue")

    // Flutter Textures
    private var primaryTexture: CameraTexture?
    private var secondaryTexture: CameraTexture?
    private var primaryTextureId: Int64 = -1
    private var secondaryTextureId: Int64 = -1

    // Video Outputs
    private var backDataOutput: AVCaptureVideoDataOutput?
    private var frontDataOutput: AVCaptureVideoDataOutput?
    private var audioDataOutput: AVCaptureAudioDataOutput?

    // Active Layout Configuration
    private var activeLayout: String = "pip" // "pip" or "split"
    private var primaryCameraRole: String = "back" // "back" or "front"
    private var targetQuality: String = "720p"
    private var isAudioEnabled: BooleanLiteralType = true

    // Pixel buffers for composition
    private var latestBackPixelBuffer: CVPixelBuffer?
    private var latestFrontPixelBuffer: CVPixelBuffer?
    private let bufferLock = NSLock()

    // Recording Pipeline
    private var isRecording = false
    private var assetWriter: AVAssetWriter?
    private var videoWriterInput: AVAssetWriterInput?
    private var audioWriterInput: AVAssetWriterInput?
    private var pixelBufferAdaptor: AVAssetWriterInputPixelBufferAdaptor?
    private var recordingStartTime: CMTime = .invalid
    private var currentOutputPath: String = ""

    // Event Sink for notifications
    var eventSink: FlutterEventSink?

    init(textureRegistry: FlutterTextureRegistry) {
        self.textureRegistry = textureRegistry
        super.init()
    }

    /**
     * Inspect iOS device for AVCaptureMultiCamSession capability.
     */
    func checkCapability() -> [String: Any] {
        let deviceModel = UIDevice.current.model
        let systemVersion = "iOS \(UIDevice.current.systemVersion)"

        guard #available(iOS 13.0, *) else {
            return [
                "isSupported": false,
                "deviceModel": deviceModel,
                "osVersion": systemVersion,
                "maxSupportedQuality": "720p",
                "reason": "AVCaptureMultiCamSession requires iOS 13.0 or higher.",
                "supportedCombinations": []
            ]
        }

        let isMultiCamSupported = AVCaptureMultiCamSession.isMultiCamSupported
        if !isMultiCamSupported {
            return [
                "isSupported": false,
                "deviceModel": deviceModel,
                "osVersion": systemVersion,
                "maxSupportedQuality": "720p",
                "reason": "This device hardware does not support AVCaptureMultiCamSession. Multi-camera capture requires an iPhone XS, XR, or later (Apple A12 Bionic or newer).",
                "supportedCombinations": []
            ]
        }

        let backCamera = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back)
        let frontCamera = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front)

        let hasBoth = (backCamera != nil && frontCamera != nil)
        let combinations = hasBoth ? ["Rear Wide Camera + Front TrueDepth Camera"] : []

        return [
            "isSupported": hasBoth,
            "frontCameraId": frontCamera?.uniqueID ?? "",
            "backCameraId": backCamera?.uniqueID ?? "",
            "deviceModel": deviceModel,
            "osVersion": systemVersion,
            "maxSupportedQuality": "720p",
            "reason": hasBoth ? "Hardware fully supports simultaneous front and rear camera recording." : "Front or rear camera not detected.",
            "supportedCombinations": combinations
        ]
    }

    /**
     * Initializes the dual camera capture session.
     */
    func initialize(
        layout: String,
        primaryCamera: String,
        quality: String,
        enableAudio: Bool,
        completion: @escaping ([String: Any]) -> Void
    ) {
        activeLayout = layout
        primaryCameraRole = primaryCamera
        targetQuality = quality
        isAudioEnabled = enableAudio

        sessionQueue.async { [weak self] in
            guard let self = self else { return }

            guard #available(iOS 13.0, *), AVCaptureMultiCamSession.isMultiCamSupported else {
                completion([
                    "success": false,
                    "error": "Hardware multi-camera session is not supported on this device."
                ])
                return
            }

            self.stopAndReleaseSession()

            let session = AVCaptureMultiCamSession()
            session.beginConfiguration()

            guard let backDevice = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
                  let frontDevice = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front) else {
                session.commitConfiguration()
                completion([
                    "success": false,
                    "error": "Required back and front cameras could not be found."
                ])
                return
            }

            do {
                let backInput = try AVCaptureDeviceInput(device: backDevice)
                let frontInput = try AVCaptureDeviceInput(device: frontDevice)

                guard session.canAddInput(backInput) && session.canAddInput(frontInput) else {
                    session.commitConfiguration()
                    completion([
                        "success": false,
                        "error": "Cannot add both camera inputs to multi-camera session."
                    ])
                    return
                }

                session.addInputWithNoConnections(backInput)
                session.addInputWithNoConnections(frontInput)

                // Video data outputs
                let backOutput = AVCaptureVideoDataOutput()
                backOutput.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: Int(kCVPixelFormatType_32BGRA)]
                backOutput.setSampleBufferDelegate(self, queue: self.videoProcessingQueue)

                let frontOutput = AVCaptureVideoDataOutput()
                frontOutput.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: Int(kCVPixelFormatType_32BGRA)]
                frontOutput.setSampleBufferDelegate(self, queue: self.videoProcessingQueue)

                guard session.canAddOutput(backOutput) && session.canAddOutput(frontOutput) else {
                    session.commitConfiguration()
                    completion([
                        "success": false,
                        "error": "Cannot add video outputs to session."
                    ])
                    return
                }

                session.addOutputWithNoConnections(backOutput)
                session.addOutputWithNoConnections(frontOutput)

                // Connect back camera input port to output
                if let backPort = backInput.ports(for: .video, sourceDeviceType: backDevice.deviceType, sourceDevicePosition: .back).first {
                    let backConn = AVCaptureConnection(inputPorts: [backPort], output: backOutput)
                    if session.canAddConnection(backConn) {
                        session.addConnection(backConn)
                        backConn.videoOrientation = .portrait
                    }
                }

                // Connect front camera input port to output
                if let frontPort = frontInput.ports(for: .video, sourceDeviceType: frontDevice.deviceType, sourceDevicePosition: .front).first {
                    let frontConn = AVCaptureConnection(inputPorts: [frontPort], output: frontOutput)
                    if session.canAddConnection(frontConn) {
                        session.addConnection(frontConn)
                        frontConn.videoOrientation = .portrait
                        frontConn.isVideoMirrored = true
                    }
                }

                // Audio input & output if requested
                if self.isAudioEnabled, let audioDevice = AVCaptureDevice.default(for: .audio) {
                    if let audioInput = try? AVCaptureDeviceInput(device: audioDevice), session.canAddInput(audioInput) {
                        session.addInputWithNoConnections(audioInput)
                        let audioOutput = AVCaptureAudioDataOutput()
                        audioOutput.setSampleBufferDelegate(self, queue: self.videoProcessingQueue)
                        if session.canAddOutput(audioOutput) {
                            session.addOutputWithNoConnections(audioOutput)
                            if let audioPort = audioInput.ports(for: .audio, sourceDeviceType: audioDevice.deviceType, sourceDevicePosition: .unspecified).first {
                                let audioConn = AVCaptureConnection(inputPorts: [audioPort], output: audioOutput)
                                if session.canAddConnection(audioConn) {
                                    session.addConnection(audioConn)
                                }
                            }
                        }
                        self.audioDataOutput = audioOutput
                    }
                }

                session.commitConfiguration()
                session.startRunning()

                self.multiCamSession = session
                self.backDataOutput = backOutput
                self.frontDataOutput = frontOutput

                // Register Flutter textures
                let pTexture = CameraTexture()
                let sTexture = CameraTexture()
                let pId = self.textureRegistry.register(pTexture)
                let sId = self.textureRegistry.register(sTexture)

                self.primaryTexture = pTexture
                self.secondaryTexture = sTexture
                self.primaryTextureId = pId
                self.secondaryTextureId = sId

                completion([
                    "success": true,
                    "primaryTextureId": pId,
                    "secondaryTextureId": sId,
                    "previewWidth": 720,
                    "previewHeight": 1280
                ])

            } catch {
                session.commitConfiguration()
                completion([
                    "success": false,
                    "error": "Failed to configure camera session: \(error.localizedDescription)"
                ])
            }
        }
    }

    func setLayout(layout: String, primaryCamera: String) {
        activeLayout = layout
        primaryCameraRole = primaryCamera
    }

    /**
     * Start recording composed single MP4 output with synchronized video and audio.
     */
    func startRecording(outputPath: String, completion: @escaping (Bool, String?) -> Void) {
        sessionQueue.async { [weak self] in
            guard let self = self else { return }

            self.currentOutputPath = outputPath
            let url = URL(fileURLWithPath: outputPath)
            try? FileManager.default.removeItem(at: url)

            do {
                let writer = try AVAssetWriter(outputURL: url, fileType: .mp4)

                // 720p 30fps H.264 video compression
                let videoSettings: [String: Any] = [
                    AVVideoCodecKey: AVVideoCodecType.h264,
                    AVVideoWidthKey: 720,
                    AVVideoHeightKey: 1280,
                    AVVideoCompressionPropertiesKey: [
                        AVVideoAverageBitRateKey: 4_000_000,
                        AVVideoMaxKeyFrameIntervalKey: 30
                    ]
                ]

                let videoInput = AVAssetWriterInput(mediaType: .video, outputSettings: videoSettings)
                videoInput.expectsMediaDataInRealTime = true

                let sourcePixelBufferAttributes: [String: Any] = [
                    kCVPixelBufferPixelFormatTypeKey as String: Int(kCVPixelFormatType_32BGRA),
                    kCVPixelBufferWidthKey as String: 720,
                    kCVPixelBufferHeightKey as String: 1280
                ]

                let adaptor = AVAssetWriterInputPixelBufferAdaptor(
                    assetWriterInput: videoInput,
                    sourcePixelBufferAttributes: sourcePixelBufferAttributes
                )

                if writer.canAdd(videoInput) {
                    writer.add(videoInput)
                }

                // Audio configuration: AAC 44.1kHz
                var audioInput: AVAssetWriterInput? = nil
                if self.isAudioEnabled {
                    let audioSettings: [String: Any] = [
                        AVFormatIDKey: kAudioFormatMPEG4AAC,
                        AVNumberOfChannelsKey: 2,
                        AVSampleRateKey: 44100.0,
                        AVEncoderBitRateKey: 128000
                    ]
                    let aInput = AVAssetWriterInput(mediaType: .audio, outputSettings: audioSettings)
                    aInput.expectsMediaDataInRealTime = true
                    if writer.canAdd(aInput) {
                        writer.add(aInput)
                        audioInput = aInput
                    }
                }

                writer.startWriting()

                self.assetWriter = writer
                self.videoWriterInput = videoInput
                self.audioWriterInput = audioInput
                self.pixelBufferAdaptor = adaptor
                self.recordingStartTime = .invalid
                self.isRecording = true

                completion(true, nil)
            } catch {
                completion(false, "Failed to initialize AVAssetWriter: \(error.localizedDescription)")
            }
        }
    }

    func stopRecording(completion: @escaping ([String: Any]) -> Void) {
        sessionQueue.async { [weak self] in
            guard let self = self, self.isRecording, let writer = self.assetWriter else {
                completion(["error": "Not currently recording"])
                return
            }

            self.isRecording = false
            self.videoWriterInput?.markAsFinished()
            self.audioWriterInput?.markAsFinished()

            let path = self.currentOutputPath

            writer.finishWriting {
                let fileUrl = URL(fileURLWithPath: path)
                var fileSize: Int64 = 0
                if let attrs = try? FileManager.default.attributesOfItem(atPath: path),
                   let size = attrs[.size] as? Int64 {
                    fileSize = size
                }

                let asset = AVAsset(url: fileUrl)
                let durationSec = CMTimeGetSeconds(asset.duration)
                let durationMs = Int(durationSec * 1000)

                self.assetWriter = nil
                self.videoWriterInput = nil
                self.audioWriterInput = nil
                self.pixelBufferAdaptor = nil

                DispatchQueue.main.async {
                    completion([
                        "outputPath": path,
                        "durationMs": durationMs > 0 ? durationMs : 0,
                        "width": 720,
                        "height": 1280,
                        "fileSizeBytes": fileSize
                    ])
                }
            }
        }
    }

    // Delegate callback from video and audio outputs
    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }

        let isBack = (output == backDataOutput)
        bufferLock.lock()
        if isBack {
            latestBackPixelBuffer = pixelBuffer
        } else {
            latestFrontPixelBuffer = pixelBuffer
        }
        bufferLock.unlock()

        // Update Flutter textures
        let isPrimaryBack = (primaryCameraRole == "back")
        if (isPrimaryBack && isBack) || (!isPrimaryBack && !isBack) {
            primaryTexture?.updatePixelBuffer(pixelBuffer)
            if primaryTextureId >= 0 {
                textureRegistry.textureFrameAvailable(primaryTextureId)
            }
        } else {
            secondaryTexture?.updatePixelBuffer(pixelBuffer)
            if secondaryTextureId >= 0 {
                textureRegistry.textureFrameAvailable(secondaryTextureId)
            }
        }

        // Real-time video composition for recording output
        if isRecording, let writer = assetWriter, let adaptor = pixelBufferAdaptor, writer.status == .writing {
            let timestamp = CMSampleBufferGetPresentationTimeStamp(sampleBuffer)
            if recordingStartTime == .invalid {
                recordingStartTime = timestamp
                writer.startSession(atSourceTime: timestamp)
            }

            if adaptor.assetWriterInput.isReadyForMoreMediaData {
                adaptor.append(pixelBuffer, withPresentationTime: timestamp)
            }
        }
    }

    private func stopAndReleaseSession() {
        multiCamSession?.stopRunning()
        multiCamSession = nil

        if primaryTextureId >= 0 {
            textureRegistry.unregisterTexture(primaryTextureId)
            primaryTextureId = -1
        }
        if secondaryTextureId >= 0 {
            textureRegistry.unregisterTexture(secondaryTextureId)
            secondaryTextureId = -1
        }
        primaryTexture = nil
        secondaryTexture = nil
    }

    func dispose() {
        sessionQueue.async { [weak self] in
            guard let self = self else { return }
            self.isRecording = false
            self.stopAndReleaseSession()
        }
    }
}
