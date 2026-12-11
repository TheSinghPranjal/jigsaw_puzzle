import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jigsaw_puzzle/core/database/app_database.dart';
import 'package:jigsaw_puzzle/core/services/app_services.dart';
import 'package:jigsaw_puzzle/data/levels/level_catalog.dart';
import 'package:jigsaw_puzzle/data/repositories/game_repository.dart';

import '../support/catalog_fixture.dart';

void main() {
  final catalog = loadCatalogFromDisk();
  final firstPortrait = catalog.track(LevelOrientation.portrait).first;

  test('portrait boards are 1200 x 1600 and landscape boards stay 1600 x 1200', () {
    final l = catalog.level(1);
    expect(firstPortrait.isPortrait, isTrue);
    expect((firstPortrait.spec.width, firstPortrait.spec.height), (1200.0, 1600.0));
    expect((l.spec.width, l.spec.height), (1600.0, 1200.0));
    expect(firstPortrait.spec.pieceCount, firstPortrait.pieceCount);
  });

  test('rows without an orientation load as landscape, and portrait files are optional', () {
    final base = LevelCatalog.parse(File(LevelCatalog.levelsAsset).readAsStringSync(), File(LevelCatalog.collectionsAsset).readAsStringSync());
    expect(base.levels.length, 500);
    expect(base.levels.every((l) => l.orientation == LevelOrientation.landscape), isTrue);
    expect(base.track(LevelOrientation.portrait), isEmpty);
    expect(base.filtered(OrientationFilter.portrait).collections, isEmpty);
  });

  test('the Settings filter lists only the chosen orientation', () {
    final p = catalog.filtered(OrientationFilter.portrait);
    expect(p.levels.length, catalog.track(LevelOrientation.portrait).length);
    expect(p.levels.every((l) => l.isPortrait), isTrue);
    expect(p.collections, isNotEmpty);
    expect(p.collections.every((c) => c.orientation == LevelOrientation.portrait), isTrue);

    final l = catalog.filtered(OrientationFilter.landscape);
    expect(l.levels.length, 500);
    expect(l.collections.length, 10);

    final both = catalog.filtered(OrientationFilter.both);
    expect(both.levels.length, catalog.levels.length);
    expect(both.collections.length, catalog.collections.where((c) => catalog.levelsOf(c).isNotEmpty).length);
  });

  test('Both is the default, and the stored value round-trips by name', () {
    expect(const AppSettings().orientationFilter, OrientationFilter.both);
    for (final f in OrientationFilter.values) {
      expect(OrientationFilter.fromName(f.name), f);
    }
    expect(OrientationFilter.fromName(null), OrientationFilter.both);
    expect(OrientationFilter.fromName('sideways'), OrientationFilter.both);
  });

  test('next level stays inside its own orientation track', () {
    expect(catalog.next(catalog.level(61))!.id, 62);
    expect(catalog.next(catalog.level(500)), isNull);
    final track = catalog.track(LevelOrientation.portrait);
    expect(catalog.next(track.first)!.id, track[1].id);
    expect(catalog.next(track.last), isNull);
  });

  test('each track unlocks on its own, one level at a time', () {
    final u = Unlocks(catalog, const <int, ProgressRow>{});
    final track = catalog.track(LevelOrientation.portrait);
    expect(u.current[LevelOrientation.landscape], 1);
    expect(u.current[LevelOrientation.portrait], track.first.id);
    expect(u.isPlayable(track.first), isTrue);
    expect(u.isPlayable(track[1]), isFalse);
    expect(u.isPlayable(catalog.level(1)), isTrue);
    expect(u.isPlayable(catalog.level(2)), isFalse);
  });

  test('a daily grid turns upright for a portrait picture', () {
    final s = PuzzleSetup.daily(firstPortrait, '2026-12-09', DailyDifficulty.easy);
    expect((s.spec.rows, s.spec.cols, s.spec.width, s.spec.height), (6, 4, 1200.0, 1600.0));
  });

  test('a partly filled portrait collection only counts levels that exist', () {
    final c = catalog.collectionOf(firstPortrait);
    final inC = catalog.levelsOf(c);
    expect(inC.first.id, firstPortrait.id);
    expect(inC.every((l) => l.isPortrait && l.collectionId == c.id), isTrue);
    expect(inC.length, lessThanOrEqualTo(50));
  });
}
