class CapturedMedia {
  const CapturedMedia({
    this.stream,
    this.videoTrackId,
    this.audioTrackId,
    this.videoTrack,
  });

  final Object? stream;
  final String? videoTrackId;
  final String? audioTrackId;
  final Object? videoTrack;
}

abstract interface class BabyCapture {
  CapturedMedia? get current;

  Future<CapturedMedia> open({int fps = 24});
  Future<bool> hasTorch();
  Future<bool> setTorch(bool on);
  Future<void> close();
}
