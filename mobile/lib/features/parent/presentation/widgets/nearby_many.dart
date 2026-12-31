import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../../../../core/l10n/generated/app_localizations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/display_text_scale.dart';
import '../../../../core/theme/large_text.dart';
import '../../../../core/widgets/house/design.dart';
import '../../../../core/widgets/house/ground_below.dart';
import '../../../../core/widgets/page_back_button.dart';
import '../../../../core/widgets/page_overlay.dart';
import '../../../../core/widgets/scene_page.dart';
import '../../../../core/widgets/secondary_button.dart';
import '../../../session/domain/nearby_phone.dart';
import 'find_house.dart';
import 'nearby_phone_row.dart';

class NearbyMany extends StatelessWidget {
  const NearbyMany({
    super.key,
    required this.phones,
    required this.onBack,
    required this.onConnect,
    required this.onQr,
  });

  final List<NearbyPhone> phones;
  final VoidCallback onBack;
  final ValueChanged<NearbyPhone> onConnect;
  final VoidCallback onQr;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final palette = AppColors.of(context);
    return PageOverlay(
      darkGround: Theme.of(context).brightness == Brightness.dark,
      child: Material(
        color: palette.sky,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final scale = sceneScale(constraints);
            final scene = !context.largeText;
            final top = scene
                ? designTop(context, FindHouse.height * scale)
                : PageBackButton.topOf(context) + PageBackButton.size + 8;
            return Stack(
              fit: StackFit.expand,
              children: [
                GroundBelow(
                  top: top,
                  child: Semantics(
                    container: true,
                    explicitChildNodes: true,
                    sortKey: const OrdinalSortKey(1),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (scene)
                          FindHouse(scale: scale)
                        else
                          SizedBox(height: top),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 24),
                          child: Semantics(
                            liveRegion: true,
                            child: withDisplayTextScale(
                              context,
                              Text(
                                l10n.nearbyManyTitle,
                                style: AppTextStyles.heading(
                                  palette.onGround,
                                  25,
                                  height: 1.4,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 11),
                        Expanded(
                          child: ListView.separated(
                            padding: const EdgeInsets.symmetric(horizontal: 24),
                            itemCount: phones.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 10),
                            itemBuilder: (context, index) => NearbyPhoneRow(
                              phone: phones[index],
                              onConnect: () => onConnect(phones[index]),
                            ),
                          ),
                        ),
                        Padding(
                          padding: EdgeInsets.fromLTRB(
                            24,
                            12,
                            24,
                            34 + bottomExtra(context),
                          ),
                          child: SecondaryButton(
                            label: l10n.qrCode,
                            onPressed: onQr,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                PageBackButton(onPressed: onBack),
              ],
            );
          },
        ),
      ),
    );
  }
}
