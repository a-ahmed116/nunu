import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../l10n/generated/app_localizations.dart';
import 'nunu_icons.dart';
import 'round_icon_button.dart';

class PageBackButton extends StatelessWidget {
  const PageBackButton({
    super.key,
    required this.onPressed,
    this.style = RoundIconStyle.outline,
  });

  final VoidCallback onPressed;
  final RoundIconStyle style;

  static const double start = 26;
  static const double size = 48;

  static double topOf(BuildContext context) {
    return math.max(26, MediaQuery.paddingOf(context).top - 3);
  }

  static double below(BuildContext context) => topOf(context) + size + 36;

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
        style: style,
        sortKey: const OrdinalSortKey(0),
      ),
    );
  }
}
