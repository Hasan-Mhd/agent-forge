import 'package:agent_forge/data/curriculum/curriculum.dart';
import 'package:agent_forge/data/curriculum/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final lessons = Curriculum.allLessons;

  test('8 modules with the specified lesson counts', () {
    expect(Curriculum.modules.map((m) => m.number), [1, 2, 3, 4, 5, 6, 7, 8]);
    expect(Curriculum.modules.map((m) => m.lessons.length), [4, 4, 3, 4, 3, 6, 3, 3]);
    expect(lessons.length, 30);
    // One radar axis per module, in order.
    expect(Curriculum.modules.map((m) => m.axis), SkillAxis.values);
  });

  test('lesson ids are unique and follow m<module>-l<n>', () {
    expect(lessons.map((l) => l.id).toSet().length, lessons.length);
    for (final m in Curriculum.modules) {
      for (final (i, l) in m.lessons.indexed) {
        expect(l.id, 'm${m.number}-l${i + 1}');
        expect(Curriculum.moduleOfLesson(l.id), same(m));
      }
    }
  });

  test('every lesson has all required sections', () {
    for (final l in lessons) {
      final where = 'lesson ${l.id}';
      expect(l.concept.trim().length, greaterThan(1500), reason: '$where concept too thin');
      expect(l.concept.contains('## '), isTrue, reason: '$where concept needs a heading');
      expect(l.flow.diagram.trim(), isNotEmpty, reason: where);
      expect(l.code, isNotEmpty, reason: where);
      for (final c in l.code) {
        expect(c.code.trim().split('\n').length, greaterThanOrEqualTo(5), reason: '$where ${c.title}');
        expect(c.language, isNotEmpty);
      }
      expect(l.pitfalls.length, greaterThanOrEqualTo(4), reason: where);
      expect(l.takeaways.length, greaterThanOrEqualTo(4), reason: where);
      expect(l.minutes, inInclusiveRange(10, 40), reason: where);
      expect(l.xp, inInclusiveRange(40, 100), reason: where);
    }
  });

  test('every knowledge check has 3 valid questions', () {
    for (final l in lessons) {
      expect(l.quiz.length, 3, reason: l.id);
      for (final q in l.quiz) {
        expect(q.options.length, greaterThanOrEqualTo(3), reason: '${l.id}: ${q.prompt}');
        expect(q.options.toSet().length, q.options.length, reason: 'duplicate option in ${l.id}');
        expect(q.answer, inInclusiveRange(0, q.options.length - 1), reason: l.id);
        expect(q.explanation.trim(), isNotEmpty, reason: l.id);
      }
    }
  });

  test('answer positions are not all the same (no trivially guessable quizzes)', () {
    final positions = lessons.expand((l) => l.quiz).map((q) => q.answer).toSet();
    expect(positions.length, greaterThan(1));
  });

  test('flow diagrams fit a 320 dp screen (≤ 46 columns)', () {
    final tooWide = [
      for (final l in lessons)
        for (final line in l.flow.diagram.split('\n'))
          if (line.length > 46) '${l.id} (${line.length}): $line',
    ];
    expect(tooWide, isEmpty, reason: tooWide.join('\n'));
  });

  test('no placeholder or escaped-dollar artefacts in content', () {
    final bad = RegExp(r'[Ll]orem ipsum|TODO|TBD|\\\$');
    for (final l in lessons) {
      final text = [
        l.concept,
        l.flow.diagram,
        ...l.code.map((c) => c.code),
        ...l.pitfalls,
        ...l.takeaways,
      ].join('\n');
      expect(bad.hasMatch(text), isFalse, reason: '${l.id}: ${bad.firstMatch(text)?.group(0)}');
    }
  });

  test('lookups and navigation', () {
    expect(Curriculum.lessonById('m5-l2')!.title, contains('MCP'));
    expect(Curriculum.nextLesson('m1-l4')!.id, 'm2-l1'); // crosses modules
    expect(Curriculum.nextLesson('m8-l3'), isNull);
    expect(Curriculum.moduleById('m6')!.lessons.length, 6);
    expect(Curriculum.totalXp, greaterThan(1500));
  });
}
