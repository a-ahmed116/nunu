import Foundation

enum FrameMath {
  static let stateShift = 8
  static let stateScale = 1 << stateShift
  static let alphaOne = 1024
  static let gainScale = 1024
  static let toneScale = 65536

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
      var sum = 0
      for k in -radius...radius {
        sum += Int(src[row + min(width - 1, max(0, k))])
      }
      tmp[row] = Int32(sum)
      for x in 1..<width {
        let leave = min(width - 1, max(0, x - 1 - radius))
        let enter = min(width - 1, max(0, x + radius))
        sum += Int(src[row + enter]) - Int(src[row + leave])
        tmp[row + x] = Int32(sum)
      }
    }
    for x in 0..<width {
      var sum = 0
      for k in -radius...radius {
        sum += Int(tmp[min(height - 1, max(0, k)) * width + x])
      }
      dst[x] = Int32(sum / (span * span))
      for y in 1..<height {
        let leave = min(height - 1, max(0, y - 1 - radius))
        let enter = min(height - 1, max(0, y + radius))
        sum += Int(tmp[enter * width + x]) - Int(tmp[leave * width + x])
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

  static func shrinkGray(
    _ src: UnsafePointer<UInt8>,
    width: Int,
    height: Int,
    stride: Int,
    halfW: Int,
    halfH: Int,
    out: UnsafeMutablePointer<Int32>
  ) {
    for y in 0..<halfH {
      let row0 = src + (y * 2) * stride
      let row1 = src + min(height - 1, y * 2 + 1) * stride
      for x in 0..<halfW {
        let x1 = min(width - 1, x * 2 + 1)
        let sum = luma(row0[x * 2]) + luma(row0[x1]) + luma(row1[x * 2]) + luma(row1[x1])
        out[y * halfW + x] = Int32(sum / 4)
      }
    }
  }

  static func shrinkState(
    _ src: UnsafePointer<Int32>,
    width: Int,
    height: Int,
    halfW: Int,
    halfH: Int,
    out: UnsafeMutablePointer<Int32>
  ) {
    for y in 0..<halfH {
      let y1 = min(height - 1, y * 2 + 1)
      for x in 0..<halfW {
        let x1 = min(width - 1, x * 2 + 1)
        let sum = Int(src[(y * 2) * width + x * 2])
          + Int(src[(y * 2) * width + x1])
          + Int(src[y1 * width + x * 2])
          + Int(src[y1 * width + x1])
        out[y * halfW + x] = Int32(sum / 4)
      }
    }
  }
}

final class NightPipeline {
  private var state: UnsafeMutablePointer<Int32>?
  private var diff: UnsafeMutablePointer<Int32>?
  private var work: UnsafeMutablePointer<Int32>?
  private var shown: UnsafeMutablePointer<Int32>?
  private var scratch: UnsafeMutablePointer<Int32>?
  private var alpha: UnsafeMutablePointer<UInt16>?
  private var halfSrc: UnsafeMutablePointer<Int32>?
  private var halfState: UnsafeMutablePointer<Int32>?
  private var halfDiff: UnsafeMutablePointer<Int32>?
  private var halfWork: UnsafeMutablePointer<Int32>?
  private var halfScratch: UnsafeMutablePointer<Int32>?
  private var halfAlpha: UnsafeMutablePointer<UInt16>?
  private var mapX0: UnsafeMutablePointer<Int>?
  private var mapFx: UnsafeMutablePointer<Int>?
  private var mapY0: UnsafeMutablePointer<Int>?
  private var mapFy: UnsafeMutablePointer<Int>?
  private var hist: UnsafeMutablePointer<Int>
  private var absHist: UnsafeMutablePointer<Int>
  private var shoulder: UnsafeMutablePointer<UInt8>
  private var tiles = [Double](repeating: 0, count: 16 * 16)
  private var gains = [Double](repeating: 1, count: 16 * 16)
  private var smooth = [Double](repeating: 1, count: 16 * 16)
  private var order = [Double](repeating: 0, count: 16 * 16)
  private var shownMap = [Int](repeating: FrameMath.toneScale, count: 16 * 16)
  private var colGain = [Int](repeating: FrameMath.toneScale, count: 16)
  private var alphaTable = [UInt16](repeating: 0, count: 512)
  var gain: Double = 1
  var blackPoint: Int = 0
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
  private var halfW = 0
  private var halfH = 0
  private var useHalf = false
  private var toneReady = false
  private var shownBlack = 0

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
    toneReady = false
    shownBlack = 0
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
        if useHalf {
          updateMotionHalf(src, state: state, alpha: alpha, width: width, height: height, stride: stride)
        } else {
          updateMotion(src, state: state, diff: diff, work: work, scratch: scratch, alpha: alpha, width: width, height: height, stride: stride)
        }
      }
      blend(src, state: state, alpha: alpha, width: width, height: height, stride: stride)
      if dropBlur {
        copyState(state, shown, count: width * height)
      } else if useHalf {
        blurMovingHalf(state, alpha: alpha, shown: shown, width: width, height: height)
      } else {
        blurMoving(state, alpha: alpha, shown: shown, work: work, scratch: scratch, width: width, height: height)
      }
    }
    frameIndex += 1
    toneMap(shown, width: width, height: height, dst: dst, dstStride: dstStride)
  }

  func shownGainAt(x: Int, y: Int) -> Double {
    if width <= 0 || height <= 0 { return gain }
    let tileW = max(1, width / tilesX)
    let tileH = max(1, height / tilesY)
    let yy = min(Double(tilesY - 1), max(0, (Double(y) + 0.5) / Double(tileH) - 0.5))
    let y0 = min(Int(yy), tilesY - 2)
    let fy = yy - Double(y0)
    let xx = min(Double(tilesX - 1), max(0, (Double(x) + 0.5) / Double(tileW) - 0.5))
    let x0 = min(Int(xx), tilesX - 2)
    let fx = xx - Double(x0)
    let g00 = Double(shownMap[y0 * tilesX + x0])
    let g01 = Double(shownMap[y0 * tilesX + x0 + 1])
    let g10 = Double(shownMap[(y0 + 1) * tilesX + x0])
    let g11 = Double(shownMap[(y0 + 1) * tilesX + x0 + 1])
    let top = g00 * (1 - fx) + g01 * fx
    let bot = g10 * (1 - fx) + g11 * fx
    return (top * (1 - fy) + bot * fy) / Double(FrameMath.toneScale)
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
    useHalf = width >= 640 && height >= 360
    halfW = width / 2
    halfH = height / 2
    mapX0 = allocInt(width)
    mapFx = allocInt(width)
    mapY0 = allocInt(height)
    mapFy = allocInt(height)
    fillBlendMaps(width: width, height: height)
    if useHalf {
      let halfCount = halfW * halfH
      halfSrc = alloc32(halfCount)
      halfState = alloc32(halfCount)
      halfDiff = alloc32(halfCount)
      halfWork = alloc32(halfCount)
      halfScratch = alloc32(halfCount)
      let nextHalf = UnsafeMutablePointer<UInt16>.allocate(capacity: halfCount)
      nextHalf.initialize(repeating: UInt16(FrameMath.alphaOne), count: halfCount)
      halfAlpha = nextHalf
    }
    gain = 1
    hasPrev = false
    noise = 2
    frameIndex = 0
    toneReady = false
    shownBlack = 0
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
    fillAlphaTable()
    for p in 0..<(width * height) {
      alpha[p] = alphaTable[min(511, abs(Int(work[p])))]
    }
  }

  private func updateMotionHalf(
    _ src: UnsafePointer<UInt8>,
    state: UnsafeMutablePointer<Int32>,
    alpha: UnsafeMutablePointer<UInt16>,
    width: Int,
    height: Int,
    stride: Int
  ) {
    guard let halfSrc, let halfState, let halfDiff, let halfWork, let halfScratch, let halfAlpha else { return }
    FrameMath.shrinkGray(src, width: width, height: height, stride: stride, halfW: halfW, halfH: halfH, out: halfSrc)
    FrameMath.shrinkState(state, width: width, height: height, halfW: halfW, halfH: halfH, out: halfState)
    for i in 0..<256 { absHist[i] = 0 }
    let halfCount = halfW * halfH
    for i in 0..<halfCount {
      let d = Int(halfSrc[i]) - FrameMath.roundedState(Int(halfState[i]))
      halfDiff[i] = Int32(d)
      absHist[min(255, abs(d))] += 1
    }
    let median = FrameMath.medianAbs(absHist, total: halfCount)
    noise = 0.9 * noise + 0.1 * max(0.5, 1.4826 * median)
    FrameMath.boxSigned(halfDiff, halfWork, width: halfW, height: halfH, radius: 2, tmp: halfScratch)
    fillAlphaTable()
    for i in 0..<halfCount {
      halfAlpha[i] = alphaTable[min(511, abs(Int(halfWork[i])))]
    }
    for y in 0..<height {
      let hy = min(halfH - 1, y / 2)
      for x in 0..<width {
        let hx = min(halfW - 1, x / 2)
        alpha[y * width + x] = halfAlpha[hy * halfW + hx]
      }
    }
  }

  private func fillAlphaTable() {
    let threshold = noise / 9
    let amin = AnalysisNumbers.nightAMin
    for level in 0..<512 {
      var a = amin
      if threshold > 0 {
        a = amin + (1 - amin) * (Double(level) - 3 * threshold) / (4 * threshold)
      }
      a = min(1, max(amin, a))
      alphaTable[level] = UInt16((a * Double(FrameMath.alphaOne)).rounded())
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

  private func blurMovingHalf(
    _ state: UnsafeMutablePointer<Int32>,
    alpha: UnsafeMutablePointer<UInt16>,
    shown: UnsafeMutablePointer<Int32>,
    width: Int,
    height: Int
  ) {
    guard let halfState, let halfWork, let halfScratch else { return }
    FrameMath.shrinkState(state, width: width, height: height, halfW: halfW, halfH: halfH, out: halfState)
    FrameMath.boxSigned(halfState, halfWork, width: halfW, height: halfH, radius: 1, tmp: halfScratch)
    let cut = UInt16((AnalysisNumbers.nightBlurAlpha * Double(FrameMath.alphaOne)).rounded())
    for y in 0..<height {
      let hy = min(halfH - 1, y / 2)
      for x in 0..<width {
        let i = y * width + x
        if alpha[i] > cut {
          let hx = min(halfW - 1, x / 2)
          shown[i] = halfWork[hy * halfW + hx]
        } else {
          shown[i] = state[i]
        }
      }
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
    let rawBlack = FrameMath.percentile(hist, total: count, fraction: AnalysisNumbers.nightBlackPercentile)
    measureTiles(shown, width: width, height: height, black: rawBlack)
    buildGains()
    holdMap(rawBlack: rawBlack)
    guard let mapX0, let mapFx, let mapY0, let mapFy else { return }
    let black = shownBlack
    for y in 0..<height {
      let y0 = mapY0[y]
      let fy = mapFy[y]
      for tx in 0..<tilesX {
        let top = shownMap[y0 * tilesX + tx]
        let bot = shownMap[(y0 + 1) * tilesX + tx]
        colGain[tx] = top + (((bot - top) * fy + 512) >> 10)
      }
      let row = dst + y * dstStride
      let src = shown + y * width
      var x = 0
      var x0 = mapX0[0]
      var local = colGain[x0]
      var step = 0
      while x < width {
        let next = mapX0[x]
        if x == 0 || next != x0 {
          x0 = next
          let g0 = colGain[min(x0, tilesX - 1)]
          let g1 = colGain[min(x0 + 1, tilesX - 1)]
          local = g0 + (((g1 - g0) * mapFx[x] + 512) >> 10)
          step = ((g1 - g0) * (mapFx[min(width - 1, x + 1)] - mapFx[x]) + 512) >> 10
          if next == x0 && mapFx[x] == 0 && (x + 1 >= width || mapX0[x + 1] != x0) {
            step = 0
          }
        } else {
          local += step
        }
        let lifted = max(0, FrameMath.roundedState(Int(src[x])) - black)
        let gained = (lifted * local + FrameMath.toneScale / 2) / FrameMath.toneScale
        row[x] = shoulder[min(8191, max(0, gained))]
        x += 1
      }
    }
  }

  private func fillBlendMaps(width: Int, height: Int) {
    guard let mapX0, let mapFx, let mapY0, let mapFy else { return }
    let tileW = max(1, width / tilesX)
    let tileH = max(1, height / tilesY)
    for y in 0..<height {
      let yy = min(Double(tilesY - 1), max(0, (Double(y) + 0.5) / Double(tileH) - 0.5))
      let y0 = min(Int(yy), tilesY - 2)
      mapY0[y] = y0
      mapFy[y] = Int(((yy - Double(y0)) * 1024).rounded())
    }
    for x in 0..<width {
      let xx = min(Double(tilesX - 1), max(0, (Double(x) + 0.5) / Double(tileW) - 0.5))
      let x0 = min(Int(xx), tilesX - 2)
      mapX0[x] = xx >= Double(tilesX - 1) ? tilesX - 1 : x0
      mapFx[x] = xx >= Double(tilesX - 1) ? 0 : Int(((xx - Double(x0)) * 1024).rounded())
    }
  }

  private func holdMap(rawBlack: Int) {
    let count = tilesX * tilesY
    if !toneReady {
      for i in 0..<count {
        shownMap[i] = Int((smooth[i] * Double(FrameMath.toneScale)).rounded())
      }
      shownBlack = rawBlack
      toneReady = true
      blackPoint = shownBlack
    } else {
      for i in 0..<count {
        let target = Int((smooth[i] * Double(FrameMath.toneScale)).rounded())
        let cur = shownMap[i]
        let toward = cur + (target - cur) / 10
        let step = max(FrameMath.toneScale / 100, abs(cur) / 10)
        if toward > cur + step {
          shownMap[i] = cur + step
        } else if toward < cur - step {
          shownMap[i] = cur - step
        } else {
          shownMap[i] = toward
        }
      }
      if rawBlack > shownBlack {
        shownBlack += 1
      } else if rawBlack < shownBlack {
        shownBlack -= 1
      }
    }
    var sum = 0
    for i in 0..<count { sum += shownMap[i] }
    gain = Double(sum) / Double(count * FrameMath.toneScale)
    blackPoint = shownBlack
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
    for i in 0..<count { order[i] = tiles[i] }
    for i in 1..<count {
      let value = order[i]
      var j = i
      while j > 0 && order[j - 1] > value {
        order[j] = order[j - 1]
        j -= 1
      }
      order[j] = value
    }
    let median = order[count / 2]
    let overall = min(
      AnalysisNumbers.nightGainMax,
      max(AnalysisNumbers.nightGainMin, AnalysisNumbers.nightTarget / max(median, 0.3))
    )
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

  private func allocInt(_ count: Int) -> UnsafeMutablePointer<Int> {
    let next = UnsafeMutablePointer<Int>.allocate(capacity: max(1, count))
    next.initialize(repeating: 0, count: max(1, count))
    return next
  }

  private func releaseFrames() {
    state?.deallocate()
    diff?.deallocate()
    work?.deallocate()
    shown?.deallocate()
    scratch?.deallocate()
    alpha?.deallocate()
    halfSrc?.deallocate()
    halfState?.deallocate()
    halfDiff?.deallocate()
    halfWork?.deallocate()
    halfScratch?.deallocate()
    halfAlpha?.deallocate()
    mapX0?.deallocate()
    mapFx?.deallocate()
    mapY0?.deallocate()
    mapFy?.deallocate()
    state = nil
    diff = nil
    work = nil
    shown = nil
    scratch = nil
    alpha = nil
    halfSrc = nil
    halfState = nil
    halfDiff = nil
    halfWork = nil
    halfScratch = nil
    halfAlpha = nil
    mapX0 = nil
    mapFx = nil
    mapY0 = nil
    mapFy = nil
  }

  private static func tone(_ value: Double) -> Int {
    if value < AnalysisNumbers.nightShoulder { return Int(value.rounded()) }
    let lifted = AnalysisNumbers.nightShoulder + AnalysisNumbers.nightShoulderSpan * (1 - exp(-(value - AnalysisNumbers.nightShoulder) / AnalysisNumbers.nightShoulderSpan))
    return Int(lifted.rounded())
  }
}
