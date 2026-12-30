import Foundation

final class LoudnessWindow {
  private let need: Int
  private var buf: [Float]
  private var filled = 0

  init(sampleRate: Int) {
    need = max(1, sampleRate * AnalysisNumbers.loudnessWindowMs / 1000)
    buf = [Float](repeating: 0, count: need)
  }

  func push(_ mono: [Float], count: Int, emit: (Double) -> Void) {
    var i = 0
    while i < count {
      let take = min(need - filled, count - i)
      for k in 0..<take { buf[filled + k] = mono[i + k] }
      filled += take
      i += take
      if filled >= need {
        emit(AudioMath.loudnessOf(buf, count: need))
        filled = 0
      }
    }
  }
}
