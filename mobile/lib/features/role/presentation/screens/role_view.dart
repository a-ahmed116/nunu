import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/l10n/generated/app_localizations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/display_text_scale.dart';
import '../../../../core/theme/large_text.dart';
import '../../../../core/widgets/balanced_text.dart';
import '../../../../core/widgets/house/design.dart';
import '../../../../core/widgets/nunu_icons.dart';
import '../../../../core/widgets/pill_button.dart';
import '../../../../core/widgets/round_icon_button.dart';
import '../widgets/role_house.dart';

class RoleView extends StatelessWidget {
  const RoleView({
    super.key,
    required this.onParent,
    required this.onBaby,
    required this.onLanguage,
    required this.onSettings,
  });

  final VoidCallback onParent;
  final VoidCallback onBaby;
  final VoidCallback onLanguage;
  final VoidCallback onSettings;

  static const double _headerHeight = 109;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final palette = AppColors.of(context);
    return Material(
      color: palette.sky,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final top = designTop(context, 56);
          final widthScale = constraints.maxWidth / designWidth;
          final room = constraints.maxHeight - top - _headerHeight;
          final scale = math.min(
            widthScale,
            math.max(room / RoleHouse.height, widthScale * 0.85),
          );
          return SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: EdgeInsets.fromLTRB(24, top, 24, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                l10n.appName,
                                style: AppTextStyles.heading(
                                  palette.ink,
                                  34,
                                  height: 1.3,
                                ),
                              ),
                            ),
                            SizedBox(
                              width: context.largeText ? null : 102,
                              child: PillButton(
                                label: l10n.languageName,
                                onPressed: onLanguage,
                                fill: palette.pill,
                                ink: palette.ink,
                                height: 48,
                                size: 16,
                                weight: 500,
                              ),
                            ),
                            const SizedBox(width: 10),
                            RoundIconButton(
                              glyph: NunuGlyph.settings,
                              semanticLabel: l10n.settings,
                              onPressed: onSettings,
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        withDisplayTextScale(
                          context,
                          BalancedText(
                            l10n.roleTitle,
                            style: AppTextStyles.heading(
                              palette.ink,
                              26,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (context.largeText)
                    RoleChoices(onParent: onParent, onBaby: onBaby)
                  else
                    RoleHouse(
                      scale: scale,
                      onParent: onParent,
                      onBaby: onBaby,
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
