import Foundation

func fail(_ message: String) -> Never {
  fputs(message + "\n", stderr)
  exit(1)
}

func near(_ got: Double, _ want: Double, _ tol: Double, _ name: String) {
  if abs(got - want) > tol {
    fail("\(name): got \(got) want \(want)")
  }
}

func nearGrey(_ got: Int, _ want: Int, _ name: String) {
  if abs(got - want) > 1 {
    fail("\(name): got \(got) want \(want)")
  }
}

func nightFrame(width: Int, height: Int, door: Bool, noiseAt: Int, shift: Int) -> [UInt8] {
  var src = [UInt8](repeating: 0, count: width * height)
  for y in 0..<height {
    for x in 0..<width {
      let noise = ((x * 3 + y * 5 + noiseAt) % 5) - 2
      var value = 8 + noise
      let crib = width == 96 && height == 160
        ? (y >= 80 && y < 140 && x >= 20 && x < 60)
        : (y >= height / 2 && y < height / 2 + height / 4 && x >= width / 5 && x < width / 5 + width / 3)
      if crib { value = 12 + noise }
      let lit = width == 96 && height == 160
        ? (y >= 10 && y < 100 && x >= 70 && x < 86)
        : (y >= height / 16 && y < height * 5 / 8 && x >= width * 7 / 10 && x < width * 7 / 10 + width / 6)
      if door && lit { value = 170 }
      let moved = x - shift
      if shift != 0 && y >= 60 && y < 100 && moved >= 30 && moved < 50 {
        value = 40
      }
      src[y * width + x] = UInt8(min(255, max(0, value)))
    }
  }
  return src
}

func runNight(_ frames: [[UInt8]], width: Int, height: Int, stride: Int) -> ([UInt8], NightPipeline) {
  let pipeline = NightPipeline()
  var dst = [UInt8](repeating: 0, count: stride * height)
  for frame in frames {
    var packed = frame
    if stride != width {
      packed = [UInt8](repeating: 0, count: stride * height)
      for y in 0..<height {
        for x in 0..<width {
          packed[y * stride + x] = frame[y * width + x]
        }
      }
    }
    packed.withUnsafeBufferPointer { srcBuf in
      dst.withUnsafeMutableBufferPointer { dstBuf in
        pipeline.process(
          srcBuf.baseAddress!,
          width: width,
          height: height,
          stride: stride,
          dst: dstBuf.baseAddress!,
          dstStride: stride
        )
      }
    }
  }
  return (dst, pipeline)
}

func regionMean(_ dst: [UInt8], stride: Int, x0: Int, y0: Int, x1: Int, y1: Int) -> Double {
  var sum = 0
  var n = 0
  for y in y0..<y1 {
    for x in x0..<x1 {
      sum += Int(dst[y * stride + x])
      n += 1
    }
  }
  return Double(sum) / Double(n)
}

func regionStd(_ dst: [UInt8], stride: Int, x0: Int, y0: Int, x1: Int, y1: Int) -> Double {
  let mean = regionMean(dst, stride: stride, x0: x0, y0: y0, x1: x1, y1: y1)
  var sum = 0.0
  var n = 0
  for y in y0..<y1 {
    for x in x0..<x1 {
      let d = Double(dst[y * stride + x]) - mean
      sum += d * d
      n += 1
    }
  }
  return sqrt(sum / Double(n))
}

