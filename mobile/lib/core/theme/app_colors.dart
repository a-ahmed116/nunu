import 'package:flutter/material.dart';

import 'palette.dart';

abstract final class AppColors {
  static const Color ink = Color(0xFF24324F);
  static const Color cream = Color(0xFFFFF6E3);
  static const Color amber = Color(0xFFFFC857);
  static const Color panel = Color(0xFF1F2C4C);
  static const Color control = Color(0xFF2C3B62);
  static const Color fault = Color(0xFFFF8A73);
  static const Color moonQuiet = Color(0xFFE3B04B);
  static const Color moonWaiting = Color(0xFFC9B98F);
  static const Color moonLost = Color(0xFF8791A8);
  static const Color liveSecondary = Color(0xFFD5DCEC);
  static const Color sliderTrack = Color(0xFF41517C);
  static const Color rowDivider = Color(0xFF33436B);
  static const Color ribbonQuiet = Color(0xFF7F8DB0);
  static const Color veil = Color(0xFF0D1428);
  static const Color moon = Color(0xFFFFD15C);
  static const Color moonShade = Color(0xFFF5B93A);
  static const Color cheek = Color(0xFFF2917A);
  static const Color coral = Color(0xFFF2715A);
  static const Color coralDeep = Color(0xFFD95B45);
  static const Color broken = Color(0xFFC9432F);
  static const Color babySkin = Color(0xFFF6C9A6);
  static const Color babyHair = Color(0xFF7A4B32);
  static const Color parentSkin = Color(0xFFE9B48E);
  static const Color parentHair = Color(0xFF3A2A2A);
  static const Color shirt = Color(0xFF2F7F93);
  static const Color phoneScreen = Color(0xFFFFF3C9);
  static const Color star = Color(0xFFFFE9A8);
  static const Color searchingArc = Color(0xFFF0A81E);
  static const Color dimMoon = Color(0xFF8A7747);
  static const Color dimTitle = Color(0xFFA3A8B5);
  static const Color dimHint = Color(0xFF8D93A1);
  static const Color black = Color(0xFF000000);
  static const Color white = Color(0xFFFFFFFF);
  static const Color transparent = Color(0x00000000);
  static const Color glow = Color(0xFF5A0A00);
  static const Color lamp = Color(0xFFFFE2B8);

  static const Palette day = Palette(
    sky: Color(0xFFBFE4F3),
    ink: ink,
    sub: Color(0xFF3A4A6B),
    pill: white,
    body: cream,
    roof: coral,
    baby: Color(0xFFFFD97A),
    babyFloor: Color(0xFFF0B94A),
    parent: Color(0xFF9ADBCB),
    parentFloor: Color(0xFF6DBFAC),
    ground: Color(0xFF7CC29A),
    groundFront: Color(0xFF7CC29A),
    roleGround: Color(0xFF5FAE83),
    primary: ink,
    onPrimary: cream,
    secondary: white,
    onSecondary: ink,
    emptyRoom: Color(0xFFD9D3C6),
    emptyFloor: Color(0xFFC7C0B1),
    card: white,
    segment: Color(0xFFE3F1F7),
    switchOn: Color(0xFF2F7D5B),
    onGround: Color(0xFF12231C),
    busy: Color(0xFF5C6A85),
    stars: false,
  );

  static const Palette night = Palette(
    sky: Color(0xFF1B2748),
    ink: cream,
    sub: Color(0xFFC9D3EA),
    pill: Color(0xFF31416A),
    body: Color(0xFFD8C7A3),
    roof: Color(0xFFB9503F),
    baby: Color(0xFFE8BE62),
    babyFloor: Color(0xFFCD9F45),
    parent: Color(0xFF74B8A8),
    parentFloor: Color(0xFF569989),
    ground: Color(0xFF2F5A56),
    groundFront: Color(0xFF264A49),
    roleGround: Color(0xFF264A49),
    primary: amber,
    onPrimary: ink,
    secondary: Color(0xFF31416A),
    onSecondary: cream,
    emptyRoom: Color(0xFF4A5677),
    emptyFloor: Color(0xFF3E4A6A),
    card: Color(0xFF283760),
    segment: Color(0xFF1B2748),
    switchOn: Color(0xFF74B8A8),
    onGround: white,
    busy: Color(0xFFC9D3EA),
    stars: true,
  );

  static Palette of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? night : day;
}
