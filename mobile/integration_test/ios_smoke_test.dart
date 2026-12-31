import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:integration_test/integration_test.dart';
import 'package:nunu/app.dart';
import 'package:nunu/core/di/injection.dart';
import 'package:nunu/features/role/presentation/screens/role_view.dart';
import 'package:nunu/features/settings/domain/app_settings.dart';
import 'package:nunu/features/settings/presentation/bloc/settings_cubit.dart';
import 'package:nunu/features/session/data/lan_discovery.dart';
import 'package:nunu/features/session/data/session_client.dart';
import 'package:nunu/features/session/data/session_server.dart';
import 'package:nunu/features/session/domain/session_message.dart';
import 'package:nunu/features/session/domain/sdp_hosts.dart';
import 'package:nunu_native/nunu_native.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'iPhone simulator starts the app and the LAN path',
    (tester) async {
      await configureDependencies();
      await tester.pumpWidget(const NunuApp());
      await tester.pump();
      final semantics = tester.ensureSemantics();
      addTearDown(semantics.dispose);
      expect(find.byType(NunuApp), findsOneWidget);
      await _waitUntil(
        tester,
        () =>
            find.text('Where will this phone be?').evaluate().isNotEmpty ||
            find.text('أين سيكون هذا الهاتف؟').evaluate().isNotEmpty,
        const Duration(seconds: 8),
        label: () => 'choose-phone screen did not appear',
      );
      expect(find.byType(RoleView), findsOneWidget);
      if (find.text('Where will this phone be?').evaluate().isNotEmpty) {
        expect(find.bySemanticsLabel('Nunu'), findsOneWidget);
        expect(find.text('Baby phone'), findsOneWidget);
        expect(find.text('Put it by the cot'), findsOneWidget);
        expect(find.text('Parent phone'), findsOneWidget);
        expect(find.text('See and hear your baby'), findsOneWidget);
        await tester.tap(find.text('العربية'));
        await tester.pump();
        await _waitUntil(
          tester,
          () => find.text('أين سيكون هذا الهاتف؟').evaluate().isNotEmpty,
          const Duration(seconds: 5),
          label: () => 'Arabic choose-phone screen did not appear',
        );
      }
      expect(find.bySemanticsLabel('نونو'), findsOneWidget);
      expect(find.text('أين سيكون هذا الهاتف؟'), findsOneWidget);
      expect(find.text('هاتف الطفل'), findsOneWidget);
      expect(find.text('ضعه بجانب السرير'), findsOneWidget);
      expect(find.text('هاتف الوالدين'), findsOneWidget);
      expect(find.text('شاهد واسمع طفلك'), findsOneWidget);
      await getIt<SettingsCubit>().setLanguage(LanguageChoice.system);
      await tester.pump();

      final native = getIt<NunuNative>();
      await native.isPipSupported();

      BatteryChanged? battery;
      final batterySub = native.events.listen((event) {
        if (event is BatteryChanged) battery = event;
      });
      await native.watchBattery(true);
      await _waitUntil(
        tester,
        () => battery != null,
        const Duration(seconds: 5),
        label: () => 'no battery event',
      );
      expect(battery!.level == null || battery!.level! >= 0, isTrue);
      await batterySub.cancel();
      await native.watchBattery(false);

      await native.play(NunuSound.chime);
      await native.play(NunuSound.battery);
      await native.setKeepScreenOn(true);
      await native.setKeepScreenOn(false);

      expect(await native.setNightExposure(true), isFalse);
      try {
        await native.startAnalysis(
          videoTrackId: 'missing-video',
          audioTrackId: 'missing-audio',
        );
        fail('startAnalysis with unknown ids should fail');
      } on PlatformException catch (error) {
        expect(error.code, 'no_track');
      }
      await native.stopAnalysis();

      final addresses = await localLanAddresses();
      expect(addresses, isNotEmpty, reason: 'no LAN address: $addresses');
      expect(addresses.any((address) => address.startsWith('127.')), isFalse);

      final server = SessionServer();
      final client = SessionClient();
      addTearDown(() async {
        await client.close();
        await server.stop();
      });
      await server.start();
      expect(server.port, greaterThan(0));

      final welcome = Completer<WelcomeMessage>();
      final hello = Completer<HelloMessage>();
      final clientSub = client.messages.listen((message) {
        if (message is WelcomeMessage && !welcome.isCompleted) {
          welcome.complete(message);
        }
      });
      final serverSub = server.messages.listen((inbound) {
        final message = inbound.message;
        if (message is HelloMessage && !hello.isCompleted) {
          hello.complete(message);
        }
      });
      addTearDown(() async {
        await clientSub.cancel();
        await serverSub.cancel();
      });

      await client.connect(host: addresses.first, port: server.port);
      client.send(
        const SessionMessage.hello(
          v: 1,
          parentId: 'ios-smoke-parent',
          session: null,
        ),
      );
      final helloMessage = await hello.future.timeout(const Duration(seconds: 8));
      final welcomeMessage =
          await welcome.future.timeout(const Duration(seconds: 8));
      expect(helloMessage.parentId, 'ios-smoke-parent');
      expect(welcomeMessage.session, isNotEmpty);

      final left = await createPeerConnection({
        'iceServers': <Map<String, Object>>[],
        'sdpSemantics': 'unified-plan',
      });
      final right = await createPeerConnection({
        'iceServers': <Map<String, Object>>[],
        'sdpSemantics': 'unified-plan',
      });
      addTearDown(() async {
        await left.close();
        await right.close();
      });

      final leftLive = Completer<void>();
      final rightLive = Completer<void>();
      left.onIceConnectionState = (state) {
        if (_iceLive(state) && !leftLive.isCompleted) leftLive.complete();
      };
      right.onIceConnectionState = (state) {
        if (_iceLive(state) && !rightLive.isCompleted) rightLive.complete();
      };
      right.onDataChannel = (_) {};

      await left.createDataChannel(
        'ctl',
        RTCDataChannelInit()..ordered = true,
      );
      final offer = await left.createOffer();
      await left.setLocalDescription(offer);
      final offerSdp = await _localSdp(left);
      await right.setRemoteDescription(
        RTCSessionDescription(keepHostCandidates(offerSdp), 'offer'),
      );
      final answer = await right.createAnswer();
      await right.setLocalDescription(answer);
      final answerSdp = await _localSdp(right);
      await left.setRemoteDescription(
        RTCSessionDescription(keepHostCandidates(answerSdp), 'answer'),
      );

      await leftLive.future.timeout(const Duration(seconds: 20));
      await rightLive.future.timeout(const Duration(seconds: 20));

      final leftTypes = candidateTypesIn(offerSdp);
      final rightTypes = candidateTypesIn(answerSdp);
      expect(leftTypes, isNotEmpty);
      expect(rightTypes, isNotEmpty);
      expect(leftTypes, everyElement('host'));
      expect(rightTypes, everyElement('host'));
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );
}

bool _iceLive(RTCIceConnectionState? state) {
  return state == RTCIceConnectionState.RTCIceConnectionStateConnected ||
      state == RTCIceConnectionState.RTCIceConnectionStateCompleted;
}

Future<String> _localSdp(RTCPeerConnection pc) async {
  final deadline = DateTime.now().add(const Duration(seconds: 8));
  while (DateTime.now().isBefore(deadline)) {
    if (pc.iceGatheringState ==
        RTCIceGatheringState.RTCIceGatheringStateComplete) {
      break;
    }
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
  final sdp = (await pc.getLocalDescription())?.sdp;
  expect(sdp, isNotNull);
  return sdp!;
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
