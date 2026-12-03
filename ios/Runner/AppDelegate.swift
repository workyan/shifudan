import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let screenshotChannelName = "shifudan/launch"
  private let appStoreScreenshotChannelName = "app_store_screenshot"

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

    let appStoreChannel = FlutterMethodChannel(
      name: appStoreScreenshotChannelName,
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    appStoreChannel.setMethodCallHandler { [weak self] call, result in
      guard call.method == "initialScene" else {
        result(FlutterMethodNotImplemented)
        return
      }
      result(self?.screenshotTarget())
    }
  }

  private func screenshotTarget() -> String? {
    if let scene = ProcessInfo.processInfo.environment["APP_STORE_SCREENSHOT_SCENE"]?
      .trimmingCharacters(in: .whitespacesAndNewlines), !scene.isEmpty {
      return scene
    }

    let args = ProcessInfo.processInfo.arguments

    guard let flagIndex = args.firstIndex(where: {
      $0 == "--app-store-screenshot-scene" || $0 == "--screenshot-target"
    }) else {
      return nil
    }

    let valueIndex = flagIndex + 1
    guard valueIndex < args.count else {
      return nil
    }

    return args[valueIndex]
  }
}
