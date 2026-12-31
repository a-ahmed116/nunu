enum BabyStartFault { media, start }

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

  Future<void> start();
  Future<void> end();
  void setDimmed(bool dimmed);
  void setInFront(bool inFront);
}
