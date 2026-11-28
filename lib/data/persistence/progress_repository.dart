import '../models/srs.dart';
import '../models/user_progress.dart';
import 'key_value_store.dart';

/// Per-project portfolio state: completed milestone ids + the GitHub repo link.
class ProjectState {
  const ProjectState({this.milestones = const {}, this.repoUrl = ''});

  final Set<String> milestones;
  final String repoUrl;

  ProjectState copyWith({Set<String>? milestones, String? repoUrl}) => ProjectState(
        milestones: milestones ?? this.milestones,
        repoUrl: repoUrl ?? this.repoUrl,
      );

  Map<String, Object?> toJson() => {'milestones': milestones.toList()..sort(), 'repo': repoUrl};

  factory ProjectState.fromJson(Object? j) {
    if (j is! Map) return const ProjectState();
    return ProjectState(
      milestones: {...?(j['milestones'] as List?)?.cast<String>()},
      repoUrl: j['repo'] as String? ?? '',
    );
  }
}

/// A behavioural interview story in STAR form.
class StarStory {
  const StarStory({
    required this.id,
    required this.questionId,
    this.situation = '',
    this.task = '',
    this.action = '',
    this.result = '',
    this.updatedDay = 0,
  });

  final String id;
  final String questionId;
  final String situation;
  final String task;
  final String action;
  final String result;
  final int updatedDay;

  Map<String, Object?> toJson() => {
        'id': id,
        'q': questionId,
        's': situation,
        't': task,
        'a': action,
        'r': result,
        'day': updatedDay,
      };

  factory StarStory.fromJson(Map<String, Object?> j) => StarStory(
        id: j['id'] as String,
        questionId: j['q'] as String? ?? '',
        situation: j['s'] as String? ?? '',
        task: j['t'] as String? ?? '',
        action: j['a'] as String? ?? '',
        result: j['r'] as String? ?? '',
        updatedDay: (j['day'] as num?)?.toInt() ?? 0,
      );
}

/// Typed access to every persisted learner domain. The only class that knows
/// box names and key layouts.
class ProgressRepository {
  ProgressRepository(this._store);

  final KeyValueStore _store;

  static const _progressKey = 'state';

  // ---- course progress -----------------------------------------------------
  UserProgress loadProgress() =>
      UserProgress.fromJson(_store.read(StoreBox.progress, _progressKey) as Map<String, Object?>?);

  Future<void> saveProgress(UserProgress p) =>
      _store.write(StoreBox.progress, _progressKey, p.toJson());

  // ---- notes (lessonId → text) --------------------------------------------
  Map<String, String> loadNotes() => _store
      .readAll(StoreBox.notes)
      .map((k, v) => MapEntry(k, v as String? ?? ''));

  Future<void> saveNote(String lessonId, String text) => text.trim().isEmpty
      ? _store.delete(StoreBox.notes, lessonId)
      : _store.write(StoreBox.notes, lessonId, text);

  // ---- bookmarks / study queue (ids like `lesson:m1-l2`, `res:karpathy`) -
  Set<String> loadBookmarks() => _store.readAll(StoreBox.bookmarks).keys.toSet();

  Future<void> setBookmark(String id, bool on) =>
      on ? _store.write(StoreBox.bookmarks, id, true) : _store.delete(StoreBox.bookmarks, id);

  // ---- lab sandbox inputs & scores ----------------------------------------
  Map<String, Object?> loadLabs() => _store.readAll(StoreBox.labs);

  Future<void> saveLabValue(String key, Object? value) =>
      _store.write(StoreBox.labs, key, value);

  // ---- portfolio projects --------------------------------------------------
  Map<String, ProjectState> loadProjects() => _store
      .readAll(StoreBox.projects)
      .map((k, v) => MapEntry(k, ProjectState.fromJson(v)));

  Future<void> saveProject(String projectId, ProjectState s) =>
      _store.write(StoreBox.projects, projectId, s.toJson());

  // ---- flashcards SRS ------------------------------------------------------
  Map<String, SrsCard> loadSrs() => _store.readAll(StoreBox.srs).map(
        (k, v) => MapEntry(k, SrsCard.fromJson((v as Map).cast<String, Object?>())),
      );

  Future<void> saveSrs(String cardId, SrsCard card) =>
      _store.write(StoreBox.srs, cardId, card.toJson());

  // ---- STAR stories --------------------------------------------------------
  List<StarStory> loadStories() => _store
      .readAll(StoreBox.star)
      .values
      .map((v) => StarStory.fromJson((v as Map).cast<String, Object?>()))
      .toList()
    ..sort((a, b) => b.updatedDay.compareTo(a.updatedDay));

  Future<void> saveStory(StarStory s) => _store.write(StoreBox.star, s.id, s.toJson());

  Future<void> deleteStory(String id) => _store.delete(StoreBox.star, id);

  // ---- reset ---------------------------------------------------------------
  Future<void> resetAll() async {
    for (final b in StoreBox.values) {
      await _store.clear(b);
    }
  }
}
