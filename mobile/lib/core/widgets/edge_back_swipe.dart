import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class EdgeBackSwipe extends StatefulWidget {
  const EdgeBackSwipe({super.key, required this.router, required this.child});

  final GoRouter router;
  final Widget child;

  @override
  State<EdgeBackSwipe> createState() => _EdgeBackSwipeState();
}

class _EdgeBackSwipeState extends State<EdgeBackSwipe> {
  static const _edge = 24.0;
  static const _distance = 80.0;
  static const _fling = 300.0;

  var _fromLeft = false;
  var _dx = 0.0;
  var _armed = false;

  NavigatorState? get _nav =>
      widget.router.routerDelegate.navigatorKey.currentState;

  Route<dynamic>? _top() {
    final nav = _nav;
    if (nav == null) return null;
    Route<dynamic>? top;
    nav.popUntil((route) {
      top = route;
      return true;
    });
    return top;
  }

  bool _nativeStart(Route<dynamic>? route) {
    return route is ModalRoute<dynamic> && route.popGestureEnabled;
  }

  bool _allowed(PointerDownEvent event) {
    if (defaultTargetPlatform != TargetPlatform.iOS) return false;
    final nav = _nav;
    final box = context.findRenderObject();
    if (nav == null || !nav.canPop() || box is! RenderBox) return false;
    final local = box.globalToLocal(event.position);
    final left = local.dx <= _edge;
    final right = local.dx >= box.size.width - _edge;
    if (!left && !right) return false;
    final route = _top();
    if (_nativeStart(route)) {
      final rtl = Directionality.of(nav.context) == TextDirection.rtl;
      final startLeft = !rtl;
      if (startLeft && left) return false;
      if (!startLeft && right) return false;
    }
    _fromLeft = left;
    return true;
  }

  void _finish(DragEndDetails details) {
    if (!_armed) return;
    _armed = false;
    final inward = _fromLeft ? _dx : -_dx;
    final velocity = details.primaryVelocity ?? 0;
    final flung = _fromLeft ? velocity > _fling : velocity < -_fling;
    if (inward < _distance && !flung) return;
    widget.router.routerDelegate.popRoute();
  }

  @override
  Widget build(BuildContext context) {
    if (defaultTargetPlatform != TargetPlatform.iOS) return widget.child;
    return RawGestureDetector(
      behavior: HitTestBehavior.translucent,
      gestures: {
        _EdgeDrag: GestureRecognizerFactoryWithHandlers<_EdgeDrag>(
          () => _EdgeDrag(allowed: _allowed),
          (recognizer) {
            recognizer.allowed = _allowed;
            recognizer.onStart = (_) {
              _dx = 0;
              _armed = true;
            };
            recognizer.onUpdate = (details) {
              _dx += details.delta.dx;
            };
            recognizer.onEnd = _finish;
            recognizer.onCancel = () {
              _armed = false;
            };
          },
        ),
      },
      child: widget.child,
    );
  }
}

class _EdgeDrag extends HorizontalDragGestureRecognizer {
  _EdgeDrag({required this.allowed});

  bool Function(PointerDownEvent event) allowed;

  @override
  bool isPointerAllowed(PointerEvent event) {
    if (event is! PointerDownEvent || !allowed(event)) return false;
    return super.isPointerAllowed(event);
  }
}
