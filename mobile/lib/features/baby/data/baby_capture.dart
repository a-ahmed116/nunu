class CaptureTrack {
  CaptureTrack(this.id);

  final String id;
  var stopped = false;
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

  Future<CapturedMedia> open({int fps = 24});
  Future<CapturedMedia> swapVideo({required int fps});
  Future<bool> hasTorch();
  Future<bool> setTorch(bool on);
  Future<void> close();
}
