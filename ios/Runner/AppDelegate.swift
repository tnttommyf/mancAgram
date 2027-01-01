import AuthenticationServices
import ImageIO
import Vision
import Photos
import AVFoundation
import CoreImage
import AudioToolbox
import Flutter
import UIKit
import UserNotifications

// Group screens share the Flutter surface. Nested viewers must not remove
// protection while the underlying chat is still visible.
@MainActor
final class GroupCaptureShield {
  private var depth = 0
  private weak var host: UIWindow?
  private weak var surface: CALayer?
  private var background: UIColor?

  func enter(_ window: UIWindow) -> Bool {
    guard let view = window.rootViewController?.viewIfLoaded,
          view.window === window else { return false }
    if depth > 0 {
      guard surface === view.layer else { return false }
    } else {
      if surface != nil && !restore() { return false }
      guard MancApplyGroupCapture(view.layer, true) else {
        _ = MancApplyGroupCapture(view.layer, false)
        return false
      }
      host = window
      surface = view.layer
      background = window.backgroundColor
      window.backgroundColor = .black
    }
    depth += 1
    return true
  }

  @discardableResult
  func leave() -> Bool {
    guard depth > 0 else { return true }
    depth -= 1
    guard depth == 0 else { return true }
    return restore()
  }

  private func restore() -> Bool {
    if let layer = surface, !MancApplyGroupCapture(layer, false) {
      // Keep the reference so a subsequent activation can retry restoration.
      return false
    }
    host?.backgroundColor = background
    host = nil
    surface = nil
    background = nil
    return true
  }

