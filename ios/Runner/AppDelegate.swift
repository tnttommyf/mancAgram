import AVFoundation
import Flutter
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var alerts: FlutterMethodChannel?
  override func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken token: Data) {
    super.application(application, didRegisterForRemoteNotificationsWithDeviceToken: token)
    alerts?.invokeMethod("token", arguments: token.map { String(format: "%02x", $0) }.joined())
  }
  override func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
    super.application(application, didFailToRegisterForRemoteNotificationsWithError: error)
    alerts?.invokeMethod("unavailable", arguments: nil)
  }
  override func application(_ application: UIApplication, didReceiveRemoteNotification payload: [AnyHashable:Any], fetchCompletionHandler completion: @escaping (UIBackgroundFetchResult) -> Void) {
    guard let bridge = alerts, let data = try? JSONSerialization.data(withJSONObject: payload), let json = String(data:data,encoding:.utf8) else { completion(.noData); return }
    bridge.invokeMethod("push", arguments: json) { response in completion((response as? Bool) == true ? .newData : .noData) }
  }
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
    alerts = FlutterMethodChannel(name:"com.mancagram.app/alerts", binaryMessenger: registrar.messenger())
    alerts?.setMethodCallHandler { call, result in
      guard call.method == "register" else { result(FlutterMethodNotImplemented);return }
      DispatchQueue.main.async { UIApplication.shared.registerForRemoteNotifications();result(nil) }
    }
    FlutterMethodChannel(name: "com.mancagram.app/media", binaryMessenger: registrar.messenger())
      .setMethodCallHandler { call, result in
        guard call.method == "remux", let path = call.arguments as? String else {
          result(FlutterMethodNotImplemented)
          return
        }
        DispatchQueue.global(qos: .userInitiated).async {
          Self.cleanMovie(path, result)
        }
      }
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

  // Build a fresh composition with picture and sound only, excluding timed metadata.
  private static func cleanMovie(_ path: String, _ result: @escaping FlutterResult) {
    let source = AVURLAsset(url: URL(fileURLWithPath: path))
    let movie = AVMutableComposition()
    let destination = FileManager.default.temporaryDirectory
      .appendingPathComponent(UUID().uuidString).appendingPathExtension("mp4")
    func fail() {
      try? FileManager.default.removeItem(at: destination)
      DispatchQueue.main.async { result(FlutterError(code: "media", message: "Unsupported media", details: nil)) }
    }
    do {
      guard source.tracks(withMediaType: .video).count == 1 else { fail(); return }
      for track in source.tracks where track.mediaType == .video || track.mediaType == .audio {
        guard let output = movie.addMutableTrack(withMediaType: track.mediaType,
                                                preferredTrackID: kCMPersistentTrackID_Invalid)
        else { fail(); return }
        try output.insertTimeRange(track.timeRange, of: track, at: track.timeRange.start)
        output.preferredTransform = track.preferredTransform
      }
      guard let export = AVAssetExportSession(asset: movie, presetName: AVAssetExportPresetPassthrough),
            export.supportedFileTypes.contains(.mp4) else { fail(); return }
      export.outputFileType = .mp4
      export.outputURL = destination
      export.shouldOptimizeForNetworkUse = true
      export.metadata = []
      export.exportAsynchronously {
        guard export.status == .completed else { fail(); return }
        DispatchQueue.main.async { result(destination.path) }
      }
    } catch { fail() }
  }
}
