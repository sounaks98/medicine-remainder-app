/// Versioned Drift migrations (P5-01).
abstract final class DatabaseMigrations {
  static const int currentVersion = 3;
  static const List<int> supportedVersions = [1, 2, currentVersion];
}
