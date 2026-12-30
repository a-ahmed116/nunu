import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../l10n/generated/app_localizations.dart';
import '../theme/app_colors.dart';
import 'always_dark.dart';
import 'edge_rim.dart';
import 'nunu_icons.dart';
import 'round_icon_button.dart';

class ConnectPage extends StatelessWidget {
  const ConnectPage({
    super.key,
    required this.rim,
    required this.headline,
    required this.secondary,
    required this.onBack,
    this.primary,
  });

  final EdgeRimState rim;
  final Widget headline;
  final Widget? primary;
  final Widget secondary;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return AlwaysDark(
      child: Material(
        color: AppColors.groundDark,
        child: LayoutBuilder(
          builder: (context, constraints) {
            return Stack(
              fit: StackFit.expand,
              children: [
                Semantics(
                  container: true,
                  explicitChildNodes: true,
                  sortKey: const OrdinalSortKey(1),
                  child: Column(
                    children: [
                      Expanded(
                        child: Padding(
                          padding: EdgeInsets.only(
                            top: constraints.maxHeight * 158 / 844,
                            bottom: 16,
                          ),
                          child: headline,
                        ),
                      ),
                      Padding(
                        padding: EdgeInsetsDirectional.fromSTEB(
                          24,
                          0,
                          24,
                          _bottomPad(context),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (primary != null) ...[
                              primary!,
                              const SizedBox(height: 16),
                            ],
                            secondary,
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                EdgeRim(state: rim),
                PositionedDirectional(
                  top: math.max(0, MediaQuery.paddingOf(context).top - 3),
                  start: 26,
                  child: RoundIconButton(
                    glyph: rtl ? NunuGlyph.arrowRight : NunuGlyph.arrowLeft,
                    semanticLabel: l10n.back,
                    onPressed: onBack,
                    sortKey: const OrdinalSortKey(0),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  double _bottomPad(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return bottom + 14 > 48 ? bottom + 14 : 48;
  }
}
