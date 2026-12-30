import '../../session/domain/event_kind.dart';
import '../../session/domain/night_event.dart';

const int nightLogMaxMinutes = 240;
const int nightLogMaxEvents = 200;

class NightLogMinute {
  const NightLogMinute({required this.minute, required this.peak});

  final DateTime minute;
  final double peak;
}

class NightLog {
  final List<NightLogMinute> _minutes = [];
  final List<NightEvent> _events = [];

  List<NightLogMinute> get minutes => List.unmodifiable(_minutes);

  List<NightEvent> get events => List.unmodifiable(_events);

  void clear() {
    _minutes.clear();
    _events.clear();
  }

  void recordLevel(double level, DateTime at) {
    final key = _floorMinute(at);
    final index = _minutes.indexWhere((item) => item.minute == key);
    if (index >= 0) {
      final current = _minutes[index];
      if (level <= current.peak) return;
      _minutes[index] = NightLogMinute(minute: key, peak: level);
    } else {
      _minutes.add(NightLogMinute(minute: key, peak: level));
      _minutes.sort((a, b) => a.minute.compareTo(b.minute));
      while (_minutes.length > nightLogMaxMinutes) {
        _minutes.removeAt(0);
      }
    }
  }

  void recordEvent({
    required int id,
    required EventKind kind,
    required int atMs,
    required DateTime sessionStart,
    int? lengthMs,
  }) {
    final at = sessionStart.add(Duration(milliseconds: atMs));
    _events.add(
      NightEvent(id: id, kind: kind, at: at, lengthMs: lengthMs),
    );
    while (_events.length > nightLogMaxEvents) {
      _events.removeAt(0);
    }
  }

  void patchEventEnd(int id, int lengthMs) {
    final index = _events.indexWhere((item) => item.id == id);
    if (index < 0) return;
    final item = _events[index];
    _events[index] = item.copyWith(lengthMs: lengthMs);
  }

  DateTime _floorMinute(DateTime at) => at.isUtc
      ? DateTime.utc(at.year, at.month, at.day, at.hour, at.minute)
      : DateTime(at.year, at.month, at.day, at.hour, at.minute);
}