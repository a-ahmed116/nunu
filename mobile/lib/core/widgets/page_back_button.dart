import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../l10n/generated/app_localizations.dart';
import 'house/design.dart';
import 'nunu_icons.dart';
import 'round_icon_button.dart';

class PageBackButton extends StatelessWidget {
  const PageBackButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  static const double start = 24;
  static const double size = 48;

  static double topOf(BuildContext context) => designTop(context, 56);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return PositionedDirectional(
      top: topOf(context),
      start: start,
      child: RoundIconButton(
        glyph: rtl ? NunuGlyph.arrowRight : NunuGlyph.arrowLeft,
        semanticLabel: l10n.back,
        onPressed: onPressed,
        sortKey: const OrdinalSortKey(0),
      ),
    );
  }
}
