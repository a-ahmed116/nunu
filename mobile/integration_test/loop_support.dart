import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

Future<void> waitUntil(
  WidgetTester tester,
  bool Function() ready,
  Duration timeout, {
  String Function()? label,
}) async {
  final deadline = DateTime.now().add(timeout);
  while (!ready()) {
    if (DateTime.now().isAfter(deadline)) {
      fail(label?.call() ?? 'timeout');
    }
    await tester.pump(const Duration(milliseconds: 50));
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
}

Future<int> inboundFrames(RTCPeerConnection? pc) async {
  if (pc == null) return 0;
  final reports = await pc.getStats();
  var total = 0;
  for (final report in reports) {
    if (report.type != 'inbound-rtp') continue;
    final values = report.values;
    final media = values['kind'] ?? values['mediaType'];
    if (media != 'video') continue;
    total += (values['framesReceived'] as num?)?.toInt() ?? 0;
  }
  return total;
}
