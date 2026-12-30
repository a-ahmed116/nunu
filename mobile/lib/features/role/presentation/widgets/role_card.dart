import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/large_text.dart';
import '../../../../core/widgets/balanced_text.dart';
import '../../../../core/widgets/nunu_icons.dart';
import '../../../../core/widgets/nunu_tap.dart';
import '../../../../core/widgets/round_icon_button.dart';

class RoleCard extends StatelessWidget {
  const RoleCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.assetPath,
    required this.semanticLabel,
    required this.onPressed,
    this.height = 284,
  });

  final String title;
  final String subtitle;
  final String assetPath;
  final String semanticLabel;
  final VoidCallback onPressed;
  final double? height;

  static const double _artWidth = 267;
  static const double _artHeight = 234;
  static const double _artTop = -16;
  static const double _blendTop = 196;
  static const double _blendFade = 22;
  static const double _textBand = 88;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final ground = AppColors.ground(brightness);
    final ink = AppColors.ink(brightness);
    final large = context.largeText;
    final cardHeight = height ?? 284;
    final short = !large && cardHeight < 284;
    final blendTop = short ? math.max(0.0, cardHeight - _textBand) : _blendTop;
    final artHeight = large
        ? 168.0
        : short
        ? math.max(48.0, cardHeight - _textBand)
        : _artHeight;
    final artWidth = large || short ? double.infinity : _artWidth;
    final artTop = large || short ? 0.0 : _artTop;
    final shortBlend = short ? math.max(0.0, artHeight - _blendFade) : blendTop;

    final chevron = SizedBox(
      width: 44,
      height: 44,
      child: OverflowBox(
        maxWidth: AppSpacing.minTouch,
        maxHeight: AppSpacing.minTouch,
        child: RoundIconButton(
          glyph: NunuGlyph.chevronForward,
          semanticLabel: semanticLabel,
          onPressed: onPressed,
          size: 44,
          iconSize: 22,
          style: RoundIconStyle.filled,
        ),
      ),
    );
    final text = Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 20, 14),
      child: large
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(title, style: AppTextStyles.headline(ink)),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    chevron,
                  ],
                ),
                BalancedText(subtitle, style: AppTextStyles.labelRegular(ink)),
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(title, style: AppTextStyles.headline(ink)),
                      Text(
                        subtitle,
                        maxLines: 1,
                        softWrap: false,
                        style: AppTextStyles.labelRegular(ink),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                chevron,
              ],
            ),
    );

    final art = Image.asset(
      assetPath,
      fit: short || large ? BoxFit.contain : BoxFit.cover,
      alignment: Alignment.center,
    );

    final body = large
        ? Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(height: artHeight, width: double.infinity, child: art),
              const SizedBox(height: 12),
              text,
            ],
          )
        : Stack(
            clipBehavior: Clip.hardEdge,
            children: [
              Positioned(
                left: 0,
                right: 0,
                top: artTop,
                height: artHeight,
                child: artWidth.isFinite
                    ? Center(
                        child: SizedBox(
                          width: artWidth,
                          height: artHeight,
                          child: art,
                        ),
                      )
                    : art,
              ),
              Positioned(
                left: 0,
                right: 0,
                top: shortBlend,
                bottom: 0,
                child: Column(
                  children: [
                    SizedBox(
                      height: _blendFade,
                      width: double.infinity,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [ground.withValues(alpha: 0), ground],
                          ),
                        ),
                      ),
                    ),
                    Expanded(child: ColoredBox(color: ground)),
                  ],
                ),
              ),
              Positioned(left: 0, right: 0, bottom: 0, child: text),
            ],
          );

    return NunuTap(
      label: '$title. $subtitle',
      onPressed: onPressed,
      child: SizedBox(
        height: large ? null : cardHeight,
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: ground,
            borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
          ),
          foregroundDecoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
            border: Border.all(color: AppColors.roleBorder(brightness)),
          ),
          child: body,
        ),
      ),
    );
  }
}
