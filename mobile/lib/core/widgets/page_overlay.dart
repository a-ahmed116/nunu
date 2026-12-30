import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class PageOverlay extends StatelessWidget {
  const PageOverlay({
    super.key,
    required this.darkGround,
    required this.child,
  });

  final bool darkGround;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: darkGround
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
      child: child,
    );
  }
}
