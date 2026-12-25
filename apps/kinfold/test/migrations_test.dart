import 'package:flutter_test/flutter_test.dart';
import 'package:kinfold/data/migrations.dart';
import 'package:kinfold/data/persistence.dart';

void main() {
  test('versions are in order and the app writes the latest', () {
    for (var i = 1; i < kinfoldMigrations.length; i++) {
      expect(
        kinfoldMigrations[i].version,
        greaterThan(kinfoldMigrations[i - 1].version),
      );
    }
    expect(currentSchemaVersion, kinfoldMigrations.last.version);
  });

  test('data from before versioning is brought up to date once', () async {
    final store = InMemoryStore({'memories.v1': '[]'});
    expect(await migrate(store), MigrationOutcome.migrated);
    expect(store.read(schemaVersionKey), '$currentSchemaVersion');
    expect(store.read('memories.v1'), '[]');
    expect(await migrate(store), MigrationOutcome.upToDate);
  });

  test('only newer migrations run, in order', () async {
    final ran = <int>[];
    Migration step(int v) => Migration(
      version: v,
      description: 'step $v',
      run: (s) async {
        ran.add(v);
        await s.write('touched', '$v');
      },
    );
    final store = InMemoryStore({schemaVersionKey: '1'});
    final outcome = await migrate(
      store,
      migrations: [step(1), step(2), step(3)],
    );
    expect(outcome, MigrationOutcome.migrated);
    expect(ran, [2, 3]);
    expect(store.read('touched'), '3');
    expect(store.read(schemaVersionKey), '3');
  });

  test('a failed step stops, keeps the last good version, retries', () async {
    var fail = true;
    final steps = [
      Migration(version: 1, description: 'ok', run: (_) async {}),
      Migration(
        version: 2,
        description: 'flaky',
        run: (_) async {
          if (fail) throw StateError('disk full');
        },
      ),
    ];
    final store = InMemoryStore();
    expect(await migrate(store, migrations: steps), MigrationOutcome.failed);
    expect(store.read(schemaVersionKey), '1');
    fail = false;
    expect(await migrate(store, migrations: steps), MigrationOutcome.migrated);
    expect(store.read(schemaVersionKey), '2');
  });

  test('data from a newer app is left untouched', () async {
    final store = InMemoryStore({schemaVersionKey: '99', 'x': 'y'});
    expect(await migrate(store), MigrationOutcome.newerThanApp);
    expect(store.read(schemaVersionKey), '99');
    expect(store.read('x'), 'y');
  });

  test('an unreadable version counts as before versioning', () async {
    final store = InMemoryStore({schemaVersionKey: 'oops'});
    expect(await migrate(store), MigrationOutcome.migrated);
    expect(store.read(schemaVersionKey), '$currentSchemaVersion');
  });
}
