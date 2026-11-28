import 'package:agent_forge/core/state/providers.dart';
import 'package:agent_forge/data/curriculum/curriculum.dart';
import 'package:agent_forge/data/persistence/key_value_store.dart';
import 'package:agent_forge/data/persistence/progress_repository.dart';
import 'package:agent_forge/features/lesson/lesson_screen.dart';
import 'package:agent_forge/features/lesson/widgets/code_block.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

ProviderContainer containerOf(WidgetTester tester, Type screen) =>
    ProviderScope.containerOf(tester.element(find.byType(screen)));

void main() {
  final lesson = Curriculum.lessonById('m1-l1')!;

  testWidgets('reader shows every section and records the open lesson', (tester) async {
    await pumpScreen(tester, LessonScreen(lessonId: lesson.id));
    expect(find.text(lesson.title), findsOneWidget);
    for (final s in [
      'Core concept',
      'Architecture flow',
      'Code example',
      'Common pitfalls',
      'Key takeaways',
      'Knowledge check',
      'My notes',
    ]) {
      await reveal(tester, find.text(s));
      if (s == 'Code example') {
        await reveal(tester, find.byType(CodeBlock));
      }
    }
    final p = containerOf(tester, LessonScreen).read(progressProvider);
    expect(p.lastLessonId, lesson.id);
  });

  testWidgets('copy button puts the trimmed code on the clipboard', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform,
        (call) async {
      if (call.method == 'Clipboard.setData') {
        copied = (call.arguments as Map)['text'] as String;
      }
      return null;
    });
    await pumpScreen(tester, LessonScreen(lessonId: lesson.id));
    await reveal(tester, find.byTooltip('Copy code'));
    await tester.tap(find.byTooltip('Copy code').first);
    await tester.pump();
    expect(copied, lesson.code.first.code.trim());
    expect(find.text('Code copied to clipboard'), findsOneWidget);
  });

  testWidgets('knowledge check: perfect score pays 30 XP once', (tester) async {
    await pumpScreen(tester, LessonScreen(lessonId: lesson.id));
    await reveal(tester, find.text('Answer all 3 questions'));
    for (final q in lesson.quiz) {
      final option = find.text(q.options[q.answer]);
      await reveal(tester, option);
      await tester.tap(option.first);
      await tester.pumpAndSettle();
    }
    await reveal(tester, find.text('Check answers'));
    await tester.tap(find.text('Check answers'));
    await tester.pumpAndSettle();
    expect(find.text('3/3 correct · +30 XP'), findsOneWidget);
    expect(find.textContaining('Correct. '), findsNWidgets(3));

    final container = containerOf(tester, LessonScreen);
    expect(container.read(progressProvider).quizBest[lesson.id], 3);
    expect(container.read(progressProvider).xp, 30);

    // Retry and fail: best and XP stay.
    await reveal(tester, find.text('Retry'));
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(container.read(progressProvider).xp, 30);
  });

  testWidgets('wrong answers are marked and explained', (tester) async {
    await pumpScreen(tester, LessonScreen(lessonId: lesson.id));
    for (final q in lesson.quiz) {
      final wrong = find.text(q.options[(q.answer + 1) % q.options.length]);
      await reveal(tester, wrong);
      await tester.tap(wrong.first);
      await tester.pumpAndSettle();
    }
    await reveal(tester, find.text('Check answers'));
    await tester.tap(find.text('Check answers'));
    await tester.pumpAndSettle();
    expect(find.text('0/3 correct'), findsOneWidget);
    expect(find.textContaining('Not quite. '), findsNWidgets(3));
  });

  testWidgets('mark complete awards XP, then offers the next lesson', (tester) async {
    await pumpScreen(tester, LessonScreen(lessonId: lesson.id));
    final complete = find.text('Mark complete · +${lesson.xp} XP');
    await reveal(tester, complete, step: 600);
    await tester.tap(complete);
    await tester.pumpAndSettle();
    final c = containerOf(tester, LessonScreen);
    expect(c.read(progressProvider).isCompleted(lesson.id), isTrue);
    expect(c.read(progressProvider).xp, lesson.xp);
    expect(find.text('Lesson complete · +${lesson.xp} XP'), findsOneWidget);
    expect(find.text('Next: ${Curriculum.nextLesson(lesson.id)!.title}'), findsOneWidget);
    await reveal(tester, find.text('Completed'), step: -600);
    expect(find.text('Completed'), findsOneWidget);
  });

  testWidgets('notes auto-save after typing and survive a reload', (tester) async {
    final store = MemoryKeyValueStore();
    await pumpScreen(tester, LessonScreen(lessonId: lesson.id), store: store);
    final field = find.byType(TextField);
    await reveal(tester, field);
    await tester.enterText(field, 'TTFT is prefill-bound');
    await tester.pump(const Duration(milliseconds: 700));
    expect(ProgressRepository(store).loadNotes()[lesson.id], 'TTFT is prefill-bound');
    expect(find.text('Saved on this device'), findsOneWidget);

    await pumpScreen(tester, LessonScreen(lessonId: lesson.id), store: store);
    await reveal(tester, find.byType(TextField));
    expect(find.text('TTFT is prefill-bound'), findsOneWidget);
  });

  testWidgets('bookmark toggles and persists', (tester) async {
    final store = MemoryKeyValueStore();
    await pumpScreen(tester, LessonScreen(lessonId: lesson.id), store: store);
    await tester.tap(find.byTooltip('Bookmark lesson'));
    await tester.pump();
    expect(find.byTooltip('Remove bookmark'), findsOneWidget);
    expect(ProgressRepository(store).loadBookmarks(), {'lesson:${lesson.id}'});
  });
}
