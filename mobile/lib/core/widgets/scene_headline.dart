import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../theme/display_text_scale.dart';
import 'always_dark.dart';
import 'balanced_text.dart';
import 'isolated_text.dart';

class SceneHeadline extends StatelessWidget {
  const SceneHeadline({
    super.key,
    required this.image,
    required this.title,
    required this.subtitle,
    this.imageOpacity = 1,
    this.titleDirection,
    this.overlay,
    this.sceneWidth = 300,
  });

  final ImageProvider image;
  final String title;
  final String subtitle;
  final double imageOpacity;
  final TextDirection? titleDirection;
  final Widget? overlay;
  final double sceneWidth;

  @override
  Widget build(BuildContext context) {
    final sceneHeight = sceneWidth * 263 / 300;
    return AlwaysDark(
      child: Builder(
        builder: (context) {
          return Column(
            children: [
              SizedBox(
                width: sceneWidth,
                height: sceneHeight,
                child: Stack(
                  fit: StackFit.expand,
                  clipBehavior: Clip.none,
                  children: [
                    Opacity(
                      opacity: imageOpacity,
                      child: Image(image: image, fit: BoxFit.contain),
                    ),
                    Align(
                      alignment: Alignment.topCenter,
                      child: SizedBox(
                        height: 40 * sceneWidth / 300,
                        width: sceneWidth,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                AppColors.groundDark,
                                AppColors.groundDark.withValues(alpha: 0),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    ?overlay,
                  ],
                ),
              ),
              const SizedBox(height: 27),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 44),
                  child: withDisplayTextScale(
                    context,
                    Directionality(
                      textDirection:
                          titleDirection ?? Directionality.of(context),
                      child: BalancedText(
                        title,
                        textAlign: TextAlign.center,
                        style: AppTextStyles.display(AppColors.inkDark),
                      ),
                    ),
                  ),
                ),
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 310),
                child: Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: BalancedText(
                    isolateLatin(subtitle),
                    textAlign: TextAlign.center,
                    style: AppTextStyles.secondary(AppColors.softDark),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
