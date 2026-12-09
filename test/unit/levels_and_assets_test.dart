import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jigsaw_puzzle/data/levels/level_catalog.dart';
import 'package:jigsaw_puzzle/features/puzzle/geometry/jigsaw_geometry.dart';

import '../support/catalog_fixture.dart';

bool isWebp(String path) {
  final f = File(path);
  if (!f.existsSync() || f.lengthSync() < 1000) return false;
  final h = _head(path, 12);
  return String.fromCharCodes(h.sublist(0, 4)) == 'RIFF' && String.fromCharCodes(h.sublist(8, 12)) == 'WEBP';
}

List<int> _head(String path, int n) {
  final b = File(path).openSync();
  final h = b.readSync(n);
  b.closeSync();
  return h;
}

/// Pixel size from a WebP header (lossy, lossless or extended).
(int, int) webpSize(String path) {
  final h = _head(path, 30);
  final chunk = String.fromCharCodes(h.sublist(12, 16));
  if (chunk == 'VP8X') return (1 + (h[24] | h[25] << 8 | h[26] << 16), 1 + (h[27] | h[28] << 8 | h[29] << 16));
  if (chunk == 'VP8L') {
    final bits = h[21] | h[22] << 8 | h[23] << 16 | h[24] << 24;
    return ((bits & 0x3fff) + 1, ((bits >> 14) & 0x3fff) + 1);
  }
  return ((h[26] | h[27] << 8) & 0x3fff, (h[28] | h[29] << 8) & 0x3fff);
}

void main() {
  final catalog = loadCatalogFromDisk();
  final levels = catalog.track(LevelOrientation.landscape);
  final portrait = catalog.track(LevelOrientation.portrait);
  final all = catalog.levels;

  test('exactly 500 landscape levels numbered 1 to 500', () {
    expect(levels.length, 500);
    for (var i = 0; i < 500; i++) {
      expect(levels[i].id, i + 1);
    }
  });

  test('portrait levels sit in 501-1000 and mirror their landscape twin', () {
    expect(portrait, isNotEmpty);
    for (final l in portrait) {
      expect(l.id, inInclusiveRange(501, 1000));
      final twin = catalog.level(l.id - kPortraitLevelOffset);
      expect(twin.orientation, LevelOrientation.landscape);
      expect(l.pieceCount, twin.pieceCount, reason: 'level ${l.id}');
      expect(l.tier, twin.tier, reason: 'level ${l.id}');
    }
  });

  test('piece formula: known values and every level', () {
    expect(pieceCountForLevel(1), 10);
    expect(pieceCountForLevel(10), 10);
    expect(pieceCountForLevel(11), 20);
    expect(pieceCountForLevel(191), 200);
    expect(pieceCountForLevel(500), 500);
    for (final l in levels) {
      expect(l.pieceCount, pieceCountForLevel(l.id));
    }
    for (final l in portrait) {
      expect(l.pieceCount, pieceCountForLevel(l.id - kPortraitLevelOffset));
    }
  });

  test('images, thumbnails, seeds and titles are unique', () {
    expect(all.map((l) => l.id).toSet().length, all.length);
    expect(all.map((l) => l.imageId).toSet().length, all.length);
    expect(all.map((l) => l.image).toSet().length, all.length);
    expect(all.map((l) => l.thumbnail).toSet().length, all.length);
    expect(all.map((l) => l.title).toSet().length, all.length);
    expect(all.map((l) => l.seed).toSet().length, all.length);
  });

  test('stored grids produce exactly the right count with sensible shapes', () {
    for (final l in all) {
      expect(l.spec.pieceCount, l.pieceCount, reason: 'level ${l.id}');
      final shape = (l.orientation.width / l.orientation.height) * l.rows / l.cols;
      expect(shape, inInclusiveRange(.5, 2.0), reason: 'level ${l.id} shape $shape');
    }
  });

  test('spec examples for grids hold', () {
    expect((levels[0].rows, levels[0].cols), (2, 5));
    expect((levels[10].rows, levels[10].cols), (4, 5));
    expect((levels[20].rows, levels[20].cols), (5, 6));
    expect((levels[90].rows, levels[90].cols), (10, 10));
    expect((levels[490].rows, levels[490].cols), (20, 25));
  });

  test('every level generates geometry with the stored piece count', () {
    for (final l in all) {
      expect(JigsawGeometry.generate(l.spec).pieces.length, l.pieceCount, reason: 'level ${l.id}');
    }
  });

  test('ten landscape collections of 50 in level order', () {
    final landscape = catalog.collections.where((c) => c.orientation == LevelOrientation.landscape).toList();
    expect(landscape.length, 10);
    for (final (i, c) in landscape.indexed) {
      expect(c.firstLevel, i * 50 + 1);
      expect(c.lastLevel, (i + 1) * 50);
      expect(catalog.levelsOf(c).length, 50);
      for (final l in catalog.levelsOf(c)) {
        expect(l.collectionId, c.id);
      }
    }
  });

  test('portrait collections are 50-level blocks of 501-1000 and hold their levels', () {
    final blocks = catalog.collections.where((c) => c.orientation == LevelOrientation.portrait).toList();
    expect(blocks, isNotEmpty);
    for (final c in blocks) {
      expect(c.firstLevel, greaterThan(500));
      expect(c.lastLevel, lessThanOrEqualTo(1000));
      expect((c.firstLevel - 1) % 50, 0);
      expect(c.lastLevel - c.firstLevel, 49);
    }
    for (final l in portrait) {
      final c = catalog.collectionOf(l);
      expect(c.orientation, LevelOrientation.portrait, reason: 'level ${l.id}');
      expect(l.id, inInclusiveRange(c.firstLevel, c.lastLevel), reason: 'level ${l.id}');
    }
  });

  test('every image, thumbnail and cover exists and is a real WebP', () {
    for (final l in all) {
      expect(isWebp(l.image), isTrue, reason: l.image);
      expect(isWebp(l.thumbnail), isTrue, reason: l.thumbnail);
    }
    for (final c in catalog.collections.where((c) => catalog.levelsOf(c).isNotEmpty)) {
      expect(isWebp(c.cover), isTrue, reason: c.cover);
    }
  });

  test('portrait images are 1200x1600 with 240x320 thumbnails', () {
    for (final l in portrait) {
      expect(webpSize(l.image), (1200, 1600), reason: l.image);
      expect(webpSize(l.thumbnail), (240, 320), reason: l.thumbnail);
    }
  });

  test('daily image depends only on the date and stays in range', () {
    expect(dailyLevelFor('2026-11-10', 500), dailyLevelFor('2026-11-10', 500));
    final seen = {for (var d = 1; d <= 28; d++) dailyLevelFor('2026-02-${d.toString().padLeft(2, '0')}', 500)};
    expect(seen.length, greaterThan(20));
    expect(seen.every((x) => x >= 1 && x <= 500), isTrue);
  });

  test('daily difficulty sets its own piece count', () {
    final l = levels[0];
    expect(PuzzleSetup.daily(l, '2026-11-10', DailyDifficulty.expert).spec.pieceCount, 300);
    expect(PuzzleSetup.daily(l, '2026-11-10', DailyDifficulty.easy).spec.pieceCount, 24);
  });
}
