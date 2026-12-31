import AVFoundation
import Flutter
import Network
import UIKit

public class NunuNativePlugin: NSObject, FlutterPlugin, FlutterStreamHandler {
  private var channel: FlutterMethodChannel?
  private var events: FlutterEventChannel?
  private var sink: FlutterEventSink?
  private let pip = PipController()
  private var siren: AVAudioPlayer?
  private var oneshot: AVAudioPlayer?
  private var batteryObserver: NSObjectProtocol?
  private var savedBrightness: CGFloat?
  private var wishedBrightness: CGFloat?
  private var localNetworkBrowser: NWBrowser?
  private var localNetworkTimer: DispatchWorkItem?
  private var localNetworkWaiters: [FlutterResult] = []
  private var localNetworkRunning = false
  private var frames: FrameProcessor?
  private var mic: MicProcessor?

  public static func register(with registrar: FlutterPluginRegistrar) {
    let instance = NunuNativePlugin()
    let channel = FlutterMethodChannel(name: "nunu/native", binaryMessenger: registrar.messenger())
    let events = FlutterEventChannel(name: "nunu/native/events", binaryMessenger: registrar.messenger())
    instance.channel = channel
    instance.events = events
    registrar.addMethodCallDelegate(instance, channel: channel)
    events.setStreamHandler(instance)
    instance.pip.onModeChanged = { active in
      instance.sink?(["type": "pipChanged", "active": active])
    }
    instance.pip.onFailure = { reason in
      instance.sink?(["type": "pipFailed", "reason": reason])
    }
    instance.pip.onNote = { line in
      instance.sink?(["type": "pipNote", "line": line])
    }
    NightExposure.note = { line in
      instance.emitEvent(["type": "pipNote", "line": line])
    }
    instance.watchLeave()
  }

