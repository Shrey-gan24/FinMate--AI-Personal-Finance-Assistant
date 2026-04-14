import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  // ───── BRAND ─────
  static const Color navy     = Color(0xFF0B132B);
  static const Color navyMid  = Color(0xFF1C2951);   // lighter navy for gradients
  static const Color accent      = Color(0xFF5BC0BE);
  static const Color accentLight = Color(0xFF8BD8D6);
  static const Color accentDark  = Color(0xFF3A9E9C);

  // ───── GRADIENTS ─────
  static const LinearGradient navyGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF0B132B), Color(0xFF1C2951)],
  );

  static const LinearGradient accentGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF5BC0BE), Color(0xFF3A9E9C)],
  );

  static const LinearGradient incomeGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF4CAF50), Color(0xFF2E7D32)],
  );

  static const LinearGradient expenseGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFF7043), Color(0xFFE64A19)],
  );

  static const LinearGradient goldGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFFB74D), Color(0xFFF57C00)],
  );

  static const LinearGradient purpleGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF9C27B0), Color(0xFF6A1B9A)],
  );

  // ───── LIGHT THEME ─────
  static const Color background     = Color(0xFFF5F7FA);
  static const Color cardBackground = Colors.white;
  static const Color surfaceCard    = Color(0xFFFAFBFC);

  // ───── TEXT ─────
  static const Color textPrimary   = Color(0xFF1A1A1A);
  static const Color textSecondary = Color(0xFF555555);
  static const Color textHint      = Color(0xFF888888);

  // ───── SEMANTIC ─────
  static const Color error   = Color(0xFFE85D75);
  static const Color income  = Color(0xFF4CAF50);
  static const Color expense = Color(0xFFFF7043);
  static const Color warning = Color(0xFFFFB74D);
  static const Color success = Color(0xFF00BFA5);

  static const Color divider   = Color(0xFFE0E0E0);
  static const Color inputFill = Color(0xFFF0F2F5);

  // ───── CATEGORY COLORS ─────
  static const Map<String, Color> categoryColors = {
    'Food & Dining' : Color(0xFFFF7043),
    'Transport'     : Color(0xFF5BC0BE),
    'Shopping'      : Color(0xFFFFB74D),
    'Entertainment' : Color(0xFF9C27B0),
    'Bills'         : Color(0xFF42A5F5),
    'Health'        : Color(0xFF4CAF50),
    'Education'     : Color(0xFFFF7043),
    'Travel'        : Color(0xFF00BCD4),
    'Other'         : Color(0xFF888888),
  };

  static Color categoryColor(String cat) =>
      categoryColors[cat] ?? const Color(0xFF888888);

  // ───── SHADOWS ─────
  static List<BoxShadow> get cardShadow => [
    BoxShadow(
      color: Colors.black.withValues(alpha: 0.08),
      blurRadius: 20,
      offset: const Offset(0, 4),
    ),
    BoxShadow(
      color: Colors.black.withValues(alpha: 0.04),
      blurRadius: 6,
      offset: const Offset(0, 1),
    ),
  ];

  static List<BoxShadow> get navyShadow => [
    BoxShadow(
      color: const Color(0xFF0B132B).withValues(alpha: 0.3),
      blurRadius: 20,
      offset: const Offset(0, 8),
    ),
  ];

  static List<BoxShadow> get accentShadow => [
    BoxShadow(
      color: const Color(0xFF5BC0BE).withValues(alpha: 0.35),
      blurRadius: 16,
      offset: const Offset(0, 6),
    ),
  ];
}
