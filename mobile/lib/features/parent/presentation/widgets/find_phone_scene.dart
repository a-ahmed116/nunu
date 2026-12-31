import 'package:flutter/material.dart';

import '../../../../core/l10n/generated/app_localizations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/display_text_scale.dart';
import '../../../../core/widgets/balanced_text.dart';
import '../../../../core/widgets/house/design.dart';
import '../../../../core/widgets/house/house_scene.dart';
import '../../../../core/widgets/house/moon_face.dart';
import '../../../../core/widgets/primary_button.dart';
import '../../../../core/widgets/scene_page.dart';
import '../../../../core/widgets/secondary_button.dart';
import 'find_house.dart';

class FindLook {
  const FindLook({
    required this.title,
    required this.subtitle,
    this.lit = true,
    this.link = HouseLink.none,
    this.mood = MoonMood.awake,
    this.searching = false,
    this.titleDirection,
    this.primaryLabel,
    this.primary,
    this.announce = false,
  });

  final String title;
  final String subtitle;
  final bool lit;
  final HouseLink link;
  final MoonMood mood;
  final bool searching;
  final TextDirection? titleDirection;
  final String? primaryLabel;
  final VoidCallback? primary;
  final bool announce;
}

class FindPhoneScene extends StatelessWidget {
  const FindPhoneScene({
    super.key,
    required this.look,
    required this.onBack,
    required this.onQr,
  });

  final FindLook look;
  final VoidCallback onBack;
  final VoidCallback? onQr;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final ink = AppColors.of(context).onGround;
    final label = look.primaryLabel;
    return ScenePage(
      onBack: onBack,
      groundTop: (scale) => designTop(context, FindHouse.height * scale),
      builder: (scale) => [
        FindHouse(
          scale: scale,
          lit: look.lit,
          link: look.link,
          mood: look.mood,
          searching: look.searching,
        ),
        SizedBox(height: 22 * scale),
        Semantics(
          liveRegion: look.announce,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: withDisplayTextScale(
              context,
              BalancedText(
                look.title,
                textAlign: TextAlign.center,
                textDirection: look.titleDirection,
                style: AppTextStyles.heading(ink, 27, height: 1.4),
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 40),
          child: BalancedText(
            look.subtitle,
            textAlign: TextAlign.center,
            style: AppTextStyles.copy(ink, 16, height: 1.6),
          ),
        ),
      ],
      actions: [
        if (label != null)
          PrimaryButton(
            label: label,
            onPressed: look.primary,
            enabled: look.primary != null,
          ),
        SecondaryButton(
          label: l10n.qrCode,
          onPressed: onQr,
          enabled: onQr != null,
        ),
      ],
    );
  }
}
