import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../theme/app_colors.dart';
import 'house/design.dart';
import 'house/ground_below.dart';
import 'house/hills_background.dart';
import 'page_back_button.dart';
import 'page_overlay.dart';

double sceneScale(BoxConstraints constraints) => math.min(
  constraints.maxWidth / designWidth,
  constraints.maxHeight / designHeight,
);

class ScenePage extends StatelessWidget {
  const ScenePage({
    super.key,
    required this.onBack,
    required this.builder,
    required this.actions,
    this.hillsTop,
    this.groundTop,
    this.bottom = 54,
  });

  final VoidCallback onBack;
  final List<Widget> Function(double scale) builder;
  final List<Widget> actions;
  final double? hillsTop;
  final double Function(double scale)? groundTop;
  final double bottom;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    return PageOverlay(
      darkGround: Theme.of(context).brightness == Brightness.dark,
      child: Material(
        color: palette.sky,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final scale = sceneScale(constraints);
            final hills = hillsTop;
            return Stack(
              fit: StackFit.expand,
              children: [
                if (hills != null)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: (designHeight - hills + hillsHeadroom) * scale +
                        bottomExtra(context),
                    child: HillsBackground(scale: scale),
                  ),
                Semantics(
                  container: true,
                  explicitChildNodes: true,
                  sortKey: const OrdinalSortKey(1),
                  child: SingleChildScrollView(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: constraints.maxHeight,
                      ),
                      child: GroundBelow(
                        top: groundTop?.call(scale) ?? double.infinity,
                        child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: builder(scale),
                          ),
                          Padding(
                            padding: EdgeInsets.fromLTRB(
                              24,
                              16,
                              24,
                              bottom + bottomExtra(context),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                for (var i = 0; i < actions.length; i++) ...[
                                  if (i > 0) const SizedBox(height: 16),
                                  actions[i],
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                      ),
                    ),
                  ),
                ),
                PageBackButton(onPressed: onBack),
              ],
            );
          },
        ),
      ),
    );
  }
}
