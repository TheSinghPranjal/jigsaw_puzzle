/// Board shape of a level. Landscape boards are 1600 x 1200 and portrait
/// boards 1200 x 1600; a level's image must match its board exactly.
enum LevelOrientation {
  landscape(1600, 1200),
  portrait(1200, 1600);

  const LevelOrientation(this.width, this.height);
  final double width, height;

  double get aspectRatio => width / height;

  static LevelOrientation fromName(String? name) => LevelOrientation.values.firstWhere((o) => o.name == name, orElse: () => LevelOrientation.landscape);
}

/// Which levels the player wants listed, chosen in Settings.
enum OrientationFilter {
  portrait('Portrait only'),
  landscape('Landscape only'),
  both('Both');

  const OrientationFilter(this.label);
  final String label;

  bool allows(LevelOrientation o) => switch (this) {
        OrientationFilter.both => true,
        OrientationFilter.landscape => o == LevelOrientation.landscape,
        OrientationFilter.portrait => o == LevelOrientation.portrait,
      };

  static OrientationFilter fromName(String? name) => OrientationFilter.values.firstWhere((f) => f.name == name, orElse: () => OrientationFilter.both);
}
