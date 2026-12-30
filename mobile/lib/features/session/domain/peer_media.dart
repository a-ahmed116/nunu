enum PeerIce { connected, completed, disconnected, failed, other }

abstract interface class PeerMedia {
  Stream<PeerIce> get ice;
  Stream<void> get gathering;
  bool get gatheringDone;
  bool get channelOpen;

  Future<void> openBaby();
  Future<void> openParent();
  Future<void> makeOffer({required bool restart});
  Future<void> acceptOffer(String sdp);
  Future<void> makeAnswer();
  Future<void> acceptAnswer(String sdp);
  Future<String?> readLocalSdp();
  Future<void> applySenderLimits();
  Future<void> close();
}
