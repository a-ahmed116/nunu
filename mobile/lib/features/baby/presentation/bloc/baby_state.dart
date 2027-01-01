import 'package:freezed_annotation/freezed_annotation.dart';

import '../../domain/baby_session_repository.dart';

part 'baby_state.freezed.dart';

enum BabyPhase { waiting, qr, live, dim, noMic, blocked }

@freezed
abstract class BabyState with _$BabyState {
  const factory BabyState({
    required BabyPhase phase,
    required int watcherCount,
    required Duration timer,
    required bool glow,
    @Default('') String qr,
    @Default(0) int dimX,
    @Default(0) int dimY,
    @Default(false) bool lamp,
    @Default(true) bool cameraOk,
    @Default(false) bool cameraOpen,
    @Default(false) bool previewReady,
    @Default(BabyMic.checking) BabyMic mic,
  }) = _BabyState;
}
