import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/house/design.dart';
import '../../../../core/widgets/house/house_backdrop.dart';
import '../../../../core/widgets/house/house_scene.dart';
import '../../../../core/widgets/house/moon_face.dart';
import '../../../../core/widgets/house/sound_arcs.dart';

class FindHouse extends StatelessWidget {
  const FindHouse({
    super.key,
    required this.scale,
    this.lit = true,
    this.link = HouseLink.none,
    this.mood = MoonMood.awake,
    this.searching = false,
  });

  final double scale;
  final bool lit;
  final HouseLink link;
  final MoonMood mood;
  final bool searching;

  static const double height = 506;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final side = (constraints.maxWidth - designWidth * scale) / 2;
        return HouseBackdrop(
          scale: scale,
          height: height,
          hillsTop: 470,
          origin: const Offset(66, -6),
          houseScale: 0.66,
          lit: lit,
          link: link,
          overlay: [
            if (searching)
              PositionedDirectional(
                end: side - 10 * scale,
                top: 24 * scale,
                width: 160 * scale,
                height: 160 * scale,
                child: _SearchingArcs(scale: scale),
              ),
            PositionedDirectional(
              end: side + 44 * scale,
              top: 78 * scale,
              child: MoonFace(radius: 26 * scale, mood: mood),
            ),
          ],
        );
      },
    );
  }
}

class _SearchingArcs extends StatefulWidget {
  const _SearchingArcs({required this.scale});

  final double scale;

  @override
  State<_SearchingArcs> createState() => _SearchingArcsState();
}

class _SearchingArcsState extends State<_SearchingArcs>
    with SingleTickerProviderStateMixin {
  late final _loop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _loop.reset();
    } else if (!_loop.isAnimating) {
      _loop.repeat();
    }
  }

  @override
  void dispose() {
    _loop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _loop,
      builder: (context, _) => SoundArcs(
        pairs: 3,
        radii: [for (final r in const [42.0, 56.0, 70.0]) r * widget.scale],
        color: AppColors.searchingArc,
        from: 5,
        to: 55,
        both: false,
        drift: _loop.value,
      ),
    );
  }
}
