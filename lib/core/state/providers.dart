import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/curriculum/curriculum.dart';
import '../../data/curriculum/models.dart';
import '../../data/models/day.dart';
import '../../data/models/srs.dart';
import '../../data/models/user_progress.dart';
import '../../data/persistence/progress_repository.dart';
import '../../data/persistence/settings_repository.dart';

// ---- infrastructure (overridden in main() and in tests) --------------------

final progressRepositoryProvider = Provider<ProgressRepository>(
  (ref) => throw UnimplementedError('Override progressRepositoryProvider in main()'),
);

final settingsRepositoryProvider = Provider<SettingsRepository>(
  (ref) => throw UnimplementedError('Override settingsRepositoryProvider in main()'),
);

/// Today's epoch day. Overridable so tests can time-travel streaks and SRS.
final todayProvider = Provider<int Function()>((ref) => Day.today);

// ---- settings ---------------------------------------------------------------

class SettingsNotifier extends Notifier<AppSettings> {
  @override
  AppSettings build() => ref.read(settingsRepositoryProvider).load();

  Future<void> _set(AppSettings s) async {
    state = s;
    await ref.read(settingsRepositoryProvider).save(s);
  }

  Future<void> setThemeMode(ThemeMode m) => _set(state.copyWith(themeMode: m));

  Future<void> toggleTheme() => setThemeMode(
        state.themeMode == ThemeMode.light ? ThemeMode.dark : ThemeMode.light,
      );

  Future<void> completeOnboarding(LearnerLevel level, TargetRole role) =>
      _set(state.copyWith(onboarded: true, level: level, role: role));

  Future<void> setProfile({LearnerLevel? level, TargetRole? role}) =>
      _set(state.copyWith(level: level, role: role));
}

final settingsProvider =
    NotifierProvider<SettingsNotifier, AppSettings>(SettingsNotifier.new);

// ---- course progress --------------------------------------------------------

class ProgressNotifier extends Notifier<UserProgress> {
  @override
  UserProgress build() => ref.read(progressRepositoryProvider).loadProgress();

  int get _today => ref.read(todayProvider)();

  void _commit(UserProgress next) {
    state = next;
    ref.read(progressRepositoryProvider).saveProgress(next);
  }

  void openLesson(String lessonId) => _commit(state.openLesson(lessonId));

  void completeLesson(Lesson lesson) => _commit(state.completeLesson(lesson, _today));

  void recordQuiz(String lessonId, int correct) =>
      _commit(state.recordQuiz(lessonId, correct, _today));

  /// Any learning action (lab run, flashcard review) keeps the streak alive.
  void registerActivity() => _commit(state.registerActivity(_today));

  /// One-time XP award (lab challenge solved, etc.). Returns the XP gained,
  /// 0 if [key] was already awarded.
  int awardOnce(String key, int amount) {
    final before = state.xp;
    _commit(state.awardOnce(key, amount, _today));
    return state.xp - before;
  }

  Future<void> reset() async {
    await ref.read(progressRepositoryProvider).resetAll();
    state = const UserProgress();
    ref
      ..invalidate(notesProvider)
      ..invalidate(bookmarksProvider)
      ..invalidate(labValuesProvider)
      ..invalidate(projectsProvider)
      ..invalidate(srsProvider)
      ..invalidate(starStoriesProvider);
  }
}

final progressProvider =
    NotifierProvider<ProgressNotifier, UserProgress>(ProgressNotifier.new);

/// Skill radar values (0..100) in module order.
final skillRadarProvider = Provider<List<double>>((ref) {
  final p = ref.watch(progressProvider);
  return [for (final m in Curriculum.modules) p.skillScore(m)];
});

/// The lesson the "Continue learning" card should open: the last opened lesson
/// if unfinished, otherwise the first incomplete lesson in course order.
final continueLessonProvider = Provider<Lesson?>((ref) {
  final p = ref.watch(progressProvider);
  final last = p.lastLessonId == null ? null : Curriculum.lessonById(p.lastLessonId!);
  if (last != null && !p.isCompleted(last.id)) return last;
  for (final l in Curriculum.allLessons) {
    if (!p.isCompleted(l.id)) return l;
  }
  return null; // course finished
});