  public func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    sink = events
    return nil
  }

  public func onCancel(withArguments arguments: Any?) -> FlutterError? {
    sink = nil
    return nil
  }

  private func watchLeave() {
    NotificationCenter.default.addObserver(
      forName: UIApplication.willResignActiveNotification,
      object: nil,
      queue: .main
    ) { [weak self] _ in
      let session = AVAudioSession.sharedInstance()
      self?.sink?([
        "type": "pipNote",
        "line": "audio \(session.category.rawValue) \(session.mode.rawValue)",
      ])
      self?.restoreBrightness()
    }
    NotificationCenter.default.addObserver(
      forName: UIApplication.didBecomeActiveNotification,
      object: nil,
      queue: .main
    ) { [weak self] _ in
      self?.applyWishedBrightness()
    }
  }

  private func restoreBrightness() {
    if let previous = savedBrightness {
      UIScreen.main.brightness = previous
    }
  }

  private func applyWishedBrightness() {
    if let wish = wishedBrightness {
      UIScreen.main.brightness = wish
    }
  }

  public func detachFromEngine(for registrar: FlutterPluginRegistrar) {
    restoreBrightness()
    wishedBrightness = nil
    savedBrightness = nil
    NightExposure.restoreIfNeeded()
    NightTorch.closed()
    frames?.stop()
    mic?.stop()
    frames = nil
    mic = nil
  }

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "isPipSupported":
      result(PipController.isSupported)
    case "isPipActive":
      result(pip.isActive)
    case "attachPip":
      let args = call.arguments as? [String: Any] ?? [:]
      let trackId = args["remoteTrackId"] as? String ?? ""
      let autoEnter = args["autoEnter"] as? Bool ?? false
      DispatchQueue.main.async {
        guard let source = Self.sourceView(), source.window != nil else {
          result(false)
          return
        }
        let ok = self.pip.attach(
          trackId: trackId,
          sourceView: source,
          autoEnter: autoEnter
        )
        result(ok)
      }
    case "setPipAutoEnter":
      let args = call.arguments as? [String: Any] ?? [:]
      pip.setAutoEnter(args["enabled"] as? Bool ?? false)
      result(nil)
    case "setPipRim":
      let args = call.arguments as? [String: Any] ?? [:]
      let name = args["rim"] as? String ?? "none"
      pip.setRim(PipRim(rawValue: name) ?? .none)
      result(nil)
    case "detachPip":
      pip.detach()
      result(nil)
    case "startService", "stopService":
      result(nil)
    case "startAnalysis":
      let args = call.arguments as? [String: Any] ?? [:]
      let videoTrackId = args["videoTrackId"] as? String ?? ""
      let audioTrackId = args["audioTrackId"] as? String ?? ""
      NightExposure.opened()
      if !processor().start(videoTrackId) {
        result(FlutterError(code: "no_track", message: "local video track missing", details: nil))
        return
      }
      if !microphone().start(audioTrackId) {
        frames?.stopKeepingNight()
        result(FlutterError(code: "no_track", message: "local audio track missing", details: nil))
        return
      }
      result(nil)
    case "stopAnalysis":
      NightExposure.restoreIfNeeded()
      NightTorch.closed()
      frames?.stop()
      mic?.stop()
      result(nil)
    case "setNightProcessing":
      let args = call.arguments as? [String: Any] ?? [:]
      processor().setNight(args["enabled"] as? Bool ?? false)
      result(nil)
    case "setNightExposure":
      let args = call.arguments as? [String: Any] ?? [:]
      let ok = NightExposure.set(args["enabled"] as? Bool ?? false)
      frames?.restartWatch()
      NightTorch.restore()
      result(ok)
    case "isTorchAdjustable":
      result(NightTorch.adjustable())
    case "setTorchLevel":
      let args = call.arguments as? [String: Any] ?? [:]
      let level = args["level"] as? Double ?? 0
      result(NightTorch.set(level))
    case "play":
      let args = call.arguments as? [String: Any] ?? [:]
      play(args["sound"] as? String ?? "")
      result(nil)
    case "stopSiren":
      siren?.stop()
      siren = nil
      result(nil)
    case "setKeepScreenOn":
      let args = call.arguments as? [String: Any] ?? [:]
      UIApplication.shared.isIdleTimerDisabled = args["enabled"] as? Bool ?? false
      result(nil)
    case "setScreenBrightness":
      let args = call.arguments as? [String: Any] ?? [:]
      if let value = args["value"] as? Double {
        if wishedBrightness == nil {
          savedBrightness = UIScreen.main.brightness
        }
        wishedBrightness = CGFloat(value)
        UIScreen.main.brightness = CGFloat(value)
      } else {
        wishedBrightness = nil
        if let previous = savedBrightness {
          UIScreen.main.brightness = previous
        }
        savedBrightness = nil
      }
      result(nil)
    case "watchBattery":
      let args = call.arguments as? [String: Any] ?? [:]
      watchBattery(args["enabled"] as? Bool ?? false)
      result(nil)
    case "openAppSettings":
      if let url = URL(string: UIApplication.openSettingsURLString) {
        UIApplication.shared.open(url)
      }
      result(nil)
    case "isLocalNetworkDenied":
      checkLocalNetwork(result)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func emitEvent(_ payload: [String: Any]) {
    DispatchQueue.main.async { [weak self] in
      self?.sink?(payload)
    }
  }

  private func processor() -> FrameProcessor {
    if let frames { return frames }
    let created = FrameProcessor { [weak self] payload in
      self?.emitEvent(payload)
    }
    frames = created
    return created
  }

  private func microphone() -> MicProcessor {
    if let mic { return mic }
    let created = MicProcessor { [weak self] payload in
      self?.emitEvent(payload)
    }
    mic = created
    return created
  }

  private func checkLocalNetwork(_ result: @escaping FlutterResult) {
    localNetworkWaiters.append(result)
    if localNetworkRunning { return }
    localNetworkRunning = true
    let browser = NWBrowser(for: .bonjour(type: "_nunu._tcp", domain: nil), using: .tcp)
    localNetworkBrowser = browser
    browser.stateUpdateHandler = { [weak self] state in
      guard let self else { return }
      switch state {
      case .ready:
        self.finishLocalNetwork(false)
      case .waiting(let error):
        if case .dns(let code) = error, code == -65570 {
          self.finishLocalNetwork(true)
        }
      default:
        break
      }
    }
    browser.start(queue: .main)
    let timer = DispatchWorkItem { [weak self] in
      self?.finishLocalNetwork(false)
    }
    localNetworkTimer = timer
    DispatchQueue.main.asyncAfter(deadline: .now() + 2, execute: timer)
  }

  private func finishLocalNetwork(_ denied: Bool) {
    if !localNetworkRunning { return }
    localNetworkRunning = false
    localNetworkBrowser?.stateUpdateHandler = nil
    localNetworkBrowser?.cancel()
    localNetworkBrowser = nil
    localNetworkTimer?.cancel()
    localNetworkTimer = nil
    let waiters = localNetworkWaiters
    localNetworkWaiters = []
    for waiter in waiters {
      waiter(denied)
    }
  }

  private func play(_ sound: String) {
    guard let url = Bundle.module.url(forResource: sound, withExtension: "wav", subdirectory: "Sounds")
            ?? Bundle.module.url(forResource: sound, withExtension: "wav") else { return }
    do {
      if sound == "siren" {
        if siren?.isPlaying == true { return }
        let player = try AVAudioPlayer(contentsOf: url)
        player.numberOfLoops = -1
        player.play()
        siren = player
        return
      }
      let player = try AVAudioPlayer(contentsOf: url)
      player.play()
      oneshot = player
    } catch {
    }
  }

  private func watchBattery(_ enabled: Bool) {
    UIDevice.current.isBatteryMonitoringEnabled = enabled
    if let batteryObserver {
      NotificationCenter.default.removeObserver(batteryObserver)
      self.batteryObserver = nil
    }
    NotificationCenter.default.removeObserver(
      self,
      name: UIDevice.batteryStateDidChangeNotification,
      object: nil
    )
    guard enabled else { return }
    batteryObserver = NotificationCenter.default.addObserver(
      forName: UIDevice.batteryLevelDidChangeNotification,
      object: nil,
      queue: .main
    ) { [weak self] _ in
      self?.emitBattery()
    }
    NotificationCenter.default.addObserver(
      self,
      selector: #selector(batteryStateChanged),
      name: UIDevice.batteryStateDidChangeNotification,
      object: nil
    )
    emitBattery()
  }

  @objc private func batteryStateChanged() {
    emitBattery()
  }

  private func emitBattery() {
    let level = UIDevice.current.batteryLevel
    let charging = UIDevice.current.batteryState == .charging || UIDevice.current.batteryState == .full
    var payload: [String: Any] = [
      "type": "battery",
      "charging": charging,
    ]
    if level < 0 {
      payload["level"] = NSNull()
    } else {
      payload["level"] = Double(level)
    }
    sink?(payload)
  }

  private static func sourceView() -> UIView? {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    let scene = scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
    let window = scene?.windows.first { $0.isKeyWindow } ?? scene?.windows.first
    return window?.rootViewController?.view
  }
}
