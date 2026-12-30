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

  static func resampleLinear(_ input: [Float], inRate: Int, outRate: Int) -> [Float] {
    if input.isEmpty || inRate <= 0 || outRate <= 0 { return [] }
    if inRate == outRate { return input }
    let outLen = (input.count * outRate) / inRate
    if outLen <= 0 { return [] }
    var out = Array(repeating: Float(0), count: outLen)
    let ratio = Double(inRate) / Double(outRate)
    let last = input.count - 1
    for i in 0..<outLen {
      let src = Double(i) * ratio
      let i0 = min(last, max(0, Int(src)))
      let i1 = min(i0 + 1, last)
      let frac = Float(src - Double(i0))
      out[i] = input[i0] * (1 - frac) + input[i1] * frac
    }
    return out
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
}

final class Resampler {
  private let inRate: Int
  private let outRate: Int
  private var position = 0.0

  init(inRate: Int, outRate: Int) {
    self.inRate = inRate
    self.outRate = outRate
  }

  func reset() {
    position = 0
  }

  func push(_ input: [Float], count: Int, out: inout [Float]) -> Int {
    if inRate <= 0 || outRate <= 0 || count <= 0 { return 0 }
    if inRate == outRate {
      let n = min(count, min(input.count, out.count))
      for i in 0..<n { out[i] = input[i] }
      return n
    }
    let step = Double(inRate) / Double(outRate)
    var written = 0
    while written < out.count {
      let src = position
      if src >= Double(count - 1) && count > 1 {
        position = src - Double(count)
        if position < 0 { position = 0 }
        break
      }
      if count == 1 {
        out[written] = input[0]
        written += 1
        position += step
        if position >= 1 {
          position -= 1
          break
        }
        continue
      }
      let i0 = min(count - 1, max(0, Int(src)))
      let i1 = min(i0 + 1, count - 1)
      let frac = Float(src - Double(i0))
      out[written] = input[i0] * (1 - frac) + input[i1] * frac
      written += 1
      position += step
    }
    return written
  }
}
