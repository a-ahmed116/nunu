import AVFoundation
import Foundation

func fail(_ message: String) -> Never {
  fputs(message + "\n", stderr)
  exit(1)
}

func loadMono16(_ path: String) -> [Int16] {
  let url = URL(fileURLWithPath: path)
  guard let file = try? AVAudioFile(forReading: url) else { fail("cannot read \(path)") }
  let format = file.processingFormat
  let frames = AVAudioFrameCount(file.length)
  guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames) else { fail("buffer") }
  try? file.read(into: buffer)
  guard let data = buffer.floatChannelData else { fail("no float samples in \(path)") }
  let channels = Int(format.channelCount)
  var out = [Int16](repeating: 0, count: Int(buffer.frameLength))
  for i in 0..<Int(buffer.frameLength) {
    var sum: Float = 0
    for c in 0..<channels { sum += data[c][i] }
    let sample = max(-1, min(1, sum / Float(channels)))
    out[i] = Int16(sample * 32767)
  }
  return out
}

func pcmBuffer(_ samples: ArraySlice<Int16>, rate: Double) -> AVAudioPCMBuffer {
  let format = AVAudioFormat(commonFormat: .pcmFormatInt16, sampleRate: rate, channels: 1, interleaved: true)!
  let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(samples.count))!
  buffer.frameLength = AVAudioFrameCount(samples.count)
  var i = 0
  for sample in samples {
    buffer.int16ChannelData![0][i] = sample
    i += 1
  }
  return buffer
}

func scores(for path: String) -> [Double] {
  let samples = loadMono16(path)
  var found: [Double] = []
  let lock = NSLock()
  let session = MicSession { event in
    if event["type"] as? String == "cry", let score = event["score"] as? Double {
      lock.lock(); found.append(score); lock.unlock()
    }
    if event["type"] as? String == "cryUnavailable" {
      fail("cry detector unavailable")
    }
  }
  session.start()
  Thread.sleep(forTimeInterval: 0.4)
  let chunk = 160
  var offset = 0
  while offset < samples.count {
    let end = min(offset + chunk, samples.count)
    session.offer(pcmBuffer(samples[offset..<end], rate: 16000))
    offset = end
    Thread.sleep(forTimeInterval: 0.01)
  }
  Thread.sleep(forTimeInterval: 1.0)
  session.stop()
  Thread.sleep(forTimeInterval: 0.2)
  lock.lock(); defer { lock.unlock() }
  return found
}

@main
enum NunuCryCheck {
  static func main() {
    let args = CommandLine.arguments
    if args.count < 3 { fail("usage: nunu_cry_check cry.wav speech.wav") }
    let cry = scores(for: args[1])
    let other = scores(for: args[2])
    if cry.isEmpty { fail("no cry scores") }
    if other.isEmpty { fail("no speech scores") }
    let cryMax = cry.max() ?? 0
    let otherMax = other.max() ?? 0
    print("cry scores: \(cry)")
    print("speech scores: \(other)")
    print("cry max \(cryMax) speech max \(otherMax)")
    if cryMax < 0.40 { fail("cry max \(cryMax) below 0.40") }
    if otherMax >= 0.40 { fail("speech max \(otherMax) not below 0.40") }
    print("soundanalysis cry above threshold, speech below")
  }
}
