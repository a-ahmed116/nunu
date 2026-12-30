import 'package:flutter/foundation.dart';

class DiagnosticsLog {
  static const bool enabled = bool.fromEnvironment('NUNU_DIAGNOSTICS');
  static final List<String> _lines = <String>[];
  static final ValueNotifier<int> revision = ValueNotifier<int>(0);

  static List<String> get lines => List<String>.unmodifiable(_lines);

  static void add(String line) {
    if (!enabled && !kDebugMode) return;
    final stamp = DateTime.now().toIso8601String();
    _lines.add('$stamp $line');
    if (_lines.length > 200) {
      _lines.removeRange(0, _lines.length - 200);
    }
    revision.value++;
  }

  static String dump() => _lines.join('\n');
}
