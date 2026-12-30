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
    this.fps = 24,
    this.usedFallback = false,
  });

  final Object? stream;
  final String? videoTrackId;
  final String? audioTrackId;
  final Object? videoTrack;
  final Object? audioTrack;
  final int fps;
  final bool usedFallback;
}

abstract interface class BabyCapture {
  CapturedMedia? get current;

  Future<CapturedMedia> open({int fps = 24});
  Future<CapturedMedia> swapVideo({required int fps});
  Future<void> stopReplacedVideo();
  Future<bool> hasTorch();
  Future<bool> setTorch(bool on);
  Future<void> close();
}