func checkNight() {
  let width = 96
  let height = 160
  var frames: [[UInt8]] = []
  for n in 0..<8 {
    frames.append(nightFrame(width: width, height: height, door: true, noiseAt: n, shift: 0))
  }
  let (dst, pipeline) = runNight(frames, width: width, height: height, stride: width)
  let crib = regionMean(dst, stride: width, x0: 28, y0: 90, x1: 52, y1: 130)
  let mean = regionMean(dst, stride: width, x0: 0, y0: 0, x1: width, y1: height)
  let pixel = Double(dst[100 * width + 40])
  print("night mean \(mean) crib \(crib) pixel \(pixel) gain \(pipeline.gain) black \(pipeline.blackPoint) cribGain \(pipeline.shownGainAt(x: 40, y: 110))")
  print("sim delta mean \(mean - 54.926) crib \(crib - 102.186) pixel \(pixel - 83.324)")
  var settled: [[UInt8]] = []
  for n in 0..<24 {
    settled.append(nightFrame(width: width, height: height, door: true, noiseAt: n, shift: 0))
  }
  let (settledDst, settledPipe) = runNight(settled, width: width, height: height, stride: width)
  let settledCrib = regionMean(settledDst, stride: width, x0: 28, y0: 90, x1: 52, y1: 130)
  let settledMean = regionMean(settledDst, stride: width, x0: 0, y0: 0, x1: width, y1: height)
  print("night settled mean \(settledMean) crib \(settledCrib) pixel \(settledDst[100 * width + 40]) black \(settledPipe.blackPoint) cribGain \(settledPipe.shownGainAt(x: 40, y: 110))")
  if crib <= 12 * 6 || crib <= 90 {
    fail("crib stayed dark: \(crib)")
  }

  var bare: [[UInt8]] = []
  for n in 0..<8 {
    bare.append(nightFrame(width: width, height: height, door: false, noiseAt: n, shift: 0))
  }
  let (plain, _) = runNight(bare, width: width, height: height, stride: width)
  let plainCrib = regionMean(plain, stride: width, x0: 28, y0: 90, x1: 52, y1: 130)
  if crib < plainCrib * 0.95 {
    fail("door lowered crib from \(plainCrib) to \(crib)")
  }

  var still: [[UInt8]] = []
  for n in 0..<16 {
    still.append(nightFrame(width: width, height: height, door: false, noiseAt: n, shift: 0))
  }
  let inputStd = regionStd(still[0], stride: width, x0: 4, y0: 4, x1: 16, y1: 20)
  let (quiet, _) = runNight(still, width: width, height: height, stride: width)
  let outStd = regionStd(quiet, stride: width, x0: 4, y0: 4, x1: 16, y1: 20)
  let inMean = regionMean(still[0], stride: width, x0: 4, y0: 4, x1: 16, y1: 20)
  let outMean = regionMean(quiet, stride: width, x0: 4, y0: 4, x1: 16, y1: 20)
  let scaled = inputStd * outMean / max(inMean, 1)
  if outStd > scaled * 0.5 {
    fail("still noise \(outStd) above half of \(scaled)")
  }

  var moved: [[UInt8]] = []
  for n in 0..<8 {
    moved.append(nightFrame(width: width, height: height, door: false, noiseAt: n, shift: 0))
  }
  for step in 1...5 {
    moved.append(nightFrame(width: width, height: height, door: false, noiseAt: step, shift: step * 2))
  }
  let (early, _) = runNight(Array(moved.prefix(9)), width: width, height: height, stride: width)
  let (late, _) = runNight(moved, width: width, height: height, stride: width)
  let earlyEdge = abs(Int(early[80 * width + 42]) - Int(early[80 * width + 28]))
  let lateEdge = abs(Int(late[80 * width + 50]) - Int(late[80 * width + 36]))
  if Double(lateEdge) < Double(earlyEdge) * 0.8 {
    fail("moving edge fell from \(earlyEdge) to \(lateEdge)")
  }

  let wide = nightFrame(width: 160, height: 96, door: false, noiseAt: 1, shift: 0)
  let (wideOut, _) = runNight(Array(repeating: wide, count: 4), width: 160, height: 96, stride: 160)
  if regionMean(wideOut, stride: 160, x0: 0, y0: 0, x1: 160, y1: 96) <= regionMean(wide, stride: 160, x0: 0, y0: 0, x1: 160, y1: 96) {
    fail("wide frame did not brighten")
  }
  let tall = nightFrame(width: 96, height: 160, door: false, noiseAt: 1, shift: 0)
  let (tallOut, _) = runNight(Array(repeating: tall, count: 4), width: 96, height: 160, stride: 96)
  if regionMean(tallOut, stride: 96, x0: 0, y0: 0, x1: 96, y1: 160) <= regionMean(tall, stride: 96, x0: 0, y0: 0, x1: 96, y1: 160) {
    fail("tall frame did not brighten")
  }

  let lamp = NightPipeline()
  var lampDst = [UInt8](repeating: 0, count: width * height)
  for n in 0..<20 {
    let frame = nightFrame(width: width, height: height, door: false, noiseAt: n, shift: 0)
    frame.withUnsafeBufferPointer { srcBuf in
      lampDst.withUnsafeMutableBufferPointer { dstBuf in
        lamp.process(srcBuf.baseAddress!, width: width, height: height, stride: width, dst: dstBuf.baseAddress!, dstStride: width)
      }
    }
  }
  var cribGain = lamp.shownGainAt(x: 40, y: 110)
  for n in 0..<8 {
    let frame = nightFrame(width: width, height: height, door: true, noiseAt: n, shift: 0)
    frame.withUnsafeBufferPointer { srcBuf in
      lampDst.withUnsafeMutableBufferPointer { dstBuf in
        lamp.process(srcBuf.baseAddress!, width: width, height: height, stride: width, dst: dstBuf.baseAddress!, dstStride: width)
      }
    }
    let nextGain = lamp.shownGainAt(x: 40, y: 110)
    if abs(nextGain - cribGain) > cribGain * 0.1 + 0.0001 {
      fail("lamp moved crib gain from \(cribGain) to \(nextGain)")
    }
    cribGain = nextGain
  }

  let packed = nightFrame(width: 64, height: 48, door: false, noiseAt: 2, shift: 0)
  let (plainPack, _) = runNight(Array(repeating: packed, count: 3), width: 64, height: 48, stride: 64)
  let (strided, _) = runNight(Array(repeating: packed, count: 3), width: 64, height: 48, stride: 72)
  for y in 0..<48 {
    for x in 0..<64 {
      if abs(Int(plainPack[y * 64 + x]) - Int(strided[y * 72 + x])) > 1 {
        fail("stride changed pixel \(x),\(y)")
      }
    }
  }

  let bigW = 1280
  let bigH = 720
  var big = [UInt8](repeating: 10, count: bigW * bigH)
  for i in 0..<big.count { big[i] = UInt8(8 + (i % 5)) }
  let pipelineBig = NightPipeline()
  var bigDst = [UInt8](repeating: 0, count: bigW * bigH)
  var total = 0.0
  big.withUnsafeBufferPointer { srcBuf in
    bigDst.withUnsafeMutableBufferPointer { dstBuf in
      for _ in 0..<100 {
        let start = Date()
        pipelineBig.process(
          srcBuf.baseAddress!,
          width: bigW,
          height: bigH,
          stride: bigW,
          dst: dstBuf.baseAddress!,
          dstStride: bigW
        )
        total += Date().timeIntervalSince(start) * 1000
      }
    }
  }
  print("night frame ms \(total / 100)")
}

