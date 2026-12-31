import 'package:flutter/material.dart';

import 'design.dart';
import 'hills_background.dart';
import 'house_scene.dart';
import 'stars.dart';

class HouseBackdrop extends StatelessWidget {
  const HouseBackdrop({
    super.key,
    required this.scale,
    required this.height,
    required this.hillsTop,
    required this.origin,
    required this.houseScale,
    this.lit = true,
    this.link = HouseLink.none,
    this.overlay = const [],
  });

  final double scale;
  final double height;
  final double hillsTop;
  final Offset origin;
  final double houseScale;
  final bool lit;
  final HouseLink link;
  final List<Widget> overlay;

  @override
  Widget build(BuildContext context) {
    final shift = MediaQuery.paddingOf(context).top - designTopInset;
    final offset = origin + houseBounds.topLeft * houseScale;
    return SizedBox(
      height: designTop(context, height * scale),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            top: shift,
            left: 0,
            right: 0,
            height: height * scale,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(child: Stars(scale: scale)),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: (height - hillsTop + hillsHeadroom) * scale,
                  child: HillsBackground(scale: scale),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  top: offset.dy * scale,
                  child: Center(
                    child: Padding(
                      padding: EdgeInsets.only(
                        left: _lean(offset.dx) > 0 ? _lean(offset.dx) * 2 : 0,
                        right: _lean(offset.dx) < 0 ? -_lean(offset.dx) * 2 : 0,
                      ),
                      child: HouseScene(
                        scale: houseScale * scale,
                        lit: lit,
                        link: link,
                      ),
                    ),
                  ),
                ),
                ...overlay,
              ],
            ),
          ),
        ],
      ),
    );
  }

  double _lean(double left) =>
      (left + houseBounds.width * houseScale / 2 - designWidth / 2) * scale;
}
