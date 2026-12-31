import CoreVideo
import Foundation
import WebRTC
import flutter_webrtc

final class FrameProcessor: NSObject, ExternalVideoProcessingDelegate {
  private let emit: ([String: Any]) -> Void
  private let pipeline = NightPipeline()
  private var motion = [Int](repeating: 0, count: AnalysisNumbers.motionPixels)
  private var prevMotion = [Int](repeating: 0, count: AnalysisNumbers.motionPixels)
  private var hasMotion = false
  private var lastLumaAt: Int64 = 0
  private var lastMotionAt: Int64 = 0
  private var lastFrameAt: Int64 = 0
  private let gap = SampleGap(stoppedAfterMs: Int64(AnalysisNumbers.framesStoppedMs))
  private var nightWanted = false
  private var resetNight = false
  private var running = false
  private let stateLock = NSLock()
  private var stoppedSent = false
  private var skipTemporalVisible = false
  private var frameErrors = 0
  private var lastNightMs = 0
  private var untouched = 0
  private var beforeSum = 0.0
  private var afterSum = 0.0
  private var processedNight = 0
  private var lastSeen = 0.0
  private var lastMean = 0.0
  private var lastMedian = 0.0
  private var track: LocalVideoTrack?
  private var pool: CVPixelBufferPool?
  private var poolWidth = 0
  private var poolHeight = 0
  private var watch: DispatchSourceTimer?
  private var askedOpen = false

  init(emit: @escaping ([String: Any]) -> Void) {
    self.emit = emit
    super.init()
    Self.current = self
  }

  func start(_ videoTrackId: String) -> Bool {
    guard let found = Self.localVideoTrack(videoTrackId) else { return false }
    detach()
    track = found
    stateLock.locked {
      running = true
      lastFrameAt = Self.nowMs()
      gap.restart(lastFrameAt)
      stoppedSent = false
    }
    hasMotion = false
    askedOpen = false
    found.addProcessing(self)
    startWatch()
    return true
  }

  private static weak var current: FrameProcessor?

  static func nightSample() -> String {
    guard let current else { return "mean 0 seen 0 median 0 ms 0 untouched 0" }
    let before = current.processedNight == 0 ? 0 : current.beforeSum / Double(current.processedNight)
    let after = current.processedNight == 0 ? 0 : current.afterSum / Double(current.processedNight)
    return "night \(current.nightWanted) mean \(Int(current.lastMean)) seen \(Int(current.lastSeen)) median \(Int(current.lastMedian)) ms \(current.lastNightMs) untouched \(current.untouched) before \(Int(before)) after \(Int(after))"
  }

  func setNight(_ enabled: Bool) {
    stateLock.locked {
      nightWanted = enabled
      if !enabled { resetNight = true }
    }
  }

  func restartWatch() {
    stateLock.locked {
      guard running else { return }
      let now = Self.nowMs()
      lastFrameAt = now
      gap.restart(now)
      stoppedSent = false
    }
  }

  func stopKeepingNight() {
    stateLock.locked {
      running = false
      lastFrameAt = 0
      stoppedSent = false
    }
    watch?.cancel()
    watch = nil
    detach()
    hasMotion = false
    skipTemporalVisible = false
  }

  func stop() {
    stopKeepingNight()
    stateLock.locked {
      nightWanted = false
      resetNight = true
    }
  }

  func onFrame(_ frame: RTCVideoFrame) -> RTCVideoFrame {
    do {
      return try process(frame)
    } catch {
      frameErrors += 1
      emit(["type": "frameError", "count": frameErrors])
      return frame
    }
  }

