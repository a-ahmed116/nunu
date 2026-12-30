import Foundation

final class SampleGap {
  static let lateMs: Int64 = 1500

  private let stoppedAfterMs: Int64
  private var lastWatchAt: Int64 = 0
  private var floorAt: Int64 = 0
  private var armed = false

  init(stoppedAfterMs: Int64) {
    self.stoppedAfterMs = stoppedAfterMs
  }

  func restart(_ now: Int64) {
    lastWatchAt = now
    floorAt = now
    armed = true
  }

  func stopped(now: Int64, lastSampleAt: Int64) -> Bool {
    if !armed { return false }
    let late = now - lastWatchAt > Self.lateMs
    lastWatchAt = now
    if late {
      floorAt = now
      return false
    }
    let last = lastSampleAt > floorAt ? lastSampleAt : floorAt
    return now - last >= stoppedAfterMs
  }
}
