import 'package:flutter/material.dart';

class AppColors {
  // Brand Primary Palette (Refined DoneExpress Crimson)
  static const Color primary = Color(0xFFDC143C);
  static const Color primaryDark = Color(0xFFB10F2E);
  static const Color primaryLight = Color(0xFFFFF1F3);
  static const Color primaryGlow = Color(0x2EDC143C);

  // Secondary Slate / Navy Palette (Executive contrast for headers & secondary actions)
  static const Color secondary = Color(0xFF0F172A);
  static const Color secondaryLight = Color(0xFF1E293B);
  static const Color secondarySoft = Color(0xFFF1F5F9);

  // Accent Palette (Import / Consolidation / Logistics highlights)
  static const Color accentPurple = Color(0xFF6D28D9);
  static const Color accentPurpleBg = Color(0xFFF5F3FF);
  static const Color accentPurpleBgDark = Color(0x268B5CF6);

  // Dark Theme Palette
  static const Color darkBackground = Color(0xFF090E1A);
  static const Color darkSurface = Color(0xFF0F1626);
  static const Color darkCard = Color(0xFF151E32);
  static const Color darkBorder = Color(0xFF23304A);
  static const Color darkText = Color(0xFFF8FAFC);
  static const Color darkSubtext = Color(0xFF94A3B8);
  static const Color darkInputFill = Color(0xFF0D1422);

  // Light Theme Palette
  static const Color lightBackground = Color(0xFFF5F7FB);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightCard = Color(0xFFFFFFFF);
  static const Color lightBorder = Color(0xFFE2E8F0);
  static const Color lightText = Color(0xFF0F172A);
  static const Color lightSubtext = Color(0xFF64748B);
  static const Color lightInputFill = Color(0xFFF1F5F9);

  // Status Semantic Colors
  static const Color success = Color(0xFF059669);
  static const Color successBg = Color(0xFFECFDF5);
  static const Color successBgDark = Color(0x2610B981);

  static const Color warning = Color(0xFFD97706);
  static const Color warningBg = Color(0xFFFFFBEB);
  static const Color warningBgDark = Color(0x26F59E0B);

  static const Color info = Color(0xFF2563EB);
  static const Color infoBg = Color(0xFFEFF6FF);
  static const Color infoBgDark = Color(0x263B82F6);

  static const Color error = Color(0xFFE11D48);
  static const Color errorBg = Color(0xFFFFF1F2);
  static const Color errorBgDark = Color(0x26F43F5E);

  // Shimmer Colors
  static const Color shimmerBase = Color(0xFFE2E8F0);
  static const Color shimmerHighlight = Color(0xFFF8FAFC);
  static const Color darkShimmerBase = Color(0xFF1E293B);
  static const Color darkShimmerHighlight = Color(0xFF2C3B55);

  // Reusable Gradients
  static const LinearGradient brandGradient = LinearGradient(
    colors: [Color(0xFFDC143C), Color(0xFF9F1239)],
    begin: AlignmentDirectional.topStart,
    end: AlignmentDirectional.bottomEnd,
  );

  static const LinearGradient heroGradient = LinearGradient(
    colors: [Color(0xFF0F172A), Color(0xFF1E293B), Color(0xFF7F1D1D)],
    begin: AlignmentDirectional.topStart,
    end: AlignmentDirectional.bottomEnd,
  );
}
