import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var dualCameraManager: DualCameraSessionManager?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "DualCameraPlugin")
    let messenger = registrar.messenger()

    let manager = DualCameraSessionManager(textureRegistry: registrar.textures())
    self.dualCameraManager = manager

    let methodChannel = FlutterMethodChannel(name: "com.vidicam/dual_camera", binaryMessenger: messenger)
    let eventChannel = FlutterEventChannel(name: "com.vidicam/dual_camera_events", binaryMessenger: messenger)

    eventChannel.setStreamHandler(StreamHandlerBridge(manager: manager))

    methodChannel.setMethodCallHandler { [weak self] (call: FlutterMethodCall, result: @escaping FlutterResult) in
      guard let self = self, let mgr = self.dualCameraManager else {
        result(FlutterError(code: "UNAVAILABLE", message: "Dual camera manager uninitialized", details: nil))
        return
      }

      switch call.method {
      case "checkDualCameraCapability":
        let capability = mgr.checkCapability()
        result(capability)

      case "initializeDualCamera":
        let args = call.arguments as? [String: Any] ?? [:]
        let layout = args["layout"] as? String ?? "pip"
        let primaryCamera = args["primaryCamera"] as? String ?? "back"
        let quality = args["quality"] as? String ?? "720p"
        let enableAudio = args["enableAudio"] as? Bool ?? true

        mgr.initialize(layout: layout, primaryCamera: primaryCamera, quality: quality, enableAudio: enableAudio) { res in
          DispatchQueue.main.async {
            result(res)
          }
        }

      case "setLayout":
        let args = call.arguments as? [String: Any] ?? [:]
        let layout = args["layout"] as? String ?? "pip"
        let primaryCamera = args["primaryCamera"] as? String ?? "back"
        mgr.setLayout(layout: layout, primaryCamera: primaryCamera)
        result(true)

      case "startRecording":
        guard let args = call.arguments as? [String: Any],
              let outputPath = args["outputPath"] as? String else {
          result(FlutterError(code: "INVALID_ARGUMENTS", message: "outputPath is required", details: nil))
          return
        }
        mgr.startRecording(outputPath: outputPath) { success, error in
          DispatchQueue.main.async {
            if success {
              result(true)
            } else {
              result(FlutterError(code: "RECORDING_FAILED", message: error ?? "Recording start failed", details: nil))
            }
          }
        }

      case "stopRecording":
        mgr.stopRecording { res in
          DispatchQueue.main.async {
            result(res)
          }
        }

      case "disposeDualCamera":
        mgr.dispose()
        result(true)

      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  override func applicationWillTerminate(_ application: UIApplication) {
    dualCameraManager?.dispose()
    super.applicationWillTerminate(application)
  }
}

class StreamHandlerBridge: NSObject, FlutterStreamHandler {
  private weak var manager: DualCameraSessionManager?

  init(manager: DualCameraSessionManager) {
    self.manager = manager
  }

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    manager?.eventSink = events
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    manager?.eventSink = nil
    return nil
  }
}
