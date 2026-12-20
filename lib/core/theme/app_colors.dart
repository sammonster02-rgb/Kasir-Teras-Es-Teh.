import 'package:flutter/material.dart';

/// Token warna Es Teh Teras. Jangan hardcode warna di widget; pakai Theme.of(context).
class AppColors {
  AppColors._();

  // Terang
  static const primary = Color(0xFF0F5B45);
  static const primaryContainer = Color(0xFFD6EFE4);
  static const onPrimary = Color(0xFFFFFFFF);
  static const secondary = Color(0xFFD98A1F);
  static const secondaryContainer = Color(0xFFFCEBCB);
  static const background = Color(0xFFFAF7F2);
  static const surface = Color(0xFFFFFFFF);
  static const surfaceVariant = Color(0xFFF1ECE3);
  static const outline = Color(0xFFD9D2C5);
  static const onSurface = Color(0xFF1C2420);
  static const onSurfaceVariant = Color(0xFF5B665F);
  static const success = Color(0xFF2E8B57);
  static const warning = Color(0xFFE5A100);
  static const error = Color(0xFFC0392B);

  // Gelap
  static const darkBackground = Color(0xFF101613);
  static const darkSurface = Color(0xFF18201C);
  static const darkPrimary = Color(0xFF5FCB9F);
  static const darkSecondary = Color(0xFFF0B050);
  static const darkOutline = Color(0xFF2B3731);
  static const darkOnSurface = Color(0xFFE8EEEA);
}
