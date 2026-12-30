import AVFoundation
import Foundation
import SoundAnalysis

final class MicSession {
  private let emit: ([String: Any]) -> Void
  private let queue = DispatchQueue(label: "nunu.mic")
  private var pending: [Chunk] = []
  private var captureRate = 0
  private var filter: FirLowPass?
  private var resampler: Resampler?
  private var loudness: LoudnessWindow?
  private let cry = CryWindow()
  private var analyzer: SNAudioStreamAnalyzer?
  private var observer: CryObserver?
  private var framePos: AVAudioFramePosition = 0
  private var cryUnavailableSent = false
  private var skipNext = false
  private var rebuilt = false
  private(set) var running = false
  private(set) var lastProcessedAt: Int64 = 0

  init(emit: @escaping ([String: Any]) -> Void) {
    self.emit = emit
  }

  func start() {
    running = true
    lastProcessedAt = Self.nowMs()
    queue.async { [weak self] in
      self?.prepareCry()
    }
  }

  func stop() {
    running = false
    queue.async { [weak self] in
      self?.pending.removeAll()
      self?.analyzer = nil
      self?.observer = nil
    }
  }

  func offer(_ buffer: AVAudioPCMBuffer) {
    guard running else { return }
    guard let chunk = Chunk.copy(buffer) else { return }
    queue.async { [weak self] in
      self?.enqueue(chunk)
    }
  }

  private func enqueue(_ chunk: Chunk) {
    if pending.count >= 100 { pending.removeFirst() }
    pending.append(chunk)
    drain()
  }

  private func drain() {
    while running && !pending.isEmpty {
      let chunk = pending.removeFirst()
      handle(chunk)
    }
  }

  private func handle(_ chunk: Chunk) {
    do {
      try process(chunk)
      lastProcessedAt = Self.nowMs()
      rebuilt = false
    } catch {
      if !rebuilt {
        rebuilt = true
        resetSound()
        do {
          try process(chunk)
          lastProcessedAt = Self.nowMs()
        } catch {
          emit(["type": "micStopped"])
          running = false
        }
      } else {
        emit(["type": "micStopped"])
        running = false
      }
    }
  }

  private func process(_ chunk: Chunk) throws {
    if chunk.rate <= 0 || chunk.channels <= 0 { return }
    if chunk.rate != captureRate {
      captureRate = chunk.rate
      resetSound()
      if captureRate != AnalysisNumbers.crySampleRate {
        filter = FirLowPass(taps: AudioMath.lowPassTaps(sampleRate: captureRate))
      }
      resampler = Resampler(inRate: captureRate, outRate: AnalysisNumbers.crySampleRate)
      loudness = LoudnessWindow(sampleRate: captureRate)
    }
    var mono = [Float](repeating: 0, count: chunk.frames)
    AudioMath.mixToMono(chunk.pcm, channels: chunk.channels, frames: chunk.frames, out: &mono)
    loudness?.push(mono, count: chunk.frames) { [emit] level in
      emit(["type": "loudness", "level": level])
    }
    var filtered = mono
    if let filter {
      filtered = [Float](repeating: 0, count: chunk.frames)
      _ = filter.push(mono, count: chunk.frames, out: &filtered)
    }
    var resampled = [Float](repeating: 0, count: chunk.frames * AnalysisNumbers.crySampleRate / max(captureRate, 1) + 8)
    let written = resampler?.push(filtered, count: chunk.frames, out: &resampled) ?? 0
    cry.push(resampled, count: written) { [weak self] window in
      self?.score(window)
    }
  }

