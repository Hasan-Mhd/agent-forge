import 'package:agent_forge/data/curriculum/curriculum.dart';
import 'package:agent_forge/features/lesson/lesson_screen.dart';
import 'package:agent_forge/features/roadmap/module_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  testWidgets('dashboard shows radar, level card and a Start card for new learners',
      (tester) async {
    await pumpFullApp(tester);
    expect(find.text('START HERE'), findsOneWidget);
    expect(find.text(Curriculum.allLessons.first.title), findsOneWidget);
    expect(find.text('Level 1'), findsOneWidget);
    expect(find.text('150 XP to level 2'), findsOneWidget);
    await reveal(tester, find.text('Skill radar'));
    expect(find.text('0% overall'), findsOneWidget);
  });

  testWidgets('Start → lesson → complete → back: dashboard updates', (tester) async {
    await pumpFullApp(tester);
    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();
    expect(find.byType(LessonScreen), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing, reason: 'reader is full-screen');

    final first = Curriculum.allLessons.first;
    final complete = find.text('Mark complete · +${first.xp} XP');
    await reveal(tester, complete, step: 600);
    await tester.tap(complete);
    await tester.pumpAndSettle();

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('CONTINUE LEARNING'), findsOneWidget);
    expect(find.text(Curriculum.allLessons[1].title), findsOneWidget);
    expect(find.text('${first.xp}'), findsOneWidget); // total XP stat
    expect(find.text('1/30'), findsOneWidget);
  });

  testWidgets('module card → module screen → lesson tile → reader', (tester) async {
    await pumpFullApp(tester);
    final m4 = Curriculum.moduleById('m4')!;
    await reveal(tester, find.text(m4.title));
    await tester.tap(find.text(m4.title));
    await tester.pumpAndSettle();
    expect(find.byType(ModuleScreen), findsOneWidget);
    expect(find.byType(NavigationBar), findsOneWidget, reason: 'module page stays in the tab');
    expect(find.text('What you will be able to do'), findsOneWidget);

    await reveal(tester, find.text(m4.lessons[2].title));
    await tester.tap(find.text(m4.lessons[2].title));
    await tester.pumpAndSettle();
    expect(find.text('Module 4 · 3/4'), findsOneWidget);
  });

  testWidgets('next-lesson button crosses into the next module', (tester) async {
    await pumpFullApp(tester);
    final m1 = Curriculum.moduleById('m1')!;
    await reveal(tester, find.text(m1.title));
    await tester.tap(find.text(m1.title));
    await tester.pumpAndSettle();
    final last = m1.lessons.last;
    await reveal(tester, find.text(last.title));
    await tester.tap(find.text(last.title));
    await tester.pumpAndSettle();

    final complete = find.text('Mark complete · +${last.xp} XP');
    await reveal(tester, complete, step: 600);
    await tester.tap(complete);
    await tester.pumpAndSettle();
    final next = Curriculum.nextLesson(last.id)!;
    await tester.tap(find.text('Next: ${next.title}'));
    await tester.pumpAndSettle();
    expect(find.text('Module 2 · 1/4'), findsOneWidget);
    expect(find.text(next.title), findsOneWidget);
  });
}
