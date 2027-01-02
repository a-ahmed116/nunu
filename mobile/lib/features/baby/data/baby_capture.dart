class CaptureTrack {
  CaptureTrack(this.id);

  final String id;
  var stopped = false;
  var enabled = true;
}

class CapturedMedia {
  const CapturedMedia({
    this.stream,
    this.videoTrackId,
    this.audioTrackId,
    this.videoTrack,
    this.audioTrack,
  });

  final Object? stream;
  final String? videoTrackId;
  final String? audioTrackId;
  final Object? videoTrack;
  final Object? audioTrack;
}

abstract interface class BabyCapture {
  CapturedMedia? get current;
  Object? get preview;

  Future<CapturedMedia> open({
    required bool microphone,
    void Function()? onCamera,
    bool Function()? stillWanted,
  });
  void notePicture();
  void wakeAudio();
  Future<void> listen();
  Future<void> stopListening({required bool keepRecording});
  Future<bool> hasTorch();
  Future<bool> setTorch(bool on, {double level = 1});
  Future<void> setVideoEnabled(bool enabled);
  Future<void> close();
}