  private func process(_ frame: RTCVideoFrame) throws -> RTCVideoFrame {
    let snap = stateLock.locked { () -> (Bool, Bool, Bool, Int64) in
      if !running { return (false, false, false, 0) }
      lastFrameAt = Self.nowMs()
      stoppedSent = false
      let doReset = resetNight
      if doReset { resetNight = false }
      return (true, doReset, nightWanted, lastFrameAt)
    }
    if !snap.0 { return frame }
    if !askedOpen {
      askedOpen = true
      DispatchQueue.main.async { NightExposure.opened() }
    }
    let doReset = snap.1
    let night = snap.2
    let now = snap.3
    if doReset {
      pipeline.reset()
      skipTemporalVisible = false
    }
    let lumaDue = now - lastLumaAt >= Int64(AnalysisNumbers.lumaIntervalMs)
    let motionDue = now - lastMotionAt >= Int64(AnalysisNumbers.motionIntervalMs)
    if !night && !lumaDue && !motionDue { return frame }
    guard let luma = Self.lumaPlane(frame) else {
      noteUntouched()
      return frame
    }
    defer { luma.unlock() }
    measure(luma, now: now, lumaDue: lumaDue, motionDue: motionDue, night: night)
    if !night { return frame }
    let started = Self.nowMs()
    let out = try nightFrame(luma, frame: frame)
    lastNightMs = Int(Self.nowMs() - started)
    pipeline.noteDuration(lastNightMs)
    skipTemporalVisible = pipeline.skipTemporal
    if out === frame {
      noteUntouched()
    } else if lumaDue {
      noteProcessed(out)
    } else {
      processedNight += 1
      beforeSum += lastSeen
    }
    return out
  }

  private func noteUntouched() {
    untouched += 1
    if untouched == 1 || untouched % 30 == 0 {
      NightExposure.say("night untouched \(untouched) before \(Int(lastSeen)) after \(Int(lastMean)) median \(Int(lastMedian))")
    }
  }

  private func noteProcessed(_ frame: RTCVideoFrame) {
    beforeSum += lastSeen
    processedNight += 1
    if let luma = Self.lumaPlane(frame) {
      afterSum += FrameMath.meanLuma(luma.ptr, width: luma.width, height: luma.height, stride: luma.stride)
      luma.unlock()
    }
  }

  private func measure(_ luma: LumaPlane, now: Int64, lumaDue: Bool, motionDue: Bool, night: Bool) {
    if lumaDue {
      lastLumaAt = now
      let seen = FrameMath.meanLuma(luma.ptr, width: luma.width, height: luma.height, stride: luma.stride)
      let mean = NightExposure.dayMean(seen)
      lastSeen = seen
      lastMean = mean
      if lumaDue { lastMedian = Self.medianLuma(luma) }
      emit([
        "type": "luma",
        "mean": mean,
        "seen": seen,
        "skipTemporal": skipTemporalVisible,
        "frameErrors": frameErrors,
        "frameMs": night ? lastNightMs : NSNull(),
      ])
    }
    if motionDue {
      lastMotionAt = now
      motion.withUnsafeMutableBufferPointer { out in
        FrameMath.downscaleGray(luma.ptr, width: luma.width, height: luma.height, stride: luma.stride, out: out.baseAddress!)
      }
      if hasMotion {
        let share = prevMotion.withUnsafeBufferPointer { prev in
          motion.withUnsafeBufferPointer { cur in
            FrameMath.motionShare(prev.baseAddress!, cur.baseAddress!, count: prev.count)
          }
        }
        emit(["type": "motion", "share": share])
      }
      prevMotion = motion
      hasMotion = true
    }
  }

  private func nightFrame(_ luma: LumaPlane, frame: RTCVideoFrame) throws -> RTCVideoFrame {
    let width = luma.width
    let height = luma.height
    let buffer = try makeBuffer(width: width, height: height)
    CVPixelBufferLockBaseAddress(buffer, [])
    defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
    guard let dst = CVPixelBufferGetBaseAddressOfPlane(buffer, 0) else {
      return frame
    }
    let dstStride = CVPixelBufferGetBytesPerRowOfPlane(buffer, 0)
    pipeline.process(
      luma.ptr,
      width: width,
      height: height,
      stride: luma.stride,
      dst: dst.assumingMemoryBound(to: UInt8.self),
      dstStride: dstStride
    )
    Self.fillChroma(buffer)
    let wrapped = RTCCVPixelBuffer(pixelBuffer: buffer)
    return RTCVideoFrame(buffer: wrapped, rotation: frame.rotation, timeStampNs: frame.timeStampNs)
  }

