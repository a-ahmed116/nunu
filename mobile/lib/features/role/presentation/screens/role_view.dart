import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:nunu/core/l10n/generated/app_localizations.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/display_text_scale.dart';
import '../../../../core/theme/large_text.dart';
import '../../../../core/widgets/balanced_text.dart';
import '../../../../core/widgets/nunu_mark.dart';
import '../../../../core/widgets/nunu_icons.dart';
import '../../../../core/widgets/nunu_tap.dart';
import '../../../../core/widgets/round_icon_button.dart';
import '../widgets/role_card.dart';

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

  static const double _cardGap = 16;
  static const double _bottomMin = 16;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.ink(brightness);
    final isEnglish = Localizations.localeOf(context).languageCode == 'en';
    final titleMaxWidth = isEnglish ? 270.0 : 290.0;
    final isLight = brightness == Brightness.light;
    final parentArt = isLight
        ? 'assets/images/role-parent-light.png'
        : 'assets/images/role-parent.png';
    final babyArt = isLight
        ? 'assets/images/role-baby-light.png'
        : 'assets/images/role-baby.png';

    return Material(
      color: AppColors.ground(brightness),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final totalHeight = constraints.maxHeight;
          final scale = MediaQuery.textScalerOf(context).scale(1);
          final topInset = MediaQuery.paddingOf(context).top + 9;
          final bottomInset = math.max(
            MediaQuery.paddingOf(context).bottom,
            _bottomMin,
          );
          final cardsTop = topInset + 48 + 16 + 80 + 16;
          final remaining = totalHeight - cardsTop - bottomInset;
          const fixedCardHeight = 284.0;
          final minCard = 120.0 + 72.0 * scale;
          final largeText = context.largeText;
          final shared =
              !largeText &&
              (totalHeight < 700 || remaining < fixedCardHeight * 2 + _cardGap);
          var cardHeight = largeText
              ? 0.0
              : shared
              ? math.max(minCard, (remaining - _cardGap) / 2)
              : fixedCardHeight;
          final cardsBlock = cardHeight * 2 + _cardGap;
          final needsScroll =
              largeText ||
              totalHeight < 700 ||
              cardsTop + cardsBlock + bottomInset > totalHeight + 0.5;

          final cards = Padding(
            padding: EdgeInsetsDirectional.fromSTEB(
              AppSpacing.xl,
              0,
              AppSpacing.xl,
              bottomInset,
            ),
            child: Column(
              children: [
                RoleCard(
                  height: largeText ? null : cardHeight,
                  title: l10n.parentPhone,
                  subtitle: l10n.parentPhoneLine,
                  assetPath: parentArt,
                  semanticLabel: l10n.parentPhone,
                  onPressed: onParent,
                ),
                const SizedBox(height: _cardGap),
                RoleCard(
                  height: largeText ? null : cardHeight,
                  title: l10n.babyPhone,
                  subtitle: l10n.babyPhoneLine,
                  assetPath: babyArt,
                  semanticLabel: l10n.babyPhone,
                  onPressed: onBaby,
                ),
              ],
            ),
          );

          final header = <Widget>[
            SizedBox(height: topInset),
            Padding(
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: AppSpacing.xl,
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: AppSpacing.minTouch,
                ),
                child: Row(
                  children: [
                    NunuMark(height: 36, semanticLabel: l10n.appName),
                    const Spacer(),
                    _LanguagePill(
                      label: l10n.languageName,
                      onPressed: onLanguage,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    RoundIconButton(
                      glyph: NunuGlyph.settings,
                      semanticLabel: l10n.settings,
                      onPressed: onSettings,
                      style: RoundIconStyle.card,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: AppSpacing.xl,
              ),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: context.largeText
                        ? constraints.maxWidth - 48
                        : titleMaxWidth,
                    minHeight: 80,
                  ),
                  child: withDisplayTextScale(
                    context,
                    BalancedText(
                      l10n.roleTitle,
                      style: AppTextStyles.title(ink),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
          ];

          if (needsScroll) {
            return SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [...header, cards],
              ),
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ...header,
              Expanded(child: cards),
            ],
          );
        },
      ),
    );
  }
}

class _LanguagePill extends StatelessWidget {
  const _LanguagePill({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return NunuTap(
      label: label,
      onPressed: onPressed,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppSpacing.minTouch),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppColors.card(brightness),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: AppColors.hairline(brightness)),
          ),
          child: Text(
            label,
            style: AppTextStyles.label(AppColors.ink(brightness)),
          ),
        ),
      ),
    );
  }
}
