import AVFoundation
import Foundation
import flutter_webrtc

enum NightTorch {
  private static var wished: Float = 0
  private static var lit = false

  static func adjustable() -> Bool {
    guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back) else {
      return false
    }
    return device.hasTorch && device.isTorchModeSupported(.on)
  }

  static func set(_ level: Double) -> Bool {
    wished = Float(min(1, max(0, level)))
    let ok = apply()
    if !ok { wished = 0 }
    return ok
  }

  static func restore() {
    if wished > 0 && !apply() { wished = 0 }
  }

  static func closed() {
    wished = 0
    lit = false
  }

  private static func apply() -> Bool {
    guard let device = currentDevice(), device.hasTorch, device.isTorchAvailable,
          device.isTorchModeSupported(.on) else { return false }
    let wantOn = wished > 0
    do {
      try device.lockForConfiguration()
      defer { device.unlockForConfiguration() }
      if !wantOn {
        device.torchMode = .off
      } else if wished >= 0.99 {
        try device.setTorchModeOn(level: AVCaptureDevice.maxAvailableTorchLevel)
      } else {
        try device.setTorchModeOn(level: max(0.01, wished))
      }
    } catch {
      return false
    }
    if wantOn != lit {
      lit = wantOn
      NightExposure.continuousFocus()
    }
    return true
  }

  private static func currentDevice() -> AVCaptureDevice? {
    guard let capturer = FlutterWebRTCPlugin.sharedSingleton()?.videoCapturer else { return nil }
    guard let input = capturer.captureSession.inputs.first as? AVCaptureDeviceInput else { return nil }
    return input.device
  }
}
