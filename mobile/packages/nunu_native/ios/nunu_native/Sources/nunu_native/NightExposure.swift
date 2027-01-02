import AVFoundation
import CoreMedia
import Foundation
import flutter_webrtc

enum NightExposure {
  private static var savedMin: CMTime?
  private static var savedMax: CMTime?
  private static var savedBoost: Bool?
  private static var savedExposureLimit: CMTime?
  private static var savedBias: Float?
  private static var savedFocus: AVCaptureDevice.FocusMode?
  private static var savedRange: AVCaptureDevice.AutoFocusRangeRestriction?
  private static var active = false
  private static var openedId: String?
  private static var focusWatch: DispatchSourceTimer?
  private static var adjustingSince: TimeInterval?
  private static var lastFocused: Float?
  static var note: ((String) -> Void)?

  static func say(_ line: String) {
    DispatchQueue.main.async { note?(line) }
  }
  private static var listedFormats = false
  private static var nightNote: DispatchWorkItem?

  static func opened() {
    guard let device = currentDevice() else { return }
    if openedId == device.uniqueID { return }
    if openedId != nil && openedId != device.uniqueID {
      stopFocusWatch()
      active = false
      clearSaved()
    }
    openedId = device.uniqueID
    do {
      try device.lockForConfiguration()
      chooseFormat(device)
      device.unlockForConfiguration()
      listFormats(device)
    } catch {
      say("night camera lock failed")
    }
  }

  static func describe() -> String {
    guard let device = currentDevice() else { return "no device" }
    let size = CMVideoFormatDescriptionGetDimensions(device.activeFormat.formatDescription)
    let exposure = CMTimeGetSeconds(device.exposureDuration)
    let boost = device.isLowLightBoostSupported && device.isLowLightBoostEnabled
    return "ios \(ProcessInfo.processInfo.operatingSystemVersionString) \(size.width)x\(size.height) fps \(Int(maxFps(device.activeFormat))) isoMax \(Int(device.activeFormat.maxISO)) exp \(String(format: "%.3f", exposure)) iso \(Int(device.iso)) bias \(device.exposureTargetBias) lens \(device.lensPosition) focus \(device.isAdjustingFocus ? "moving" : "steady") boost \(boost)"
  }

  static func nightStarted() {
    nightNote?.cancel()
    say("night camera \(describe()) \(FrameProcessor.nightSample())")
    let later = DispatchWorkItem {
      say("night camera later \(describe()) \(FrameProcessor.nightSample())")
    }
    nightNote = later
    DispatchQueue.main.asyncAfter(deadline: .now() + 5, execute: later)
  }

  static func set(_ enabled: Bool) -> Bool {
    opened()
    guard let device = currentDevice() else {
      say("night exposure failed no device")
      return false
    }
    do {
      try device.lockForConfiguration()
      defer { device.unlockForConfiguration() }
      if enabled {
        return enable(device)
      }
      restore(device)
      nightNote?.cancel()
      return true
    } catch {
      restoreIfNeeded(device)
      say("night exposure failed lock failed")
      return false
    }
  }

  static func restoreIfNeeded() {
    stopFocusWatch()
    openedId = nil
    listedFormats = false
    nightNote?.cancel()
    guard active else { return }
    guard let device = currentDevice() else {
      active = false
      clearSaved()
      return
    }
    do {
      try device.lockForConfiguration()
      restore(device)
      device.unlockForConfiguration()
    } catch {
    }
  }

  static func continuousFocus() {
    guard let device = currentDevice() else { return }
    do {
      try device.lockForConfiguration()
      if device.isFocusModeSupported(.continuousAutoFocus) {
        device.focusMode = .continuousAutoFocus
      }
      device.unlockForConfiguration()
    } catch {
    }
    lastFocused = nil
    adjustingSince = nil
    if active { startFocusWatch() }
  }

  static func dayMean(_ seen: Double) -> Double {
    guard let device = currentDevice() else { return seen }
    let seconds = CMTimeGetSeconds(device.exposureDuration)
    let iso = Double(device.iso)
    let maxIso = Double(device.activeFormat.maxISO)
    let exposure = seconds * iso
    let dayLimit = maxIso / 24.0
    if exposure <= 0 || dayLimit <= 0 { return seen }
    let biasScale = pow(2.0, -Double(device.exposureTargetBias))
    let scale = min(biasScale, dayLimit / exposure)
    return seen * scale
  }

  private static func enable(_ device: AVCaptureDevice) -> Bool {
    let wanted = CMTime(value: 1, timescale: CMTimeScale(AnalysisNumbers.nightFps))
    let ranges = device.activeFormat.videoSupportedFrameRateRanges
    let fits = ranges.contains { $0.minFrameDuration <= wanted && wanted <= $0.maxFrameDuration }
    if !fits {
      say("night exposure failed format")
      return false
    }
    if !active {
      savedMin = device.activeVideoMinFrameDuration
      savedMax = device.activeVideoMaxFrameDuration
      savedExposureLimit = device.activeMaxExposureDuration
      savedBias = device.exposureTargetBias
      savedFocus = device.focusMode
      savedRange = device.autoFocusRangeRestriction
      if device.isLowLightBoostSupported {
        savedBoost = device.automaticallyEnablesLowLightBoostWhenAvailable
      }
    }
    device.activeVideoMinFrameDuration = wanted
    device.activeVideoMaxFrameDuration = wanted
    let tenth = CMTime(seconds: 0.1, preferredTimescale: 600)
    var limit = tenth
    if CMTimeCompare(limit, device.activeFormat.maxExposureDuration) > 0 {
      limit = device.activeFormat.maxExposureDuration
    }
    if CMTimeCompare(limit, device.activeFormat.minExposureDuration) < 0 {
      limit = device.activeFormat.minExposureDuration
    }
    device.activeMaxExposureDuration = limit
    let bias = min(device.maxExposureTargetBias, max(device.minExposureTargetBias, 2))
    device.setExposureTargetBias(bias, completionHandler: nil)
    if device.isAutoFocusRangeRestrictionSupported {
      device.autoFocusRangeRestriction = .far
    }
    if device.isFocusModeSupported(.continuousAutoFocus) {
      device.focusMode = .continuousAutoFocus
    }
    if device.isLowLightBoostSupported {
      device.automaticallyEnablesLowLightBoostWhenAvailable = true
    }
    active = true
    startFocusWatch()
    nightStarted()
    return true
  }

