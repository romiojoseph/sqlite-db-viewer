import 'dart:io';
import 'package:db_lens/data/services/sqlite_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  late Directory tempDir;
  late String dbPath;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('db_lens_distinct_test_');
    dbPath = '${tempDir.path}${Platform.pathSeparator}test.db';

    final db = sqlite3.open(dbPath);
    try {
      db.execute('CREATE TABLE items (id INTEGER PRIMARY KEY, label TEXT);');
      db.execute('BEGIN TRANSACTION;');
      final stmt = db.prepare('INSERT INTO items (label) VALUES (?);');
      for (var i = 1; i <= 5; i++) {
        stmt.execute(['alpha_$i']);
      }
      stmt.execute(['100%_match']);
      stmt.execute(['under_score']);
      stmt.execute([r'back\slash']);
      stmt.execute(['plain']);
      stmt.execute(['alpha_1']);
      stmt.close();
      db.execute('COMMIT;');
    } finally {
      db.close();
    }
  });

  tearDown(() async {
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  test('returns paged distinct values with hasMore detection', () {
    final page1 = fetchDistinctValuesInIsolate(
      DistinctValuesFetchRequest(
        filePath: dbPath,
        tableName: 'items',
        columnName: 'label',
        limit: 4,
        offset: 0,
      ),
    );

    expect(page1.items.length, 4);
    expect(page1.hasMore, isTrue);
    expect(page1.items.first.value, 'alpha_1');
    expect(page1.items.first.count, 2);

    final page2 = fetchDistinctValuesInIsolate(
      DistinctValuesFetchRequest(
        filePath: dbPath,
        tableName: 'items',
        columnName: 'label',
        limit: 10,
        offset: 4,
      ),
    );

    expect(page2.items.length, 5);
    expect(page2.hasMore, isFalse);
  });

  test('escapes LIKE wildcards %, _, and \\ in searchQuery', () {
    final percentRes = fetchDistinctValuesInIsolate(
      DistinctValuesFetchRequest(
        filePath: dbPath,
        tableName: 'items',
        columnName: 'label',
        searchQuery: '%',
      ),
    );
    expect(percentRes.items.map((e) => e.value), ['100%_match']);

    final underscoreRes = fetchDistinctValuesInIsolate(
      DistinctValuesFetchRequest(
        filePath: dbPath,
        tableName: 'items',
        columnName: 'label',
        searchQuery: 'under_',
      ),
    );
    expect(underscoreRes.items.map((e) => e.value), ['under_score']);

    final backslashRes = fetchDistinctValuesInIsolate(
      DistinctValuesFetchRequest(
        filePath: dbPath,
        tableName: 'items',
        columnName: 'label',
        searchQuery: r'\',
      ),
    );
    expect(backslashRes.items.map((e) => e.value), [r'back\slash']);
  });

  test('skips GROUP BY count when knownTotalRows > 500000', () {
    final page = fetchDistinctValuesInIsolate(
      DistinctValuesFetchRequest(
        filePath: dbPath,
        tableName: 'items',
        columnName: 'label',
        limit: 3,
        offset: 0,
        knownTotalRows: 600000,
      ),
    );

    expect(page.items.length, 3);
    expect(page.hasMore, isTrue);
    expect(page.items.every((e) => e.count == 0), isTrue);
  });
}
