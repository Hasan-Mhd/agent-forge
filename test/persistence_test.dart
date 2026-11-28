import 'package:agent_forge/core/state/providers.dart';
import 'package:agent_forge/data/curriculum/curriculum.dart';
import 'package:agent_forge/data/models/srs.dart';
import 'package:agent_forge/data/persistence/key_value_store.dart';
import 'package:agent_forge/data/persistence/progress_repository.dart';
import 'package:agent_forge/data/persistence/settings_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Builds a container over [store] so a second container on the same store
/// simulates an app restart.
Future<ProviderContainer> boot(MemoryKeyValueStore store, {int day = 20000}) async {
  final prefs = await SharedPreferences.getInstance();
  final c = ProviderContainer(overrides: [
    progressRepositoryProvider.overrideWithValue(ProgressRepository(store)),
    settingsRepositoryProvider.overrideWithValue(SettingsRepository(prefs)),
    todayProvider.overrideWithValue(() => day),
  ]);
  addTearDown(c.dispose);
  return c;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('progress survives a restart', () async {
    final store = MemoryKeyValueStore();
    final lesson = Curriculum.lessonById('m4-l2')!;
    final a = await boot(store);
    a.read(progressProvider.notifier)
      ..completeLesson(lesson)
      ..recordQuiz(lesson.id, 2);

    final b = await boot(store, day: 20001);
    final p = b.read(progressProvider);
    expect(p.isCompleted(lesson.id), isTrue);
    expect(p.xp, lesson.xp + 20);
    expect(p.lastLessonId, lesson.id);
    b.read(progressProvider.notifier).registerActivity();
    expect(b.read(progressProvider).streak, 2);
  });

  test('notes, bookmarks, labs, projects, SRS and STAR persist', () async {
    final store = MemoryKeyValueStore();
    final a = await boot(store);
    a.read(notesProvider.notifier).save('m1-l1', 'Prefill dominates TTFT');
    a.read(bookmarksProvider.notifier)
      ..toggle('lesson:m1-l1')
      ..toggle('res:karpathy')
      ..toggle('res:karpathy'); // toggled off again
    a.read(labValuesProvider.notifier).set('chunk.size', 512);
    a.read(projectsProvider.notifier)
      ..toggleMilestone('p1', 'webhook')
      ..toggleMilestone('p1', 'scoring')
      ..toggleMilestone('p1', 'webhook') // un-check
      ..setRepoUrl('p1', '  https://github.com/me/lead-engine  ');
    a.read(srsProvider.notifier).review('qa-01', SrsGrade.good);
    a.read(starStoriesProvider.notifier).save(
          const StarStory(id: 's1', questionId: 'b1', situation: 'Prod outage', result: 'MTTR −40%'),
        );

    final b = await boot(store);
    expect(b.read(notesProvider), {'m1-l1': 'Prefill dominates TTFT'});
    expect(b.read(bookmarksProvider), {'lesson:m1-l1'});
    expect(b.read(labValuesProvider)['chunk.size'], 512);
    final project = b.read(projectsProvider)['p1']!;
    expect(project.milestones, {'scoring'});
    expect(project.repoUrl, 'https://github.com/me/lead-engine');
    expect(b.read(srsProvider)['qa-01']!.intervalDays, 1);
    expect(b.read(starStoriesProvider).single.result, 'MTTR −40%');
    expect(b.read(progressProvider).streak, 1, reason: 'a flashcard review counts as activity');
  });

  test('clearing a note deletes it', () async {
    final store = MemoryKeyValueStore();
    final a = await boot(store);
    a.read(notesProvider.notifier)
      ..save('m2-l1', 'x')
      ..save('m2-l1', '   ');
    expect(a.read(notesProvider), isEmpty);
    expect(store.readAll(StoreBox.notes), isEmpty);
  });

  test('reset wipes every domain', () async {
    final store = MemoryKeyValueStore();
    final a = await boot(store);
    a.read(progressProvider.notifier).completeLesson(Curriculum.allLessons.first);
    a.read(notesProvider.notifier).save('m1-l1', 'note');
    a.read(srsProvider.notifier).review('qa-01', SrsGrade.easy);
    await a.read(progressProvider.notifier).reset();

    expect(a.read(progressProvider).xp, 0);
    expect(a.read(notesProvider), isEmpty);
    expect(a.read(srsProvider), isEmpty);
    for (final box in StoreBox.values) {
      expect(store.readAll(box), isEmpty, reason: box.name);
    }
  });

  test('continue-learning points at the first unfinished lesson', () async {
    final store = MemoryKeyValueStore();
    final a = await boot(store);
    expect(a.read(continueLessonProvider)!.id, 'm1-l1');
    final n = a.read(progressProvider.notifier);
    n.completeLesson(Curriculum.lessonById('m1-l1')!);
    expect(a.read(continueLessonProvider)!.id, 'm1-l2');
    n.openLesson('m3-l2'); // opened but unfinished wins
    expect(a.read(continueLessonProvider)!.id, 'm3-l2');
  });

  test('skill radar has one value per module', () async {
    final a = await boot(MemoryKeyValueStore());
    expect(a.read(skillRadarProvider).length, 8);
  });

  test('settings persist and default to dark theme', () async {
    final a = await boot(MemoryKeyValueStore());
    expect(a.read(settingsProvider).themeMode, ThemeMode.dark);
    await a.read(settingsProvider.notifier).toggleTheme();
    await a.read(settingsProvider.notifier)
        .completeOnboarding(LearnerLevel.developer, TargetRole.agentEngineer);

    final b = await boot(MemoryKeyValueStore()); // prefs are shared
    final s = b.read(settingsProvider);
    expect(s.themeMode, ThemeMode.light);
    expect(s.onboarded, isTrue);
    expect(s.level, LearnerLevel.developer);
    expect(s.role, TargetRole.agentEngineer);
  });
}