  private func prepareCry() {
    do {
      let request = try SNClassifySoundRequest(classifierIdentifier: .version1)
      let label = request.knownClassifications.first {
        let name = $0.lowercased()
        return name.contains("baby") && name.contains("cry")
      }
      guard let label else {
        markUnavailable()
        return
      }
      let format = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 16000, channels: 1, interleaved: false)!
      let analyzer = SNAudioStreamAnalyzer(format: format)
      let observer = CryObserver(label: label) { [weak self] score in
        self?.emit(["type": "cry", "score": score])
      }
      try analyzer.add(request, withObserver: observer)
      self.analyzer = analyzer
      self.observer = observer
    } catch {
      markUnavailable()
    }
  }

  private func score(_ window: [Float]) {
    guard let analyzer else { return }
    if skipNext {
      skipNext = false
      return
    }
    let started = Self.nowMs()
    guard let format = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 16000, channels: 1, interleaved: false),
          let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(window.count)) else { return }
    buffer.frameLength = AVAudioFrameCount(window.count)
    window.withUnsafeBufferPointer { src in
      buffer.floatChannelData?[0].update(from: src.baseAddress!, count: window.count)
    }
    analyzer.analyze(buffer, atAudioFramePosition: framePos)
    framePos += AVAudioFramePosition(window.count)
    let elapsed = Self.nowMs() - started
    cry.noteScoreMs(elapsed)
    if elapsed > Int64(AnalysisNumbers.scoreBudgetMs) { skipNext = true }
  }

  private func resetSound() {
    filter = nil
    resampler = nil
    loudness = nil
    captureRate = 0
  }

  private func markUnavailable() {
    if cryUnavailableSent { return }
    cryUnavailableSent = true
    emit(["type": "cryUnavailable"])
  }

  static func nowMs() -> Int64 {
    Int64(Date().timeIntervalSince1970 * 1000)
  }
}

private struct Chunk {
  let pcm: [Int16]
  let rate: Int
  let channels: Int
  let frames: Int

  static func copy(_ buffer: AVAudioPCMBuffer) -> Chunk? {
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
    return Chunk(pcm: pcm, rate: Int(buffer.format.sampleRate), channels: channels, frames: frames)
  }
}

final class LoudnessWindow {
  private let need: Int
  private var buf: [Float]
  private var filled = 0

  init(sampleRate: Int) {
    need = max(1, sampleRate * AnalysisNumbers.loudnessWindowMs / 1000)
    buf = [Float](repeating: 0, count: need)
  }

  func push(_ mono: [Float], count: Int, emit: (Double) -> Void) {
    var i = 0
    while i < count {
      let take = min(need - filled, count - i)
      for k in 0..<take { buf[filled + k] = mono[i + k] }
      filled += take
      i += take
      if filled >= need {
        emit(AudioMath.loudnessOf(buf, count: need))
        filled = 0
      }
    }
  }
}

final class CryWindow {
  private var buf = [Float](repeating: 0, count: AnalysisNumbers.cryWindow)
  private var filled = 0
  private var hopFilled = 0
  private var skipNext = false

  func push(_ samples: [Float], count: Int, onWindow: ([Float]) -> Void) {
    var i = 0
    while i < count {
      let take = min(AnalysisNumbers.cryWindow - filled, count - i)
      for k in 0..<take { buf[filled + k] = samples[i + k] }
      filled += take
      hopFilled += take
      i += take
      if filled == AnalysisNumbers.cryWindow && hopFilled >= AnalysisNumbers.cryHop {
        if skipNext {
          skipNext = false
        } else {
          onWindow(buf)
        }
        hopFilled = 0
        let keep = AnalysisNumbers.cryWindow - AnalysisNumbers.cryHop
        for k in 0..<keep { buf[k] = buf[k + AnalysisNumbers.cryHop] }
        filled = keep
      }
    }
  }

  func noteScoreMs(_ ms: Int64) {
    if ms > Int64(AnalysisNumbers.scoreBudgetMs) { skipNext = true }
  }
}

final class CryObserver: NSObject, SNResultsObserving {
  private let label: String
  private let onScore: (Double) -> Void

  init(label: String, onScore: @escaping (Double) -> Void) {
    self.label = label
    self.onScore = onScore
  }

  func request(_ request: SNRequest, didProduce result: SNResult) {
    guard let classified = result as? SNClassificationResult else { return }
    let score = classified.classification(forIdentifier: label)?.confidence ?? 0
    onScore(score)
  }
}
