import 'package:flutter/material.dart';

class NunuTap extends StatefulWidget {
  const NunuTap({
    super.key,
    required this.label,
    required this.onPressed,
    required this.child,
    this.enabled = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final Widget child;
  final bool enabled;

  @override
  State<NunuTap> createState() => _NunuTapState();
}

class _NunuTapState extends State<NunuTap> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final tap = widget.enabled ? widget.onPressed : null;
    return Semantics(
      button: true,
      enabled: tap != null,
      label: widget.label,
      onTap: tap,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: tap == null ? null : (_) => setState(() => _pressed = true),
        onTapUp: tap == null ? null : (_) => setState(() => _pressed = false),
        onTapCancel: tap == null ? null : () => setState(() => _pressed = false),
        onTap: tap,
        child: Opacity(
          opacity: _pressed ? 0.72 : 1,
          child: widget.child,
        ),
      ),
    );
  }
}
