// Renders every Roadmap-tab screen (dashboard, 8 modules, 30 lessons) at a
// narrow 320 dp and a typical 390 dp width, scrolling each to the end, and
// fails on any layout overflow or exception.
import 'package:agent_forge/data/curriculum/curriculum.dart';
import 'package:agent_forge/features/lesson/lesson_screen.dart';
import 'package:agent_forge/features/roadmap/module_screen.dart';
import 'package:agent_forge/features/roadmap/roadmap_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  for (final width in [320.0, 390.0]) {
    final size = Size(width, 720);

    testWidgets('dashboard @${width.toInt()}dp (dark + light)', (tester) async {
      for (final dark in [true, false]) {
        await pumpScreen(tester, const RoadmapScreen(), size: size, dark: dark);
        await reveal(tester, find.text(Curriculum.modules.last.title));
        expect(tester.takeException(), isNull);
      }
    });

    for (final m in Curriculum.modules) {
      testWidgets('module ${m.number} @${width.toInt()}dp', (tester) async {
        await pumpScreen(tester, ModuleScreen(moduleId: m.id), size: size);
        await reveal(tester, find.text(m.lessons.last.title));
        expect(tester.takeException(), isNull);
      });
    }

    for (final l in Curriculum.allLessons) {
      testWidgets('lesson ${l.id} @${width.toInt()}dp', (tester) async {
        final module = Curriculum.moduleOfLesson(l.id)!;
        await pumpScreen(tester, LessonScreen(lessonId: l.id), size: size);
        await reveal(tester, find.text('Back to Module ${module.number}'), step: 600);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('unknown ids show a not-found screen', (tester) async {
    await pumpScreen(tester, const LessonScreen(lessonId: 'nope'));
    expect(find.text('That lesson does not exist.'), findsOneWidget);
    await pumpScreen(tester, const ModuleScreen(moduleId: 'm99'));
    expect(find.text('That module does not exist.'), findsOneWidget);
  });
}
