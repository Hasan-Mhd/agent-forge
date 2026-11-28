import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The learner's self-assessed starting point (onboarding, Phase 6).
enum LearnerLevel {
  newcomer('New to AI', 'I use ChatGPT/Claude but have not built with APIs.'),
  developer('Developer', 'I can code (Python/JS) but have not shipped LLM features.'),
  practitioner('AI Practitioner', 'I have built prompts/RAG and want production agents.');

  const LearnerLevel(this.label, this.description);
  final String label;
  final String description;
}

enum TargetRole {
  automationSpecialist('AI Automation Specialist'),
  agentEngineer('AI Agents Engineer'),
  freelancer('Automation Freelancer / Agency');

  const TargetRole(this.label);
  final String label;
}

class AppSettings {
  const AppSettings({
    this.themeMode = ThemeMode.dark,
    this.onboarded = false,
    this.level,
    this.role,
  });

  final ThemeMode themeMode;
  final bool onboarded;
  final LearnerLevel? level;
  final TargetRole? role;

  AppSettings copyWith({
    ThemeMode? themeMode,
    bool? onboarded,
    LearnerLevel? level,
    TargetRole? role,
  }) =>
      AppSettings(
        themeMode: themeMode ?? this.themeMode,
        onboarded: onboarded ?? this.onboarded,
        level: level ?? this.level,
        role: role ?? this.role,
      );
}

class SettingsRepository {
  SettingsRepository(this._prefs);

  final SharedPreferences _prefs;

  static const _kTheme = 'theme_mode';
  static const _kOnboarded = 'onboarded';
  static const _kLevel = 'learner_level';
  static const _kRole = 'target_role';

  AppSettings load() {
    T? byName<T extends Enum>(List<T> values, String? name) {
      for (final v in values) {
        if (v.name == name) return v;
      }
      return null;
    }

    return AppSettings(
      themeMode: byName(ThemeMode.values, _prefs.getString(_kTheme)) ?? ThemeMode.dark,
      onboarded: _prefs.getBool(_kOnboarded) ?? false,
      level: byName(LearnerLevel.values, _prefs.getString(_kLevel)),
      role: byName(TargetRole.values, _prefs.getString(_kRole)),
    );
  }

  Future<void> save(AppSettings s) async {
    await _prefs.setString(_kTheme, s.themeMode.name);
    await _prefs.setBool(_kOnboarded, s.onboarded);
    if (s.level != null) await _prefs.setString(_kLevel, s.level!.name);
    if (s.role != null) await _prefs.setString(_kRole, s.role!.name);
  }
}
