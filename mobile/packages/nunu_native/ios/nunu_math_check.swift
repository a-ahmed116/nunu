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
      if y >= height / 2 && y < height / 2 + height / 4 && x >= width / 5 && x < width / 5 + width / 3 {
        value = 12 + noise
      }
      if door && y >= height / 16 && y < height * 5 / 8 && x >= width * 7 / 10 && x < width * 7 / 10 + width / 6 {
        value = 170
      }
      let moved = x - shift
      if shift != 0 && y >= height * 3 / 8 && y < height * 5 / 8 && moved >= width / 4 && moved < width / 4 + width / 8 {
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

func checkSeam(width: Int, height: Int) {
  let pipeline = NightPipeline()
  var dst = [UInt8](repeating: 0, count: width * height)
  dst.withUnsafeMutableBufferPointer { buf in
    pipeline.seamPicture(width: width, height: height, dst: buf.baseAddress!, dstStride: width)
  }
  for y in 0..<height {
    for x in 0..<width {
      let here = Int(dst[y * width + x])
      if x + 1 < width && abs(here - Int(dst[y * width + x + 1])) > 2 {
        fail("seam x \(x),\(y) at \(width)x\(height)")
      }
      if y + 1 < height && abs(here - Int(dst[(y + 1) * width + x])) > 2 {
        fail("seam y \(x),\(y) at \(width)x\(height)")
      }
    }
  }
}

func checkNight() {
  let width = 1280
  let height = 720
  let cribX0 = width / 5 + 8
  let cribX1 = width / 5 + width / 3 - 8
  let cribY0 = height / 2 + 8
  let cribY1 = height / 2 + height / 4 - 8
  let pixelX = width / 5 + width / 6
  let pixelY = height / 2 + height / 8
  var frames: [[UInt8]] = []
  for n in 0..<8 {
    frames.append(nightFrame(width: width, height: height, door: true, noiseAt: n, shift: 0))
  }
  let (dst, pipeline) = runNight(frames, width: width, height: height, stride: width)
  let crib = regionMean(dst, stride: width, x0: cribX0, y0: cribY0, x1: cribX1, y1: cribY1)
  let mean = regionMean(dst, stride: width, x0: 0, y0: 0, x1: width, y1: height)
  let pixel = Double(dst[pixelY * width + pixelX])
  print("night mean \(mean) crib \(crib) pixel \(pixel) gain \(pipeline.gain) black \(pipeline.blackPoint)")
  print("sim delta mean \(mean - 47.991) crib \(crib - 99.383) pixel \(pixel - 98.942)")
  near(mean, 47.991, 6.0, "sim mean")
  near(crib, 99.383, 6.0, "sim crib")
  near(pixel, 98.942, 8.0, "sim pixel")
  if crib <= 90 {
    fail("crib stayed dark: \(crib)")
  }

  var still: [[UInt8]] = []
  for n in 0..<10 {
    still.append(nightFrame(width: width, height: height, door: false, noiseAt: n, shift: 0))
  }
  let stillX0 = cribX0 + 16
  let stillY0 = cribY0 + 16
  let stillX1 = stillX0 + 24
  let stillY1 = stillY0 + 24
  let inputStd = regionStd(still[0], stride: width, x0: stillX0, y0: stillY0, x1: stillX1, y1: stillY1)
  let (quiet, _) = runNight(still, width: width, height: height, stride: width)
  let outStd = regionStd(quiet, stride: width, x0: stillX0, y0: stillY0, x1: stillX1, y1: stillY1)
  let inMean = regionMean(still[0], stride: width, x0: stillX0, y0: stillY0, x1: stillX1, y1: stillY1)
  let outMean = regionMean(quiet, stride: width, x0: stillX0, y0: stillY0, x1: stillX1, y1: stillY1)
  let scaled = inputStd * outMean / max(inMean, 1)
  print("night still noise \(outStd) of \(scaled)")
  var raw = ""
  var cooked = ""
  for x in stillX0..<(stillX0 + 8) {
    raw += " \(still[9][stillY0 * width + x])"
    cooked += " \(quiet[stillY0 * width + x])"
  }
  print("night still row\(raw) ->\(cooked)")
  var lo = 255
  var hi = 0
  for y in stillY0..<stillY1 {
    for x in stillX0..<stillX1 {
      let v = Int(quiet[y * width + x])
      lo = min(lo, v)
      hi = max(hi, v)
    }
  }
  print("night still range \(lo) \(hi)")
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
  let edgeY = height / 2
  let earlyX = width / 4 + width / 8
  let lateX = earlyX + 10
  let earlyEdge = abs(Int(early[edgeY * width + earlyX + 4]) - Int(early[edgeY * width + earlyX - 4]))
  let lateEdge = abs(Int(late[edgeY * width + lateX + 4]) - Int(late[edgeY * width + lateX - 4]))
  print("night edge \(earlyEdge) then \(lateEdge)")
  if Double(lateEdge) < Double(earlyEdge) * 0.8 {
    fail("moving edge fell from \(earlyEdge) to \(lateEdge)")
  }

  checkSeam(width: 1280, height: 720)
  checkSeam(width: 720, height: 1280)

  let packed = nightFrame(width: 320, height: 240, door: false, noiseAt: 2, shift: 0)
  let (plainPack, _) = runNight(Array(repeating: packed, count: 3), width: 320, height: 240, stride: 320)
  let (strided, _) = runNight(Array(repeating: packed, count: 3), width: 320, height: 240, stride: 336)
  for y in 0..<240 {
    for x in 0..<320 {
      if abs(Int(plainPack[y * 320 + x]) - Int(strided[y * 336 + x])) > 1 {
        fail("stride changed pixel \(x),\(y)")
      }
    }
  }

  let big = nightFrame(width: width, height: height, door: false, noiseAt: 1, shift: 0)
  let pipelineBig = NightPipeline()
  var bigDst = [UInt8](repeating: 0, count: width * height)
  var total = 0.0
  big.withUnsafeBufferPointer { srcBuf in
    bigDst.withUnsafeMutableBufferPointer { dstBuf in
      for _ in 0..<100 {
        let start = Date()
        pipelineBig.process(
          srcBuf.baseAddress!,
          width: width,
          height: height,
          stride: width,
          dst: dstBuf.baseAddress!,
          dstStride: width
        )
        total += Date().timeIntervalSince(start) * 1000
      }
    }
  }
  let frameMs = total / 100
  print("night frame ms \(frameMs)")
  if frameMs > 15 {
    fail("night frame ms \(frameMs)")
  }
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
