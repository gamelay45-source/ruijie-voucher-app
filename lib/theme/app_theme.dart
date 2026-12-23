import 'package:flutter/material.dart';

/// Space RJ brand palette.
class AppColors {
  static const Color navy = Color(0xFF0B1530);
  static const Color navySoft = Color(0xFF16264A);
  static const Color royal = Color(0xFF1D4ED8);
  static const Color blue = Color(0xFF2563EB);
  static const Color cyan = Color(0xFF06B6D4);
  static const Color sky = Color(0xFFE0F2FE);
  static const Color bg = Color(0xFFF4F7FB);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color border = Color(0xFFE2E8F0);
  static const Color ink = Color(0xFF0F172A);
  static const Color muted = Color(0xFF64748B);
  static const Color faint = Color(0xFF94A3B8);
  static const Color green = Color(0xFF16A34A);
  static const Color greenSoft = Color(0xFFDCFCE7);
  static const Color amber = Color(0xFFD97706);
  static const Color amberSoft = Color(0xFFFEF3C7);
  static const Color red = Color(0xFFDC2626);
  static const Color redSoft = Color(0xFFFEE2E2);
  static const Color violet = Color(0xFF7C3AED);
  static const Color violetSoft = Color(0xFFEDE9FE);
  static const Color slateSoft = Color(0xFFF1F5F9);
}

ThemeData buildAppTheme() {
  final scheme =
      ColorScheme.fromSeed(
        seedColor: AppColors.royal,
        brightness: Brightness.light,
      ).copyWith(
        primary: AppColors.royal,
        onPrimary: Colors.white,
        secondary: AppColors.cyan,
        onSecondary: AppColors.navy,
        surface: AppColors.surface,
        onSurface: AppColors.ink,
        error: AppColors.red,
        onError: Colors.white,
      );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.bg,
    splashFactory: InkRipple.splashFactory,
    visualDensity: VisualDensity.standard,
  );
}

InputDecoration appInputDecoration({
  String? labelText,
  String? hintText,
  Widget? prefixIcon,
  Widget? suffixIcon,
  String? helperText,
  String? errorText,
  bool dense = false,
}) {
  final border = OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: const BorderSide(color: AppColors.border),
  );
  return InputDecoration(
    labelText: labelText,
    hintText: hintText,
    helperText: helperText,
    errorText: errorText,
    prefixIcon: prefixIcon,
    suffixIcon: suffixIcon,
    filled: true,
    fillColor: AppColors.surface,
    isDense: dense,
    contentPadding: EdgeInsets.symmetric(
      horizontal: 14,
      vertical: dense ? 12 : 16,
    ),
    labelStyle: const TextStyle(color: AppColors.muted, fontSize: 14),
    hintStyle: const TextStyle(color: AppColors.faint, fontSize: 14),
    helperStyle: const TextStyle(color: AppColors.muted, fontSize: 12),
    border: border,
    enabledBorder: border,
    focusedBorder: border.copyWith(
      borderSide: const BorderSide(color: AppColors.royal, width: 1.6),
    ),
    errorBorder: border.copyWith(
      borderSide: const BorderSide(color: AppColors.red, width: 1.4),
    ),
    focusedErrorBorder: border.copyWith(
      borderSide: const BorderSide(color: AppColors.red, width: 1.6),
    ),
  );
}

ButtonStyle primaryButtonStyle({double height = 52}) {
  return FilledButton.styleFrom(
    backgroundColor: AppColors.royal,
    foregroundColor: Colors.white,
    minimumSize: Size.fromHeight(height),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
    elevation: 0,
  );
}

ButtonStyle softButtonStyle({Color? color}) {
  return FilledButton.styleFrom(
    backgroundColor: color ?? AppColors.slateSoft,
    foregroundColor: AppColors.navy,
    minimumSize: const Size(0, 44),
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    textStyle: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
    elevation: 0,
  );
}

ButtonStyle outlinedButtonStyle() {
  return OutlinedButton.styleFrom(
    foregroundColor: AppColors.navy,
    minimumSize: const Size(0, 44),
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    side: const BorderSide(color: AppColors.border),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    textStyle: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
  );
}