  func resume() {
    guard let layer = surface else { return }
    if depth > 0 {
      _ = MancApplyGroupCapture(layer, true)
    } else {
      _ = restore()
    }
  }
}

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  @objc private func clearIconCount() {
    if #available(iOS 16.0, *) {
      UNUserNotificationCenter.current().setBadgeCount(0, withCompletionHandler: nil)
    } else {
      UIApplication.shared.applicationIconBadgeNumber = 0
    }
  }
  // The implicit engine may not yet be attached during an APNs cold launch.
  private var pushReady = false
  private var queued = [UUID: () -> Void]()
  private var pendingOpen: String?
  private func forwardOpen(_ json: String) {
    guard pushReady, let channel = alerts else { pendingOpen = json; return }
    channel.invokeMethod("openRemote", arguments: json)
  }
  override func userNotificationCenter(_ center: UNUserNotificationCenter,
      willPresent notification: UNNotification,
      withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
    let request = notification.request
    if request.trigger is UNPushNotificationTrigger {
      let payload = request.content.userInfo
      if payload["manc_pair"] is String, payload["manc_wake"] is String {
        completionHandler([])
        self.application(UIApplication.shared, didReceiveRemoteNotification: payload,
                         fetchCompletionHandler: { _ in })
        return
      }
      // The active Telegram session already presents the permitted in-app alert.
      if payload["manc_route"] is String {
        completionHandler([])
        return
      }
    }
    super.userNotificationCenter(center, willPresent: notification, withCompletionHandler: completionHandler)
  }

  override func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse, withCompletionHandler completionHandler: @escaping () -> Void) {
    let request = response.notification.request
    if request.trigger is UNPushNotificationTrigger,
       response.actionIdentifier == UNNotificationDefaultActionIdentifier,
       let data = try? JSONSerialization.data(withJSONObject: request.content.userInfo),
       let json = String(data: data, encoding: .utf8) {
      forwardOpen(json)
      completionHandler()
      return
    }
    super.userNotificationCenter(center, didReceive: response, withCompletionHandler: completionHandler)
  }
  private var tonePlayer: AVAudioPlayer?
  // UIKit reports ongoing capture, not impending still screenshots.
  private let groupShield = GroupCaptureShield()
  private var storyViews = 0
  private var storyCovers = [UIView]()
  private let captureWindows = NSHashTable<UIWindow>.weakObjects()
  @objc private func updateStoryProtection(_ note: Notification? = nil) {
    if note?.name == UIApplication.didBecomeActiveNotification {
      groupShield.resume()
    }
    for cover in storyCovers { cover.removeFromSuperview() }
    storyCovers.removeAll()
    guard storyViews > 0 else { return }
    let resign = note?.name == UIApplication.willResignActiveNotification ||
      note?.name == UIScene.willDeactivateNotification ||
      note?.name == UIApplication.didEnterBackgroundNotification
    for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
      for window in scene.windows where !window.isHidden && window.rootViewController != nil {
        var captured = scene.screen.isCaptured
        if #available(iOS 17.0, *) {
          if !captureWindows.contains(window) {
            captureWindows.add(window)
            window.registerForTraitChanges([UITraitSceneCaptureState.self]) {
              [weak self] (_: UIWindow, _: UITraitCollection) in
              self?.updateStoryProtection()
            }
          }
          captured = captured || window.traitCollection.sceneCaptureState == .active
        }
        if resign || captured || scene.activationState != .foregroundActive ||
            UIApplication.shared.applicationState != .active {
          let cover = UIView(frame: window.bounds)
          cover.backgroundColor = .black
          cover.autoresizingMask = [.flexibleWidth, .flexibleHeight]
          cover.layer.zPosition = 100000
          window.addSubview(cover)
          storyCovers.append(cover)
        }
      }
    }
  }
  private var alerts: FlutterMethodChannel?
  private var pendingRegistration: (String, Any)?
  private func registration(_ method: String, _ value: Any) {
    guard pushReady, let channel = alerts else {
      pendingRegistration = (method, value)
      return
    }
    channel.invokeMethod(method, arguments: value)
  }
  // AltPair may change both the topic and the APNs environment. Read the
  // embedded profile of the installed app, never infer them from build mode.
  private func provisioningMode() -> String {
    guard let bundle = Bundle.main.bundleIdentifier,
          let url = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"),
          let data = try? Data(contentsOf: url),
          let start = data.range(of: Data("<plist".utf8)),
          let end = data.range(of: Data("</plist>".utf8), in: start.lowerBound..<data.endIndex),
          let profile = try? PropertyListSerialization.propertyList(
            from: data.subdata(in: start.lowerBound..<end.upperBound),
            options: [], format: nil) as? [String: Any],
          let expiry = profile["ExpirationDate"] as? Date, expiry > Date(),
          let teams = profile["TeamIdentifier"] as? [String],
          let rights = profile["Entitlements"] as? [String: Any],
          let team = rights["com.apple.developer.team-identifier"] as? String,
          teams.contains(team),
          let prefixes = profile["ApplicationIdentifierPrefix"] as? [String],
          let identifier = rights["application-identifier"] as? String,
          prefixes.contains(where: { identifier == $0 + "." + bundle }),
          let mode = rights["aps-environment"] as? String,
          ["development", "production"].contains(mode) else { return "" }
    return mode
  }
  private func diagnostics(_ result: @escaping FlutterResult) {
    let bundle = Bundle.main.bundleIdentifier ?? ""
    let mode = provisioningMode()
    UNUserNotificationCenter.current().getNotificationSettings { settings in
      DispatchQueue.main.async {
        result(["bundle": bundle, "mode": mode,
                "lock": settings.lockScreenSetting == .enabled,
                "alerts": settings.alertSetting == .enabled,
                "sound": settings.soundSetting == .enabled])
      }
    }
  }
  override func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken token: Data) {
    super.application(application, didRegisterForRemoteNotificationsWithDeviceToken: token)
    let mode = provisioningMode()
    guard !mode.isEmpty, let bundle = Bundle.main.bundleIdentifier else {
      registration("unavailable", "entitlement")
      return
    }
    registration("token", ["mode": mode, "bundle": bundle, "token": token.map { String(format: "%02x", $0) }.joined()])

  }
  override func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
    super.application(application, didFailToRegisterForRemoteNotificationsWithError: error)
    let failure = error as NSError
    let reason = failure.domain == NSCocoaErrorDomain && failure.code == 3000 ? "entitlement" : "registration"
    registration("unavailable", reason)
  }
  override func application(_ application: UIApplication, didReceiveRemoteNotification payload: [AnyHashable:Any], fetchCompletionHandler completion: @escaping (UIBackgroundFetchResult) -> Void) {
    if payload["manc_wake"] == nil { clearIconCount() }
    guard let data = try? JSONSerialization.data(withJSONObject: payload), let json = String(data:data,encoding:.utf8) else { completion(.noData); return }
    let id = UUID()
    var finished = false
    func finish(_ value: UIBackgroundFetchResult) {
      guard !finished else { return }
      finished = true
      self.queued.removeValue(forKey: id)
      completion(value)
    }
    let deliver = { [weak self] in
      guard let channel = self?.alerts else { finish(.failed); return }
      channel.invokeMethod("push", arguments: json) { response in
        finish((response as? Bool) == true ? .newData : .noData)
      }
    }
    if pushReady { deliver() }
    else if queued.count < 32 { queued[id] = deliver }
    else { finish(.failed); return }
    DispatchQueue.main.asyncAfter(deadline: .now() + 25) { finish(.failed) }
  }
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    clearIconCount()
    NotificationCenter.default.addObserver(self, selector: #selector(clearIconCount), name: UIApplication.didBecomeActiveNotification, object: nil)
    UNUserNotificationCenter.current().delegate = self
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    guard let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "LocalArtwork") else { return }
    if #available(iOS 15.0, *) {
      let login = LoginAssertion()
      FlutterMethodChannel(name:"com.mancagram.app/login-passkey",binaryMessenger:registrar.messenger()).setMethodCallHandler { call,result in
        login.handle(call,result:result)
      }
    }
    let gifTextures = registrar.textures()
    var silentLoops = [Int64: SilentGifTexture]()
    FlutterMethodChannel(name: "com.mancagram.app/silent-gif", binaryMessenger: registrar.messenger()).setMethodCallHandler { call, result in
      if call.method == "open", let path = call.arguments as? String {
        DispatchQueue.global(qos: .userInitiated).async {
          let asset = silentGifAsset(AVURLAsset(url: URL(fileURLWithPath: path)))
          DispatchQueue.main.async {
            guard let movie = asset, let gif = SilentGifTexture(movie, gifTextures) else {
              result(FlutterError(code: "gif", message: "Cannot decode animation", details: nil))
              return
            }
            silentLoops[gif.id] = gif
            result([gif.id, Double(gif.size.width), Double(gif.size.height)] as [Any])
          }
        }
        return
      }
      guard let id = (call.arguments as? NSNumber)?.int64Value else { result(FlutterMethodNotImplemented); return }
      switch call.method {
      case "close": silentLoops.removeValue(forKey: id)?.close()
      case "play": silentLoops[id]?.setPlaying(true)
      case "pause": silentLoops[id]?.setPlaying(false)
      default: result(FlutterMethodNotImplemented); return
      }
      result(nil)
    }
    let receiver = VoiceReceiver()
    FlutterMethodChannel(name:"com.mancagram.app/device68",binaryMessenger:registrar.messenger()).setMethodCallHandler { call,result in
      switch call.method {
      case "battery":
        let device = UIDevice.current
        let enabled = device.isBatteryMonitoringEnabled
        device.isBatteryMonitoringEnabled = true
        let value = device.batteryLevel
        device.isBatteryMonitoringEnabled = enabled
        result(Int((value * 100).rounded()))
      case "ear":
        receiver.listen(call.arguments as? Bool == true)
        result(nil)
      default: result(FlutterMethodNotImplemented)
      }
    }
    let avatarQueue = DispatchQueue(label:"com.mancagram.app.share.avatars",qos:.utility)
    var directoryRevision = 0
    FlutterMethodChannel(name:"com.mancagram.app/incoming",binaryMessenger:registrar.messenger()).setMethodCallHandler { call,result in
      let fm = FileManager.default
      guard let root = ShareContainer.root else {
        if call.method == "directory" {result(FlutterError(code:"SHARE_GROUP",message:"App-Gruppe nicht freigegeben",details:nil))}
        else {result(nil)}
        return
      }
      do {
        let directory = root.appendingPathComponent("recipients.json")
        switch call.method {
        case "directory":
          directoryRevision += 1
          let revision = directoryRevision
          guard var data = call.arguments as? [String:Any] else {
            if fm.fileExists(atPath:directory.path) {try fm.removeItem(at:directory)}
            result(nil);return
          }
          data["timestamp"] = Date().timeIntervalSince1970
          let snapshot = data
          avatarQueue.async {
            var output = snapshot
            let rows = snapshot["chats"] as? [[String:String]] ?? []
            output["chats"] = rows.enumerated().map { pair -> [String:String] in
              var row = pair.element
              let path = row.removeValue(forKey:"localAvatar")
              if pair.offset < 150, let path = path, path.hasPrefix(NSHomeDirectory()+"/"),
                 let source = CGImageSourceCreateWithURL(URL(fileURLWithPath:path) as CFURL,nil),
                 let thumb = CGImageSourceCreateThumbnailAtIndex(source,0,
                   [kCGImageSourceCreateThumbnailFromImageAlways:true,
                    kCGImageSourceCreateThumbnailWithTransform:true,
                    kCGImageSourceThumbnailMaxPixelSize:96] as CFDictionary),
                 let jpeg = UIImage(cgImage:thumb).jpegData(compressionQuality:0.72) {
                row["thumb"] = jpeg.base64EncodedString()
              }
              return row
            }
            let encoded = try? JSONSerialization.data(withJSONObject:output)
            DispatchQueue.main.async {
              guard revision == directoryRevision else {result(nil);return}
              do {
                guard let encoded = encoded else {throw CocoaError(.fileWriteUnknown)}
                try encoded.write(to:directory,options:[.atomic,.completeFileProtection])
                result(nil)
              } catch { result(FlutterError(code:"SHARE",message:"Empfänger nicht verfügbar",details:nil)) }
            }
          }
        case "take":
          let folders = try fm.contentsOfDirectory(at:root,includingPropertiesForKeys:[.creationDateKey],options:.skipsHiddenFiles)
          for dir in folders where UUID(uuidString:dir.lastPathComponent) != nil {
            if let date = try dir.resourceValues(forKeys:[.creationDateKey]).creationDate, date.timeIntervalSinceNow < -86400 {
              try? fm.removeItem(at:dir)
              continue
            }
            let url = dir.appendingPathComponent("pending.json")
            guard fm.fileExists(atPath:url.path) else {continue}
            let raw = try Data(contentsOf:url)
            guard let draft = try JSONSerialization.jsonObject(with:raw) as? [String:Any],
                  let paths = draft["files"] as? [String], paths.count <= 50,
                  paths.allSatisfy({ URL(fileURLWithPath:$0).resolvingSymlinksInPath().path.hasPrefix(dir.resolvingSymlinksInPath().path+"/") }) else {
              try fm.removeItem(at:url)
              result(["error":true]);return
            }
            try fm.removeItem(at:url)
            result(draft);return
          }
          result(nil)
        default:result(FlutterMethodNotImplemented)
        }
      } catch {result(FlutterError(code:"SHARE",message:"Übergabe nicht verfügbar",details:nil))}
    }
    FlutterMethodChannel(name: "com.mancagram.app/matte37", binaryMessenger: registrar.messenger()).setMethodCallHandler { call, result in
      guard #available(iOS 17.0, *), call.method == "subject",
            let bytes = call.arguments as? FlutterStandardTypedData else { result(nil); return }
      DispatchQueue.global(qos: .userInitiated).async {
        do {
          let handler = VNImageRequestHandler(data: bytes.data, options: [:])
          let request = VNGenerateForegroundInstanceMaskRequest()
          try handler.perform([request])
          guard let mask = request.results?.first, !mask.allInstances.isEmpty else {
            DispatchQueue.main.async { result(nil) }
            return
          }
          let cut = try mask.generateMaskedImage(ofInstances: mask.allInstances, from: handler, croppedToInstancesExtent: false)
          let png = CIContext().pngRepresentation(of: CIImage(cvPixelBuffer: cut), format: .RGBA8, colorSpace: CGColorSpaceCreateDeviceRGB())
          DispatchQueue.main.async { result(png.map { FlutterStandardTypedData(bytes: $0) }) }
        } catch {
          DispatchQueue.main.async { result(nil) }
        }
      }
    }
    FlutterMethodChannel(name: "com.mancagram.app/clip35", binaryMessenger: registrar.messenger()).setMethodCallHandler { call,result in
      if call.method == "galleryFrame" {
        guard let args = call.arguments as? [String:Any], let path = args["path"] as? String else {
          result(nil); return
        }
        let url = URL(fileURLWithPath:path).resolvingSymlinksInPath()
        guard url.path.hasPrefix(URL(fileURLWithPath:NSHomeDirectory()).resolvingSymlinksInPath().path + "/") else {
          result(nil); return
        }
        DispatchQueue.global(qos:.utility).async {
          let reader = AVAssetImageGenerator(asset:AVURLAsset(url:url))
          reader.maximumSize = CGSize(width:420,height:420)
          reader.appliesPreferredTrackTransform = true
          let frame = try? reader.copyCGImage(at:CMTime(value:1,timescale:2),actualTime:nil)
          let data = frame.flatMap { UIImage(cgImage:$0).jpegData(compressionQuality:0.85) }
          DispatchQueue.main.async { result(data.map { FlutterStandardTypedData(bytes:$0) }) }
        }
        return
      }
      guard call.method == "extract", let args = call.arguments as? [String:Any],
        let path = args["path"] as? String, let dir = args["directory"] as? String,
        let start = args["start"] as? Int, start >= 0,
        let frames = args["frames"] as? Int, (10...100).contains(frames),
        URL(fileURLWithPath:dir).resolvingSymlinksInPath().path.hasPrefix(URL(fileURLWithPath:NSHomeDirectory()).resolvingSymlinksInPath().path + "/") else {
        result(FlutterError(code:"INVALID",message:"clip",details:nil));return
      }
      DispatchQueue.global(qos:.userInitiated).async {
        let reader = AVAssetImageGenerator(asset:AVURLAsset(url:URL(fileURLWithPath:path)))
        reader.appliesPreferredTrackTransform = true
        reader.maximumSize = CGSize(width:960,height:960)
        reader.requestedTimeToleranceBefore = CMTime(value:50,timescale:1000)
        reader.requestedTimeToleranceAfter = reader.requestedTimeToleranceBefore
        do {
          for i in 0..<frames {
            try autoreleasepool {
              let frame = try reader.copyCGImage(at:CMTime(value:Int64(start+100*i),timescale:1000),actualTime:nil)
              guard let data = UIImage(cgImage:frame).jpegData(compressionQuality:0.93) else { throw CocoaError(.fileReadCorruptFile) }
              try data.write(to:URL(fileURLWithPath:dir).appendingPathComponent("\(i).jpg"))
            }
          }
          DispatchQueue.main.async { result(true) }
        } catch { DispatchQueue.main.async { result(FlutterError(code:"DECODE",message:"clip",details:nil)) } }
      }
    }
    FlutterMethodChannel(name: "com.mancagram.app/permissions", binaryMessenger: registrar.messenger()).setMethodCallHandler { call, result in
      let key = call.arguments as? String
      func openSettings() {
        var address = UIApplication.openSettingsURLString
        if #available(iOS 16.0, *), key == "Benachrichtigungen" {
          address = UIApplication.openNotificationSettingsURLString
        }
        guard let url = URL(string: address) else { result(false); return }
        UIApplication.shared.open(url, options: [:]) { success in
          if !success && address != UIApplication.openSettingsURLString,
             let fallback = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(fallback, options: [:]) { result($0) }
          } else { result(success) }
        }
      }
      func done() {
        DispatchQueue.main.async { result(true) } // Dart rereads the OS status after dismissal.
      }
      func capture(_ type: AVMediaType) -> String {
        switch AVCaptureDevice.authorizationStatus(for: type) {
        case .authorized: return "Erlaubt"
        case .notDetermined: return "Nicht erteilt"
        case .restricted: return "Eingeschränkter Zugriff"
        default: return "Verweigert"
        }
      }
      if call.method == "open" { openSettings(); return }
      guard call.method == "status" || call.method == "request" else {
        result(FlutterMethodNotImplemented); return
      }
      UNUserNotificationCenter.current().getNotificationSettings { settings in
        DispatchQueue.main.async {
          let media: String
          switch PHPhotoLibrary.authorizationStatus(for: .readWrite) {
          case .authorized: media = "Erlaubt"
          case .notDetermined: media = "Nicht erteilt"
          case .restricted, .limited: media = "Eingeschränkter Zugriff"
          default: media = "Verweigert"
          }
          let notifications: String
          switch settings.authorizationStatus {
          case .authorized: notifications = "Erlaubt"
          case .notDetermined: notifications = "Nicht erteilt"
          case .ephemeral, .provisional: notifications = "Eingeschränkter Zugriff"
          default: notifications = "Verweigert"
          }
          let values = ["Fotos und Videos":media, "Mikrofon":capture(.audio),
                        "Kamera":capture(.video), "Benachrichtigungen":notifications]
          if call.method == "status" { result(values); return }
          guard let k = key, let state = values[k] else { result(false); return }
          guard state == "Nicht erteilt" else { openSettings(); return }
          switch k {
          case "Fotos und Videos":
            PHPhotoLibrary.requestAuthorization(for: .readWrite) { _ in done() }
          case "Mikrofon": AVCaptureDevice.requestAccess(for: .audio) { _ in done() }
          case "Kamera": AVCaptureDevice.requestAccess(for: .video) { _ in done() }
          default:
            UNUserNotificationCenter.current().requestAuthorization(options: [.alert,.sound]) { _, error in
              DispatchQueue.main.async { result(error == nil) }
            }
          }
        }
      }
    }
    registrar.register(StoryMediaFactory(registrar.messenger()), withId: "com.mancagram.app/secure-story")
    for name in [UIWindow.didBecomeVisibleNotification, UIWindow.didBecomeKeyNotification, UIScreen.capturedDidChangeNotification, UIScene.willDeactivateNotification, UIApplication.didEnterBackgroundNotification, UIApplication.willResignActiveNotification, UIApplication.didBecomeActiveNotification, UIScene.didActivateNotification] {
      NotificationCenter.default.addObserver(self, selector: #selector(updateStoryProtection(_:)), name: name, object: nil)
    }
    FlutterMethodChannel(name: "com.mancagram.app/story-protection", binaryMessenger: registrar.messenger())
      .setMethodCallHandler { [weak self] call, result in
        guard let self else { result(FlutterMethodNotImplemented); return }
        let group = (call.arguments as? String) == "protectedGroup"
        switch call.method {
        case "enter":
          if group {
            let window = UIApplication.shared.connectedScenes
              .compactMap { $0 as? UIWindowScene }
              .flatMap { $0.windows }
              .first { !$0.isHidden && $0.rootViewController is FlutterViewController }
            guard let window, self.groupShield.enter(window) else {
              result(FlutterError(code: "PROTECTION", message: "Group capture unavailable", details: nil))
              return
            }
          }
          self.storyViews += 1
        case "leave":
          self.storyViews = max(0, self.storyViews - 1)
          if group { self.groupShield.leave() }
        default: result(FlutterMethodNotImplemented); return
        }
        self.updateStoryProtection()
        result(nil)
      }
    FlutterMethodChannel(name: "com.mancagram.app/info", binaryMessenger: registrar.messenger())
      .setMethodCallHandler { call, result in
        if call.method == "build" {
          result(Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String)
          return
        }
        guard call.method == "version" else { result(FlutterMethodNotImplemented); return }
        result(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String)
      }
    let images = PhotoLibrary18()
    FlutterMethodChannel(name:"com.mancagram.app/photos",binaryMessenger:registrar.messenger()).setMethodCallHandler { call,result in images.handle(call,result: result) }
    FlutterMethodChannel(name: "com.mancagram.app/document", binaryMessenger: registrar.messenger())
      .setMethodCallHandler { call, result in
        guard (call.method == "export" || call.method == "gallery"), let args = call.arguments as? [String:String],
              let path = args["path"], let name = args["name"],
              !name.isEmpty, name != ".", name != "..", !name.contains("/"),
              let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
        else { result(FlutterMethodNotImplemented); return }
        let src = URL(fileURLWithPath:path).resolvingSymlinksInPath()
        let update = base.appendingPathComponent("manc-update/release.ipa").standardizedFileURL
        guard (src.path.hasPrefix(base.resolvingSymlinksInPath().path + "/td-") && src.path.contains("/files/")) ||
          (name == "mancAgram.ipa" && src.path == update.resolvingSymlinksInPath().path) else {
          result(FlutterError(code:"document",message:"Invalid path",details:nil));return
        }
        if call.method == "gallery" {
          guard name == "photo.jpg" else { result(FlutterMethodNotImplemented);return }
          PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
            guard status == .authorized || status == .limited else {
              DispatchQueue.main.async { result(FlutterError(code:"photos",message:"Zugriff verweigert",details:nil)) }
              return
            }
            PHPhotoLibrary.shared().performChanges({
              PHAssetCreationRequest.forAsset().addResource(with: .photo, fileURL: src, options: nil)
            }) { ok, _ in
              DispatchQueue.main.async {
                if ok { result(true) } else { result(FlutterError(code:"photos",message:"Speichern fehlgeschlagen",details:nil)) }
              }
            }
          }
          return
        }
        let fm = FileManager.default
        let folder = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let url = folder.appendingPathComponent(name)
        do {
          try fm.createDirectory(at:folder,withIntermediateDirectories:true)
          try fm.linkItem(at:src,to:url)
          guard var controller = UIApplication.shared.connectedScenes.compactMap({$0 as? UIWindowScene})
            .flatMap({$0.windows}).first(where:{$0.isKeyWindow})?.rootViewController else {
            throw CocoaError(.fileNoSuchFile)
          }
          while let top = controller.presentedViewController { controller = top }
          let sheet = UIActivityViewController(activityItems:[url],applicationActivities:nil)
          sheet.popoverPresentationController?.sourceView = controller.view
          sheet.popoverPresentationController?.sourceRect = CGRect(x:controller.view.bounds.midX,y:controller.view.bounds.midY,width:1,height:1)
          sheet.completionWithItemsHandler = { _,done,_,_ in
            try? fm.removeItem(at:folder)
            result(done)
          }
          controller.present(sheet,animated:true)
        } catch {
          try? fm.removeItem(at:folder)
          result(FlutterError(code:"document",message:"Export failed",details:nil))
        }
      }
    alerts = FlutterMethodChannel(name:"com.mancagram.app/alerts", binaryMessenger: registrar.messenger())
    alerts?.setMethodCallHandler { call, result in
      if call.method == "stopTone" || call.method == "tone" {
        self.tonePlayer?.stop()
        self.tonePlayer = nil
        if call.method == "stopTone" { result(nil); return }
        if let name = call.arguments as? String, ["chime","pulse","pearl","velvet","orbit","bell","echo","ring","crystal","drop","wood","opal","silk","dew","bamboo","hush","sonar","lumen","ripple","halo","bloom","radar","comet","prism","nova","pixel","spark","beacon","quartz","vector","flare"].contains(name),
           let url = Bundle.main.url(forResource: name, withExtension: "wav") {
          self.tonePlayer = try? AVAudioPlayer(contentsOf: url)
          self.tonePlayer?.numberOfLoops = 0
          self.tonePlayer?.play()
        } else { AudioServicesPlaySystemSound(1007) }
        result(nil)
        return
      }
      if call.method == "diagnostics" {
        self.diagnostics(result)
        return
      }
      if call.method == "ready" {
        self.pushReady = true
        let deliveries = Array(self.queued.values)
        self.queued.removeAll()
        result(nil)
        if let (method, value) = self.pendingRegistration {
          self.pendingRegistration = nil
          self.registration(method, value)
        }
        deliveries.forEach { $0() }
        if let json = self.pendingOpen { self.pendingOpen = nil; self.forwardOpen(json) }
        return
      }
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



final class PhotoLibrary18 {
  private let queue = DispatchQueue(label: "com.mancagram.photos", qos: .userInitiated)
  private var library: PHFetchResult<PHAsset>?
  private var album: String?
  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    if call.method == "access" {
      PHPhotoLibrary.requestAuthorization(for: .readWrite) { status in
        self.queue.async {
          self.library = nil
          DispatchQueue.main.async { result(status == .authorized || status == .limited) }
        }
      }
      return
    }
    if call.method == "settings" {
      if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
      result(nil)
      return
    }
    queue.async {
      autoreleasepool {
        func finish(_ value: Any?) { DispatchQueue.main.async { result(value) } }
        if call.method == "albums" {
          var folders = [["id":"", "name":NSLocalizedString("Fotos", comment: "")]]
          for kind in [PHAssetCollectionType.album,.smartAlbum] {
            let collections = PHAssetCollection.fetchAssetCollections(with: kind, subtype: .any, options: nil)
            collections.enumerateObjects { item,_,_ in
              if item.assetCollectionSubtype != .smartAlbumAllHidden && item.assetCollectionSubtype != .smartAlbumUserLibrary, let name = item.localizedTitle {
                folders.append(["id":item.localIdentifier, "name":name])
              }
            }
          }
          finish(folders)
          return
        }
        if call.method == "page", let args = call.arguments as? [String:Any], let id = args["id"] as? String {
          let offset = args["offset"] as? Int ?? 0
          if self.library == nil || self.album != id || offset == 0 {
            let opt = PHFetchOptions()
            opt.includeHiddenAssets = false
            opt.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
            var types = [Int]()
            if args["images"] as? Bool != false { types.append(PHAssetMediaType.image.rawValue) }
            if args["videos"] as? Bool == true { types.append(PHAssetMediaType.video.rawValue) }
            opt.predicate = NSPredicate(format:"mediaType IN %@", types as NSArray)
            if id.isEmpty { self.library = PHAsset.fetchAssets(with: opt) }
            else if let col = PHAssetCollection.fetchAssetCollections(withLocalIdentifiers:[id],options:nil).firstObject {
              self.library = PHAsset.fetchAssets(in:col,options:opt)
            } else { finish([]);return }
            self.album = id
          }
          guard let library = self.library, offset >= 0, offset < library.count else {finish([]);return}
          finish((offset..<min(offset+60,library.count)).map { index in
            let item = library.object(at:index)
            return ["id":(item.mediaType == .video ? "video:" : "") + item.localIdentifier]
          })
          return
        }
        guard let raw = call.arguments as? String else {finish(nil);return}
        let video = raw.hasPrefix("video:")
        let id = video ? String(raw.dropFirst(6)) : raw
        guard let asset = PHAsset.fetchAssets(withLocalIdentifiers:[id],options:nil).firstObject,
              asset.mediaType == (video ? PHAssetMediaType.video : PHAssetMediaType.image), !asset.isHidden else {finish(nil);return}
        if video && call.method != "thumb" {
          let options = PHVideoRequestOptions()
          options.isNetworkAccessAllowed = true
          options.deliveryMode = .highQualityFormat
          PHImageManager.default().requestAVAsset(forVideo: asset,options:options) { av,_,_ in
            guard let src = (av as? AVURLAsset)?.url else {finish(nil);return}
            if call.method == "size" {finish(try? src.resourceValues(forKeys:[.fileSizeKey]).fileSize);return}
            let dst = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathExtension(src.pathExtension)
            do {try FileManager.default.copyItem(at:src,to:dst);finish(dst.path)} catch {finish(nil)}
          }
          return
        }
        let opt = PHImageRequestOptions()
        opt.isNetworkAccessAllowed = true
        opt.deliveryMode = .highQualityFormat
        opt.isSynchronous = true
        if call.method == "thumb" {
          opt.resizeMode = .fast
          PHImageManager.default().requestImage(for:asset,targetSize:CGSize(width:350,height:350),contentMode:.aspectFill,options:opt) { image,_ in
            finish(image?.jpegData(compressionQuality:0.87).map{FlutterStandardTypedData(bytes:$0)})
          }
        } else {
          PHImageManager.default().requestImageDataAndOrientation(for:asset,options:opt) { data,_,_,_ in
            if call.method == "size" { finish(data?.count) }
            else { finish(data.map{FlutterStandardTypedData(bytes:$0)}) }
          }
        }
      }
    }
  }
}

