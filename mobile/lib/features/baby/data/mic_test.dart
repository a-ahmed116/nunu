import 'dart:async';

import '../../../core/time/clock.dart';

const Duration micTestLimit = Duration(seconds: 4);

class MicTest {
  MicTest(this.clock);

  final Clock clock;
  Completer<bool?>? _verdict;
  Timer? _limit;

  Future<bool?> start() {
    cancel();
    final verdict = _verdict = Completer<bool?>();
    return verdict.future;
  }

  void recordingStarted() {
    if (_verdict == null) return;
    _limit = clock.once(micTestLimit, fail);
  }

  void heard() => _finish(true);

  void fail() => _finish(false);

  void cancel() => _finish(null);

  void _finish(bool? heard) {
    _limit?.cancel();
    _limit = null;
    final verdict = _verdict;
    _verdict = null;
    verdict?.complete(heard);
  }
}
