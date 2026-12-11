import 'dart:convert';

import 'package:flutter/services.dart';

import '../../features/puzzle/geometry/jigsaw_geometry.dart';
import 'level_orientation.dart';

export 'level_orientation.dart';

/// `pieceCount = 10 × ceil(level / 10)` for landscape levels 1–500.
/// Portrait level N + 500 reuses the piece count of landscape level N.
int pieceCountForLevel(int level) => 10 * ((level + 9) ~/ 10);

/// A portrait level's id is its landscape twin's id plus this offset.
const int kPortraitLevelOffset = 500;

/// The landscape board. Use [LevelOrientation] for anything level-specific.
const double kImageWidth = 1600, kImageHeight = 1200;

class PuzzleLevel {
  const PuzzleLevel({
    required this.id,
    required this.collectionId,
    required this.imageId,
    required this.title,
    required this.description,
    required this.pieceCount,
    required this.rows,
    required this.cols,
    required this.merges,
    required this.seed,
    required this.rotation,
    required this.tier,
    required this.difficulty,
    required this.rewardCoins,
    required this.image,
    required this.thumbnail,
    required this.estimatedMinutes,
    this.orientation = LevelOrientation.landscape,
    this.category,
  });

  final LevelOrientation orientation;
  final String? category;
  final int id, pieceCount, rows, cols, seed, tier, rewardCoins, estimatedMinutes;
  final String collectionId, imageId, title, description, difficulty, image, thumbnail;
  final List<List<int>> merges;
  final bool rotation;

  factory PuzzleLevel.fromJson(Map<String, dynamic> j) => PuzzleLevel(
        id: j['levelId'] as int,
        collectionId: j['collectionId'] as String,
        imageId: j['imageId'] as String,
        title: j['title'] as String,
        description: j['description'] as String,
        pieceCount: j['pieceCount'] as int,
        rows: j['rows'] as int,
        cols: j['cols'] as int,
        merges: [for (final m in j['merges'] as List) (m as List).cast<int>()],
        seed: j['seed'] as int,
        rotation: j['rotation'] as bool,
        tier: j['tier'] as int,
        difficulty: j['difficulty'] as String,
        rewardCoins: j['rewardCoins'] as int,
        image: j['image'] as String,
        thumbnail: j['thumbnail'] as String,
        estimatedMinutes: j['estimatedMinutes'] as int,
        orientation: LevelOrientation.fromName(j['orientation'] as String?),
        category: j['category'] as String?,
      );

  bool get isPortrait => orientation == LevelOrientation.portrait;

  PuzzleSpec get spec => PuzzleSpec(rows: rows, cols: cols, seed: seed, width: orientation.width, height: orientation.height, merges: merges);
}

class PuzzleCollection {
  const PuzzleCollection({required this.id, required this.order, required this.title, required this.description, required this.firstLevel, required this.lastLevel, required this.cover, this.orientation = LevelOrientation.landscape});
  final String id, title, description, cover;
  final int order, firstLevel, lastLevel;
  final LevelOrientation orientation;

  factory PuzzleCollection.fromJson(Map<String, dynamic> j) => PuzzleCollection(
        id: j['id'] as String,
        order: j['order'] as int,
        title: j['title'] as String,
        description: j['description'] as String,
        firstLevel: j['firstLevel'] as int,
        lastLevel: j['lastLevel'] as int,
        cover: j['cover'] as String,
        orientation: LevelOrientation.fromName(j['orientation'] as String?),
      );
}

/// Every level the game knows, landscape (1–500) and portrait (501–1000).
///
/// Level ids need not be contiguous: a portrait level exists only once its
/// image and JSON row are added, so look levels up by id, never by index.
class LevelCatalog {
  LevelCatalog(Iterable<PuzzleLevel> levels, Iterable<PuzzleCollection> collections)
      : levels = List.unmodifiable([...levels]..sort((a, b) => a.id.compareTo(b.id))),
        collections = List.unmodifiable([...collections]..sort((a, b) => a.order.compareTo(b.order))) {
    for (final l in this.levels) {
      _byId[l.id] = l;
    }
  }

  static const levelsAsset = 'assets/data/levels.json';
  static const collectionsAsset = 'assets/data/collections.json';
  static const portraitLevelsAsset = 'assets/data/portrait_levels.json';
  static const portraitCollectionsAsset = 'assets/data/portrait_collections.json';

  final List<PuzzleLevel> levels;
  final List<PuzzleCollection> collections;
  final Map<int, PuzzleLevel> _byId = {};
  final Map<LevelOrientation, List<PuzzleLevel>> _tracks = {};

