import 'package:flutter/material.dart';

abstract final class AppColors {
  static const Color groundDark = Color(0xFF070B0A);
  static const Color groundLight = Color(0xFFF3EFE7);
  static const Color cardDark = Color(0xFF111917);
  static const Color cardLight = Color(0xFFFFFFFF);
  static const Color sheet = Color(0xFF0E1513);
  static const Color inkDark = Color(0xFFF4EFE6);
  static const Color inkLight = Color(0xFF14201C);
  static const Color onSelectedDark = Color(0xFF0B1210);
  static const Color onSelectedLight = Color(0xFFF3EFE7);
  static const Color selectedDark = Color(0xFFF4EFE6);
  static const Color selectedLight = Color(0xFF14201C);
  static const Color secondaryDark = Color(0xA3FFFFFF);
  static const Color secondaryLight = Color(0xAD14201C);
  static const Color hairlineDark = Color(0x14FFFFFF);
  static const Color hairlineLight = Color(0x1414201C);
  static const Color trackDark = Color(0x12FFFFFF);
  static const Color trackLight = Color(0x1214201C);
  static const Color mintDark = Color(0xFF7FCDB0);
  static const Color mintLight = Color(0xFF1F7F63);
  static const Color logoGold = Color(0xFFE8B84F);
  static const Color amberDark = Color(0xFFFFB020);
  static const Color amberLight = Color(0xFFA86400);
  static const Color redDark = Color(0xFFFF5A4F);
  static const Color redLight = Color(0xFFC4362C);
  static const Color movement = Color(0xFFBDB7AC);
  static const Color glow = Color(0xFF5A0A00);
  static const Color lamp = Color(0xFFFFE2B8);
  static const Color cream = Color(0xFFF4EFE6);
  static const Color inkOnCream = Color(0xFF0B1210);
  static const Color black = Color(0xFF000000);
  static const Color white = Color(0xFFFFFFFF);
  static const Color dimGround = Color(0xFF000000);
  static const Color transparent = Color(0x00000000);
  static const Color glassFill = Color(0xB20B1210);
  static const Color glassBorder = Color(0x59FFFFFF);
  static const Color closeFill = Color(0x66000000);
  static const Color closeBorder = Color(0x2EFFFFFF);
  static const Color cameraFill = Color(0x8C000000);
  static const Color cameraBorder = Color(0x4DFFFFFF);
  static const Color cameraIcon = Color(0xD1FFFFFF);
  static const Color sheetBorder = Color(0x1AFFFFFF);
  static const Color handle = Color(0x8CFFFFFF);
  static const Color outlineDark = Color(0x57F4EFE6);
  static const Color outlineLight = Color(0x5714201C);
  static const Color roleBorderDark = Color(0x24F4EFE6);
  static const Color roleBorderLight = Color(0x2414201C);
  static const Color softDark = Color(0xB8F4EFE6);
  static const Color creamWait = Color(0x3DF4EFE6);
  static const Color foundLine = Color(0x4DF4EFE6);
  static const Color searchLine = Color(0x29F4EFE6);
  static const Color dimRim = Color(0x1FFFFFFF);
  static const Color white82 = Color(0xD1FFFFFF);
  static const Color white86 = Color(0xDBFFFFFF);
  static const Color white68 = Color(0xADFFFFFF);
  static const Color white65 = Color(0xA6FFFFFF);
  static const Color white72 = Color(0xB8FFFFFF);
  static const Color reconnectTrack = Color(0x80F4EFE6);
  static const Color endOutline = Color(0x8CF4EFE6);
  static const Color mint45 = Color(0x737FCDB0);
  static const Color mint85 = Color(0xD97FCDB0);
  static const Color ribbonQuiet = Color(0x8C7FCDB0);
  static const Color rowDivider = Color(0x17FFFFFF);

  static Color ground(Brightness brightness) =>
      brightness == Brightness.dark ? groundDark : groundLight;
  static Color card(Brightness brightness) =>
      brightness == Brightness.dark ? cardDark : cardLight;
  static Color ink(Brightness brightness) =>
      brightness == Brightness.dark ? inkDark : inkLight;
  static Color onSelected(Brightness brightness) =>
      brightness == Brightness.dark ? onSelectedDark : onSelectedLight;
  static Color selected(Brightness brightness) =>
      brightness == Brightness.dark ? selectedDark : selectedLight;
  static Color secondary(Brightness brightness) =>
      brightness == Brightness.dark ? secondaryDark : secondaryLight;
  static Color hairline(Brightness brightness) =>
      brightness == Brightness.dark ? hairlineDark : hairlineLight;
  static Color track(Brightness brightness) =>
      brightness == Brightness.dark ? trackDark : trackLight;
  static Color outline(Brightness brightness) =>
      brightness == Brightness.dark ? outlineDark : outlineLight;
  static Color roleBorder(Brightness brightness) =>
      brightness == Brightness.dark ? roleBorderDark : roleBorderLight;
  static Color mint(Brightness brightness) =>
      brightness == Brightness.dark ? mintDark : mintLight;
  static Color amber(Brightness brightness) =>
      brightness == Brightness.dark ? amberDark : amberLight;
  static Color red(Brightness brightness) =>
      brightness == Brightness.dark ? redDark : redLight;
}
