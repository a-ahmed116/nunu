import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:integration_test/integration_test.dart';
import 'package:nunu/core/time/clock.dart';
import 'package:nunu/features/baby/data/webrtc_baby_capture.dart';
import 'package:nunu/features/session/data/lan_discovery.dart';
import 'package:nunu/features/session/data/session_client.dart';
import 'package:nunu/features/session/data/session_server.dart';
import 'package:nunu/features/session/data/webrtc_peer_media.dart';
import 'package:nunu/features/session/domain/lan_address.dart';
import 'package:nunu/features/session/domain/link_state.dart';
import 'package:nunu/features/session/domain/peer_link.dart';
import 'package:nunu/features/session/domain/sdp_hosts.dart';
import 'package:nunu/features/session/domain/session_message.dart';
import 'package:permission_handler/permission_handler.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('two PeerLinks go live with host candidates and an open channel',
      (tester) async {
    await Permission.camera.request();
    await Permission.microphone.request();

    final addresses = await localLanAddresses();
    expect(addresses, isNotEmpty);
    expect(addresses.any((address) => address.startsWith('127.')), isFalse);
    final host = addresses.first;

    final capture = WebrtcBabyCapture();
    final opened = await capture.open();
    final stream = opened.stream;
    expect(stream, isA<MediaStream>());

    final server = SessionServer(
      addressCheck: isAllowedRemote,
      deviceName: 'loop',
    );
    await server.start();
    final client = SessionClient();
    final babyMedia = WebrtcPeerMedia(localStream: stream as MediaStream);
    final parentMedia = WebrtcPeerMedia();
    const clock = SystemClock();
    late PeerLink babyLink;
    late PeerLink parentLink;
    SessionClientHandle? babyHandle;
    String? session;
    var babyStarted = false;
    var parentStarted = false;

    addTearDown(() async {
      await parentLink.close();
      await babyLink.close();
      await client.close();
      await server.stop();
      await capture.close();
    });

    babyLink = PeerLink(
      media: babyMedia,
      clock: clock,
      baby: true,
      onOffer: (sdp, restart) {
        final handle = babyHandle;
        if (handle == null) return;
        server.send(
          handle,
          SessionMessage.offer(sdp: sdp, restart: restart),
        );
      },
    );
    parentLink = PeerLink(
      media: parentMedia,
      clock: clock,
      baby: false,
      onAnswer: (sdp) {
        client.send(SessionMessage.answer(sdp: sdp));
      },
    );

    final serverSub = server.messages.listen((inbound) async {
      babyHandle = inbound.client;
      final message = inbound.message;
      if (message is HelloMessage) {
        if (!babyStarted) {
          babyStarted = true;
          await babyLink.start();
        }
      } else if (message is AnswerMessage) {
        await babyLink.handleAnswer(message.sdp);
      }
    });
    addTearDown(serverSub.cancel);

    Future<void> listenClient() async {
      await client.connect(host: host, port: server.port);
    }

    final clientSub = client.messages.listen((message) async {
      if (message is WelcomeMessage) {
        session = message.session;
        if (!parentStarted) {
          parentStarted = true;
          await parentLink.start();
        }
      } else if (message is OfferMessage) {
        await parentLink.handleOffer(message.sdp);
      }
    });
    addTearDown(clientSub.cancel);

    final connectStarted = DateTime.now();
    await listenClient();
    client.send(
      const SessionMessage.hello(
        v: 1,
        parentId: 'loop-parent-id-01',
        session: null,
      ),
    );

    await _waitUntil(
      tester,
      () =>
          babyLink.state == LinkState.live &&
          parentLink.state == LinkState.live &&
          babyMedia.channelOpen &&
          parentMedia.channelOpen,
      const Duration(seconds: 90),
    );
    debugPrint(
      'connected in ${DateTime.now().difference(connectStarted).inMilliseconds} ms',
    );

    final babySdp = (await babyMedia.connection?.getLocalDescription())?.sdp;
    final parentSdp = (await parentMedia.connection?.getLocalDescription())?.sdp;
    expect(babySdp, isNotNull);
    expect(parentSdp, isNotNull);
    expect(candidateTypesIn(babySdp!), isNotEmpty);
    expect(candidateTypesIn(parentSdp!), isNotEmpty);
    expect(candidateTypesIn(babySdp), everyElement('host'));
    expect(candidateTypesIn(parentSdp), everyElement('host'));
    expect(babyMedia.channelOpen, isTrue);
    expect(parentMedia.channelOpen, isTrue);

    final framesBefore = await _inboundCount(parentMedia.connection, 'video');
    final audioBefore = await _inboundCount(parentMedia.connection, 'audio');
    final swapped = await capture.swapVideo(fps: 10);
    final videoTrack = swapped.videoTrack;
    final sendStream = swapped.stream;
    expect(videoTrack, isA<MediaStreamTrack>());
    expect(sendStream, isA<MediaStream>());
    await babyMedia.replaceVideoTrack(videoTrack!, sendStream!);
    await capture.stopReplacedVideo();
    await _waitUntil(
      tester,
      () => babyLink.state == LinkState.live && parentLink.state == LinkState.live,
      const Duration(seconds: 20),
    );
    await Future<void>.delayed(const Duration(seconds: 2));
    final framesAfter = await _inboundCount(parentMedia.connection, 'video');
    final audioAfter = await _inboundCount(parentMedia.connection, 'audio');
    expect(framesAfter, greaterThan(framesBefore));
    expect(audioAfter, greaterThan(audioBefore));
    expect(parentMedia.remoteStream, isNotNull);
    expect(
      (parentMedia.remoteStream as MediaStream).getAudioTracks(),
      isNotEmpty,
    );

    final closed = client.closed.first;
    await server.dropSockets();
    await closed.timeout(const Duration(seconds: 10));
    final resumeStarted = DateTime.now();
    await listenClient();
    client.send(
      SessionMessage.hello(
        v: 1,
        parentId: 'loop-parent-id-01',
        session: session,
      ),
    );
    await _waitUntil(
      tester,
      () =>
          babyLink.state == LinkState.live &&
          parentLink.state == LinkState.live &&
          babyMedia.channelOpen &&
          parentMedia.channelOpen &&
          client.isOpen,
      const Duration(seconds: 90),
    );
    debugPrint(
      'resumed in ${DateTime.now().difference(resumeStarted).inMilliseconds} ms',
    );
    final framesResume = await _inboundCount(parentMedia.connection, 'video');
    await Future<void>.delayed(const Duration(seconds: 2));
    expect(
      await _inboundCount(parentMedia.connection, 'video'),
      greaterThan(framesResume),
    );
  });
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
