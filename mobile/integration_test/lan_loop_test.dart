import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:nunu/app.dart';
import 'package:nunu/core/di/injection.dart';
import 'package:nunu/features/session/data/lan_discovery.dart';
import 'package:nunu/features/session/domain/link_state.dart';
import 'package:nunu/features/session/domain/nearby_phone.dart';
import 'package:nunu/features/spike/spike_session.dart';
import 'package:nunu_native/nunu_native.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'baby and parent connect on the device LAN address',
    (tester) async {
      await configureDependencies();
      await tester.pumpWidget(const NunuApp());
      await tester.pump();

      final native = getIt<NunuNative>();
      final baby = SpikeSession(native);
      final parent = SpikeSession(native);
      addTearDown(() async {
        await parent.stop();
        await baby.stop();
      });

      await baby.startBaby();
      expect(baby.errorKey, isNull);
      expect(baby.serverPort, greaterThan(0));

      final addresses = await localLanAddresses();
      expect(addresses, isNotEmpty, reason: 'no private address: $addresses');
      expect(addresses.any((address) => address.startsWith('127.')), isFalse);

      await parent.startParent();
      final started = DateTime.now();
      await parent.connectTo(
        NearbyPhone(
          id: 'lan-loop-baby-id',
          name: 'lan-loop',
          busy: false,
          addresses: addresses,
          port: baby.serverPort,
        ),
      );

      await _waitUntil(
        tester,
        () => parent.peer.linkState == LinkState.live,
        const Duration(seconds: 90),
        label: () =>
            'live baby=${baby.linkLabel} parent=${parent.linkLabel} err=${parent.errorKey} session=${parent.sessionId} open=${parent.sessionClient?.isOpen} babyPc=${baby.peer.connection != null} parentPc=${parent.peer.connection != null} video=${parent.peer.remoteVideoTrackId} ice=${parent.peer.linkState.name} addr=$addresses port=${baby.serverPort}',
      );
      final liveMs = DateTime.now().difference(started).inMilliseconds;
      debugPrint('time to live: ${liveMs}ms');

      expect(baby.peer.candidateTypes, isNotEmpty);
      expect(parent.peer.candidateTypes, isNotEmpty);
      expect(baby.peer.candidateTypes, everyElement('host'));
      expect(parent.peer.candidateTypes, everyElement('host'));

      final firstVideo = await _inbound(parent, 'video', 'framesDecoded');
      final firstAudio = await _inbound(parent, 'audio', 'packetsReceived');
      await Future<void>.delayed(const Duration(seconds: 5));
      await tester.pump();
      final secondVideo = await _inbound(parent, 'video', 'framesDecoded');
      final secondAudio = await _inbound(parent, 'audio', 'packetsReceived');
      expect(secondVideo, greaterThan(firstVideo));
      expect(secondAudio, greaterThan(firstAudio));

      await parent.toggleMute();
      expect(parent.muted, isTrue);
      await parent.toggleMute();
      expect(parent.muted, isFalse);

      final session = parent.sessionId;
      expect(session, isNotNull);
      expect(session, isNotEmpty);
      await parent.sessionClient?.close();
      await _waitUntil(
        tester,
        () => parent.sessionClient?.isOpen != true,
        const Duration(seconds: 5),
        label: () => 'socket still open',
      );
      await parent.connectTo(
        NearbyPhone(
          id: 'lan-loop-baby-id',
          name: 'lan-loop',
          busy: false,
          addresses: addresses,
          port: baby.serverPort,
        ),
      );
      await _waitUntil(
        tester,
        () => parent.sessionId == session && parent.errorKey == null,
        const Duration(seconds: 30),
        label: () =>
            'resume session=${parent.sessionId} err=${parent.errorKey} ice=${parent.peer.linkState.name}',
      );
      expect(parent.sessionId, session);
      expect(parent.linkLabel, isNot('ended'));
    },
    timeout: const Timeout(Duration(minutes: 4)),
  );
}

Future<void> _waitUntil(
  WidgetTester tester,
  bool Function() ready,
  Duration timeout, {
  required String Function() label,
}) async {
  final deadline = DateTime.now().add(timeout);
  while (!ready()) {
    if (DateTime.now().isAfter(deadline)) {
      fail(label());
    }
    await tester.pump(const Duration(milliseconds: 50));
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
}

Future<num> _inbound(SpikeSession session, String kind, String key) async {
  final connection = session.peer.connection;
  expect(connection, isNotNull);
  final reports = await connection!.getStats();
  num best = 0;
  for (final report in reports) {
    if (report.type != 'inbound-rtp' && report.type != 'ssrc') continue;
    final values = report.values;
    final media = values['kind'] ?? values['mediaType'];
    if (media != kind) continue;
    final value = values[key];
    num parsed = 0;
    if (value is num) parsed = value;
    if (value is String) parsed = num.tryParse(value) ?? 0;
    if (parsed > best) best = parsed;
  }
  return best;
}
