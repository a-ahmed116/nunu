import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/diagnostics/diagnostics_log.dart';
import '../../../core/di/injection.dart';
import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/page_overlay.dart';
import '../../spike/spike_session.dart';

class DiagnosticsScreen extends StatelessWidget {
  const DiagnosticsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (!DiagnosticsLog.enabled) {
      return const SizedBox.shrink();
    }
    final session = getIt<SpikeSession>();
    return PageOverlay(
      darkGround: true,
      child: Scaffold(
      backgroundColor: AppColors.groundDark,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsetsDirectional.all(AppSpacing.lg),
          child: ValueListenableBuilder<int>(
            valueListenable: DiagnosticsLog.revision,
            builder: (context, _, _) {
              return ListenableBuilder(
                listenable: session,
                builder: (context, _) {
                  final text = [
                    '${l10n.linkState}: ${session.linkLabel}',
                    '${l10n.candidateTypes}: ${session.candidateLabel}',
                    '${l10n.pipState}: ${session.inWindow}',
                    DiagnosticsLog.dump(),
                  ].join('\n');
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        l10n.diagnosticsTitle,
                        style: Theme.of(context).textTheme.headlineMedium,
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      Expanded(
                        child: SingleChildScrollView(
                          child: Text(
                            text,
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () async {
                          await Clipboard.setData(
                            ClipboardData(text: DiagnosticsLog.dump()),
                          );
                        },
                        child: Text(l10n.diagnosticsCopy),
                      ),
                    ],
                  );
                },
              );
            },
          ),
        ),
      ),
      ),
    );
  }
}