  private static func restore(_ device: AVCaptureDevice) {
    stopFocusWatch()
    if let savedMin { device.activeVideoMinFrameDuration = savedMin }
    if let savedMax { device.activeVideoMaxFrameDuration = savedMax }
    if let savedExposureLimit { device.activeMaxExposureDuration = savedExposureLimit }
    if let savedBias { device.setExposureTargetBias(savedBias, completionHandler: nil) }
    if let savedRange, device.isAutoFocusRangeRestrictionSupported {
      device.autoFocusRangeRestriction = savedRange
    }
    if let savedFocus, device.isFocusModeSupported(savedFocus) {
      device.focusMode = savedFocus
    }
    if let savedBoost, device.isLowLightBoostSupported {
      device.automaticallyEnablesLowLightBoostWhenAvailable = savedBoost
    }
    active = false
    clearSaved()
  }

  private static func restoreIfNeeded(_ device: AVCaptureDevice) {
    if active { restore(device) }
  }

  private static func clearSaved() {
    savedMin = nil
    savedMax = nil
    savedBoost = nil
    savedExposureLimit = nil
    savedBias = nil
    savedFocus = nil
    savedRange = nil
  }

  private static func chooseFormat(_ device: AVCaptureDevice) {
    let pixel = CMFormatDescriptionGetMediaSubType(device.activeFormat.formatDescription)
    var best: AVCaptureDevice.Format?
    var bestFps = -1.0
    var bestIso: Float = -1
    var bestCapped = false
    for format in device.formats {
      let size = CMVideoFormatDescriptionGetDimensions(format.formatDescription)
      if size.width != 1280 || size.height != 720 { continue }
      if CMFormatDescriptionGetMediaSubType(format.formatDescription) != pixel { continue }
      let fps = maxFps(format)
      if fps < 24 { continue }
      let capped = fps <= 60
      let iso = format.maxISO
      let better: Bool
      if best == nil {
        better = true
      } else if capped != bestCapped {
        better = capped
      } else if iso != bestIso {
        better = iso > bestIso
      } else {
        better = fps < bestFps
      }
      if better {
        best = format
        bestFps = fps
        bestIso = iso
        bestCapped = capped
      }
    }
    if let best, best != device.activeFormat {
      device.activeFormat = best
      let day = CMTime(value: 1, timescale: 24)
      device.activeVideoMinFrameDuration = day
      device.activeVideoMaxFrameDuration = day
    }
  }

  private static func maxFps(_ format: AVCaptureDevice.Format) -> Double {
    format.videoSupportedFrameRateRanges.map(\.maxFrameRate).max() ?? 0
  }

  private static func listFormats(_ device: AVCaptureDevice) {
    if listedFormats { return }
    listedFormats = true
    let pixel = CMFormatDescriptionGetMediaSubType(device.activeFormat.formatDescription)
    let chosen = device.activeFormat
    say("camera chosen \(describe())")
    for format in device.formats {
      let size = CMVideoFormatDescriptionGetDimensions(format.formatDescription)
      if size.width != 1280 || size.height != 720 { continue }
      if CMFormatDescriptionGetMediaSubType(format.formatDescription) != pixel { continue }
      if format == chosen { continue }
      say("camera other 1280x720 fps \(Int(maxFps(format))) iso \(Int(format.maxISO))")
    }
  }

  private static func startFocusWatch() {
    stopFocusWatch()
    adjustingSince = nil
    let timer = DispatchSource.makeTimerSource(queue: .main)
    timer.schedule(deadline: .now() + 0.5, repeating: 0.5)
    timer.setEventHandler { checkFocus() }
    focusWatch = timer
    timer.resume()
  }

  private static func stopFocusWatch() {
    focusWatch?.cancel()
    focusWatch = nil
    adjustingSince = nil
  }

  private static func checkFocus() {
    guard active, let device = currentDevice() else { return }
    if !device.isAdjustingFocus {
      lastFocused = device.lensPosition
      adjustingSince = nil
      return
    }
    let now = ProcessInfo.processInfo.systemUptime
    if adjustingSince == nil {
      adjustingSince = now
      return
    }
    guard now - (adjustingSince ?? now) >= 3 else { return }
    guard device.isFocusModeSupported(.locked) else { return }
    let position = lastFocused ?? 0.8
    do {
      try device.lockForConfiguration()
      device.setFocusModeLocked(lensPosition: position, completionHandler: nil)
      device.unlockForConfiguration()
    } catch {
    }
    adjustingSince = nil
  }

  private static func currentDevice() -> AVCaptureDevice? {
    guard let capturer = FlutterWebRTCPlugin.sharedSingleton()?.videoCapturer else { return nil }
    let inputs = capturer.captureSession.inputs
    guard let input = inputs.first as? AVCaptureDeviceInput else { return nil }
    return input.device
  }
}
