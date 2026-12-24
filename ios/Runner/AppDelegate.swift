import Photos
import AVFoundation
import AudioToolbox
import Flutter
import UIKit
import UserNotifications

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
  private var storyViews = 0
  private var storyCovers = [UIView]()
  @objc private func updateStoryProtection(_ note: Notification? = nil) {
    for cover in storyCovers { cover.removeFromSuperview() }
    storyCovers.removeAll()
    guard storyViews > 0 else { return }
    let resign = note?.name == UIApplication.willResignActiveNotification ||
      note?.name == UIScene.willDeactivateNotification ||
      note?.name == UIApplication.didEnterBackgroundNotification
    for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
      if resign || scene.screen.isCaptured || scene.activationState != .foregroundActive {
        for window in scene.windows where !window.isHidden && window.rootViewController != nil {
          let cover = UIView(frame: window.bounds)
          cover.backgroundColor = .black
          cover.autoresizingMask = [.flexibleWidth, .flexibleHeight]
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
  private func provisioningMode() -> String {
    // Sideloading can change the provisioning environment after compilation.
    var mode = ""
    if let url = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"),
       let data = try? Data(contentsOf: url),
       let start = data.range(of: Data("<plist".utf8)),
       let end = data.range(of: Data("</plist>".utf8), in: start.lowerBound..<data.endIndex),
       let profile = try? PropertyListSerialization.propertyList(from: data.subdata(in: start.lowerBound..<end.upperBound), options: [], format: nil) as? [String: Any],
       let rights = profile["Entitlements"] as? [String: Any] {
      mode = rights["aps-environment"] as? String ?? ""
    }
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
    registration("token", ["mode": provisioningMode(), "token": token.map { String(format: "%02x", $0) }.joined()])

  }
  override func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
    super.application(application, didFailToRegisterForRemoteNotificationsWithError: error)
    let failure = error as NSError
    let reason = failure.domain == NSCocoaErrorDomain && failure.code == 3000 ? "entitlement" : "registration"
    registration("unavailable", reason)
  }
  override func application(_ application: UIApplication, didReceiveRemoteNotification payload: [AnyHashable:Any], fetchCompletionHandler completion: @escaping (UIBackgroundFetchResult) -> Void) {
    clearIconCount()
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
    for name in [UIScreen.capturedDidChangeNotification, UIScene.willDeactivateNotification, UIApplication.didEnterBackgroundNotification, UIApplication.willResignActiveNotification, UIApplication.didBecomeActiveNotification, UIScene.didActivateNotification] {
      NotificationCenter.default.addObserver(self, selector: #selector(updateStoryProtection(_:)), name: name, object: nil)
    }
    FlutterMethodChannel(name: "com.mancagram.app/story-protection", binaryMessenger: registrar.messenger())
      .setMethodCallHandler { [weak self] call, result in
        guard let self else { result(FlutterMethodNotImplemented); return }
        switch call.method {
        case "enter": self.storyViews += 1
        case "leave": self.storyViews = max(0, self.storyViews - 1)
        default: result(FlutterMethodNotImplemented); return
        }
        self.updateStoryProtection()
        result(nil)
      }
    FlutterMethodChannel(name: "com.mancagram.app/info", binaryMessenger: registrar.messenger())
      .setMethodCallHandler { call, result in
        guard call.method == "version" else { result(FlutterMethodNotImplemented); return }
        result(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String)
      }
    let images = PhotoLibrary18()
    FlutterMethodChannel(name:"com.mancagram.app/photos",binaryMessenger:registrar.messenger()).setMethodCallHandler { call,result in images.handle(call,result: result) }
    FlutterMethodChannel(name: "com.mancagram.app/document", binaryMessenger: registrar.messenger())
      .setMethodCallHandler { call, result in
        guard call.method == "export", let args = call.arguments as? [String:String],
              let path = args["path"], let name = args["name"],
              !name.isEmpty, name != ".", name != "..", !name.contains("/"),
              let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
        else { result(FlutterMethodNotImplemented); return }
        let src = URL(fileURLWithPath:path).resolvingSymlinksInPath()
        guard src.path.hasPrefix(base.resolvingSymlinksInPath().path + "/td-"), src.path.contains("/files/") else {
          result(FlutterError(code:"document",message:"Invalid path",details:nil));return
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
        if let name = call.arguments as? String, ["chime","pulse","pearl","velvet","orbit","bell","echo","ring","crystal","drop","wood"].contains(name),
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
