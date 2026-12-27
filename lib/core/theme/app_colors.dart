import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  // Brand & Semantic accents
  static const Color emerald = Color(0xFF10B981);
  static const Color emeraldSoft = Color(0xFF34D399);
  static const Color coral = Color(0xFFF43F5E);
  static const Color coralSoft = Color(0xFFFB7185);
  static const Color indigo = Color(0xFF6366F1);
  static const Color indigoDeep = Color(0xFF4F46E5);
  static const Color amber = Color(0xFFF59E0B);
  static const Color sky = Color(0xFF0EA5E9);

  // Dark Mode (Deep Slate palette)
  static const Color darkBg = Color(0xFF0F172A);
  static const Color darkSurface = Color(0xFF1E293B);
  static const Color darkSurfaceElevated = Color(0xFF273449);
  static const Color darkBorder = Color(0xFF334155);
  static const Color darkTextPrimary = Color(0xFFF8FAFC);
  static const Color darkTextSecondary = Color(0xFFCBD5E1);

  // Light Mode (Soft Slate-Mist background with crisp high-contrast ink)
  static const Color lightBg = Color(0xFFE8EDF5);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceElevated = Color(0xFFF1F5F9);
  static const Color lightBorder = Color(0xFFCBD5E1);
  static const Color lightTextPrimary = Color(0xFF0F172A);
  static const Color lightTextSecondary = Color(0xFF475569);

  // Hero balance card gradients
  static const LinearGradient heroGradientDark = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFF1E1B4B),
      Color(0xFF312E81),
      Color(0xFF0F766E),
    ],
  );

  // Deep rich gradient in light mode so white balance text stays razor-sharp
  static const LinearGradient heroGradientLight = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFF312E81),
      Color(0xFF4338CA),
      Color(0xFF047857),
    ],
  );
}
