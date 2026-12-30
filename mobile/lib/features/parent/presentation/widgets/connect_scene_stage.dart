import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/widgets/scene_headline.dart';

class ConnectSceneStage extends StatelessWidget {
  const ConnectSceneStage({
    super.key,
    required this.headline,
    required this.bottomReserve,
  });

  final SceneHeadline headline;
  final double bottomReserve;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final textScale = MediaQuery.textScalerOf(context).scale(1);
        final top = sceneTop(
          constraints.maxHeight,
          textScale,
          MediaQuery.paddingOf(context).top,
        );
        return Padding(
          padding: EdgeInsets.only(bottom: bottomReserve),
          child: SingleChildScrollView(
            padding: EdgeInsets.only(top: top),
            child: Align(alignment: Alignment.topCenter, child: headline),
          ),
        );
      },
    );
  }

  static double sceneTop(double height, double textScale, double topInset) {
    return textScale > 1.3 ? topInset + 56 : height * 158 / 844;
  }

  static double scaleFor(
    BoxConstraints constraints,
    double bottomReserve, {
    double textScale = 1,
    double topInset = 0,
  }) {
    final widthScale = math.min(1.0, (constraints.maxWidth - 48) / 300);
    final top = sceneTop(constraints.maxHeight, textScale, topInset);
    final budget = (textScale > 1.3 ? 220.0 : 180.0) * textScale;
    final room = constraints.maxHeight - top - bottomReserve - budget;
    final minScale = textScale > 1.3 ? 0.28 : 0.45;
    final heightScale = room <= 0 ? minScale : room / 263;
    return math.min(widthScale, heightScale).clamp(minScale, 1.0).toDouble();
  }
}

double connectBottomReserve(BuildContext context, {required bool primary}) {
  final bottom = MediaQuery.paddingOf(context).bottom;
  final pad = bottom + 14 > 48 ? bottom + 14 : 48.0;
  final scale = math.max(1.0, MediaQuery.textScalerOf(context).scale(1));
  return pad + 56 * scale + (primary ? 16 + 64 * scale : 0);
}
