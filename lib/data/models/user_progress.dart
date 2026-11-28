import '../curriculum/models.dart';

/// Immutable snapshot of the learner's course progress.
///
/// All mutations are pure functions returning a new snapshot, so the rules
/// (XP, streaks, skill scores) are unit-testable without Flutter or storage.
class UserProgress {
  const UserProgress({
    this.completed = const {},
    this.quizBest = const {},
    this.xp = 0,
    this.streak = 0,
    this.bestStreak = 0,
    this.lastActiveDay,
    this.activeDays = const [],
    this.lastLessonId,
    this.awarded = const {},
  });

  /// lessonId → epoch day it was completed.
  final Map<String, int> completed;

  /// lessonId → best knowledge-check score (0..3).
  final Map<String, int> quizBest;
  final int xp;
  final int streak;
  final int bestStreak;
  final int? lastActiveDay;

  /// Sorted epoch days with any learning activity (last [keepDays] kept).
  final List<int> activeDays;
  final String? lastLessonId;

  /// Keys of one-time XP awards already paid (lab challenges etc.).
  final Set<String> awarded;

  static const xpPerCorrectAnswer = 10;
  static const keepDays = 120;

  bool isCompleted(String lessonId) => completed.containsKey(lessonId);

  /// XP level curve: level n needs 150·n·(n+1)/2 total XP (150, 450, 900…).
  int get level {
    var lvl = 1;
    while (xp >= xpForLevel(lvl + 1)) {
      lvl++;
    }
    return lvl;
  }

  static int xpForLevel(int level) => 150 * (level - 1) * level ~/ 2;

  /// 0..1 progress from the current level to the next.
  double get levelProgress {
    final lo = xpForLevel(level);
    final hi = xpForLevel(level + 1);
    return (xp - lo) / (hi - lo);
  }

  /// Streak that is still alive today (a streak whose last day was before
  /// yesterday is shown as 0 until the learner is active again).
  int liveStreak(int today) {
    final last = lastActiveDay;
    if (last == null || today - last > 1) return 0;
    return streak;
  }

  UserProgress registerActivity(int today) {
    final last = lastActiveDay;
    int next;
    if (last == null) {
      next = 1;
    } else if (today == last) {
      next = streak == 0 ? 1 : streak;
    } else if (today == last + 1) {
      next = streak + 1;
    } else if (today < last) {
      // Clock moved backwards (manual date change): don't punish or reward.
      return this;
    } else {
      next = 1;
    }
    final days = [...activeDays];
    if (days.isEmpty || days.last != today) days.add(today);
    final trimmed = days.where((d) => today - d < keepDays).toList();
    return _copy(
      streak: next,
      bestStreak: next > bestStreak ? next : bestStreak,
      lastActiveDay: today,
      activeDays: trimmed,
    );
  }

  UserProgress completeLesson(Lesson lesson, int today) {
    final withActivity = registerActivity(today)._copy(lastLessonId: lesson.id);
    if (isCompleted(lesson.id)) return withActivity;
    return withActivity._copy(
      completed: {...completed, lesson.id: today},
      xp: xp + lesson.xp,
    );
  }

  /// Records a knowledge-check attempt. Only an improvement on the best score
  /// pays XP, so retaking a quiz can't be farmed.
  UserProgress recordQuiz(String lessonId, int correct, int today) {
    final withActivity = registerActivity(today);
    final best = quizBest[lessonId] ?? 0;
    if (correct <= best) return withActivity;
    return withActivity._copy(
      quizBest: {...quizBest, lessonId: correct},
      xp: xp + (correct - best) * xpPerCorrectAnswer,
    );
  }

  UserProgress openLesson(String lessonId) => _copy(lastLessonId: lessonId);

  /// Pays [amount] XP the first time [key] is awarded (e.g. `lab:bug-03`);
  /// later calls only count as activity.
  UserProgress awardOnce(String key, int amount, int today) {
    final withActivity = registerActivity(today);
    if (awarded.contains(key)) return withActivity;
    return withActivity._copy(awarded: {...awarded, key}, xp: xp + amount);
  }

  /// 0..100 skill score for a module: 70% lessons completed, 30% mean of the
  /// best quiz scores (unattempted quizzes count as 0).
  double skillScore(CurriculumModule module) {
    if (module.lessons.isEmpty) return 0;
    final done = module.lessons.where((l) => isCompleted(l.id)).length;
    final quizSum = module.lessons.fold<int>(0, (s, l) => s + (quizBest[l.id] ?? 0));
    final completion = done / module.lessons.length;
    final quiz = quizSum / (module.lessons.length * 3);
    return (completion * 70 + quiz * 30).clamp(0, 100).toDouble();
  }

  int completedIn(CurriculumModule module) =>
      module.lessons.where((l) => isCompleted(l.id)).length;

  // ---- serialisation -------------------------------------------------------

  Map<String, Object?> toJson() => {
        'v': 1,
        'completed': completed,
        'quizBest': quizBest,
        'xp': xp,
        'streak': streak,
        'bestStreak': bestStreak,
        'lastActiveDay': lastActiveDay,
        'activeDays': activeDays,
        'lastLessonId': lastLessonId,
        'awarded': (awarded.toList()..sort()),
      };

  factory UserProgress.fromJson(Map<String, Object?>? json) {
    if (json == null) return const UserProgress();
    Map<String, int> intMap(Object? v) => v is Map
        ? {for (final e in v.entries) e.key.toString(): (e.value as num).toInt()}
        : const {};
    return UserProgress(
      completed: intMap(json['completed']),
      quizBest: intMap(json['quizBest']),
      xp: (json['xp'] as num?)?.toInt() ?? 0,
      streak: (json['streak'] as num?)?.toInt() ?? 0,
      bestStreak: (json['bestStreak'] as num?)?.toInt() ?? 0,
      lastActiveDay: (json['lastActiveDay'] as num?)?.toInt(),
      activeDays: (json['activeDays'] as List?)?.map((e) => (e as num).toInt()).toList() ??
          const [],
      lastLessonId: json['lastLessonId'] as String?,
      awarded: {...?(json['awarded'] as List?)?.cast<String>()},
    );
  }

  UserProgress _copy({
    Map<String, int>? completed,
    Map<String, int>? quizBest,
    int? xp,
    int? streak,
    int? bestStreak,
    int? lastActiveDay,
    List<int>? activeDays,
    String? lastLessonId,
    Set<String>? awarded,
  }) =>
      UserProgress(
        completed: completed ?? this.completed,
        quizBest: quizBest ?? this.quizBest,
        xp: xp ?? this.xp,
        streak: streak ?? this.streak,
        bestStreak: bestStreak ?? this.bestStreak,
        lastActiveDay: lastActiveDay ?? this.lastActiveDay,
        activeDays: activeDays ?? this.activeDays,
        lastLessonId: lastLessonId ?? this.lastLessonId,
        awarded: awarded ?? this.awarded,
      );
}