// Flutter draws controls only. Never composite story pixels into a Flutter texture.
private final class StoryMediaFactory: NSObject, FlutterPlatformViewFactory {
  let messenger: FlutterBinaryMessenger
  init(_ messenger: FlutterBinaryMessenger) { self.messenger = messenger; super.init() }
  func create(withFrame frame: CGRect, viewIdentifier id: Int64, arguments: Any?) -> FlutterPlatformView {
    StorySurface(frame, FlutterMethodChannel(name: "com.mancagram.app/secure-story/\(id)", binaryMessenger: messenger))
  }
}

private final class StoryCanvas: UIView {
  override class var layerClass: AnyClass { AVSampleBufferDisplayLayer.self }
  var display: AVSampleBufferDisplayLayer { layer as! AVSampleBufferDisplayLayer }
}

private final class StorySurface: NSObject, FlutterPlatformView {
  private let canvas: StoryCanvas
  private let channel: FlutterMethodChannel
  private var gifFrames: SilentGifFrames?
  private var player: AVPlayer?
  private var output: AVPlayerItemVideoOutput?
  private var timer: Timer?
  private var first = true
  private var playing = false
  private var ended = false
  private var stopped = false
  private var lastProgress = -1.0
  private static let context = CIContext(options: [.cacheIntermediates: false])

