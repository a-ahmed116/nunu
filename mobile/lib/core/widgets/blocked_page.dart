import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../theme/display_text_scale.dart';
import 'balanced_text.dart';
import 'house/design.dart';
import 'house/moon_face.dart';
import 'primary_button.dart';
import 'scene_page.dart';
import 'secondary_button.dart';

class BlockedPage extends StatelessWidget {
  const BlockedPage({
    super.key,
    required this.mood,
    required this.prop,
    required this.title,
    required this.body,
    required this.primaryLabel,
    required this.onPrimary,
    required this.secondaryLabel,
    required this.onSecondary,
    required this.onBack,
  });

  final MoonMood mood;
  final MoonProp prop;
  final String title;
  final String body;
  final String primaryLabel;
  final VoidCallback onPrimary;
  final String secondaryLabel;
  final VoidCallback onSecondary;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    return ScenePage(
      onBack: onBack,
      hillsTop: 560,
      builder: (scale) => [
        SizedBox(height: designTop(context, 214 * scale)),
        Center(
          child: MoonFace(radius: 86 * scale, mood: mood, prop: prop),
        ),
        SizedBox(height: 44 * scale),
        Semantics(
          liveRegion: true,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: withDisplayTextScale(
              context,
              BalancedText(
                title,
                textAlign: TextAlign.center,
                style: AppTextStyles.heading(palette.ink, 27, height: 1.4),
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 40),
          child: BalancedText(
            body,
            textAlign: TextAlign.center,
            style: AppTextStyles.copy(palette.ink, 16, height: 1.6),
          ),
        ),
      ],
      actions: [
        PrimaryButton(label: primaryLabel, onPressed: onPrimary),
        SecondaryButton(label: secondaryLabel, onPressed: onSecondary),
      ],
    );
  }
}
