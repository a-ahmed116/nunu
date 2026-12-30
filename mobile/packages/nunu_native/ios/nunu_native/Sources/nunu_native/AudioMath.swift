import Foundation

enum AudioMath {
  static func pcm16ToFloat(_ sample: Int16) -> Float {
    Float(sample) / Float(AnalysisNumbers.pcmFullScale)
  }

  static func mixToMono(_ interleaved: [Int16], channels: Int, frames: Int, out: inout [Float]) {
    if channels <= 1 {
      let n = min(frames, min(interleaved.count, out.count))
      for i in 0..<n {
        out[i] = pcm16ToFloat(interleaved[i])
      }
      return
    }
    let n = min(frames, out.count)
    for i in 0..<n {
      var sum = 0.0
      for c in 0..<channels {
        let index = i * channels + c
        if index < interleaved.count {
          sum += Double(pcm16ToFloat(interleaved[index]))
        }
      }
      out[i] = Float(sum / Double(channels))
    }
  }

  static func rms(_ samples: [Float], count: Int) -> Double {
    if count <= 0 { return 0 }
    var sum = 0.0
    let n = min(count, samples.count)
    for i in 0..<n {
      let v = Double(samples[i])
      sum += v * v
    }
    return sqrt(sum / Double(n))
  }

  static func loudness(_ rms: Double) -> Double {
    if rms <= 0 { return 0 }
    let db = 20 * log10(rms)
    let span = AnalysisNumbers.loudnessMaxDb - AnalysisNumbers.loudnessMinDb
    let mapped = (db - AnalysisNumbers.loudnessMinDb) / span
    return min(1, max(0, mapped))
  }

  static func loudnessOf(_ samples: [Float], count: Int) -> Double {
    loudness(rms(samples, count: count))
  }

  static func lowPassTaps(sampleRate: Int, cutoffHz: Double = 7000, length: Int = 63) -> [Float] {
    let n = length % 2 == 0 ? length + 1 : length
    let mid = n / 2
    var taps = Array(repeating: Float(0), count: n)
    let fc = cutoffHz / Double(sampleRate)
    var sum = 0.0
    for i in 0..<n {
      let x = i - mid
      let sinc = x == 0 ? 2 * fc : sin(2 * Double.pi * fc * Double(x)) / (Double.pi * Double(x))
      let window = 0.54 - 0.46 * cos(2 * Double.pi * Double(i) / Double(n - 1))
      let value = sinc * window
      taps[i] = Float(value)
      sum += value
    }
    if sum != 0 {
      for i in 0..<n {
        taps[i] = Float(Double(taps[i]) / sum)
      }
    }
    return taps
  }
}

final class FirLowPass {
  private let taps: [Float]
  private var history: [Float]
  private var index = 0

  init(taps: [Float]) {
    self.taps = taps
    history = Array(repeating: 0, count: taps.count)
  }

  func reset() {
    for i in 0..<history.count { history[i] = 0 }
    index = 0
  }

  func push(_ input: [Float], count: Int, out: inout [Float]) -> Int {
    let n = min(count, min(input.count, out.count))
    let tapCount = taps.count
    for i in 0..<n {
      history[index] = input[i]
      var sum = 0.0
      var tapIndex = index
      for t in 0..<tapCount {
        sum += Double(history[tapIndex]) * Double(taps[t])
        tapIndex -= 1
        if tapIndex < 0 { tapIndex = tapCount - 1 }
      }
      out[i] = Float(sum)
      index += 1
      if index == tapCount { index = 0 }
    }
    return n
  }
}

final class Resampler {
  private let inRate: Int
  private let outRate: Int
  private var position = 0.0
  private var last: Float = 0
  private var hasLast = false

  init(inRate: Int, outRate: Int) {
    self.inRate = inRate
    self.outRate = outRate
  }

  func reset() {
    position = 0
    last = 0
    hasLast = false
  }

  func push(_ input: [Float], count: Int, out: inout [Float]) -> Int {
    if inRate <= 0 || outRate <= 0 || count <= 0 { return 0 }
    if inRate == outRate {
      let n = min(count, min(input.count, out.count))
      for i in 0..<n { out[i] = input[i] }
      if n > 0 {
        last = input[n - 1]
        hasLast = true
      }
      return n
    }
    let step = Double(inRate) / Double(outRate)
    var written = 0
    while written < out.count {
      let src = position
      let i0 = Int(floor(src))
      let i1 = i0 + 1
      if i1 >= count { break }
      let a = sampleAt(input, count: count, index: i0)
      let b = sampleAt(input, count: count, index: i1)
      let frac = Float(src - Double(i0))
      out[written] = a * (1 - frac) + b * frac
      written += 1
      position += step
    }
    if count > 0 {
      last = input[count - 1]
      hasLast = true
    }
    position -= Double(count)
    return written
  }

  private func sampleAt(_ input: [Float], count: Int, index: Int) -> Float {
    if index < 0 { return hasLast ? last : input[0] }
    if index >= count { return input[count - 1] }
    return input[index]
  }
}
