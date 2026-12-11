import 'dart:io';

import 'package:jigsaw_puzzle/data/levels/level_catalog.dart';

/// The full catalog, landscape and portrait, read straight from assets/data.
LevelCatalog loadCatalogFromDisk() => LevelCatalog.parse(
      File(LevelCatalog.levelsAsset).readAsStringSync(),
      File(LevelCatalog.collectionsAsset).readAsStringSync(),
      portraitLevelsJson: File(LevelCatalog.portraitLevelsAsset).readAsStringSync(),
      portraitCollectionsJson: File(LevelCatalog.portraitCollectionsAsset).readAsStringSync(),
    );
