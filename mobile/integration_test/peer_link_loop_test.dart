import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:integration_test/integration_test.dart';
import 'package:nunu/core/time/clock.dart';
import 'package:nunu/features/baby/data/baby_session_repository_impl.dart';
import 'package:nunu/features/baby/data/webrtc_baby_capture.dart';
import 'package:nunu/features/baby/domain/cry_judge.dart';
import 'package:nunu/features/parent/data/parent_alerts.dart';
import 'package:nunu/features/parent/data/parent_session_repository_impl.dart';
import 'package:nunu/features/session/data/discovery_repository_impl.dart';
import 'package:nunu/features/session/data/lan_discovery.dart';
import 'package:nunu/features/session/data/session_server.dart';
import 'package:nunu/features/session/data/webrtc_peer_media.dart';
import 'package:nunu/features/session/domain/link_state.dart';
import 'package:nunu/features/session/domain/nearby_phone.dart';
import 'package:nunu_native/nunu_native.dart';
import 'package:permission_handler/permission_handler.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('two PeerLinks go live with host candidates and an open channel',
      (tester) async {
    await Permission.camera.request();
    await Permission.microphone.request();
    await Permission.notification.request();

    final addresses = await localLanAddresses();
    expect(addresses, isNotEmpty);
    expect(addresses.any((address) => address.startsWith('127.')), isFalse);

    const clock = SystemClock();
    final nativeBaby = MethodChannelNunuNative();
    final nativeParent = MethodChannelNunuNative();
    final capture = WebrtcBabyCapture();
    final babyDiscovery = DiscoveryRepositoryImpl();
    final parentDiscovery = DiscoveryRepositoryImpl();
    SessionServer? server;
    final sockets = <SessionClientHandle>[];
    final babyMedia = <WebrtcPeerMedia>[];
    final parentMedia = <WebrtcPeerMedia>[];

    final baby = BabySessionRepositoryImpl(
      clock: clock,
      native: nativeBaby,
      discovery: babyDiscovery,
      capture: capture,
      mediaFactory: ({localStream}) {
        final media = WebrtcPeerMedia(localStream: localStream, clock: clock);
        babyMedia.add(media);
        return media;
      },
      cryPlatform: CryPlatform.android,
      serverFactory: (name) {
        final created = SessionServer(deviceName: name);
        server = created;
        created.messages.listen((inbound) {
          if (!sockets.contains(inbound.client)) sockets.add(inbound.client);
        });
        return created;
      },
    );
    final parent = ParentSessionRepositoryImpl(
      clock: clock,
      native: nativeParent,
      discovery: parentDiscovery,
      mediaFactory: ({localStream}) {
        final media = WebrtcPeerMedia(clock: clock);
        parentMedia.add(media);
        return media;
      },
      alerts: _NoAlerts(),
    );

    var printing = true;
    addTearDown(() async {
      printing = false;
      await parent.end();
      await baby.end();
      await babyDiscovery.dispose();
      await parentDiscovery.dispose();
    });
    unawaited(() async {
      while (printing) {
        final media = parentMedia.isEmpty ? null : parentMedia.last;
        final frames = await _inboundCount(media == null ? null : _pc(media), 'video');
        final audio = await _inboundCount(media == null ? null : _pc(media), 'audio');
        debugPrint('frames $frames audio $audio');
        await Future<void>.delayed(const Duration(seconds: 2));
      }
    }());

    final connectStarted = DateTime.now();
    await baby.start();
    await parent.startFind();
    await parent.connect(
      NearbyPhone(
        id: baby.snapshot.babyId,
        name: 'loop',
        busy: false,
        addresses: addresses,
        port: baby.snapshot.port,
      ),
    );
    await _waitUntil(
      tester,
      () =>
          parent.snapshot.link == LinkState.live &&
          parent.connection.media?.channelOpen == true,
      const Duration(seconds: 90),
    );
    debugPrint(
      'connected in ${DateTime.now().difference(connectStarted).inMilliseconds} ms',
    );

    final framesBefore =
        await _inboundCount(_pc(parentMedia.last), 'video');
    final audioBefore =
        await _inboundCount(_pc(parentMedia.last), 'audio');
    expect(await baby.camera.swapVideo(fps: 10), isTrue);
    await Future<void>.delayed(const Duration(seconds: 2));
    expect(
      await _inboundCount(_pc(parentMedia.last), 'video'),
      greaterThan(framesBefore),
    );
    expect(
      await _inboundCount(_pc(parentMedia.last), 'audio'),
      greaterThan(audioBefore),
    );
    await Future<void>.delayed(const Duration(seconds: 3));
    final framesAfterSwap =
        await _inboundCount(_pc(parentMedia.last), 'video');
    final audioAfterSwap =
        await _inboundCount(_pc(parentMedia.last), 'audio');
    await Future<void>.delayed(const Duration(seconds: 2));
    expect(
      await _inboundCount(_pc(parentMedia.last), 'video'),
      greaterThan(framesAfterSwap),
    );
    expect(
      await _inboundCount(_pc(parentMedia.last), 'audio'),
      greaterThan(audioAfterSwap),
    );

    await _drop(sockets);
    await _waitUntil(
      tester,
      () => parent.connection.client?.isOpen != true,
      const Duration(seconds: 10),
    );
    final resumeStarted = DateTime.now();
    await _waitUntil(
      tester,
      () =>
          parent.snapshot.link == LinkState.live &&
          parent.connection.media?.channelOpen == true &&
          parent.connection.client?.isOpen == true,
      const Duration(seconds: 90),
    );
    debugPrint(
      'resumed in ${DateTime.now().difference(resumeStarted).inMilliseconds} ms',
    );
    final framesResume =
        await _inboundCount(_pc(parentMedia.last), 'video');
    await _waitFrames(tester, parentMedia.last, framesResume);

    await babyMedia.last.channel?.close();
    await _drop(sockets);
    await _waitUntil(
      tester,
      () => parent.connection.client?.isOpen != true,
      const Duration(seconds: 10),
    );
    final channelStarted = DateTime.now();
    await _waitUntil(
      tester,
      () =>
          parent.snapshot.link == LinkState.live &&
          parent.connection.media?.channelOpen == true &&
          babyMedia.last.channelOpen &&
          parent.connection.client?.isOpen == true,
      const Duration(seconds: 90),
    );
    debugPrint(
      'channel back in ${DateTime.now().difference(channelStarted).inMilliseconds} ms',
    );
    final framesChannel =
        await _inboundCount(_pc(parentMedia.last), 'video');
    await _waitFrames(tester, parentMedia.last, framesChannel);
    expect(server, isNotNull);
  });
}