  bool contains(int id) => _byId.containsKey(id);
  PuzzleLevel level(int id) => _byId[id] ?? (throw ArgumentError.value(id, 'id', 'no such level'));
  PuzzleCollection collection(String id) => collections.firstWhere((c) => c.id == id);
  PuzzleCollection collectionOf(PuzzleLevel l) => collection(l.collectionId);

  /// The levels of [c] that exist today, in id order.
  List<PuzzleLevel> levelsOf(PuzzleCollection c) => [
        for (final l in levels)
          if (l.id >= c.firstLevel && l.id <= c.lastLevel && l.orientation == c.orientation) l,
      ];

  /// Levels of one orientation in play order. Each track unlocks on its own.
  List<PuzzleLevel> track(LevelOrientation o) => _tracks[o] ??= List.unmodifiable(levels.where((l) => l.orientation == o));

  /// The level after [l] in its own orientation track, if any.
  PuzzleLevel? next(PuzzleLevel l) {
    final t = track(l.orientation);
    final i = t.indexWhere((x) => x.id == l.id);
    return i >= 0 && i + 1 < t.length ? t[i + 1] : null;
  }

  /// A view holding only the levels [f] allows, and the collections that still have levels.
  LevelCatalog filtered(OrientationFilter f) {
    final kept = [for (final l in levels) if (f.allows(l.orientation)) l];
    final used = {for (final l in kept) l.collectionId};
    return LevelCatalog(kept, collections.where((c) => f.allows(c.orientation) && used.contains(c.id)));
  }

  static LevelCatalog parse(String levelsJson, String collectionsJson, {String? portraitLevelsJson, String? portraitCollectionsJson}) {
    List<Map<String, dynamic>> rows(String? json) => json == null ? const [] : [for (final j in jsonDecode(json) as List) j as Map<String, dynamic>];
    return LevelCatalog(
      [for (final j in [...rows(levelsJson), ...rows(portraitLevelsJson)]) PuzzleLevel.fromJson(j)],
      [for (final j in [...rows(collectionsJson), ...rows(portraitCollectionsJson)]) PuzzleCollection.fromJson(j)],
    );
  }

  static Future<LevelCatalog> load() async => parse(
        await rootBundle.loadString(levelsAsset),
        await rootBundle.loadString(collectionsAsset),
        portraitLevelsJson: await rootBundle.loadString(portraitLevelsAsset),
        portraitCollectionsJson: await rootBundle.loadString(portraitCollectionsAsset),
      );
}

enum DailyDifficulty {
  easy('Easy', 4, 6),
  medium('Medium', 6, 8),
  hard('Hard', 9, 12),
  expert('Expert', 15, 20);

  const DailyDifficulty(this.label, this.rows, this.cols);
  final String label;
  final int rows, cols;
  int get pieces => rows * cols;
}

String dateKey(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime parseDateKey(String key) {
  final p = key.split('-').map(int.parse).toList();
  return DateTime(p[0], p[1], p[2]);
}

/// The same local date always yields the same image.
int dailyLevelFor(String key, int levelCount) {
  var h = 0x811c9dc5;
  for (final unit in key.codeUnits) {
    h = ((h ^ unit) * 0x01000193) & 0xffffffff;
  }
  return (h % levelCount) + 1;
}

/// What the game screen needs, for campaign and daily puzzles alike.
class PuzzleSetup {
  const PuzzleSetup({required this.key, required this.level, required this.spec, required this.title, this.date, this.difficulty, this.rotation = false});

  final String key;
  final PuzzleLevel level;
  final PuzzleSpec spec;
  final String title;
  final String? date;
  final DailyDifficulty? difficulty;
  final bool rotation;

  bool get isDaily => date != null;

  factory PuzzleSetup.campaign(PuzzleLevel l, {bool rotation = false}) =>
      PuzzleSetup(key: 'campaign:${l.id}', level: l, spec: l.spec, title: l.title, rotation: rotation || l.rotation);

  factory PuzzleSetup.daily(PuzzleLevel l, String date, DailyDifficulty d, {bool rotation = false}) {
    final o = l.orientation;
    final upright = o == LevelOrientation.portrait;
    return PuzzleSetup(
      key: 'daily:$date',
      level: l,
      title: 'Daily · ${l.title}',
      date: date,
      difficulty: d,
      rotation: rotation,
      spec: PuzzleSpec(rows: upright ? d.cols : d.rows, cols: upright ? d.rows : d.cols, seed: (date.hashCodeStable + d.index * 101) & 0x7fffffff, width: o.width, height: o.height),
    );
  }
}

extension on String {
  int get hashCodeStable {
    var h = 17;
    for (final u in codeUnits) {
      h = (h * 31 + u) & 0x7fffffff;
    }
    return h;
  }
}
