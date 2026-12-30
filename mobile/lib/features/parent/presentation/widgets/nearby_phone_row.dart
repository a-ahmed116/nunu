import 'package:flutter/material.dart';

import '../../../../core/l10n/generated/app_localizations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/large_text.dart';
import '../../../../core/widgets/nunu_icons.dart';
import '../../../../core/widgets/nunu_tap.dart';
import '../../../session/domain/nearby_phone.dart';

class NearbyPhoneRow extends StatelessWidget {
  const NearbyPhoneRow({
    super.key,
    required this.phone,
    required this.onConnect,
    this.connecting = false,
  });

  final NearbyPhone phone;
  final VoidCallback onConnect;
  final bool connecting;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final ready = !phone.busy;
    final nameColor = ready ? AppColors.inkDark : AppColors.secondaryDark;
    final action = connecting ? l10n.connecting : l10n.connect;
    return NunuTap(
      label: '${phone.name}. ${ready ? l10n.ready : l10n.busy}',
      onPressed: ready && !connecting ? onConnect : null,
      enabled: ready && !connecting,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 80),
        child: Padding(
          padding: const EdgeInsetsDirectional.symmetric(horizontal: 16),
          child: context.largeText
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 12),
                    _identity(nameColor, ready, l10n),
                    if (ready) ...[
                      const SizedBox(height: 8),
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: _pill(action),
                      ),
                    ],
                    const SizedBox(height: 12),
                  ],
                )
              : Row(
                  children: [
                    Expanded(child: _identity(nameColor, ready, l10n)),
                    if (ready) ...[const SizedBox(width: 14), _pill(action)],
                  ],
                ),
        ),
      ),
    );
  }

  Widget _identity(Color nameColor, bool ready, AppLocalizations l10n) {
    return Row(
      children: [
        NunuIcon(NunuGlyph.phone, size: 22, color: AppColors.secondaryDark),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                phone.name,
                textDirection: TextDirection.ltr,
                style: AppTextStyles.bodyStrong(nameColor),
              ),
              Text(
                ready ? l10n.ready : l10n.busy,
                style: AppTextStyles.rowLine(AppColors.secondaryDark),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _pill(String action) {
    return Opacity(
      opacity: connecting ? 0.4 : 1,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: AppColors.cream,
          borderRadius: BorderRadius.circular(20),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 40),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: Text(
              action,
              style: AppTextStyles.pill(AppColors.inkOnCream),
            ),
          ),
        ),
      ),
    );
  }
}
