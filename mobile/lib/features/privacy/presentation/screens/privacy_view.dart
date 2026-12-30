import 'package:flutter/material.dart';
import 'package:nunu/core/l10n/generated/app_localizations.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/balanced_text.dart';
import '../../../../core/widgets/nunu_card.dart';
import '../../../../core/widgets/nunu_icons.dart';
import '../../../../core/widgets/screen_bar.dart';
import '../widgets/privacy_house.dart';

class PrivacyView extends StatelessWidget {
  const PrivacyView({super.key, required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.ink(brightness);
    final secondary = AppColors.secondary(brightness);
    final backGlyph = Directionality.of(context) == TextDirection.rtl
        ? NunuGlyph.arrowRight
        : NunuGlyph.arrowLeft;

    return Material(
      color: AppColors.ground(brightness),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 52),
            Padding(
              padding: const EdgeInsetsDirectional.symmetric(horizontal: AppSpacing.xl),
              child: ScreenBar(
                backGlyph: backGlyph,
                backLabel: l10n.back,
                title: l10n.privacy,
                titleStyle: AppTextStyles.title(ink).copyWith(height: 48 / 28),
                onBack: onBack,
              ),
            ),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsetsDirectional.symmetric(horizontal: AppSpacing.xl),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 272),
                child: NunuCard(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 24, bottom: 16),
                    child: Column(
                      children: [
                        PrivacyHouse(semanticLabel: l10n.privacyHeroLabel),
                        const SizedBox(height: 16),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
                          child: BalancedText(
                            l10n.privacyStatement,
                            textAlign: TextAlign.center,
                            style: AppTextStyles.statement(ink),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsetsDirectional.symmetric(horizontal: AppSpacing.xl),
              child: NunuCard(
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: 18,
                  vertical: 4,
                ),
                child: Column(
                  children: [
                    _PrivacyInfoRow(
                      icon: NunuGlyph.phones,
                      title: l10n.privacyLiveTitle,
                      body: l10n.privacyLiveBody,
                      secondary: secondary,
                      ink: ink,
                    ),
                    _PrivacyDivider(brightness: brightness),
                    _PrivacyInfoRow(
                      icon: NunuGlyph.person,
                      title: l10n.privacyAccountTitle,
                      body: l10n.privacyAccountBody,
                      secondary: secondary,
                      ink: ink,
                    ),
                    _PrivacyDivider(brightness: brightness),
                    _PrivacyInfoRow(
                      icon: NunuGlyph.bin,
                      title: l10n.privacyServerTitle,
                      body: l10n.privacyServerBody,
                      secondary: secondary,
                      ink: ink,
                    ),
                    _PrivacyDivider(brightness: brightness),
                    _PrivacyInfoRow(
                      icon: NunuGlyph.eye,
                      title: l10n.privacyWatchTitle,
                      body: l10n.privacyWatchBody,
                      secondary: secondary,
                      ink: ink,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 34),
          ],
        ),
      ),
    );
  }
}

class _PrivacyInfoRow extends StatelessWidget {
  const _PrivacyInfoRow({
    required this.icon,
    required this.title,
    required this.body,
    required this.secondary,
    required this.ink,
  });

  final NunuGlyph icon;
  final String title;
  final String body;
  final Color secondary;
  final Color ink;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: NunuIcon(icon, size: 22, color: secondary),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    title,
                    style: AppTextStyles.bodyStrong(ink),
                  ),
                  BalancedText(
                    body,
                    style: AppTextStyles.rowLine(secondary),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PrivacyDivider extends StatelessWidget {
  const _PrivacyDivider({required this.brightness});

  final Brightness brightness;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 1,
      child: ColoredBox(color: AppColors.hairline(brightness)),
    );
  }
}