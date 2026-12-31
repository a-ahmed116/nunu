import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/l10n/generated/app_localizations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/display_text_scale.dart';
import '../../../../core/theme/large_text.dart';
import '../../../../core/widgets/balanced_text.dart';
import '../../../../core/widgets/house/design.dart';
import '../../../../core/widgets/house/ground_below.dart';
import '../../../../core/widgets/house/house_backdrop.dart';
import '../../../../core/widgets/house/house_scene.dart';
import '../../../../core/widgets/nunu_card.dart';
import '../../../../core/widgets/nunu_icons.dart';
import '../../../../core/widgets/screen_bar.dart';
import '../widgets/privacy_point.dart';

class PrivacyView extends StatelessWidget {
  const PrivacyView({super.key, required this.onBack});

  final VoidCallback onBack;

  static const double _sceneHeight = 414;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final palette = AppColors.of(context);
    final bar = Padding(
      padding: EdgeInsets.fromLTRB(24, designTop(context, 56), 24, 0),
      child: ScreenBar(backLabel: l10n.back, title: l10n.privacy, onBack: onBack),
    );
    final points = [
      (NunuGlyph.phone, l10n.privacyLiveTitle, l10n.privacyLiveBody),
      (NunuGlyph.person, l10n.privacyAccountTitle, l10n.privacyAccountBody),
      (NunuGlyph.bin, l10n.privacyServerTitle, l10n.privacyServerBody),
      (NunuGlyph.eye, l10n.privacyWatchTitle, l10n.privacyWatchBody),
    ];
    return Material(
      color: palette.sky,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final scale = math.min(1.0, constraints.maxWidth / designWidth);
          final large = context.largeText;
          return SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: GroundBelow(
                top: large ? 0 : designTop(context, _sceneHeight * scale),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (large)
                      ColoredBox(color: palette.sky, child: bar)
                    else
                      Stack(
                        children: [
                          HouseBackdrop(
                            scale: scale,
                            height: _sceneHeight,
                            hillsTop: 380,
                            origin: const Offset(108, 28),
                            houseScale: 0.475,
                            link: HouseLink.ok,
                          ),
                          bar,
                        ],
                      ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: withDisplayTextScale(
                        context,
                        BalancedText(
                          l10n.privacyStatement,
                          textAlign: TextAlign.center,
                          style: AppTextStyles.heading(
                            palette.onGround,
                            22,
                            height: 1.5,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 13),
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        24,
                        0,
                        24,
                        24 + bottomExtra(context),
                      ),
                      child: NunuCard(
                        radius: 28,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 18,
                        ),
                        child: Column(
                          children: [
                            for (var i = 0; i < points.length; i++) ...[
                              if (i > 0) const SizedBox(height: 13),
                              PrivacyPoint(
                                icon: points[i].$1,
                                title: points[i].$2,
                                body: points[i].$3,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
