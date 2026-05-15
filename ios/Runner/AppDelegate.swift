import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let screenshotChannelName = "shifudan/launch"

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    let channel = FlutterMethodChannel(
      name: screenshotChannelName,
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )

    channel.setMethodCallHandler { [weak self] call, result in
      guard call.method == "screenshotTarget" else {
        result(FlutterMethodNotImplemented)
        return
      }

      result(self?.screenshotTarget())
    }
  }

  private func screenshotTarget() -> String? {
    let args = ProcessInfo.processInfo.arguments

    guard let flagIndex = args.firstIndex(of: "--screenshot-target") else {
      return nil
    }

    let valueIndex = flagIndex + 1
    guard valueIndex < args.count else {
      return nil
    }

    return args[valueIndex]
  }
}
