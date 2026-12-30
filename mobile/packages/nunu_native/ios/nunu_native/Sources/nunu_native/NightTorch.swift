import AVFoundation
import Foundation
import flutter_webrtc

enum NightTorch {
  private static var wished: Float = 0

  static func adjustable() -> Bool {
    guard let device = currentDevice() else { return false }
    return device.hasTorch && device.isTorchAvailable
  }

  static func set(_ level: Double) -> Bool {
    wished = Float(min(1, max(0, level)))
    return apply()
  }

  static func restore() {
    if wished > 0 { _ = apply() }
  }

  private static func apply() -> Bool {
    guard let device = currentDevice(), device.hasTorch else { return false }
    do {
      try device.lockForConfiguration()
      defer { device.unlockForConfiguration() }
      if wished <= 0 {
        device.torchMode = .off
      } else {
        let top = AVCaptureDevice.maxAvailableTorchLevel
        let level = max(0.01, min(top, wished * top))
        try device.setTorchModeOn(level: level)
      }
    } catch {
      return false
    }
    NightExposure.continuousFocus()
    return true
  }

  private static func currentDevice() -> AVCaptureDevice? {
    guard let capturer = FlutterWebRTCPlugin.sharedSingleton()?.videoCapturer else { return nil }
    guard let input = capturer.captureSession.inputs.first as? AVCaptureDeviceInput else { return nil }
    return input.device
  }
}
