import 'dart:async';

import 'package:nunu/core/time/clock.dart';

class FakeClock implements Clock {
  FakeClock([DateTime? start]) : _now = start ?? DateTime.utc(2026, 1, 1);

  DateTime _now;
  Duration _uptime = Duration.zero;
  int _nextId = 0;
  final List<_FakeJob> _jobs = [];

  @override
  DateTime now() => _now;

  @override
  Duration uptime() => _uptime;

  @override
  Timer once(Duration delay, void Function() callback) {
    return _add(delay, null, callback);
  }

  @override
  Timer periodic(Duration interval, void Function() callback) {
    return _add(interval, interval, callback);
  }

  void elapse(Duration duration) {
    final end = _uptime + duration;
    while (true) {
      _jobs.removeWhere((job) => job.cancelled);
      _jobs.sort((a, b) {
        final byTime = a.at.compareTo(b.at);
        if (byTime != 0) return byTime;
        return a.id.compareTo(b.id);
      });
      if (_jobs.isEmpty || _jobs.first.at > end) break;
      final job = _jobs.first;
      final step = job.at - _uptime;
      _uptime = job.at;
      _now = _now.add(step);
      if (job.period == null) {
        job.cancelled = true;
        _jobs.remove(job);
      } else {
        job.at = job.at + job.period!;
      }
      job.timer.markTick();
      job.callback();
    }
    final rest = end - _uptime;
    _uptime = end;
    _now = _now.add(rest);
  }

  void jumpWall(Duration duration) {
    _now = _now.add(duration);
  }

  Timer _add(Duration delay, Duration? period, void Function() callback) {
    final id = _nextId;
    _nextId += 1;
    final timer = _FakeTimer(() {
      for (final job in _jobs) {
        if (job.id == id) job.cancelled = true;
      }
    });
    _jobs.add(
      _FakeJob(
        id: id,
        at: _uptime + delay,
        period: period,
        callback: callback,
        timer: timer,
      ),
    );
    return timer;
  }
}

class _FakeJob {
  _FakeJob({
    required this.id,
    required this.at,
    required this.period,
    required this.callback,
    required this.timer,
  });

  final int id;
  Duration at;
  final Duration? period;
  final void Function() callback;
  final _FakeTimer timer;
  bool cancelled = false;
}

class _FakeTimer implements Timer {
  _FakeTimer(this._onCancel);

  final void Function() _onCancel;
  bool _active = true;
  int _ticks = 0;

  void markTick() {
    _ticks += 1;
    if (_ticks > 0 && !_active) return;
  }

  @override
  void cancel() {
    if (!_active) return;
    _active = false;
    _onCancel();
  }

  @override
  bool get isActive => _active;

  @override
  int get tick => _ticks;
}
