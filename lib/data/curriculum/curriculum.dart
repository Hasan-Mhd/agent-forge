import 'models.dart';
import 'module_01_foundations.dart';
import 'module_02_automation.dart';
import 'module_03_prompting.dart';
import 'module_04_rag.dart';
import 'module_05_tools_mcp.dart';
import 'module_06_agents.dart';
import 'module_07_production.dart';
import 'module_08_deployment.dart';

/// Registry and lookups over the 8-module curriculum.
abstract final class Curriculum {
  static const List<CurriculumModule> modules = [
    module01,
    module02,
    module03,
    module04,
    module05,
    module06,
    module07,
    module08,
  ];

  static final List<Lesson> allLessons = [for (final m in modules) ...m.lessons];

  static final Map<String, Lesson> _byId = {for (final l in allLessons) l.id: l};

  static final Map<String, CurriculumModule> _moduleOf = {
    for (final m in modules)
      for (final l in m.lessons) l.id: m,
  };

  static Lesson? lessonById(String id) => _byId[id];

  static CurriculumModule? moduleOfLesson(String lessonId) => _moduleOf[lessonId];

  static CurriculumModule? moduleById(String id) {
    for (final m in modules) {
      if (m.id == id) return m;
    }
    return null;
  }

  /// Next lesson in course order, crossing module boundaries; null at the end.
  static Lesson? nextLesson(String lessonId) {
    final i = allLessons.indexWhere((l) => l.id == lessonId);
    if (i < 0 || i + 1 >= allLessons.length) return null;
    return allLessons[i + 1];
  }

  static int get totalXp => modules.fold(0, (s, m) => s + m.totalXp);
  static int get totalMinutes => modules.fold(0, (s, m) => s + m.totalMinutes);
}
