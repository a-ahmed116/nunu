import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:integration_test/integration_test.dart';
import 'package:nunu/core/time/clock.dart';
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

    final stream = await navigator.mediaDevices.getUserMedia({
      'audio': {
        'echoCancellation': false,
        'noiseSuppression': false,
        'autoGainControl': true,
      },
      'video': {
        'facingMode': 'environment',
        'width': 1280,
        'height': 720,
        'frameRate': 24,
      },
    });

    final server = SessionServer(
      addressCheck: isAllowedRemote,
      deviceName: 'loop',
    );
    await server.start();
    final client = SessionClient();
    final babyMedia = WebrtcPeerMedia(localStream: stream);
    final parentMedia = WebrtcPeerMedia();
    const clock = SystemClock();
    late PeerLink babyLink;
    late PeerLink parentLink;
    SessionClientHandle? babyHandle;

    addTearDown(() async {
      await parentLink.close();
      await babyLink.close();
      await client.close();
      await server.stop();
      for (final track in stream.getTracks()) {
        await track.stop();
      }
      await stream.dispose();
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
        await babyLink.start();
      } else if (message is AnswerMessage) {
        await babyLink.handleAnswer(message.sdp);
      }
    });
    addTearDown(serverSub.cancel);

    await client.connect(host: host, port: server.port);
    final clientSub = client.messages.listen((message) async {
      if (message is WelcomeMessage) {
        await parentLink.start();
      } else if (message is OfferMessage) {
        await parentLink.handleOffer(message.sdp);
      }
    });
    addTearDown(clientSub.cancel);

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
      const Duration(seconds: 20),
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
  });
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
