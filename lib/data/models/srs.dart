/// Spaced-repetition scheduling for interview flashcards.
///
/// A compact SM-2 variant with Anki-style four-button grading:
/// - **Again**: lapse — relearn today, ease −0.20.
/// - **Hard**: small step (×1.2), ease −0.15.
/// - **Good**: 1 day → 3 days → interval × ease.
/// - **Easy**: bigger jump (× ease × 1.3), ease +0.15.
/// Ease never drops below 1.3, the SM-2 floor that stops "ease hell" spirals.
library;

enum SrsGrade { again, hard, good, easy }

enum Mastery { fresh, learning, reviewing, mastered }

class SrsCard {
  const SrsCard({
    this.ease = initialEase,
    this.intervalDays = 0,
    this.reps = 0,
    this.lapses = 0,
    this.dueDay,
  });

  static const initialEase = 2.5;
  static const minEase = 1.3;
  static const masteredInterval = 21;

  final double ease;
  final int intervalDays;

  /// Consecutive successful reviews since the last lapse.
  final int reps;
  final int lapses;

  /// Epoch day the card is next due; null = never reviewed (due now).
  final int? dueDay;

  bool isDue(int today) => dueDay == null || dueDay! <= today;

  Mastery get mastery {
    if (dueDay == null) return Mastery.fresh;
    if (intervalDays >= masteredInterval) return Mastery.mastered;
    if (reps >= 2) return Mastery.reviewing;
    return Mastery.learning;
  }

  SrsCard review(SrsGrade grade, int today) {
    switch (grade) {
      case SrsGrade.again:
        return SrsCard(
          ease: _clampEase(ease - 0.20),
          intervalDays: 0,
          reps: 0,
          lapses: lapses + 1,
          dueDay: today,
        );
      case SrsGrade.hard:
        final next = reps == 0 ? 1 : _atLeast((intervalDays * 1.2).round(), intervalDays + 1);
        return _advance(next, ease - 0.15, today);
      case SrsGrade.good:
        final next = switch (reps) {
          0 => 1,
          1 => 3,
          _ => _atLeast((intervalDays * ease).round(), intervalDays + 1),
        };
        return _advance(next, ease, today);
      case SrsGrade.easy:
        final next = reps == 0
            ? 3
            : _atLeast((intervalDays * ease * 1.3).round(), intervalDays + 2);
        return _advance(next, ease + 0.15, today);
    }
  }

  SrsCard _advance(int interval, double newEase, int today) => SrsCard(
        ease: _clampEase(newEase),
        intervalDays: interval,
        reps: reps + 1,
        lapses: lapses,
        dueDay: today + interval,
      );

  static double _clampEase(double e) => e < minEase ? minEase : e;
  static int _atLeast(int v, int min) => v < min ? min : v;

  Map<String, Object?> toJson() => {
        'ease': ease,
        'interval': intervalDays,
        'reps': reps,
        'lapses': lapses,
        'due': dueDay,
      };

  factory SrsCard.fromJson(Map<String, Object?> j) => SrsCard(
        ease: (j['ease'] as num?)?.toDouble() ?? initialEase,
        intervalDays: (j['interval'] as num?)?.toInt() ?? 0,
        reps: (j['reps'] as num?)?.toInt() ?? 0,
        lapses: (j['lapses'] as num?)?.toInt() ?? 0,
        dueDay: (j['due'] as num?)?.toInt(),
      );
}
