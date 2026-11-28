import 'package:agent_forge/data/models/srs.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const today = 20000;

  test('a new card is fresh and due now', () {
    const c = SrsCard();
    expect(c.isDue(today), isTrue);
    expect(c.mastery, Mastery.fresh);
  });

  test('Good ladder: 1 day, 3 days, then interval × ease', () {
    var c = const SrsCard().review(SrsGrade.good, today);
    expect(c.intervalDays, 1);
    expect(c.dueDay, today + 1);
    expect(c.isDue(today), isFalse);
    c = c.review(SrsGrade.good, today + 1);
    expect(c.intervalDays, 3);
    c = c.review(SrsGrade.good, today + 4);
    expect(c.intervalDays, (3 * 2.5).round()); // 8
    expect(c.ease, 2.5);
    expect(c.mastery, Mastery.reviewing);
  });

  test('Again lapses: due today, reps reset, ease −0.2', () {
    var c = const SrsCard().review(SrsGrade.good, today).review(SrsGrade.good, today + 1);
    c = c.review(SrsGrade.again, today + 4);
    expect(c.reps, 0);
    expect(c.lapses, 1);
    expect(c.intervalDays, 0);
    expect(c.dueDay, today + 4);
    expect(c.ease, closeTo(2.3, 1e-9));
    expect(c.mastery, Mastery.learning);
  });

  test('Hard grows slower than Good, Easy faster', () {
    final base = const SrsCard()
        .review(SrsGrade.good, today)
        .review(SrsGrade.good, today + 1); // interval 3
    final hard = base.review(SrsGrade.hard, today + 4);
    final good = base.review(SrsGrade.good, today + 4);
    final easy = base.review(SrsGrade.easy, today + 4);
    expect(hard.intervalDays, lessThan(good.intervalDays));
    expect(easy.intervalDays, greaterThan(good.intervalDays));
    expect(hard.intervalDays, greaterThan(base.intervalDays), reason: 'always moves forward');
    expect(hard.ease, closeTo(2.35, 1e-9));
    expect(easy.ease, closeTo(2.65, 1e-9));
  });

  test('ease never drops below the 1.3 floor', () {
    var c = const SrsCard();
    for (var i = 0; i < 20; i++) {
      c = c.review(SrsGrade.again, today);
    }
    expect(c.ease, SrsCard.minEase);
  });

  test('reaching a 21-day interval counts as mastered', () {
    var c = const SrsCard();
    var day = today;
    while (c.intervalDays < SrsCard.masteredInterval) {
      c = c.review(SrsGrade.easy, day);
      day = c.dueDay!;
    }
    expect(c.mastery, Mastery.mastered);
  });

  test('JSON round-trip', () {
    final c = const SrsCard().review(SrsGrade.easy, today).review(SrsGrade.hard, today + 3);
    final back = SrsCard.fromJson(c.toJson());
    expect(back.ease, c.ease);
    expect(back.intervalDays, c.intervalDays);
    expect(back.reps, c.reps);
    expect(back.lapses, c.lapses);
    expect(back.dueDay, c.dueDay);
  });
}
