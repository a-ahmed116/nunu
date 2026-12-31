import 'package:flutter/material.dart';

import '../theme/app_spacing.dart';
import 'house/design.dart';
import 'house/hill_panel.dart';

class HillSheet extends StatelessWidget {
  const HillSheet({
    super.key,
    required this.semanticLabel,
    required this.crest,
    required this.crestSize,
    required this.crestLift,
    required this.child,
  });

  final String semanticLabel;
  final Widget crest;
  final double crestSize;
  final double crestLift;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return Semantics(
      label: semanticLabel,
      container: true,
      explicitChildNodes: true,
      child: MediaQuery(
        data: media.copyWith(
          textScaler: media.textScaler.clamp(maxScaleFactor: 1.3),
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: media.size.height - media.padding.top - AppSpacing.xl,
          ),
          child: HillPanel(
            crest: crest,
            crestSize: crestSize,
            crestLift: crestLift,
            child: Padding(
              padding: EdgeInsets.only(bottom: bottomExtra(context)),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}
