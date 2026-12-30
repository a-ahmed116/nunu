import AVFoundation
import Foundation

struct AudioChunk {
  let pcm: [Int16]
  let rate: Int
  let channels: Int
  let frames: Int

  static func copy(_ buffer: AVAudioPCMBuffer) -> AudioChunk? {
    let frames = Int(buffer.frameLength)
    let channels = Int(buffer.format.channelCount)
    if frames <= 0 || channels <= 0 { return nil }
    var pcm = [Int16](repeating: 0, count: frames * channels)
    if let ints = buffer.int16ChannelData {
      if buffer.format.isInterleaved {
        for i in 0..<(frames * channels) { pcm[i] = ints[0][i] }
      } else {
        for c in 0..<channels {
          for f in 0..<frames { pcm[f * channels + c] = ints[c][f] }
        }
      }
    } else if let floats = buffer.floatChannelData {
      for c in 0..<channels {
        for f in 0..<frames {
          let sample = floats[buffer.format.isInterleaved ? 0 : c][buffer.format.isInterleaved ? f * channels + c : f]
          pcm[f * channels + c] = Int16(max(-1, min(1, sample)) * 32767)
        }
      }
    } else {
      return nil
    }
    return AudioChunk(pcm: pcm, rate: Int(buffer.format.sampleRate), channels: channels, frames: frames)
  }
}
