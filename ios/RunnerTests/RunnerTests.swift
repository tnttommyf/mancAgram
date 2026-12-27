import Flutter
import Testing
import UIKit
@testable import Runner

struct RunnerTests {
  @Test @MainActor
  func groupSurfaceRestoresAfterLastViewer() {
    // Exercises UIKit transitions, not the output of a hardware screenshot.
    let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
    let shield = GroupCaptureShield()
    #expect(!shield.enter(window))
    let root = UIViewController()
    window.rootViewController = root
    root.loadViewIfNeeded()
    if root.view.window == nil { window.addSubview(root.view) }
    window.backgroundColor = .blue
    let original = root.view.layer
    let parent = original.superlayer
    for _ in 0..<3 {
      #expect(shield.enter(window))
      #expect(shield.enter(window))
      shield.resume()
      #expect(shield.leave())
      #expect(window.backgroundColor == UIColor.black)
      #expect(shield.leave())
      #expect(window.backgroundColor == UIColor.blue)
      #expect(original === root.view.layer)
      #expect(original.superlayer === parent)
    }
  }


  func testExample() {
    // If you add code to the Runner application, consider adding tests here.
    // See https://developer.apple.com/xcode/swift-testing/ for more information about using
    // Swift Testing.
  }

}
