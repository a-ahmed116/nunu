import '../../../../core/widgets/house/moon_face.dart';
import '../bloc/live_state.dart';

MoonMood liveMood(LiveStatus status, {bool pictureShown = true}) {
  return switch (status) {
    LiveStatus.crying => MoonMood.crying,
    LiveStatus.lost || LiveStatus.cameraStopped => MoonMood.lost,
    LiveStatus.reconnecting ||
    LiveStatus.videoPaused ||
    LiveStatus.noSound => MoonMood.waiting,
    LiveStatus.quiet => pictureShown ? MoonMood.asleep : MoonMood.waiting,
  };
}