class _NoAlerts implements ParentAlerts {
  @override
  Future<void> prepare() async {}

  @override
  Future<void> notify(ParentAlertKind kind, String body) async {}
}

RTCPeerConnection? _pc(WebrtcPeerMedia media) => media.connection;

Future<void> _drop(List<SessionClientHandle> sockets) async {
  for (final handle in List<SessionClientHandle>.from(sockets)) {
    try {
      await handle.socket.close();
    } catch (_) {}
  }
}

Future<void> _waitFrames(
  WidgetTester tester,
  WebrtcPeerMedia media,
  int before,
) async {
  final deadline = DateTime.now().add(const Duration(seconds: 20));
  while (DateTime.now().isBefore(deadline)) {
    if (await _inboundCount(_pc(media), 'video') > before) return;
    await tester.pump(const Duration(milliseconds: 100));
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
  fail('timeout');
}

Future<int> _inboundCount(RTCPeerConnection? pc, String kind) async {
  if (pc == null) return 0;
  final reports = await pc.getStats();
  var total = 0;
  for (final report in reports) {
    if (report.type != 'inbound-rtp') continue;
    final values = report.values;
    final media = values['kind'] ?? values['mediaType'];
    if (media != kind) continue;
    final key = kind == 'video' ? 'framesReceived' : 'packetsReceived';
    total += (values[key] as num?)?.toInt() ?? 0;
  }
  return total;
}

Future<void> _waitUntil(
  WidgetTester tester,
  bool Function() ready,
  Duration timeout,
) async {
  final deadline = DateTime.now().add(timeout);
  while (!ready()) {
    if (DateTime.now().isAfter(deadline)) {
      fail('timeout');
    }
    await tester.pump(const Duration(milliseconds: 100));
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
}
