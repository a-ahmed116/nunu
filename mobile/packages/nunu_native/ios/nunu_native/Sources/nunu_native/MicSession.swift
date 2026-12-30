import AVFoundation
import CoreMedia
import Foundation
import SoundAnalysis

final class MicSession {
  private let emit: ([String: Any]) -> Void
  private let queue = DispatchQueue(label: "nunu.mic")
  private let lock = NSLock()
  private var waiting = 0
  private var captureRate = 0
  private var filter: FirLowPass?
  private var resampler: Resampler?
  private var loudness: LoudnessWindow?
  private var analyzer: SNAudioStreamAnalyzer?
  private var observer: CryObserver?
  private var framePos: AVAudioFramePosition = 0
  private var cryUnavailableSent = false
  private var runningFlag = false
  private var processedAt: Int64 = 0

  var running: Bool {
    lock.lock(); defer { lock.unlock() }
    return runningFlag
  }

  var lastProcessedAt: Int64 {
    lock.lock(); defer { lock.unlock() }
    return processedAt
  }

  init(emit: @escaping ([String: Any]) -> Void) {
    self.emit = emit
  }

  func start() {
    setRunning(true)
    markProcessed()
    queue.async { [weak self] in
      self?.prepareCry()
    }
  }

  func stop() {
    setRunning(false)
    queue.async { [weak self] in
      self?.analyzer = nil
      self?.observer = nil
    }
  }

  func offer(_ buffer: AVAudioPCMBuffer) {
    guard running else { return }
    guard let chunk = AudioChunk.copy(buffer) else { return }
    lock.lock()
    if waiting >= 100 {
      lock.unlock()
      return
    }
    waiting += 1
    lock.unlock()
    queue.async { [weak self] in
      defer { self?.dropWait() }
      self?.handle(chunk)
    }
  }

  private func handle(_ chunk: AudioChunk) {
    for attempt in 0...1 {
      do {
        try process(chunk)
        markProcessed()
        return
      } catch {
        if attempt == 0 {
          captureRate = 0
        } else {
          emit(["type": "micStopped"])
          setRunning(false)
        }
      }
    }
  }

  private func process(_ chunk: AudioChunk) throws {
    if chunk.rate <= 0 || chunk.channels <= 0 { return }
    if chunk.rate != captureRate { buildSound(chunk.rate) }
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
    var resampled = [Float](repeating: 0, count: chunk.frames * AnalysisNumbers.crySampleRate / captureRate + 8)
    let written = resampler?.push(filtered, count: chunk.frames, out: &resampled) ?? 0
    feedCry(resampled, count: written)
  }

  private func buildSound(_ rate: Int) {
    captureRate = rate
    filter = rate == AnalysisNumbers.crySampleRate ? nil : FirLowPass(taps: AudioMath.lowPassTaps(sampleRate: rate))
    resampler = Resampler(inRate: rate, outRate: AnalysisNumbers.crySampleRate)
    loudness = LoudnessWindow(sampleRate: rate)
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
      let wanted = CMTime(seconds: 0.975, preferredTimescale: 1000)
      switch request.windowDurationConstraint {
      case .durationRange(let range):
        if CMTimeRangeContainsTime(range, time: wanted) {
          request.windowDuration = wanted
        }
      case .enumeratedDurations(let durations):
        if durations.contains(where: { CMTimeCompare($0, wanted) == 0 }) {
          request.windowDuration = wanted
        }
      @unknown default:
        break
      }
      request.overlapFactor = 0.5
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

  private func feedCry(_ samples: [Float], count: Int) {
    guard let analyzer, count > 0 else { return }
    guard let format = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 16000, channels: 1, interleaved: false),
          let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(count)) else { return }
    buffer.frameLength = AVAudioFrameCount(count)
    samples.withUnsafeBufferPointer { src in
      buffer.floatChannelData?[0].update(from: src.baseAddress!, count: count)
    }
    analyzer.analyze(buffer, atAudioFramePosition: framePos)
    framePos += AVAudioFramePosition(count)
  }

  private func markUnavailable() {
    if cryUnavailableSent { return }
    cryUnavailableSent = true
    emit(["type": "cryUnavailable"])
  }

  private func setRunning(_ value: Bool) {
    lock.lock(); runningFlag = value; lock.unlock()
  }

  private func markProcessed() {
    let now = Self.nowMs()
    lock.lock(); processedAt = now; lock.unlock()
  }

  private func dropWait() {
    lock.lock(); waiting -= 1; lock.unlock()
  }

  static func nowMs() -> Int64 {
    Int64(ProcessInfo.processInfo.systemUptime * 1000)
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
