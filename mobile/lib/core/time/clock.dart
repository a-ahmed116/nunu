import 'dart:async';

abstract interface class Clock {
  DateTime now();
  Duration uptime();
  Timer once(Duration delay, void Function() callback);
  Timer periodic(Duration interval, void Function() callback);
}

final class SystemClock implements Clock {
  const SystemClock();

  static final Stopwatch _watch = Stopwatch()..start();

  @override
  DateTime now() => DateTime.now();

  @override
  Duration uptime() => _watch.elapsed;

  @override
  Timer once(Duration delay, void Function() callback) =>
      Timer(delay, callback);

  @override
  Timer periodic(Duration interval, void Function() callback) =>
      Timer.periodic(interval, (_) => callback());
}