// ---- notes --------------------------------------------------------------------

class NotesNotifier extends Notifier<Map<String, String>> {
  @override
  Map<String, String> build() => ref.read(progressRepositoryProvider).loadNotes();

  void save(String lessonId, String text) {
    final next = {...state};
    if (text.trim().isEmpty) {
      next.remove(lessonId);
    } else {
      next[lessonId] = text;
    }
    state = next;
    ref.read(progressRepositoryProvider).saveNote(lessonId, text);
  }
}

final notesProvider =
    NotifierProvider<NotesNotifier, Map<String, String>>(NotesNotifier.new);

// ---- bookmarks / study queue -------------------------------------------------

class BookmarksNotifier extends Notifier<Set<String>> {
  @override
  Set<String> build() => ref.read(progressRepositoryProvider).loadBookmarks();

  void toggle(String id) {
    final on = !state.contains(id);
    state = on ? {...state, id} : ({...state}..remove(id));
    ref.read(progressRepositoryProvider).setBookmark(id, on);
  }
}

final bookmarksProvider =
    NotifierProvider<BookmarksNotifier, Set<String>>(BookmarksNotifier.new);

// ---- lab sandbox values ------------------------------------------------------

class LabValuesNotifier extends Notifier<Map<String, Object?>> {
  @override
  Map<String, Object?> build() => ref.read(progressRepositoryProvider).loadLabs();

  void set(String key, Object? value) {
    state = {...state, key: value};
    ref.read(progressRepositoryProvider).saveLabValue(key, value);
  }
}

final labValuesProvider =
    NotifierProvider<LabValuesNotifier, Map<String, Object?>>(LabValuesNotifier.new);

// ---- portfolio projects ------------------------------------------------------

class ProjectsNotifier extends Notifier<Map<String, ProjectState>> {
  @override
  Map<String, ProjectState> build() => ref.read(progressRepositoryProvider).loadProjects();

  void _put(String id, ProjectState s) {
    state = {...state, id: s};
    ref.read(progressRepositoryProvider).saveProject(id, s);
  }

  void toggleMilestone(String projectId, String milestoneId) {
    final cur = state[projectId] ?? const ProjectState();
    final set = {...cur.milestones};
    if (!set.remove(milestoneId)) set.add(milestoneId);
    _put(projectId, cur.copyWith(milestones: set));
  }

  void setRepoUrl(String projectId, String url) =>
      _put(projectId, (state[projectId] ?? const ProjectState()).copyWith(repoUrl: url.trim()));
}

final projectsProvider =
    NotifierProvider<ProjectsNotifier, Map<String, ProjectState>>(ProjectsNotifier.new);

// ---- flashcards SRS ----------------------------------------------------------

class SrsNotifier extends Notifier<Map<String, SrsCard>> {
  @override
  Map<String, SrsCard> build() => ref.read(progressRepositoryProvider).loadSrs();

  void review(String cardId, SrsGrade grade) {
    final today = ref.read(todayProvider)();
    final next = (state[cardId] ?? const SrsCard()).review(grade, today);
    state = {...state, cardId: next};
    ref.read(progressRepositoryProvider).saveSrs(cardId, next);
    ref.read(progressProvider.notifier).registerActivity();
  }
}

final srsProvider = NotifierProvider<SrsNotifier, Map<String, SrsCard>>(SrsNotifier.new);

// ---- STAR stories ------------------------------------------------------------

class StarStoriesNotifier extends Notifier<List<StarStory>> {
  @override
  List<StarStory> build() => ref.read(progressRepositoryProvider).loadStories();

  void save(StarStory story) {
    final s = StarStory(
      id: story.id,
      questionId: story.questionId,
      situation: story.situation,
      task: story.task,
      action: story.action,
      result: story.result,
      updatedDay: ref.read(todayProvider)(),
    );
    state = [s, ...state.where((e) => e.id != s.id)];
    ref.read(progressRepositoryProvider).saveStory(s);
  }

  void delete(String id) {
    state = state.where((e) => e.id != id).toList();
    ref.read(progressRepositoryProvider).deleteStory(id);
  }
}

final starStoriesProvider =
    NotifierProvider<StarStoriesNotifier, List<StarStory>>(StarStoriesNotifier.new);
