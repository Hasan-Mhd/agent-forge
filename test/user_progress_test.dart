import 'package:agent_forge/data/curriculum/curriculum.dart';
import 'package:agent_forge/data/models/day.dart';
import 'package:agent_forge/data/models/user_progress.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final l1 = Curriculum.lessonById('m1-l1')!;
  final l2 = Curriculum.lessonById('m1-l2')!;
  const d = 20000; // an arbitrary epoch day

  group('streak', () {
    test('first activity starts a 1-day streak', () {
      final p = const UserProgress().registerActivity(d);
      expect(p.streak, 1);
      expect(p.bestStreak, 1);
      expect(p.lastActiveDay, d);
    });

    test('same day does not increase, next day does', () {
      var p = const UserProgress().registerActivity(d);
      p = p.registerActivity(d);
      expect(p.streak, 1);
      p = p.registerActivity(d + 1).registerActivity(d + 2);
      expect(p.streak, 3);
      expect(p.bestStreak, 3);
    });

    test('a missed day resets to 1 but keeps the best streak', () {
      var p = const UserProgress().registerActivity(d).registerActivity(d + 1);
      p = p.registerActivity(d + 3);
      expect(p.streak, 1);
      expect(p.bestStreak, 2);
    });

    test('liveStreak shows 0 once the streak is broken, before new activity', () {
      final p = const UserProgress().registerActivity(d).registerActivity(d + 1);
      expect(p.liveStreak(d + 1), 2);
      expect(p.liveStreak(d + 2), 2); // still alive "today" until midnight passes
      expect(p.liveStreak(d + 3), 0);
    });

    test('clock moving backwards changes nothing', () {
      final p = const UserProgress().registerActivity(d);
      expect(identical(p.registerActivity(d - 5), p), isTrue);
    });

    test('activeDays deduplicates and trims to the retention window', () {
      var p = const UserProgress();
      for (var i = 0; i < 130; i++) {
        p = p.registerActivity(d + i).registerActivity(d + i);
      }
      expect(p.activeDays.length, UserProgress.keepDays);
      expect(p.activeDays.last, d + 129);
    });
  });

  group('XP', () {
    test('completing a lesson awards its XP once', () {
      var p = const UserProgress().completeLesson(l1, d);
      expect(p.xp, l1.xp);
      expect(p.isCompleted(l1.id), isTrue);
      p = p.completeLesson(l1, d + 1);
      expect(p.xp, l1.xp, reason: 'no double award');
      expect(p.streak, 2, reason: 'but revisiting still counts as activity');
    });

    test('quiz pays only for improvements on the best score', () {
      var p = const UserProgress().recordQuiz(l1.id, 1, d);
      expect(p.xp, 10);
      p = p.recordQuiz(l1.id, 1, d);
      expect(p.xp, 10);
      p = p.recordQuiz(l1.id, 3, d);
      expect(p.xp, 30);
      expect(p.quizBest[l1.id], 3);
      p = p.recordQuiz(l1.id, 0, d);
      expect(p.xp, 30);
      expect(p.quizBest[l1.id], 3);
    });

    test('level curve: 150, 450, 900 XP thresholds', () {
      expect(UserProgress.xpForLevel(1), 0);
      expect(UserProgress.xpForLevel(2), 150);
      expect(UserProgress.xpForLevel(3), 450);
      expect(UserProgress.xpForLevel(4), 900);
      expect(const UserProgress(xp: 149).level, 1);
      expect(const UserProgress(xp: 150).level, 2);
      expect(const UserProgress(xp: 300).levelProgress, closeTo(0.5, 1e-9));
    });
  });

  group('skill score', () {
    final m1 = Curriculum.modules.first;

    test('0 with no progress, 100 with everything done and perfect quizzes', () {
      expect(const UserProgress().skillScore(m1), 0);
      var p = const UserProgress();
      for (final l in m1.lessons) {
        p = p.completeLesson(l, d).recordQuiz(l.id, 3, d);
      }
      expect(p.skillScore(m1), 100);
    });

    test('weights: 70% completion, 30% quizzes', () {
      // 2 of 4 lessons done, no quizzes → 35
      var p = const UserProgress().completeLesson(l1, d).completeLesson(l2, d);
      expect(p.skillScore(m1), closeTo(35, 1e-9));
      // plus one perfect quiz (3 of 12 points) → 35 + 7.5
      p = p.recordQuiz(l1.id, 3, d);
      expect(p.skillScore(m1), closeTo(42.5, 1e-9));
    });
  });

  test('JSON round-trip preserves everything', () {
    final p = const UserProgress()
        .completeLesson(l1, d)
        .recordQuiz(l1.id, 2, d)
        .registerActivity(d + 1)
        .openLesson(l2.id);
    final back = UserProgress.fromJson(p.toJson());
    expect(back.completed, p.completed);
    expect(back.quizBest, p.quizBest);
    expect(back.xp, p.xp);
    expect(back.streak, p.streak);
    expect(back.bestStreak, p.bestStreak);
    expect(back.lastActiveDay, p.lastActiveDay);
    expect(back.activeDays, p.activeDays);
    expect(back.lastLessonId, l2.id);
  });

  test('fromJson tolerates null and missing fields', () {
    expect(UserProgress.fromJson(null).xp, 0);
    expect(UserProgress.fromJson({'xp': 40}).completed, isEmpty);
  });

  test('Day uses the local calendar date, not the instant', () {
    final late = DateTime(2026, 3, 29, 23, 59);
    final early = DateTime(2026, 3, 30, 0, 1);
    expect(Day.fromDate(early) - Day.fromDate(late), 1);
    expect(Day.fromDate(DateTime(2026, 3, 29, 1)), Day.fromDate(late));
    expect(Day.toDate(Day.fromDate(late)), DateTime.utc(2026, 3, 29));
  });
}
