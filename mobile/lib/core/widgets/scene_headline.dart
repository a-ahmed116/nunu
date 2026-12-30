import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import 'always_dark.dart';

class SceneHeadline extends StatelessWidget {
  const SceneHeadline({
    super.key,
    required this.image,
    required this.title,
    required this.subtitle,
    this.imageOpacity = 1,
    this.titleDirection,
  });

  final ImageProvider image;
  final String title;
  final String subtitle;
  final double imageOpacity;
  final TextDirection? titleDirection;

  @override
  Widget build(BuildContext context) {
    return AlwaysDark(
      child: Builder(
        builder: (context) {
          return Column(
            children: [
              SizedBox(
                width: 300,
                height: 263,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Opacity(
                      opacity: imageOpacity,
                      child: Image(image: image, fit: BoxFit.contain),
                    ),
                    const Align(
                      alignment: Alignment.topCenter,
                      child: SizedBox(
                        height: 40,
                        width: 300,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                AppColors.groundDark,
                                AppColors.transparent,
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 27),
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 44),
                child: Text(
                  title,
                  textAlign: TextAlign.center,
                  textDirection: titleDirection,
                  style: AppTextStyles.display(AppColors.inkDark),
                ),
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 310),
                child: Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text(
                    subtitle,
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
