import 'package:flutter/foundation.dart';

import 'persistence.dart';

/// One change to how saved data is laid out.
///
/// Each migration must be safe to run twice: if the app closes part-way,
/// it runs again at the next start.
class Migration {
  const Migration({
    required this.version,
    required this.description,
    required this.run,
  });

  /// The schema version the data is at once this migration has run.
  final int version;
  final String description;
  final Future<void> Function(KeyValueStore store) run;
}

/// Where the schema version is kept.
const schemaVersionKey = 'schema.version';

/// Every migration, oldest first. Add new ones at the end with the next
/// version number; never change or remove one that has shipped.
final kinfoldMigrations = <Migration>[
  Migration(
    version: 1,
    description:
        'Start counting versions. Data saved before this already reads '
        'correctly: each store accepts its older formats.',
    run: (_) async {},
  ),
];

/// The version this build of the app writes.
int get currentSchemaVersion =>
    kinfoldMigrations.isEmpty ? 0 : kinfoldMigrations.last.version;

/// What [migrate] did.
enum MigrationOutcome {
  /// The data was already up to date.
  upToDate,

  /// One or more migrations ran.
  migrated,

  /// The data was saved by a newer version of the app. Nothing was
  /// changed; the stores read what they understand.
  newerThanApp,

  /// A migration failed. The version stays at the last one that worked,
  /// so it is tried again at the next start.
  failed,
}

/// Brings saved data up to [currentSchemaVersion] before anything reads it.
Future<MigrationOutcome> migrate(
  KeyValueStore store, {
  List<Migration>? migrations,
}) async {
  final steps = migrations ?? kinfoldMigrations;
  final latest = steps.isEmpty ? 0 : steps.last.version;
  final saved = int.tryParse(store.read(schemaVersionKey) ?? '') ?? 0;
  if (saved > latest) {
    debugPrint('Saved data is version $saved; this app knows $latest.');
    return MigrationOutcome.newerThanApp;
  }
  var ran = false;
  for (final step in steps) {
    if (step.version <= saved) continue;
    try {
      await step.run(store);
      await store.write(schemaVersionKey, '${step.version}');
      ran = true;
    } on Object catch (error) {
      debugPrint('Migration ${step.version} failed: $error');
      return MigrationOutcome.failed;
    }
  }
  return ran ? MigrationOutcome.migrated : MigrationOutcome.upToDate;
}
