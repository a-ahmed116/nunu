import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'page_overlay.dart';

class AlwaysDark extends StatelessWidget {
  const AlwaysDark({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return PageOverlay(
      darkGround: true,
      child: Theme(
        data: AppTheme.dark(),
        child: child,
      ),
    );
  }
}
