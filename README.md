# jigsaw_puzzle

A new Flutter project.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.

## Portrait levels

Levels 1–500 are landscape (1600×1200 boards). Levels 501–1000 are reserved for
portrait (1200×1600 boards); portrait level `N + 500` is the portrait version of
landscape level `N`. Only portrait levels that have an image and a JSON row are
listed and playable, and they unlock one at a time on their own track.

Settings → Puzzles → Picture orientation lets the player list **Portrait only**,
**Landscape only** or **Both** (default).

To add more portrait levels:

1. Center-crop the source to 3:4 and export `assets/puzzle_images/portrait/level_<id>.webp`
   at 1200×1600 (WebP q72, method 4) and `assets/thumbnails/levels/level_<id>_thumb.webp`
   at 240×320 (q70).
2. Add a row to `assets/data/portrait_levels.json` with `"orientation": "portrait"`
   (copy an existing row; use the landscape twin's piece count with rows and cols swapped).
3. If the level starts a new 50-level block, add that block to
   `assets/data/portrait_collections.json` with a 640×480 cover.

No Dart or `pubspec.yaml` change is needed.
