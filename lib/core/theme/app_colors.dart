import 'package:flutter/material.dart';

/// AgentForge "Developer Dark" palette plus its light-mode counterparts.
abstract final class AppColors {
  // Brand accents (shared by both themes).
  static const indigo = Color(0xFF6366F1); // primary
  static const indigoLight = Color(0xFFA5A7FF);
  static const emerald = Color(0xFF10B981); // completed / verified
  static const amber = Color(0xFFF59E0B); // warnings / pro tips
  static const rose = Color(0xFFF43F5E); // errors / pitfalls
  static const sky = Color(0xFF38BDF8); // info / links

  // Dark surfaces.
  static const darkBackground = Color(0xFF0B0F19);
  static const darkSurface = Color(0xFF131A2A);
  static const darkSurfaceHigh = Color(0xFF1A2236);
  static const darkOutline = Color(0xFF263049);
  static const darkText = Color(0xFFE6E9F2);
  static const darkTextMuted = Color(0xFF8C95AD);

  // Light surfaces.
  static const lightBackground = Color(0xFFF6F7FB);
  static const lightSurface = Color(0xFFFFFFFF);
  static const lightSurfaceHigh = Color(0xFFEEF0F7);
  static const lightOutline = Color(0xFFDCE0EC);
  static const lightText = Color(0xFF111827);
  static const lightTextMuted = Color(0xFF5B6478);

  /// One accent per curriculum module (index 0..7), used on cards and the radar.
  static const moduleAccents = <Color>[
    Color(0xFF6366F1), // 1 Foundations
    Color(0xFFF59E0B), // 2 Automation
    Color(0xFFEC4899), // 3 Prompting
    Color(0xFF10B981), // 4 RAG
    Color(0xFF38BDF8), // 5 Tools & MCP
    Color(0xFF8B5CF6), // 6 Agents
    Color(0xFFF43F5E), // 7 Evals & Security
    Color(0xFF14B8A6), // 8 Deployment
  ];

  static Color moduleAccent(int moduleNumber) =>
      moduleAccents[(moduleNumber - 1) % moduleAccents.length];
}