func checkMotion() {
  let prev = [Int](repeating: 40, count: AnalysisNumbers.motionPixels)
  var cur = prev
  for i in 0..<307 {
    cur[i] = 40 + AnalysisNumbers.motionDiff + 1
  }
  let share = prev.withUnsafeBufferPointer { prevBuf in
    cur.withUnsafeBufferPointer { curBuf in
      FrameMath.motionShare(prevBuf.baseAddress!, curBuf.baseAddress!, count: prev.count)
    }
  }
  near(share, 0.09993489583333333, 1e-4, "motion")
}

func tone(_ rate: Int, _ hz: Double) -> [Float] {
  var input = [Float](repeating: 0, count: rate)
  for i in 0..<rate {
    input[i] = Float(sin(2.0 * Double.pi * hz * Double(i) / Double(rate)))
  }
  return input
}

func checkSound() {
  let inRate = 48000
  let input = tone(inRate, 440.0)
  let resampler = Resampler(inRate: inRate, outRate: 16000)
  var resampled = [Float](repeating: 0, count: 20000)
  let written = resampler.push(input, count: input.count, out: &resampled)
  if written != 16000 { fail("resample count \(written)") }
  near(Double(resampled[0]), 0.0, 1e-4, "resample 0")
  near(Double(resampled[100]), -1.0, 1e-4, "resample 100")
  near(Double(resampled[written - 1]), -0.1719291, 1e-4, "resample last")

  near(AudioMath.loudnessOf([Float](repeating: 0, count: 3200), count: 3200), 0.0, 1e-4, "silence")
  near(AudioMath.loudnessOf([Float](repeating: 1, count: 3200), count: 3200), 1.0, 1e-4, "full")

  let taps = AudioMath.lowPassTaps(sampleRate: 48000)
  near(Double(taps[0]), -1.0706775e-4, 1e-4, "tap0")
  near(Double(taps[taps.count / 2]), 0.29125232, 1e-4, "tap mid")
  let filter = FirLowPass(taps: taps)
  var filtered = [Float](repeating: 0, count: input.count)
  _ = filter.push(input, count: input.count, out: &filtered)
  near(AudioMath.rms(Array(filtered[256...]), count: filtered.count - 256), 0.7059059682612887, 1e-4, "lp 440")
  let high = tone(48000, 15000.0)
  let filter2 = FirLowPass(taps: taps)
  var filteredHigh = [Float](repeating: 0, count: high.count)
  _ = filter2.push(high, count: high.count, out: &filteredHigh)
  near(AudioMath.rms(Array(filteredHigh[256...]), count: filteredHigh.count - 256), 2.642997219201181e-4, 1e-4, "lp 15k")
  near(AudioMath.rms(Array(input[256...]), count: input.count - 256), 0.7070515835619849, 1e-4, "dry 440")
}

func checkSampleGap() {
  let late = SampleGap(stoppedAfterMs: Int64(AnalysisNumbers.framesStoppedMs))
  late.restart(0)
  if late.stopped(now: 500, lastSampleAt: 0) { fail("late setup") }
  if late.stopped(now: 7500, lastSampleAt: 0) { fail("late watcher") }
  let dead = SampleGap(stoppedAfterMs: Int64(AnalysisNumbers.framesStoppedMs))
  dead.restart(0)
  var alarms = 0
  var sent = false
  var now: Int64 = 0
  while now < 8000 {
    now += 500
    if dead.stopped(now: now, lastSampleAt: 0) && !sent {
      sent = true
      alarms += 1
    }
  }
  if alarms != 1 { fail("dead camera alarms \(alarms)") }
}

@main
enum NunuMathCheck {
  static func main() {
    checkNight()
    checkMotion()
    checkSound()
    checkSampleGap()
    print("native maths match Kotlin")
  }
}
