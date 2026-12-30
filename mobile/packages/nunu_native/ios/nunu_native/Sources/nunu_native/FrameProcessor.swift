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
  private var nightWanted = false
  private var resetNight = false
  private var running = false
  private var stoppedSent = false
  private var skipTemporalVisible = false
  private var frameErrors = 0
  private var track: LocalVideoTrack?
  private var pool: CVPixelBufferPool?
  private var poolWidth = 0
  private var poolHeight = 0
  private var watch: DispatchSourceTimer?

  init(emit: @escaping ([String: Any]) -> Void) {
    self.emit = emit
  }

  func start(_ videoTrackId: String) -> Bool {
    guard let found = Self.localVideoTrack(videoTrackId) else { return false }
    detach()
    track = found
    running = true
    lastFrameAt = Self.nowMs()
    stoppedSent = false
    hasMotion = false
    found.addProcessing(self)
    startWatch()
    return true
  }

  func moveTo(_ videoTrackId: String) -> Bool {
    if !running { return false }
    guard let found = Self.localVideoTrack(videoTrackId) else { return false }
    track?.removeProcessing(self)
    track = found
    lastFrameAt = Self.nowMs()
    stoppedSent = false
    hasMotion = false
    found.addProcessing(self)
    startWatch()
    return true
  }

  func setNight(_ enabled: Bool) {
    nightWanted = enabled
    if !enabled { resetNight = true }
  }

  func stopKeepingNight() {
    running = false
    watch?.cancel()
    watch = nil
    detach()
    hasMotion = false
    skipTemporalVisible = false
    lastFrameAt = 0
    stoppedSent = false
  }

  func stop() {
    stopKeepingNight()
    nightWanted = false
    resetNight = true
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
    if !running { return frame }
    lastFrameAt = Self.nowMs()
    stoppedSent = false
    if resetNight {
      pipeline.reset()
      skipTemporalVisible = false
      resetNight = false
    }
    let night = nightWanted
    let now = lastFrameAt
    let lumaDue = now - lastLumaAt >= Int64(AnalysisNumbers.lumaIntervalMs)
    let motionDue = now - lastMotionAt >= Int64(AnalysisNumbers.motionIntervalMs)
    if !night && !lumaDue && !motionDue { return frame }
    guard let luma = Self.lumaPlane(frame) else { return frame }
    defer { luma.unlock() }
    measure(luma, now: now, lumaDue: lumaDue, motionDue: motionDue)
    if !night { return frame }
    let started = Self.nowMs()
    let out = try nightFrame(luma, frame: frame)
    pipeline.noteDuration(Int(Self.nowMs() - started))
    skipTemporalVisible = pipeline.skipTemporal
    return out
  }

  private func measure(_ luma: LumaPlane, now: Int64, lumaDue: Bool, motionDue: Bool) {
    if lumaDue {
      lastLumaAt = now
      let mean = FrameMath.meanLuma(luma.ptr, width: luma.width, height: luma.height, stride: luma.stride)
      emit([
        "type": "luma",
        "mean": mean,
        "skipTemporal": skipTemporalVisible,
        "frameErrors": frameErrors,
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
    guard let dst = CVPixelBufferGetBaseAddressOfPlane(buffer, 0) else { return frame }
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
      guard let self, self.running else { return }
      if self.lastFrameAt > 0 && Self.nowMs() - self.lastFrameAt >= Int64(AnalysisNumbers.framesStoppedMs) {
        if !self.stoppedSent {
          self.stoppedSent = true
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
    Int64(Date().timeIntervalSince1970 * 1000)
  }

  private static func fillChroma(_ buffer: CVPixelBuffer) {
    guard let base = CVPixelBufferGetBaseAddressOfPlane(buffer, 1) else { return }
    let height = CVPixelBufferGetHeightOfPlane(buffer, 1)
    let stride = CVPixelBufferGetBytesPerRowOfPlane(buffer, 1)
    memset(base, 128, stride * height)
  }

  private static func lumaPlane(_ frame: RTCVideoFrame) -> LumaPlane? {
    if let cv = frame.buffer as? RTCCVPixelBuffer {
      return LumaPlane(pixelBuffer: cv.pixelBuffer)
    }
    let i420 = frame.buffer.toI420()
    return LumaPlane(i420: i420)
  }
}

private final class LumaPlane {
  let ptr: UnsafePointer<UInt8>
  let width: Int
  let height: Int
  let stride: Int
  private let pixelBuffer: CVPixelBuffer?
  private let i420: RTCI420BufferProtocol?

  init?(pixelBuffer: CVPixelBuffer) {
    CVPixelBufferLockBaseAddress(pixelBuffer, .readOnly)
    let planes = CVPixelBufferGetPlaneCount(pixelBuffer)
    let base: UnsafeMutableRawPointer?
    if planes > 0 {
      base = CVPixelBufferGetBaseAddressOfPlane(pixelBuffer, 0)
      stride = CVPixelBufferGetBytesPerRowOfPlane(pixelBuffer, 0)
      width = CVPixelBufferGetWidthOfPlane(pixelBuffer, 0)
      height = CVPixelBufferGetHeightOfPlane(pixelBuffer, 0)
    } else {
      base = CVPixelBufferGetBaseAddress(pixelBuffer)
      stride = CVPixelBufferGetBytesPerRow(pixelBuffer)
      width = CVPixelBufferGetWidth(pixelBuffer)
      height = CVPixelBufferGetHeight(pixelBuffer)
    }
    guard let base else {
      CVPixelBufferUnlockBaseAddress(pixelBuffer, .readOnly)
      return nil
    }
    ptr = UnsafePointer(base.assumingMemoryBound(to: UInt8.self))
    self.pixelBuffer = pixelBuffer
    i420 = nil
  }

  init(i420: RTCI420BufferProtocol) {
    ptr = UnsafePointer(i420.dataY)
    width = Int(i420.width)
    height = Int(i420.height)
    stride = Int(i420.strideY)
    pixelBuffer = nil
    self.i420 = i420
  }

  func unlock() {
    if let pixelBuffer {
      CVPixelBufferUnlockBaseAddress(pixelBuffer, .readOnly)
    }
  }
}