  private func makeBuffer(width: Int, height: Int) throws -> CVPixelBuffer {
    if pool == nil || poolWidth != width || poolHeight != height {
      let attrs: [String: Any] = [
        kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarFullRange,
        kCVPixelBufferWidthKey as String: width,
        kCVPixelBufferHeightKey as String: height,
        kCVPixelBufferIOSurfacePropertiesKey as String: [:],
      ]
      var created: CVPixelBufferPool?
      CVPixelBufferPoolCreate(nil, nil, attrs as CFDictionary, &created)
      pool = created
      poolWidth = width
      poolHeight = height
    }
    var buffer: CVPixelBuffer?
    guard let pool, CVPixelBufferPoolCreatePixelBuffer(nil, pool, &buffer) == kCVReturnSuccess, let buffer else {
      throw NSError(domain: "nunu", code: 1)
    }
    return buffer
  }

  private func startWatch() {
    watch?.cancel()
    let timer = DispatchSource.makeTimerSource(queue: .main)
    timer.schedule(deadline: .now() + 0.5, repeating: 0.5)
    timer.setEventHandler { [weak self] in
      guard let self else { return }
      let snap = self.stateLock.locked { (self.running, self.lastFrameAt, self.stoppedSent) }
      guard snap.0 else { return }
      let stopped = self.stateLock.locked { self.gap.stopped(now: Self.nowMs(), lastSampleAt: snap.1) }
      if stopped {
        if !snap.2 {
          self.stateLock.locked { self.stoppedSent = true }
          self.emit(["type": "cameraStopped"])
        }
      }
    }
    watch = timer
    timer.resume()
  }

  private func detach() {
    track?.removeProcessing(self)
    track = nil
  }

  static func localVideoTrack(_ trackId: String) -> LocalVideoTrack? {
    FlutterWebRTCPlugin.sharedSingleton()?.localTracks?[trackId] as? LocalVideoTrack
  }

  private static func nowMs() -> Int64 {
    Int64(ProcessInfo.processInfo.systemUptime * 1000)
  }

  private static func fillChroma(_ buffer: CVPixelBuffer) {
    guard let base = CVPixelBufferGetBaseAddressOfPlane(buffer, 1) else { return }
    let height = CVPixelBufferGetHeightOfPlane(buffer, 1)
    let stride = CVPixelBufferGetBytesPerRowOfPlane(buffer, 1)
    memset(base, 128, stride * height)
  }

  private static func medianLuma(_ luma: LumaPlane) -> Double {
    var hist = [Int](repeating: 0, count: 256)
    for y in 0..<luma.height {
      let row = luma.ptr + y * luma.stride
      for x in 0..<luma.width {
        hist[Int(row[x])] += 1
      }
    }
    let mid = luma.width * luma.height / 2
    var seen = 0
    for value in 0..<256 {
      seen += hist[value]
      if seen > mid { return Double(value) }
    }
    return 0
  }

  private static func lumaPlane(_ frame: RTCVideoFrame) -> LumaPlane? {
    if let cv = frame.buffer as? RTCCVPixelBuffer {
      let format = CVPixelBufferGetPixelFormatType(cv.pixelBuffer)
      if format == kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange ||
          format == kCVPixelFormatType_420YpCbCr8BiPlanarFullRange {
        return LumaPlane(pixelBuffer: cv.pixelBuffer)
      }
    }
    return LumaPlane(i420: frame.buffer.toI420())
  }
}
