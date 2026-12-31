import 'package:flutter/material.dart';

import '../../../../core/l10n/generated/app_localizations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/house/design.dart';
import '../../../../core/widgets/house/hills_background.dart';
import '../../../../core/widgets/house/house_scene.dart';
import '../../../../core/widgets/house/moon_face.dart';
import '../../../../core/widgets/house/stars.dart';
import '../../../../core/widgets/nunu_tap.dart';

class RoleHouse extends StatelessWidget {
  const RoleHouse({
    super.key,
    required this.scale,
    required this.onParent,
    required this.onBaby,
  });

  final double scale;
  final VoidCallback onParent;
  final VoidCallback onBaby;

  static const double _top = 176;
  static const double _hillsTop = 742;
  static const double height = designHeight - _top;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final extra = bottomExtra(context);
    return SizedBox(
      height: height * scale + extra,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final side = (constraints.maxWidth - designWidth * scale) / 2;
          Widget room(double y, String title, String line, VoidCallback tap) {
            return Positioned(
              left: side + 48 * scale,
              width: 294 * scale,
              top: (y - _top) * scale,
              height: 230 * scale,
              child: _Room(
                title: title,
                line: line,
                inset: 18 * scale,
                onPressed: tap,
              ),
            );
          }

          return Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: side,
                top: -_top * scale,
                width: designWidth * scale,
                height: designHeight * scale,
                child: Stars(scale: scale),
              ),
              Positioned(
                left: 0,
                right: 0,
                top: (_hillsTop - hillsHeadroom - _top) * scale,
                bottom: 0,
                child: HillsBackground(scale: scale, role: true),
              ),
              PositionedDirectional(
                start: side + 32 * scale,
                top: (186 - _top) * scale,
                child: MoonFace(radius: 26 * scale),
              ),
              Positioned(
                left: side + houseBounds.left * scale,
                top: (houseBounds.top - _top) * scale,
                child: HouseScene(scale: scale),
              ),
              room(278, l10n.babyPhone, l10n.babyPhoneLine, onBaby),
              room(522, l10n.parentPhone, l10n.parentPhoneLine, onParent),
            ],
          );
        },
      ),
    );
  }
}

class RoleChoices extends StatelessWidget {
  const RoleChoices({super.key, required this.onParent, required this.onBaby});

  final VoidCallback onParent;
  final VoidCallback onBaby;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final palette = AppColors.of(context);
    Widget choice(Color color, String title, String line, VoidCallback tap) {
      return DecoratedBox(
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(18),
        ),
        child: _Room(title: title, line: line, inset: 18, onPressed: tap),
      );
    }

    return Padding(
      padding: EdgeInsets.fromLTRB(24, 24, 24, 24 + bottomExtra(context)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          choice(palette.baby, l10n.babyPhone, l10n.babyPhoneLine, onBaby),
          const SizedBox(height: 16),
          choice(
            palette.parent,
            l10n.parentPhone,
            l10n.parentPhoneLine,
            onParent,
          ),
        ],
      ),
    );
  }
}

class _Room extends StatelessWidget {
  const _Room({
    required this.title,
    required this.line,
    required this.inset,
    required this.onPressed,
  });

  final String title;
  final String line;
  final double inset;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return NunuTap(
      label: '$title. $line',
      onPressed: onPressed,
      child: Padding(
        padding: EdgeInsets.fromLTRB(inset, 12, inset, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              title,
              style: AppTextStyles.heading(AppColors.ink, 23, height: 1.4),
            ),
            const SizedBox(height: 1),
            Text(line, style: AppTextStyles.copy(AppColors.ink, 14, height: 1.5)),
          ],
        ),
      ),
    );
  }
}
