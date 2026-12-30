import 'package:flutter/material.dart';

extension LargeText on BuildContext {
  bool get largeText => MediaQuery.textScalerOf(this).scale(1) > 1.3;
}
