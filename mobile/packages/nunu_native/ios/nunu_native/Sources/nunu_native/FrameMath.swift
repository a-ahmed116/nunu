import Foundation

enum FrameMath {
  static func luma(_ value: UInt8) -> Int { Int(value) }

  static func clampByte(_ value: Int) -> Int { min(255, max(0, value)) }

  static func meanLuma(_ data: [UInt8], width: Int, height: Int, stride: Int) -> Double {
    if width <= 0 || height <= 0 { return 0 }
    var sum = 0
    let count = width * height
    for y in 0..<height {
      let row = y * stride
      for x in 0..<width {
        sum += luma(data[row + x])
      }
    }
    return Double(sum) / Double(count)
  }

  static func meanInts(_ data: [Int], count: Int) -> Double {
    if count <= 0 { return 0 }
    var sum = 0
    for i in 0..<count {
      sum += data[i]
    }
    return Double(sum) / Double(count)
  }

  static func copyPlane(
    _ src: [UInt8],
    srcStride: Int,
    dst: inout [Int],
    width: Int,
    height: Int
  ) {
    var i = 0
    for y in 0..<height {
      let row = y * srcStride
      for x in 0..<width {
        dst[i] = luma(src[row + x])
        i += 1
      }
    }
  }

  static func writePlane(
    _ src: [Int],
    dst: inout [UInt8],
    dstStride: Int,
    width: Int,
    height: Int
  ) {
    var i = 0
    for y in 0..<height {
      let row = y * dstStride
      for x in 0..<width {
        dst[row + x] = UInt8(clampByte(src[i]))
        i += 1
      }
    }
  }

  static func downscaleGray(
    _ src: [UInt8],
    width: Int,
    height: Int,
    stride: Int,
    out: inout [Int]
  ) {
    let outW = AnalysisNumbers.motionWidth
    let outH = AnalysisNumbers.motionHeight
    for oy in 0..<outH {
      let y0 = oy * height / outH
      let y1 = max(y0 + 1, (oy + 1) * height / outH)
      for ox in 0..<outW {
        let x0 = ox * width / outW
        let x1 = max(x0 + 1, (ox + 1) * width / outW)
        var sum = 0
        var count = 0
        for y in y0..<y1 {
          let row = y * stride
          for x in x0..<x1 {
            sum += luma(src[row + x])
            count += 1
          }
        }
        out[oy * outW + ox] = count == 0 ? 0 : sum / count
      }
    }
  }

  static func motionShare(_ prev: [Int], _ cur: [Int]) -> Double {
    let count = min(prev.count, cur.count)
    if count == 0 { return 0 }
    var changed = 0
    for i in 0..<count {
      if abs(cur[i] - prev[i]) > AnalysisNumbers.motionDiff {
        changed += 1
      }
    }
    return Double(changed) / Double(count)
  }

  static func temporalAlpha(_ delta: Int) -> Double {
    let d = abs(delta)
    if d < AnalysisNumbers.temporalDiffLow { return AnalysisNumbers.temporalAMin }
    if d >= AnalysisNumbers.temporalDiffHigh { return 1 }
    let span = Double(AnalysisNumbers.temporalDiffHigh - AnalysisNumbers.temporalDiffLow)
    let t = Double(d - AnalysisNumbers.temporalDiffLow) / span
    return AnalysisNumbers.temporalAMin + t * (1 - AnalysisNumbers.temporalAMin)
  }

  static func temporalSmooth(_ prev: [Int], _ cur: [Int], out: inout [Int], count: Int) {
    for i in 0..<count {
      let a = temporalAlpha(cur[i] - prev[i])
      let mixed = Double(prev[i]) + a * Double(cur[i] - prev[i])
      out[i] = clampByte(Int(mixed.rounded()))
    }
  }

  static func histogram(_ data: [Int], count: Int, hist: inout [Int]) {
    for i in 0..<hist.count { hist[i] = 0 }
    for i in 0..<count {
      hist[clampByte(data[i])] += 1
    }
  }

