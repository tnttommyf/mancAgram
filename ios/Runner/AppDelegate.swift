import Flutter
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    UNUserNotificationCenter.current().delegate = self
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    guard let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "LocalArtwork") else { return }
    FlutterMethodChannel(name: "com.mancagram.app/local", binaryMessenger: registrar.messenger())
      .setMethodCallHandler { call, result in
        guard call.method == "prepare", let name = call.arguments as? String,
              name.range(of: #"^design-[0-5]-[0-9]+-[a-z]+[.]jpg$"#, options: .regularExpression) != nil
        else { result(FlutterMethodNotImplemented); return }
        do {
          let files = FileManager.default
          let root = try files.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                   appropriateFor: nil, create: true)
          var url = root.appendingPathComponent(name)
          try Data().write(to: url, options: [.withoutOverwriting, .completeFileProtection])
          var values = URLResourceValues()
          values.isExcludedFromBackup = true
          try url.setResourceValues(values)
          result(nil)
        } catch {
          result(FlutterError(code: "local_art", message: nil, details: nil))
        }
      }
  }
}
