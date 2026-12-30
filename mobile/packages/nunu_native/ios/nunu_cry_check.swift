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

func upsampleStereo48(_ mono16: [Int16]) -> [Int16] {
  var out = [Int16]()
  out.reserveCapacity(mono16.count * 6)
  for sample in mono16 {
    for _ in 0..<3 {
      out.append(sample)
      out.append(sample)
    }
  }
  return out
}

func pcmBuffer(_ samples: ArraySlice<Int16>, rate: Double, channels: AVAudioChannelCount) -> AVAudioPCMBuffer {
  let format = AVAudioFormat(commonFormat: .pcmFormatInt16, sampleRate: rate, channels: channels, interleaved: true)!
  let frames = samples.count / Int(channels)
  let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(frames))!
  buffer.frameLength = AVAudioFrameCount(frames)
  var i = 0
  for sample in samples {
    buffer.int16ChannelData![0][i] = sample
    i += 1
  }
  return buffer
}

func scores(for path: String, rate: Double, channels: Int) -> [Double] {
  let mono = loadMono16(path)
  let samples = rate == 48000 ? upsampleStereo48(mono) : mono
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
  let chunkFrames = Int(rate / 100)
  let chunk = chunkFrames * channels
  var offset = 0
  while offset < samples.count {
    let end = min(offset + chunk, samples.count)
    session.offer(pcmBuffer(samples[offset..<end], rate: rate, channels: AVAudioChannelCount(channels)))
    offset = end
    Thread.sleep(forTimeInterval: 0.01)
  }
  Thread.sleep(forTimeInterval: 1.0)
  session.stop()
  Thread.sleep(forTimeInterval: 0.2)
  lock.lock(); defer { lock.unlock() }
  return found
}

func check(_ title: String, cry: [Double], speech: [Double]) {
  if cry.isEmpty { fail("no \(title) cry scores") }
  if speech.isEmpty { fail("no \(title) speech scores") }
  let cryMax = cry.max() ?? 0
  let speechMax = speech.max() ?? 0
  print("\(title) cry scores: \(cry)")
  print("\(title) speech scores: \(speech)")
  print("\(title) cry max \(cryMax) speech max \(speechMax)")
  if cryMax < 0.40 { fail("\(title) cry max \(cryMax) below 0.40") }
  if speechMax >= 0.40 { fail("\(title) speech max \(speechMax) not below 0.40") }
}

@main
enum NunuCryCheck {
  static func main() {
    let args = CommandLine.arguments
    if args.count < 3 { fail("usage: nunu_cry_check cry.wav speech.wav") }
    check("16 kHz", cry: scores(for: args[1], rate: 16000, channels: 1), speech: scores(for: args[2], rate: 16000, channels: 1))
    check("48 kHz stereo", cry: scores(for: args[1], rate: 48000, channels: 2), speech: scores(for: args[2], rate: 48000, channels: 2))
    print("soundanalysis cry above threshold, speech below")
  }
}
