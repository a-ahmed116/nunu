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

func checkNight() {
  let width = 64
  let height = 48
  var src = [UInt8](repeating: 0, count: width * height)
  for y in 0..<height {
    for x in 0..<width {
      src[y * width + x] = UInt8(4 + (x * 20) / (width - 1))
    }
  }
  var dst = [UInt8](repeating: 0, count: width * height)
  let pipeline = NightPipeline()
  src.withUnsafeBufferPointer { srcBuf in
    dst.withUnsafeMutableBufferPointer { dstBuf in
      for _ in 0..<80 {
        pipeline.process(
          srcBuf.baseAddress!,
          width: width,
          height: height,
          stride: width,
          dst: dstBuf.baseAddress!,
          dstStride: width
        )
      }
    }
  }
  var sum = 0
  var minV = 255
  var maxV = 0
  for value in dst {
    let v = Int(value)
    sum += v
    if v < minV { minV = v }
    if v > maxV { maxV = v }
  }
  near(Double(sum) / Double(dst.count), 82.734375, 1.0, "night mean")
  nearGrey(minV, 0, "night min")
  nearGrey(maxV, 149, "night max")
  near(pipeline.gain, 6.0, 1e-4, "night gain")
  nearGrey(Int(dst[0]), 0, "night first")
  nearGrey(Int(dst[dst.count - 1]), 149, "night last")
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

func checkSmoothing() {
  var state = [UInt16](repeating: 0, count: 64)
  var hist = [Int](repeating: 0, count: 256)
  let start = [UInt8](repeating: 40, count: 64)
  let next = [UInt8](repeating: 41, count: 64)
  state.withUnsafeMutableBufferPointer { stateBuf in
    start.withUnsafeBufferPointer { startBuf in
      FrameMath.fillFixed(stateBuf.baseAddress!, src: startBuf.baseAddress!, width: 8, height: 8, stride: 8)
    }
    next.withUnsafeBufferPointer { nextBuf in
      hist.withUnsafeMutableBufferPointer { histBuf in
        for _ in 0..<16 {
          FrameMath.smoothFixed(
            stateBuf.baseAddress!,
            src: nextBuf.baseAddress!,
            width: 8,
            height: 8,
            stride: 8,
            hist: histBuf.baseAddress!
          )
        }
      }
    }
    if FrameMath.rounded(Int(stateBuf[0])) != 41 {
      fail("step of 1 did not arrive")
    }
  }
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
    checkSmoothing()
    checkSound()
    checkSampleGap()
    print("native maths match Kotlin")
  }
}
