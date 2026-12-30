import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../theme/app_colors.dart';
import 'always_dark.dart';
import 'edge_rim.dart';
import 'page_back_button.dart';

class ConnectPage extends StatelessWidget {
  const ConnectPage({
    super.key,
    required this.rim,
    required this.headline,
    required this.secondary,
    required this.onBack,
    this.primary,
  });

  final EdgeRimState rim;
  final Widget headline;
  final Widget? primary;
  final Widget secondary;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return AlwaysDark(
      child: Material(
        color: AppColors.groundDark,
        child: LayoutBuilder(
          builder: (context, constraints) {
            return Stack(
              fit: StackFit.expand,
              children: [
                Semantics(
                  container: true,
                  explicitChildNodes: true,
                  sortKey: const OrdinalSortKey(1),
                  child: Column(
                    children: [
                      Expanded(
                        child: Padding(
                          padding: EdgeInsets.only(
                            top: math.max(
                              constraints.maxHeight * 158 / 844,
                              PageBackButton.topOf(context) +
                                  PageBackButton.size +
                                  16,
                            ),
                            bottom: 16,
                          ),
                          child: headline,
                        ),
                      ),
                      Padding(
                        padding: EdgeInsetsDirectional.fromSTEB(
                          24,
                          0,
                          24,
                          _bottomPad(context),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (primary != null) ...[
                              primary!,
                              const SizedBox(height: 16),
                            ],
                            secondary,
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                EdgeRim(state: rim),
                PageBackButton(onPressed: onBack),
              ],
            );
          },
        ),
      ),
    );
  }

  double _bottomPad(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return bottom + 14 > 48 ? bottom + 14 : 48;
  }
}