  func view() -> UIView { canvas }

  init(_ frame: CGRect, _ channel: FlutterMethodChannel) {
    canvas = StoryCanvas(frame: frame)
    self.channel = channel
    super.init()
    canvas.backgroundColor = .black
    canvas.display.preventsCapture = true
    canvas.display.videoGravity = .resizeAspect
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else { result(nil); return }
      switch call.method {
      case "load": self.load(call.arguments as? [String: Any] ?? [:])
      case "play":
        self.playing = call.arguments as? Bool == true
        self.sync()
      case "seek":
        if let position = call.arguments as? Double, position.isFinite,
           let duration = self.player?.currentItem?.duration.seconds, duration.isFinite, duration > 0 {
          self.ended = false
          self.lastProgress = -1
          self.player?.seek(to: CMTime(seconds: min(1, max(0, position)) * duration, preferredTimescale: 600))
        }
      case "stop": self.stop()
      default: result(FlutterMethodNotImplemented); return
      }
      result(nil)
    }
    NotificationCenter.default.addObserver(self, selector: #selector(sync), name: UIApplication.didBecomeActiveNotification, object: nil)
    NotificationCenter.default.addObserver(self, selector: #selector(pause), name: UIApplication.willResignActiveNotification, object: nil)
  }

  @objc private func updateTile(_ event: Notification?) {
    canvas.isHidden = event?.name == UIApplication.willResignActiveNotification ||
      UIApplication.shared.applicationState != .active || (canvas.window?.screen ?? UIScreen.main).isCaptured
  }

  private func load(_ args: [String: Any]) {
    guard !stopped, canvas.display.preventsCapture else { fail(); return }
    if args["thumbnail"] as? Bool == true {
      canvas.display.videoGravity = .resizeAspectFill
      canvas.clipsToBounds = true
      for name in [UIApplication.willResignActiveNotification, UIApplication.didBecomeActiveNotification, UIScreen.capturedDidChangeNotification] {
        NotificationCenter.default.addObserver(self, selector: #selector(updateTile(_:)), name: name, object: nil)
      }
      updateTile(nil)
    }
    let file = (args["path"] as? String).map { URL(fileURLWithPath: $0) }
    if args["video"] as? Bool == true {
      guard let url = file else { fail(); return }
      let asset = AVURLAsset(url: url)
      if args["silentGif"] as? Bool == true {
        let frames = SilentGifFrames(asset)
        frames.present = { [weak self] buffer in
          guard let self = self, !self.stopped, self.first || self.playing,
                UIApplication.shared.applicationState == .active else { return }
          self.show(buffer)
        }
        frames.failed = { [weak self] in self?.fail() }
        gifFrames = frames
        sync()
        return
      }
      let item = AVPlayerItem(asset: asset)
      item.videoComposition = AVMutableVideoComposition(propertiesOf: asset)
      let sink = AVPlayerItemVideoOutput(pixelBufferAttributes: [
        kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA
      ])
      item.add(sink)
      output = sink
      player = AVPlayer(playerItem: item)
      NotificationCenter.default.addObserver(self, selector: #selector(finished), name: .AVPlayerItemDidPlayToEndTime, object: item)
      NotificationCenter.default.addObserver(self, selector: #selector(fail), name: .AVPlayerItemFailedToPlayToEndTime, object: item)
      let poll = Timer(timeInterval: 1.0 / 60, repeats: true) { [weak self] _ in self?.tick() }
      timer = poll
      RunLoop.main.add(poll, forMode: .common)
      // Decode the first frame even if the viewer is currently paused.
      if UIApplication.shared.applicationState == .active { player?.play() }
      return
    }
    let bytes = (args["bytes"] as? FlutterStandardTypedData)?.data
    DispatchQueue.global(qos: .userInitiated).async { [weak self] in
      let buffer = StorySurface.photo(file, bytes)
      DispatchQueue.main.async {
        guard let self = self, !self.stopped else { return }
        guard let buffer = buffer else { self.fail(); return }
        self.show(buffer)
      }
    }
  }

  private static func photo(_ file: URL?, _ bytes: Data?) -> CVPixelBuffer? {
    let opts: [CIImageOption: Any] = [.applyOrientationProperty: true]
    guard let image = file.flatMap({ CIImage(contentsOf: $0, options: opts) })
      ?? bytes.flatMap({ CIImage(data: $0, options: opts) }) else { return nil }
    let extent = image.extent
    guard !extent.isEmpty, extent.width.isFinite, extent.height.isFinite else { return nil }
    let scale = min(1, 4096 / max(extent.width, extent.height))
    let source = image.transformed(by: CGAffineTransform(translationX: -extent.minX, y: -extent.minY))
      .transformed(by: CGAffineTransform(scaleX: scale, y: scale))
    var pixels: CVPixelBuffer?
    let attrs = [kCVPixelBufferIOSurfacePropertiesKey as String: [String: Any]()] as CFDictionary
    guard CVPixelBufferCreate(nil, Int(source.extent.width.rounded()), Int(source.extent.height.rounded()),
                              kCVPixelFormatType_32BGRA, attrs, &pixels) == kCVReturnSuccess,
          let buffer = pixels else { return nil }
    context.render(source, to: buffer)
    return buffer
  }

  @objc private func pause() { gifFrames?.play(false); player?.pause() }
  @objc private func sync() {
    guard !stopped else { return }
    if canvas.display.requiresFlushToResumeDecoding { fail(); return }
    if (playing || first) && UIApplication.shared.applicationState == .active {
      if let frames = gifFrames { frames.play(true); return }
      if ended { player?.seek(to: .zero); ended = false; lastProgress = -1 }
      player?.play()
    } else { pause() }
  }
  @objc private func finished() {
    if first { fail(); return }
    ended = true
    playing = false
    channel.invokeMethod("progress", arguments: 1.0)
  }
  private func tick() {
    guard let item = player?.currentItem, let sink = output, !ended else { return }
    if item.status == .failed || canvas.display.status == .failed { fail(); return }
    let time = item.currentTime()
    if sink.hasNewPixelBuffer(forItemTime: time),
       let pixels = sink.copyPixelBuffer(forItemTime: time, itemTimeForDisplay: nil) {
      show(pixels)
    }
    let d = item.duration.seconds
    if !first && playing && d.isFinite && d > 0 && time.seconds - lastProgress >= 0.04 {
      lastProgress = time.seconds
      channel.invokeMethod("progress", arguments: min(0.99999, max(0, lastProgress / d)))
    }
  }

  private func show(_ buffer: CVPixelBuffer) {
    let layer = canvas.display
    guard layer.preventsCapture && layer.status != .failed else { fail(); return }
    guard layer.isReadyForMoreMediaData else { return }
    var format: CMVideoFormatDescription?
    var sample: CMSampleBuffer?
    var timing = CMSampleTimingInfo(duration: .invalid, presentationTimeStamp: .zero, decodeTimeStamp: .invalid)
    guard CMVideoFormatDescriptionCreateForImageBuffer(allocator: kCFAllocatorDefault,
      imageBuffer: buffer, formatDescriptionOut: &format) == noErr, let desc = format,
      CMSampleBufferCreateReadyWithImageBuffer(allocator: kCFAllocatorDefault, imageBuffer: buffer,
        formatDescription: desc, sampleTiming: &timing, sampleBufferOut: &sample) == noErr,
      let frame = sample else { fail(); return }
    if let attachments = CMSampleBufferGetSampleAttachmentsArray(frame, createIfNecessary: true) {
      let dict = unsafeBitCast(CFArrayGetValueAtIndex(attachments, 0), to: CFMutableDictionary.self)
      CFDictionarySetValue(dict, Unmanaged.passUnretained(kCMSampleAttachmentKey_DisplayImmediately).toOpaque(),
                           Unmanaged.passUnretained(kCFBooleanTrue).toOpaque())
    }
    layer.enqueue(frame)
    if layer.status == .failed { fail(); return }
    if first {
      first = false
      sync()
      channel.invokeMethod("ready", arguments: nil)
    }
  }

  @objc private func fail() {
    guard !stopped else { return }
    stop()
    channel.invokeMethod("failed", arguments: nil)
  }
  private func stop() {
    stopped = true
    NotificationCenter.default.removeObserver(self)
    timer?.invalidate()
    gifFrames?.play(false)
    gifFrames = nil
    player?.pause()
    player = nil
    output = nil
    canvas.display.flushAndRemoveImage()
  }
  deinit {
    stop()
    channel.setMethodCallHandler(nil)
  }
}

@available(iOS 15.0, *)
private final class LoginAssertion: NSObject, ASAuthorizationControllerDelegate, ASAuthorizationControllerPresentationContextProviding {
  private var callback: FlutterResult?
  private var anchor: UIWindow?
  private var controller: ASAuthorizationController?

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard call.method == "get", callback == nil, let raw = call.arguments as? String,
          let options = try? JSONSerialization.jsonObject(with: Data(raw.utf8)) as? [String:Any],
          let rp = options["rpId"] as? String, rp == "telegram.org",
          let encoded = options["challenge"] as? String,
          let window = UIApplication.shared.connectedScenes.compactMap({$0 as? UIWindowScene})
            .flatMap({$0.windows}).first(where: {$0.isKeyWindow}) else { result(nil); return }
    let base = encoded.replacingOccurrences(of:"-",with:"+").replacingOccurrences(of:"_",with:"/")
    guard let challenge = Data(base64Encoded:base + String(repeating:"=",count:(4-base.count%4)%4)) else { result(nil); return }
    let request = ASAuthorizationPlatformPublicKeyCredentialProvider(relyingPartyIdentifier:rp)
      .createCredentialAssertionRequest(challenge:challenge)
    if options["userVerification"] as? String == "required" { request.userVerificationPreference = .required }
    callback = result
    anchor = window
    let auth = ASAuthorizationController(authorizationRequests:[request])
    controller = auth
    auth.delegate = self
    auth.presentationContextProvider = self
    auth.performRequests()
  }

  func presentationAnchor(for controller: ASAuthorizationController) -> ASPresentationAnchor { anchor! }

  private func finish(_ value: String?) {
    let result = callback
    callback = nil
    controller = nil
    anchor = nil
    result?(value)
  }

  func authorizationController(controller: ASAuthorizationController, didCompleteWithError error: Error) { finish(nil) }
  func authorizationController(controller: ASAuthorizationController, didCompleteWithAuthorization authorization: ASAuthorization) {
    guard let key = authorization.credential as? ASAuthorizationPlatformPublicKeyCredentialAssertion else { finish(nil); return }
    let id = key.credentialID.base64EncodedString().replacingOccurrences(of:"+",with:"-")
      .replacingOccurrences(of:"/",with:"_").replacingOccurrences(of:"=",with:"")
    let proof: [String:Any] = ["id":id,"type":"public-key","response":[
      "clientDataJSON":key.rawClientDataJSON.base64EncodedString(),
      "authenticatorData":key.rawAuthenticatorData.base64EncodedString(),
      "signature":key.signature.base64EncodedString(),"userHandle":key.userID.base64EncodedString()]]
    let encoded = try? JSONSerialization.data(withJSONObject:proof)
    finish(encoded.flatMap {String(data:$0,encoding:.utf8)})
  }
}

private final class VoiceReceiver {
  private var observer: NSObjectProtocol?
  private var previous: (AVAudioSession.Category, AVAudioSession.Mode, AVAudioSession.CategoryOptions)?
  private var wasEnabled = false

  func listen(_ enabled: Bool) {
    if !enabled {
      guard let observer = observer else { return }
      NotificationCenter.default.removeObserver(observer)
      self.observer = nil
      UIDevice.current.isProximityMonitoringEnabled = wasEnabled
      restore()
    } else if observer == nil {
      let device = UIDevice.current
      wasEnabled = device.isProximityMonitoringEnabled
      observer = NotificationCenter.default.addObserver(forName: UIDevice.proximityStateDidChangeNotification, object: device, queue: .main) { [weak self] _ in self?.changed() }
      device.isProximityMonitoringEnabled = true
      changed()
    }
  }

  private func changed() {
    guard observer != nil, UIDevice.current.proximityState else { restore(); return }
    let audio = AVAudioSession.sharedInstance()
    guard previous == nil, audio.currentRoute.outputs.contains(where: { $0.portType == .builtInSpeaker }) else { return }
    previous = (audio.category, audio.mode, audio.categoryOptions)
    do {
      try audio.setCategory(.playAndRecord, mode: .default, options: [])
      try audio.overrideOutputAudioPort(.none)
      try audio.setActive(true)
    } catch { restore() }
  }

  private func restore() {
    guard let old = previous else { return }
    previous = nil
    let audio = AVAudioSession.sharedInstance()
    guard audio.category == .playAndRecord && audio.mode == .default else { return }
    try? audio.setCategory(old.0, mode: old.1, options: old.2)
  }
}

// A Telegram MP4 animation can contain a silent audio track. Never give that
// track to AVPlayer, even during preparation or while switching to full screen.
private func silentGifAsset(_ asset: AVAsset) -> AVAsset? {
  guard let source = asset.tracks(withMediaType: .video).first else { return nil }
  let movie = AVMutableComposition()
  guard let video = movie.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid) else { return nil }
  do {
    try video.insertTimeRange(source.timeRange, of: source, at: .zero)
    video.preferredTransform = source.preferredTransform
    return movie
  } catch { return nil }
}

// Decode only video samples. No playback session, including for protected GIFs.
private final class SilentGifFrames {
  private let asset: AVAsset
  private let queue = DispatchQueue(label: "com.mancagram.app.gif.frames", qos: .userInitiated)
  private var generation = 0
  private var active = false
  private var reader: AVAssetReader?
  private var output: AVAssetReaderOutput?
  private var origin: CFTimeInterval?
  private var firstTime = 0.0
  private var lastTime = 0.0
  private var lastDuration = 1.0 / 30
  var present: ((CVPixelBuffer) -> Void)?
  var failed: (() -> Void)?

  init(_ asset: AVAsset) { self.asset = asset }

  func play(_ value: Bool) {
    queue.async { [weak self] in
      guard let self = self, self.active != value else { return }
      self.active = value
      self.generation += 1
      self.origin = nil
      if value {
        self.read(self.generation)
      } else {
        self.reader?.cancelReading()
        self.reader = nil
        self.output = nil
      }
    }
  }

  private func begin() -> Bool {
    guard let track = asset.tracks(withMediaType: .video).first,
          let reader = try? AVAssetReader(asset: asset) else { return false }
    let settings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
    let sink: AVAssetReaderOutput
    if track.preferredTransform.isIdentity {
      sink = AVAssetReaderTrackOutput(track: track, outputSettings: settings)
    } else {
      let rotated = AVAssetReaderVideoCompositionOutput(videoTracks: [track], videoSettings: settings)
      rotated.videoComposition = AVMutableVideoComposition(propertiesOf: asset)
      sink = rotated
    }
    sink.alwaysCopiesSampleData = false
    guard reader.canAdd(sink) else { return false }
    reader.add(sink)
    guard reader.startReading() else { return false }
    self.reader = reader
    output = sink
    origin = nil
    return true
  }

  private func read(_ token: Int) {
    guard token == generation, active else { return }
    if reader == nil && !begin() { reportFailure(); return }
    guard let sample = output?.copyNextSampleBuffer(),
          let pixels = CMSampleBufferGetImageBuffer(sample) else {
      guard reader?.status == .completed, let origin = origin else { reportFailure(); return }
      let wait = max(0, origin + lastTime + lastDuration - CACurrentMediaTime())
      reader = nil
      output = nil
      queue.asyncAfter(deadline: .now() + wait) { [weak self] in self?.read(token) }
      return
    }
    let pts = CMSampleBufferGetPresentationTimeStamp(sample).seconds
    let duration = CMSampleBufferGetDuration(sample).seconds
    guard pts.isFinite else { reportFailure(); return }
    if origin == nil {
      origin = CACurrentMediaTime()
      firstTime = pts
    }
    lastTime = max(0, pts - firstTime)
    lastDuration = duration.isFinite && duration > 0 ? duration : 1.0 / 30
    let delay = max(0, (origin ?? CACurrentMediaTime()) + lastTime - CACurrentMediaTime())
    queue.asyncAfter(deadline: .now() + delay) { [weak self] in
      guard let self = self, token == self.generation else { return }
      DispatchQueue.main.async { [weak self] in self?.present?(pixels) }
      self.read(token)
    }
  }

  private func reportFailure() {
    DispatchQueue.main.async { [weak self] in self?.failed?() }
  }
}

private final class SilentGifTexture: NSObject, FlutterTexture {
  private weak var registry: FlutterTextureRegistry?
  private let frames: SilentGifFrames
  private let lock = NSLock()
  private var latest: CVPixelBuffer?
  private(set) var id: Int64 = -1
  let size: CGSize
  init?(_ asset: AVAsset, _ textures: FlutterTextureRegistry) {
    guard let video = asset.tracks(withMediaType: .video).first else { return nil }
    let rect = CGRect(origin: .zero, size: video.naturalSize).applying(video.preferredTransform)
    guard rect.width > 0, rect.height > 0 else { return nil }
    size = CGSize(width: rect.width, height: rect.height)
    registry = textures
    frames = SilentGifFrames(asset)
    super.init()
    id = textures.register(self)
    frames.present = { [weak self] frame in
      guard let self = self else { return }
      self.lock.lock()
      self.latest = frame
      self.lock.unlock()
      self.registry?.textureFrameAvailable(self.id)
    }
  }
  func setPlaying(_ on: Bool) { frames.play(on) }
  func copyPixelBuffer() -> Unmanaged<CVPixelBuffer>? {
    lock.lock()
    defer { lock.unlock() }
    guard let frame = latest else { return nil }
    return Unmanaged.passRetained(frame)
  }
  func close() {
    frames.present = nil
    frames.play(false)
    registry?.unregisterTexture(id)
  }
}
