import AVFoundation
import Foundation
import flutter_webrtc

enum NightExposure {
  private static var savedMin: CMTime?
  private static var savedMax: CMTime?
  private static var savedBoost: Bool?
  private static var active = false

  static func set(_ enabled: Bool) -> Bool {
    guard let device = currentDevice() else { return false }
    do {
      try device.lockForConfiguration()
      defer { device.unlockForConfiguration() }
      if enabled {
        return enable(device)
      }
      restore(device)
      return true
    } catch {
      restoreIfNeeded(device)
      return false
    }
  }

  static func restoreIfNeeded() {
    guard active, let device = currentDevice() else { return }
    do {
      try device.lockForConfiguration()
      restore(device)
      device.unlockForConfiguration()
    } catch {
    }
  }

  private static func enable(_ device: AVCaptureDevice) -> Bool {
    let wanted = CMTime(value: 1, timescale: CMTimeScale(AnalysisNumbers.nightFps))
    let ranges = device.activeFormat.videoSupportedFrameRateRanges
    let fits = ranges.contains { $0.minFrameDuration <= wanted && wanted <= $0.maxFrameDuration }
    if !fits { return false }
    if !active {
      savedMin = device.activeVideoMinFrameDuration
      savedMax = device.activeVideoMaxFrameDuration
      if device.isLowLightBoostSupported {
        savedBoost = device.automaticallyEnablesLowLightBoostWhenAvailable
      }
    }
    device.activeVideoMinFrameDuration = wanted
    device.activeVideoMaxFrameDuration = wanted
    if device.isLowLightBoostSupported {
      device.automaticallyEnablesLowLightBoostWhenAvailable = true
    }
    active = true
    return true
  }

  private static func restore(_ device: AVCaptureDevice) {
    if let savedMin { device.activeVideoMinFrameDuration = savedMin }
    if let savedMax { device.activeVideoMaxFrameDuration = savedMax }
    if let savedBoost, device.isLowLightBoostSupported {
      device.automaticallyEnablesLowLightBoostWhenAvailable = savedBoost
    }
    savedMin = nil
    savedMax = nil
    savedBoost = nil
    active = false
  }

  private static func restoreIfNeeded(_ device: AVCaptureDevice) {
    if active { restore(device) }
  }

  private static func currentDevice() -> AVCaptureDevice? {
    guard let capturer = FlutterWebRTCPlugin.sharedSingleton()?.videoCapturer else { return nil }
    let inputs = capturer.captureSession.inputs
    guard let input = inputs.first as? AVCaptureDeviceInput else { return nil }
    return input.device
  }
}
