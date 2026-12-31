import 'package:flutter/material.dart';

import '../../../../core/l10n/generated/app_localizations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/large_text.dart';
import '../../../../core/widgets/nunu_card.dart';
import '../../../../core/widgets/nunu_icons.dart';
import '../../../../core/widgets/nunu_tap.dart';
import '../../../session/domain/nearby_phone.dart';

class NearbyPhoneRow extends StatelessWidget {
  const NearbyPhoneRow({
    super.key,
    required this.phone,
    required this.onConnect,
  });

  final NearbyPhone phone;
  final VoidCallback onConnect;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final palette = AppColors.of(context);
    final ready = !phone.busy;
    final ink = ready ? palette.ink : palette.busy;
    final status = ready ? l10n.ready : l10n.busy;
    final identity = Row(
      children: [
        NunuIcon(NunuGlyph.phone, size: 26, color: ink),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                phone.name,
                textDirection: TextDirection.ltr,
                style: AppTextStyles.copy(ink, 17, weight: 600, height: 1.5),
              ),
              Text(status, style: AppTextStyles.copy(ink, 14, height: 1.5)),
            ],
          ),
        ),
      ],
    );
    final action = DecoratedBox(
      decoration: BoxDecoration(
        color: palette.primary,
        borderRadius: BorderRadius.circular(24),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 92, minHeight: 48),
        child: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Text(
              l10n.connect,
              style: AppTextStyles.copy(palette.onPrimary, 15, weight: 600),
            ),
          ),
        ),
      ),
    );
    return NunuTap(
      label: '${phone.name}. $status',
      onPressed: ready ? onConnect : null,
      enabled: ready,
      child: NunuCard(
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 80),
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(22, 12, 12, 12),
            child: context.largeText
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      identity,
                      if (ready) ...[const SizedBox(height: 8), action],
                    ],
                  )
                : Row(
                    children: [
                      Expanded(child: identity),
                      if (ready) ...[const SizedBox(width: 12), action],
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
