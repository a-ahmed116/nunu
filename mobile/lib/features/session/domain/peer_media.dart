enum PeerIce { connected, completed, disconnected, failed, other }

const Duration peerGatherTimeout = Duration(seconds: 3);

abstract interface class PeerMedia {
  Stream<PeerIce> get ice;
  bool get channelOpen;
  Stream<bool> get channelOpenChanges;
  Stream<String> get channelMessages;
  Object? get remoteStream;
  Stream<Object?> get remoteStreamChanges;

  Future<void> openBaby();
  Future<void> openParent();
  Future<String?> makeOffer({required bool restart});
  Future<void> acceptOffer(String sdp);
  Future<String?> makeAnswer();
  Future<void> acceptAnswer(String sdp);
  Future<void> applySenderLimits();
  Future<void> sendChannel(String text);
  Future<void> replaceVideoTrack(Object track, Object stream);
  Future<void> setRemoteAudioEnabled(bool enabled);
  Future<void> close();
}
