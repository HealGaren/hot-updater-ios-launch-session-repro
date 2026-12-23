import HotUpdater
import React
import React_RCTAppDelegate
import ReactAppDependencyProvider
import UIKit

class SceneDelegate: RCTDefaultReactNativeFactoryDelegate, UIWindowSceneDelegate {
  var window: UIWindow?
  var reactNativeFactory: RCTReactNativeFactory?

  func scene(
    _ scene: UIScene,
    willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions
  ) {
    guard let windowScene = scene as? UIWindowScene else {
      return
    }

    LaunchLog.write("scene-connect")
    NotificationCenter.default.addObserver(
      forName: NSNotification.Name("RCTContentDidAppearNotification"), object: nil, queue: nil
    ) { _ in LaunchLog.write("first-screen") }

    dependencyProvider = RCTAppDependencyProvider()
    reactNativeFactory = RCTReactNativeFactory(delegate: self)
    window = UIWindow(windowScene: windowScene)
    
    #if DEBUG
    let devMenuConfiguration = RCTDevMenuConfiguration(
      devMenuEnabled: true,
      shakeGestureEnabled: true,
      keyboardShortcutsEnabled: true
    )
    reactNativeFactory?.devMenuConfiguration = devMenuConfiguration
    #endif
    
    reactNativeFactory?.startReactNative(
      withModuleName: "HotUpdaterSessionRepro",
      in: window,
      connectionOptions: connectionOptions
    )
    LaunchLog.write("scene-connected")
  }

  func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {
    RCTLinkingManager.scene(scene, openURLContexts: URLContexts)
  }

  func scene(_ scene: UIScene, continue userActivity: NSUserActivity) {
    RCTLinkingManager.scene(scene, continue: userActivity)
  }

  /// `-mode` picks what runs before React Native gets the bundle URL:
  /// - hot-updater (default): `HotUpdater.bundleURL()`
  /// - embedded: nothing; the app's own main.jsbundle
  /// - default-session, background-session: one plain URLSession, without
  ///   Hot Updater
  override func bundleURL() -> URL? {
    let embedded = Bundle.main.url(forResource: "main", withExtension: "jsbundle")
    LaunchLog.write("bundle-url-start")
    defer { LaunchLog.write("bundle-url-end") }
    switch UserDefaults.standard.string(forKey: "mode") ?? "hot-updater" {
    case "embedded":
      return embedded
    case "default-session":
      Self.probe = URLSession(configuration: .default, delegate: nil, delegateQueue: nil)
      return embedded
    case "background-session":
      Self.probe = URLSession(
        configuration: .background(withIdentifier: "repro.background"),
        delegate: nil,
        delegateQueue: nil
      )
      return embedded
    default:
      return HotUpdater.bundleURL()
    }
  }

  private static var probe: URLSession?
}
