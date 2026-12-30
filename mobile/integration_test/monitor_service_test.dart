import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:nunu/app.dart';
import 'package:nunu/core/di/injection.dart';
import 'package:nunu_native/nunu_native.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'start and stop the monitor service without killing the app',
    (tester) async {
      await configureDependencies();
      await tester.pumpWidget(const NunuApp());
      await tester.pump();

      final native = getIt<NunuNative>();
      for (var i = 0; i < 20; i++) {
        await native.startService(
          role: MonitorRole.parent,
          title: 'Nunu is monitoring',
        );
        await native.stopService();
      }
      await native.startService(
        role: MonitorRole.parent,
        title: 'Nunu is monitoring',
      );
      await native.stopService();
      await native.startService(
        role: MonitorRole.parent,
        title: 'Nunu is monitoring',
      );
      await tester.pump(const Duration(seconds: 8));
      expect(find.byType(NunuApp), findsOneWidget);
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
