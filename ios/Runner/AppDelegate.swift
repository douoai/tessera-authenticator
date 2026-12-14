import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  /// Must match `MethodChannelScreenSecurity.channelName` on the Dart side.
  private static let securityChannelName = "com.tessera.authenticator/security"

  private var protectionEnabled = false
  private var isForeground = true
  private var privacyCover: UIView?
  private var observers: [NSObjectProtocol] = []

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    let channel = FlutterMethodChannel(
      name: Self.securityChannelName,
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    channel.setMethodCallHandler { [weak self] call, result in
      guard call.method == "setSecure" else {
        result(FlutterMethodNotImplemented)
        return
      }
      let enabled = (call.arguments as? [String: Any])?["enabled"] as? Bool ?? true
      self?.setProtectionEnabled(enabled)
      result(nil)
    }

    observeLifecycle()
  }

  private func observeLifecycle() {
    let center = NotificationCenter.default
    observers.append(
      center.addObserver(
        forName: UIApplication.willResignActiveNotification,
        object: nil,
        queue: .main
      ) { [weak self] _ in
        self?.isForeground = false
        self?.refreshCover()
      }
    )
    observers.append(
      center.addObserver(
        forName: UIApplication.didBecomeActiveNotification,
        object: nil,
        queue: .main
      ) { [weak self] _ in
        self?.isForeground = true
        self?.refreshCover()
      }
    )
    // AirPlay, screen recording and other mirrored captures report through this
    // notification. iOS exposes no API that blocks a hardware screenshot, so the
    // cover below only hides content from captures the system announces.
    observers.append(
      center.addObserver(
        forName: UIScreen.capturedDidChangeNotification,
        object: nil,
        queue: .main
      ) { [weak self] _ in
        self?.refreshCover()
      }
    )
  }

  private func setProtectionEnabled(_ enabled: Bool) {
    let update = { [weak self] in
      guard let self else { return }
      self.protectionEnabled = enabled
      self.refreshCover()
    }
    if Thread.isMainThread {
      update()
    } else {
      DispatchQueue.main.async(execute: update)
    }
  }

  private func refreshCover() {
    guard protectionEnabled, shouldHideContent else {
      removeCover()
      return
    }
    installCoverIfNeeded()
  }

  private var shouldHideContent: Bool {
    if !isForeground {
      return true
    }
    if let screen = activeWindowScene?.screen, screen.isCaptured {
      return true
    }
    return false
  }

  private var activeWindowScene: UIWindowScene? {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    return scenes.first(where: { $0.activationState == .foregroundActive })
      ?? scenes.first(where: { $0.activationState == .foregroundInactive })
      ?? scenes.first
  }

  private var activeWindow: UIWindow? {
    guard let scene = activeWindowScene else { return nil }
    return scene.windows.first(where: { $0.isKeyWindow }) ?? scene.windows.first
  }

  private func installCoverIfNeeded() {
    guard privacyCover == nil, let window = activeWindow else { return }

    let cover = UIView(frame: window.bounds)
    cover.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    cover.backgroundColor = .systemBackground
    cover.isUserInteractionEnabled = true

    let icon = UIImageView(image: UIImage(systemName: "lock.shield.fill"))
    icon.tintColor = .secondaryLabel
    icon.contentMode = .scaleAspectFit
    icon.translatesAutoresizingMaskIntoConstraints = false

    let label = UILabel()
    label.text = "Tessera"
    label.font = .preferredFont(forTextStyle: .headline)
    label.textColor = .secondaryLabel
    label.translatesAutoresizingMaskIntoConstraints = false

    cover.addSubview(icon)
    cover.addSubview(label)
    NSLayoutConstraint.activate([
      icon.centerXAnchor.constraint(equalTo: cover.centerXAnchor),
      icon.centerYAnchor.constraint(equalTo: cover.centerYAnchor, constant: -12),
      icon.widthAnchor.constraint(equalToConstant: 44),
      icon.heightAnchor.constraint(equalToConstant: 44),
      label.centerXAnchor.constraint(equalTo: cover.centerXAnchor),
      label.topAnchor.constraint(equalTo: icon.bottomAnchor, constant: 10),
    ])

    window.addSubview(cover)
    window.bringSubviewToFront(cover)
    privacyCover = cover
  }

  private func removeCover() {
    privacyCover?.removeFromSuperview()
    privacyCover = nil
  }

  deinit {
    let center = NotificationCenter.default
    for observer in observers {
      center.removeObserver(observer)
    }
  }
}
