import Foundation

enum FrameMath {
  static let fracBits = 4
  static let fracScale = 1 << fracBits
  static let fracRound = 1 << (fracBits - 1)
  static let alphaOne = 1024

  static let gammaTable: [UInt8] = (0..<256).map { value in
    let n = Double(value) / 255
    return UInt8(clampByte(Int((pow(n, AnalysisNumbers.gamma) * 255).rounded())))
  }

  static let alphaTable: [Int] = (0..<256).map { delta in
    min(alphaOne, max(0, Int((temporalAlpha(delta) * Double(alphaOne)).rounded())))
  }

  static func luma(_ value: UInt8) -> Int { Int(value) }

  static func clampByte(_ value: Int) -> Int { min(255, max(0, value)) }

  static func rounded(_ state: Int) -> Int { clampByte((state + fracRound) >> fracBits) }

  static func meanLuma(
    _ data: UnsafePointer<UInt8>,
    width: Int,
    height: Int,
    stride: Int
  ) -> Double {
    if width <= 0 || height <= 0 { return 0 }
    var sum = 0
    let count = width * height
    for y in 0..<height {
      let row = data + y * stride
      for x in 0..<width {
        sum += luma(row[x])
      }
    }
    return Double(sum) / Double(count)
  }

  static func downscaleGray(
    _ src: UnsafePointer<UInt8>,
    width: Int,
    height: Int,
    stride: Int,
    out: UnsafeMutablePointer<Int>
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
          let row = src + y * stride
          for x in x0..<x1 {
            sum += luma(row[x])
            count += 1
          }
        }
        out[oy * outW + ox] = count == 0 ? 0 : sum / count
      }
    }
  }

  static func motionShare(_ prev: UnsafePointer<Int>, _ cur: UnsafePointer<Int>, count: Int) -> Double {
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

  static func fillFixed(
    _ state: UnsafeMutablePointer<UInt16>,
    src: UnsafePointer<UInt8>,
    width: Int,
    height: Int,
    stride: Int
  ) {
    var i = 0
    for y in 0..<height {
      let row = src + y * stride
      for x in 0..<width {
        state[i] = UInt16(luma(row[x]) << fracBits)
        i += 1
      }
    }
  }

  static func smoothFixed(
    _ state: UnsafeMutablePointer<UInt16>,
    src: UnsafePointer<UInt8>,
    width: Int,
    height: Int,
    stride: Int,
    hist: UnsafeMutablePointer<Int>
  ) {
    for i in 0..<256 { hist[i] = 0 }
    var i = 0
    for y in 0..<height {
      let row = src + y * stride
      for x in 0..<width {
        let cur = luma(row[x])
        let prev = Int(state[i])
        let prevY = rounded(prev)
        let a = alphaTable[abs(cur - prevY)]
        let target = cur << fracBits
        let next = prev + ((a * (target - prev)) >> 10)
        state[i] = UInt16(next)
        hist[rounded(next)] += 1
        i += 1
      }
    }
  }

  static func histogramFixed(
    _ state: UnsafePointer<UInt16>,
    count: Int,
    hist: UnsafeMutablePointer<Int>
  ) {
    for i in 0..<256 { hist[i] = 0 }
    for i in 0..<count {
      hist[rounded(Int(state[i]))] += 1
    }
  }

  static func percentile(_ hist: UnsafePointer<Int>, total: Int, fraction: Double) -> Int {
    if total <= 0 { return 0 }
    let target = max(1, Int((Double(total) * fraction).rounded()))
    var acc = 0
    for value in 0...255 {
      acc += hist[value]
      if acc >= target { return value }
    }
    return 255
  }

  static func meanAfterBlack(_ hist: UnsafePointer<Int>, total: Int, black: Int) -> Double {
    if total <= 0 { return 0 }
    var sum = 0
    for value in 0...255 {
      sum += max(0, value - black) * hist[value]
    }
    return Double(sum) / Double(total)
  }

  static func nextGain(previous: Double, mean: Double) -> Double {
    let safeMean = mean < 1 ? 1 : mean
    let target = min(AnalysisNumbers.gainMax, max(AnalysisNumbers.gainMin, AnalysisNumbers.targetMean / safeMean))
    let low = previous * (1 - AnalysisNumbers.gainStep)
    let high = previous * (1 + AnalysisNumbers.gainStep)
    return min(AnalysisNumbers.gainMax, max(AnalysisNumbers.gainMin, min(high, max(low, target))))
  }

  static func buildLut(black: Int, gain: Double, lut: UnsafeMutablePointer<UInt8>) {
    for value in 0..<256 {
      let lifted = max(0, value - black)
      let gained = clampByte(Int((Double(lifted) * gain).rounded()))
      lut[value] = gammaTable[gained]
    }
  }

  static func applyLut(
    _ state: UnsafePointer<UInt16>,
    width: Int,
    height: Int,
    dst: UnsafeMutablePointer<UInt8>,
    dstStride: Int,
    lut: UnsafePointer<UInt8>
  ) {
    var i = 0
    for y in 0..<height {
      let row = dst + y * dstStride
      for x in 0..<width {
        row[x] = lut[rounded(Int(state[i]))]
        i += 1
      }
    }
  }
}

final class NightPipeline {
  private var state: UnsafeMutablePointer<UInt16>?
  private var hist: UnsafeMutablePointer<Int>
  private var lut: UnsafeMutablePointer<UInt8>
  var gain: Double = 1
  var overBudget: Int = 0
  var skipTemporal: Bool = false
  var width: Int = 0
  var height: Int = 0
  var hasPrev: Bool = false

  init() {
    hist = UnsafeMutablePointer<Int>.allocate(capacity: 256)
    hist.initialize(repeating: 0, count: 256)
    lut = UnsafeMutablePointer<UInt8>.allocate(capacity: 256)
    lut.initialize(repeating: 0, count: 256)
  }

  deinit {
    state?.deallocate()
    hist.deallocate()
    lut.deallocate()
  }

  func reset() {
    state?.deallocate()
    state = nil
    gain = 1
    overBudget = 0
    skipTemporal = false
    width = 0
    height = 0
    hasPrev = false
  }

  func ensure(width: Int, height: Int) {
    let count = width * height
    if self.width == width && self.height == height && state != nil { return }
    state?.deallocate()
    let next = UnsafeMutablePointer<UInt16>.allocate(capacity: count)
    next.initialize(repeating: 0, count: count)
    state = next
    self.width = width
    self.height = height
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

  func process(
    _ src: UnsafePointer<UInt8>,
    width: Int,
    height: Int,
    stride: Int,
    dst: UnsafeMutablePointer<UInt8>,
    dstStride: Int
  ) {
    ensure(width: width, height: height)
    guard let state else { return }
    let count = width * height
    if !hasPrev || skipTemporal {
      FrameMath.fillFixed(state, src: src, width: width, height: height, stride: stride)
      FrameMath.histogramFixed(state, count: count, hist: hist)
    } else {
      FrameMath.smoothFixed(state, src: src, width: width, height: height, stride: stride, hist: hist)
    }
    hasPrev = true
    let black = FrameMath.percentile(hist, total: count, fraction: AnalysisNumbers.blackPercentile)
    let mean = FrameMath.meanAfterBlack(hist, total: count, black: black)
    gain = FrameMath.nextGain(previous: gain, mean: mean)
    FrameMath.buildLut(black: black, gain: gain, lut: lut)
    FrameMath.applyLut(state, width: width, height: height, dst: dst, dstStride: dstStride, lut: lut)
  }
}
