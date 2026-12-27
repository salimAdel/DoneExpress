import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'app_colors.dart';

/// Centralized typography tokens using Cairo with cached styles for smooth scrolling.
class AppTypography {
  static TextStyle display({Color? color}) => GoogleFonts.cairo(
        fontSize: 24,
        fontWeight: FontWeight.w800,
        height: 1.25,
        color: color,
      );

  static TextStyle h1({Color? color}) => GoogleFonts.cairo(
        fontSize: 20,
        fontWeight: FontWeight.w800,
        height: 1.3,
        color: color,
      );

  static TextStyle h2({Color? color}) => GoogleFonts.cairo(
        fontSize: 16,
        fontWeight: FontWeight.w700,
        height: 1.35,
        color: color,
      );

  static TextStyle h3({Color? color}) => GoogleFonts.cairo(
        fontSize: 14,
        fontWeight: FontWeight.w700,
        height: 1.35,
        color: color,
      );

  static TextStyle body({Color? color, FontWeight fontWeight = FontWeight.w500}) =>
      GoogleFonts.cairo(
        fontSize: 14,
        fontWeight: fontWeight,
        height: 1.45,
        color: color,
      );

  static TextStyle bodySmall({Color? color, FontWeight fontWeight = FontWeight.w500}) =>
      GoogleFonts.cairo(
        fontSize: 12.5,
        fontWeight: fontWeight,
        height: 1.4,
        color: color,
      );

  static TextStyle caption({Color? color, FontWeight fontWeight = FontWeight.w600}) =>
      GoogleFonts.cairo(
        fontSize: 11,
        fontWeight: fontWeight,
        height: 1.3,
        color: color,
      );

  static TextStyle numeric({
    double fontSize = 18,
    FontWeight fontWeight = FontWeight.w800,
    Color? color,
  }) =>
      GoogleFonts.cairo(
        fontSize: fontSize,
        fontWeight: fontWeight,
        height: 1.15,
        color: color,
        fontFeatures: const [FontFeature.tabularFigures()],
      );

  static Color primaryTextColor(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? AppColors.darkText
          : AppColors.lightText;

  static Color secondaryTextColor(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? AppColors.darkSubtext
          : AppColors.lightSubtext;
}
