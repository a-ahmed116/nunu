import 'dart:async';

abstract interface class Clock {
  DateTime now();
  Timer once(Duration delay, void Function() callback);
  Timer periodic(Duration interval, void Function() callback);
}

final class SystemClock implements Clock {
  const SystemClock();

  @override
  DateTime now() => DateTime.now();

  @override
  Timer once(Duration delay, void Function() callback) =>
      Timer(delay, callback);

  @override
  Timer periodic(Duration interval, void Function() callback) =>
      Timer.periodic(interval, (_) => callback());
}
