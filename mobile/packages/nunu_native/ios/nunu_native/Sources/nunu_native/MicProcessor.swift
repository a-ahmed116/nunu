import AVFoundation
import Foundation
import WebRTC
import flutter_webrtc

final class MicProcessor: NSObject, RTCAudioRenderer {
  private let emit: ([String: Any]) -> Void
  private var session: MicSession?
  private var track: LocalAudioTrack?
  private var watch: DispatchSourceTimer?
  private var stoppedSent = false
  private var logger: RTCCallbackLogger?
  private let gap = SampleGap(stoppedAfterMs: Int64(AnalysisNumbers.micStoppedMs))

  init(emit: @escaping ([String: Any]) -> Void) {
    self.emit = emit
  }

  func start(_ audioTrackId: String) -> Bool {
    guard let found = Self.localAudioTrack(audioTrackId) else { return false }
    stop()
    let created = MicSession(emit: emit)
    session = created
    track = found
    stoppedSent = false
    startLogger()
    gap.restart(MicSession.nowMs())
    created.start()
    found.add(self)
    startWatch()
    return true
  }

  func stop() {
    watch?.cancel()
    watch = nil
    if let track { track.remove(self) }
    track = nil
    session?.stop()
    session = nil
    logger?.stop()
    logger = nil
    stoppedSent = false
  }

  func render(pcmBuffer: AVAudioPCMBuffer) {
    session?.offer(pcmBuffer)
  }

  private func startWatch() {
    let timer = DispatchSource.makeTimerSource(queue: .main)
    timer.schedule(deadline: .now() + 0.5, repeating: 0.5)
    timer.setEventHandler { [weak self] in
      guard let self, let session = self.session else { return }
      if self.gap.stopped(now: MicSession.nowMs(), lastSampleAt: session.lastProcessedAt) {
        if !self.stoppedSent {
          self.stoppedSent = true
          self.emit(["type": "micStopped"])
          self.noteStopped(everProcessed: session.everProcessed)
        }
      } else {
        self.stoppedSent = false
      }
    }
    watch = timer
    timer.resume()
  }

  private func startLogger() {
    let created = RTCCallbackLogger()
    created.severity = .warning
    created.start { [emit] message in
      guard message.contains("AudioEngineDevice") else { return }
      let text = message.trimmingCharacters(in: .whitespacesAndNewlines).prefix(200)
      emit(["type": "pipNote", "line": "audio engine \(text)"])
    }
    logger = created
  }

  private func noteStopped(everProcessed: Bool) {
    let audio = AVAudioSession.sharedInstance()
    let inputs = audio.currentRoute.inputs.map { $0.portType.rawValue }.joined(separator: ",")
    let line = "mic stopped category=\(audio.category.rawValue) mode=\(audio.mode.rawValue)"
      + " inputAvailable=\(audio.isInputAvailable) sampleRate=\(audio.sampleRate)"
      + " inputs=\(inputs) everProcessed=\(everProcessed)"
    emit(["type": "pipNote", "line": line])
  }

  static func localAudioTrack(_ trackId: String) -> LocalAudioTrack? {
    FlutterWebRTCPlugin.sharedSingleton()?.localTracks?[trackId] as? LocalAudioTrack
  }
}
