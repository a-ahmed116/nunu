import 'package:flutter/material.dart';

TextScaler displayTextScaler(BuildContext context) {
  final scaler = MediaQuery.textScalerOf(context);
  final scale = scaler.scale(1);
  if (scale <= 1.4) return scaler;
  return const TextScaler.linear(1.4);
}

Widget withDisplayTextScale(BuildContext context, Widget child) {
  return MediaQuery(
    data: MediaQuery.of(context)
        .copyWith(textScaler: displayTextScaler(context)),
    child: child,
  );
}
