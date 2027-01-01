enum BabyStartFault { media, start }

enum BabyMic { checking, ok, refused, silent }

class BabySessionSnapshot {
  const BabySessionSnapshot({
    required this.running,
    required this.watching,
    required this.held,
    required this.glow,
    required this.nightOn,
    required this.torchOn,
    this.lamp = false,
    this.cameraOk = true,
    this.cameraOpen = false,
    this.previewReady = false,
    this.mic = BabyMic.checking,
    required this.port,
    required this.babyId,
    required this.qr,
    this.startFault,
  });

  final bool running;
  final int watching;
  final int held;
  final bool glow;
  final bool nightOn;
  final bool torchOn;
  final bool lamp;
  final bool cameraOk;
  final bool cameraOpen;
  final bool previewReady;
  final BabyMic mic;
  final int port;
  final String babyId;
  final String qr;
  final BabyStartFault? startFault;

  static const idle = BabySessionSnapshot(
    running: false,
    watching: 0,
    held: 0,
    glow: false,
    nightOn: false,
    torchOn: false,
    lamp: false,
    cameraOk: true,
    cameraOpen: false,
    previewReady: false,
    port: 0,
    babyId: '',
    qr: '',
    startFault: null,
  );
}

abstract interface class BabySessionRepository {
  Stream<BabySessionSnapshot> get snapshots;
  BabySessionSnapshot get snapshot;
  Object? get previewStream;
  void notePicture();

  Future<void> start();
  Future<void> end();
  Future<void> retryMic();
  void setDimmed(bool dimmed);
  void setInFront(bool inFront);
}