  static func percentile(_ hist: [Int], total: Int, fraction: Double) -> Int {
    if total <= 0 { return 0 }
    let target = max(1, Int((Double(total) * fraction).rounded()))
    var acc = 0
    for value in 0...255 {
      acc += hist[value]
      if acc >= target { return value }
    }
    return 255
  }

  static func subtractBlack(_ data: inout [Int], count: Int, black: Int) {
    for i in 0..<count {
      data[i] = max(0, data[i] - black)
    }
  }

  static func nextGain(previous: Double, mean: Double) -> Double {
    let safeMean = mean < 1 ? 1 : mean
    let target = min(AnalysisNumbers.gainMax, max(AnalysisNumbers.gainMin, AnalysisNumbers.targetMean / safeMean))
    let low = previous * (1 - AnalysisNumbers.gainStep)
    let high = previous * (1 + AnalysisNumbers.gainStep)
    return min(AnalysisNumbers.gainMax, max(AnalysisNumbers.gainMin, min(high, max(low, target))))
  }

  static func applyGain(_ data: inout [Int], count: Int, gain: Double) {
    for i in 0..<count {
      data[i] = clampByte(Int((Double(data[i]) * gain).rounded()))
    }
  }

  static func gammaValue(_ value: Int) -> Int {
    let n = Double(clampByte(value)) / 255
    return clampByte(Int((pow(n, AnalysisNumbers.gamma) * 255).rounded()))
  }

  static func applyGamma(_ data: inout [Int], count: Int) {
    for i in 0..<count {
      data[i] = gammaValue(data[i])
    }
  }

  static func applyLevels(_ data: inout [Int], count: Int, hist: inout [Int], gain: Double) -> Double {
    histogram(data, count: count, hist: &hist)
    let black = percentile(hist, total: count, fraction: AnalysisNumbers.blackPercentile)
    subtractBlack(&data, count: count, black: black)
    let mean = meanInts(data, count: count)
    let next = nextGain(previous: gain, mean: mean)
    applyGain(&data, count: count, gain: next)
    applyGamma(&data, count: count)
    return next
  }
}

final class NightPipeline {
  var prev: [Int] = []
  var work: [Int] = []
  var smooth: [Int] = []
  var hist: [Int] = Array(repeating: 0, count: 256)
  var gain: Double = 1
  var overBudget: Int = 0
  var skipTemporal: Bool = false
  var width: Int = 0
  var height: Int = 0
  var hasPrev: Bool = false

  func reset() {
    prev = []
    work = []
    smooth = []
    gain = 1
    overBudget = 0
    skipTemporal = false
    width = 0
    height = 0
    hasPrev = false
  }

  func ensure(width: Int, height: Int) {
    let count = width * height
    if self.width == width && self.height == height && prev.count == count { return }
    self.width = width
    self.height = height
    prev = Array(repeating: 0, count: count)
    work = Array(repeating: 0, count: count)
    smooth = Array(repeating: 0, count: count)
    gain = 1
    overBudget = 0
    skipTemporal = false
    hasPrev = false
  }

  func noteDuration(_ elapsedMs: Int) {
    if elapsedMs > AnalysisNumbers.budgetMs {
      overBudget += 1
      if overBudget >= AnalysisNumbers.overBudgetFrames {
        skipTemporal = true
      }
    } else {
      overBudget = 0
    }
  }

  func process(_ src: [UInt8], width: Int, height: Int, stride: Int, dst: inout [Int]) {
    ensure(width: width, height: height)
    let count = width * height
    FrameMath.copyPlane(src, srcStride: stride, dst: &work, width: width, height: height)
    if !hasPrev || skipTemporal {
      for i in 0..<count { smooth[i] = work[i] }
    } else {
      FrameMath.temporalSmooth(prev, work, out: &smooth, count: count)
    }
    for i in 0..<count {
      prev[i] = smooth[i]
      dst[i] = smooth[i]
    }
    hasPrev = true
    gain = FrameMath.applyLevels(&dst, count: count, hist: &hist, gain: gain)
  }
}
