import 'package:hive_ce_flutter/hive_flutter.dart';

/// The persisted domains. Each maps to one Hive box.
enum StoreBox { progress, notes, bookmarks, labs, projects, srs, star }

/// Minimal async-free key/value contract over JSON-compatible values
/// (String, num, bool, null, List and Map of those).
///
/// Hive keeps boxes in memory after opening, so reads are synchronous, and
/// writes are fire-and-forget (Hive persists them in order).
abstract interface class KeyValueStore {
  Object? read(StoreBox box, String key);
  Future<void> write(StoreBox box, String key, Object? value);
  Future<void> delete(StoreBox box, String key);
  Map<String, Object?> readAll(StoreBox box);
  Future<void> clear(StoreBox box);
}

class HiveKeyValueStore implements KeyValueStore {
  HiveKeyValueStore._(this._boxes);

  final Map<StoreBox, Box<dynamic>> _boxes;

  static Future<HiveKeyValueStore> open() async {
    await Hive.initFlutter('agent_forge');
    final boxes = <StoreBox, Box<dynamic>>{};
    final recovered = <String>[];
    for (final b in StoreBox.values) {
      try {
        boxes[b] = await Hive.openBox<dynamic>(b.name);
      } catch (_) {
        // A corrupted box must not brick the app: drop it and start that
        // domain fresh. Other domains keep their data.
        await Hive.deleteBoxFromDisk(b.name);
        boxes[b] = await Hive.openBox<dynamic>(b.name);
        recovered.add(b.name);
      }
    }
    return HiveKeyValueStore._(boxes)..recoveredBoxes = recovered;
  }

  /// Boxes that were unreadable at startup and had to be reset.
  List<String> recoveredBoxes = const [];

  @override
  Object? read(StoreBox box, String key) => _normalize(_boxes[box]!.get(key));

  @override
  Future<void> write(StoreBox box, String key, Object? value) =>
      _boxes[box]!.put(key, value);

  @override
  Future<void> delete(StoreBox box, String key) => _boxes[box]!.delete(key);

  @override
  Map<String, Object?> readAll(StoreBox box) {
    final b = _boxes[box]!;
    return {for (final k in b.keys) k.toString(): _normalize(b.get(k))};
  }

  @override
  Future<void> clear(StoreBox box) => _boxes[box]!.clear();

  /// Hive returns `Map<dynamic, dynamic>` / `List<dynamic>`; convert to the
  /// String-keyed shapes the repository expects.
  static Object? _normalize(Object? v) {
    if (v is Map) {
      return {for (final e in v.entries) e.key.toString(): _normalize(e.value)};
    }
    if (v is List) return v.map(_normalize).toList();
    return v;
  }
}

/// In-memory implementation used by tests and as a safe fallback.
class MemoryKeyValueStore implements KeyValueStore {
  final Map<StoreBox, Map<String, Object?>> _data = {
    for (final b in StoreBox.values) b: <String, Object?>{},
  };

  @override
  Object? read(StoreBox box, String key) => _data[box]![key];

  @override
  Future<void> write(StoreBox box, String key, Object? value) async =>
      _data[box]![key] = value;

  @override
  Future<void> delete(StoreBox box, String key) async => _data[box]!.remove(key);

  @override
  Map<String, Object?> readAll(StoreBox box) => Map.of(_data[box]!);

  @override
  Future<void> clear(StoreBox box) async => _data[box]!.clear();
}
