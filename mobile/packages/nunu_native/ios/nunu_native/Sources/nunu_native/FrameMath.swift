import Foundation

enum FrameMath {
  static let stateShift = 8
  static let stateScale = 1 << stateShift
  static let alphaOne = 1024
  static let gainScale = 1024

  static func luma(_ value: UInt8) -> Int { Int(value) }

  static func clampByte(_ value: Int) -> Int { min(255, max(0, value)) }

  static func roundedState(_ state: Int) -> Int {
    clampByte((state + (stateScale >> 1)) >> stateShift)
  }

  static func meanLuma(
    _ data: UnsafePointer<UInt8>,
    width: Int,
    height: Int,
    stride: Int
  ) -> Double {
    if width <= 0 || height <= 0 { return 0 }
    var sum = 0
    for y in 0..<height {
      let row = data + y * stride
      for x in 0..<width {
        sum += luma(row[x])
      }
    }
    return Double(sum) / Double(width * height)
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

  static func fillState(
    _ state: UnsafeMutablePointer<Int32>,
    src: UnsafePointer<UInt8>,
    width: Int,
    height: Int,
    stride: Int
  ) {
    var i = 0
    for y in 0..<height {
      let row = src + y * stride
      for x in 0..<width {
        state[i] = Int32(luma(row[x]) << stateShift)
        i += 1
      }
    }
  }

  static func boxSigned(
    _ src: UnsafePointer<Int32>,
    _ dst: UnsafeMutablePointer<Int32>,
    width: Int,
    height: Int,
    radius: Int,
    tmp: UnsafeMutablePointer<Int32>
  ) {
    let span = radius * 2 + 1
    for y in 0..<height {
      let row = y * width
      for x in 0..<width {
        var sum = 0
        for k in -radius...radius {
          let xx = min(width - 1, max(0, x + k))
          sum += Int(src[row + xx])
        }
        tmp[row + x] = Int32(sum)
      }
    }
    for y in 0..<height {
      for x in 0..<width {
        var sum = 0
        for k in -radius...radius {
          let yy = min(height - 1, max(0, y + k))
          sum += Int(tmp[yy * width + x])
        }
        dst[y * width + x] = Int32(sum / (span * span))
      }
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

  static func medianAbs(_ hist: UnsafePointer<Int>, total: Int) -> Double {
    if total <= 0 { return 0 }
    let mid = (total + 1) / 2
    var acc = 0
    for value in 0...255 {
      acc += hist[value]
      if acc >= mid { return Double(value) }
    }
    return 255
  }
}

final class NightPipeline {
  private var state: UnsafeMutablePointer<Int32>?
  private var diff: UnsafeMutablePointer<Int32>?
  private var work: UnsafeMutablePointer<Int32>?
  private var shown: UnsafeMutablePointer<Int32>?
  private var scratch: UnsafeMutablePointer<Int32>?
  private var alpha: UnsafeMutablePointer<UInt16>?
  private var hist: UnsafeMutablePointer<Int>
  private var absHist: UnsafeMutablePointer<Int>
  private var shoulder: UnsafeMutablePointer<UInt8>
  private var tiles = [Double](repeating: 0, count: 16 * 16)
  private var gains = [Double](repeating: 1, count: 16 * 16)
  private var smooth = [Double](repeating: 1, count: 16 * 16)
  var gain: Double = 1
  var overBudget: Int = 0
  var skipTemporal: Bool = false
  var width: Int = 0
  var height: Int = 0
  var hasPrev: Bool = false
  private var noise = 2.0
  private var dropBlur = false
  private var slowMotion = false
  private var frameIndex = 0
  private var tilesX = 9
  private var tilesY = 16

  init() {
    hist = UnsafeMutablePointer<Int>.allocate(capacity: 256)
    hist.initialize(repeating: 0, count: 256)
    absHist = UnsafeMutablePointer<Int>.allocate(capacity: 256)
    absHist.initialize(repeating: 0, count: 256)
    shoulder = UnsafeMutablePointer<UInt8>.allocate(capacity: 8192)
    shoulder.initialize(repeating: 0, count: 8192)
    for value in 0..<8192 {
      shoulder[value] = UInt8(FrameMath.clampByte(Self.tone(Double(value))))
    }
  }

  deinit {
    releaseFrames()
    hist.deallocate()
    absHist.deallocate()
    shoulder.deallocate()
  }

  func reset() {
    releaseFrames()
    gain = 1
    overBudget = 0
    skipTemporal = false
    width = 0
    height = 0
    hasPrev = false
    noise = 2
    dropBlur = false
    slowMotion = false
    frameIndex = 0
  }

  func noteDuration(_ elapsedMs: Int) {
    if elapsedMs > AnalysisNumbers.budgetMs {
      overBudget += 1
      if overBudget >= AnalysisNumbers.overBudgetFrames {
        if !dropBlur {
          dropBlur = true
        } else {
          slowMotion = true
        }
        skipTemporal = true
        overBudget = 0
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
    guard let state, let diff, let work, let shown, let scratch, let alpha else { return }
    if !hasPrev {
      FrameMath.fillState(state, src: src, width: width, height: height, stride: stride)
      copyState(state, shown, count: width * height)
      hasPrev = true
    } else {
      let refresh = !slowMotion || frameIndex % 2 == 0
      if refresh {
        updateMotion(src, state: state, diff: diff, work: work, scratch: scratch, alpha: alpha, width: width, height: height, stride: stride)
      }
      blend(src, state: state, alpha: alpha, width: width, height: height, stride: stride)
      if dropBlur {
        copyState(state, shown, count: width * height)
      } else {
        blurMoving(state, alpha: alpha, shown: shown, work: work, scratch: scratch, width: width, height: height)
      }
    }
    frameIndex += 1
    toneMap(shown, width: width, height: height, dst: dst, dstStride: dstStride)
  }

  private func ensure(width: Int, height: Int) {
    let count = width * height
    if self.width == width && self.height == height && state != nil { return }
    releaseFrames()
    state = alloc32(count)
    diff = alloc32(count)
    work = alloc32(count)
    shown = alloc32(count)
    scratch = alloc32(count)
    let nextAlpha = UnsafeMutablePointer<UInt16>.allocate(capacity: count)
    nextAlpha.initialize(repeating: UInt16(FrameMath.alphaOne), count: count)
    alpha = nextAlpha
    self.width = width
    self.height = height
    tilesX = width > height ? 16 : 9
    tilesY = width > height ? 9 : 16
    gain = 1
    hasPrev = false
    noise = 2
    frameIndex = 0
  }

  private func updateMotion(
    _ src: UnsafePointer<UInt8>,
    state: UnsafeMutablePointer<Int32>,
    diff: UnsafeMutablePointer<Int32>,
    work: UnsafeMutablePointer<Int32>,
    scratch: UnsafeMutablePointer<Int32>,
    alpha: UnsafeMutablePointer<UInt16>,
    width: Int,
    height: Int,
    stride: Int
  ) {
    for i in 0..<256 { absHist[i] = 0 }
    var i = 0
    for y in 0..<height {
      let row = src + y * stride
      for x in 0..<width {
        let delta = Int(row[x]) - FrameMath.roundedState(Int(state[i]))
        diff[i] = Int32(delta)
        absHist[min(255, abs(delta))] += 1
        i += 1
      }
    }
    let median = FrameMath.medianAbs(absHist, total: width * height)
    noise = 0.9 * noise + 0.1 * max(0.5, 1.4826 * median)
    FrameMath.boxSigned(diff, work, width: width, height: height, radius: 4, tmp: scratch)
    let threshold = noise / 9
    let amin = AnalysisNumbers.nightAMin
    i = 0
    for _ in 0..<(width * height) {
      let level = Double(abs(Int(work[i])))
      var a = amin
      if threshold > 0 {
        a = amin + (1 - amin) * (level - 3 * threshold) / (4 * threshold)
      }
      a = min(1, max(amin, a))
      alpha[i] = UInt16((a * Double(FrameMath.alphaOne)).rounded())
      i += 1
    }
  }

  private func blend(
    _ src: UnsafePointer<UInt8>,
    state: UnsafeMutablePointer<Int32>,
    alpha: UnsafeMutablePointer<UInt16>,
    width: Int,
    height: Int,
    stride: Int
  ) {
    var i = 0
    for y in 0..<height {
      let row = src + y * stride
      for x in 0..<width {
        let prev = Int(state[i])
        let target = Int(row[x]) << FrameMath.stateShift
        let a = Int(alpha[i])
        state[i] = Int32(prev + ((a * (target - prev)) >> 10))
        i += 1
      }
    }
  }

  private func blurMoving(
    _ state: UnsafeMutablePointer<Int32>,
    alpha: UnsafeMutablePointer<UInt16>,
    shown: UnsafeMutablePointer<Int32>,
    work: UnsafeMutablePointer<Int32>,
    scratch: UnsafeMutablePointer<Int32>,
    width: Int,
    height: Int
  ) {
    FrameMath.boxSigned(state, work, width: width, height: height, radius: 1, tmp: scratch)
    let cut = UInt16((AnalysisNumbers.nightBlurAlpha * Double(FrameMath.alphaOne)).rounded())
    for i in 0..<(width * height) {
      shown[i] = alpha[i] > cut ? work[i] : state[i]
    }
  }

  private func toneMap(
    _ shown: UnsafeMutablePointer<Int32>,
    width: Int,
    height: Int,
    dst: UnsafeMutablePointer<UInt8>,
    dstStride: Int
  ) {
    for i in 0..<256 { hist[i] = 0 }
    let count = width * height
    for i in 0..<count {
      hist[FrameMath.roundedState(Int(shown[i]))] += 1
    }
    let black = FrameMath.percentile(hist, total: count, fraction: AnalysisNumbers.nightBlackPercentile)
    measureTiles(shown, width: width, height: height, black: black)
    buildGains()
    let tileW = max(1, width / tilesX)
    let tileH = max(1, height / tilesY)
    for y in 0..<height {
      let yy = min(Double(tilesY - 1), max(0, (Double(y) + 0.5) / Double(tileH) - 0.5))
      let y0 = min(Int(yy), tilesY - 2)
      let fy = yy - Double(y0)
      let row = dst + y * dstStride
      for x in 0..<width {
        let xx = min(Double(tilesX - 1), max(0, (Double(x) + 0.5) / Double(tileW) - 0.5))
        let x0 = min(Int(xx), tilesX - 2)
        let fx = xx - Double(x0)
        let g00 = smooth[y0 * tilesX + x0]
        let g01 = smooth[y0 * tilesX + x0 + 1]
        let g10 = smooth[(y0 + 1) * tilesX + x0]
        let g11 = smooth[(y0 + 1) * tilesX + x0 + 1]
        let top = g00 * (1 - fx) + g01 * fx
        let bot = g10 * (1 - fx) + g11 * fx
        let local = top * (1 - fy) + bot * fy
        let lifted = max(0, FrameMath.roundedState(Int(shown[y * width + x])) - black)
        let gained = Int((Double(lifted) * local).rounded())
        row[x] = shoulder[min(8191, max(0, gained))]
      }
    }
  }

  private func measureTiles(
    _ shown: UnsafeMutablePointer<Int32>,
    width: Int,
    height: Int,
    black: Int
  ) {
    let tileW = max(1, width / tilesX)
    let tileH = max(1, height / tilesY)
    for ty in 0..<tilesY {
      for tx in 0..<tilesX {
        var sum = 0
        var n = 0
        let y0 = ty * tileH
        let x0 = tx * tileW
        for y in y0..<(y0 + tileH) {
          for x in x0..<(x0 + tileW) {
            let lifted = max(0, FrameMath.roundedState(Int(shown[y * width + x])) - black)
            sum += min(lifted, AnalysisNumbers.nightTileCut)
            n += 1
          }
        }
        tiles[ty * tilesX + tx] = n == 0 ? 0 : Double(sum) / Double(n)
      }
    }
  }

  private func buildGains() {
    let count = tilesX * tilesY
    var ordered = Array(tiles.prefix(count))
    ordered.sort()
    let median = ordered[count / 2]
    let overall = min(
      AnalysisNumbers.nightGainMax,
      max(AnalysisNumbers.nightGainMin, AnalysisNumbers.nightTarget / max(median, 0.3))
    )
    gain = overall
    let low = overall / AnalysisNumbers.nightGainRatio
    let high = min(AnalysisNumbers.nightGainMax, overall * 1.6)
    for i in 0..<count {
      let raw = AnalysisNumbers.nightTarget / max(tiles[i], 0.3)
      let clipped = min(AnalysisNumbers.nightGainMax, max(AnalysisNumbers.nightGainMin, raw))
      gains[i] = min(high, max(low, clipped))
    }
    for ty in 0..<tilesY {
      for tx in 0..<tilesX {
        var sum = 0.0
        for oy in -1...1 {
          for ox in -1...1 {
            let yy = min(tilesY - 1, max(0, ty + oy))
            let xx = min(tilesX - 1, max(0, tx + ox))
            let weight = (oy == 0 && ox == 0) ? 4.0 : ((oy == 0 || ox == 0) ? 2.0 : 1.0)
            sum += gains[yy * tilesX + xx] * weight
          }
        }
        smooth[ty * tilesX + tx] = sum / 16
      }
    }
  }

  private func copyState(
    _ src: UnsafeMutablePointer<Int32>,
    _ dst: UnsafeMutablePointer<Int32>,
    count: Int
  ) {
    for i in 0..<count { dst[i] = src[i] }
  }

  private func alloc32(_ count: Int) -> UnsafeMutablePointer<Int32> {
    let next = UnsafeMutablePointer<Int32>.allocate(capacity: count)
    next.initialize(repeating: 0, count: count)
    return next
  }

  private func releaseFrames() {
    state?.deallocate()
    diff?.deallocate()
    work?.deallocate()
    shown?.deallocate()
    scratch?.deallocate()
    alpha?.deallocate()
    state = nil
    diff = nil
    work = nil
    shown = nil
    scratch = nil
    alpha = nil
  }

  private static func tone(_ value: Double) -> Int {
    if value < AnalysisNumbers.nightShoulder { return Int(value.rounded()) }
    let lifted = AnalysisNumbers.nightShoulder + AnalysisNumbers.nightShoulderSpan * (1 - exp(-(value - AnalysisNumbers.nightShoulder) / AnalysisNumbers.nightShoulderSpan))
    return Int(lifted.rounded())
  }
}
