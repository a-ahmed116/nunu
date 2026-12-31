import 'package:flutter/material.dart';

class BabyCameraScrims extends StatelessWidget {
  const BabyCameraScrims({super.key, this.bottomHeight = 220});

  final double bottomHeight;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const Align(
          alignment: Alignment.topCenter,
          child: SizedBox(
            height: 150,
            width: double.infinity,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0xC7000000),
                    Color(0x8C000000),
                    Color(0x00000000),
                  ],
                  stops: [0, 0.6, 1],
                ),
              ),
            ),
          ),
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: SizedBox(
            height: bottomHeight,
            width: double.infinity,
            child: const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: [
                    Color(0xD1000000),
                    Color(0x99000000),
                    Color(0x00000000),
                  ],
                  stops: [0, 0.55, 1],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
