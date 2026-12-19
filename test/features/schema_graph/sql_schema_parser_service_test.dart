import 'package:db_lens/features/schema_graph/services/sql_schema_parser_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('parseSqlSchemaInIsolate', () {
    test('extracts inline and composite foreign keys', () {
      const sql = '''
        CREATE TABLE customers (
          id INTEGER PRIMARY KEY,
          name TEXT NOT NULL
        );

        CREATE TABLE orders (
          id INTEGER PRIMARY KEY,
          customer_id INTEGER NOT NULL REFERENCES customers(id) ON DELETE CASCADE
        );

        CREATE TABLE order_lines (
          order_id INTEGER NOT NULL,
          line_no INTEGER NOT NULL,
          product_sku TEXT,
          PRIMARY KEY (order_id, line_no)
        );

        CREATE TABLE order_line_refs (
          id INTEGER PRIMARY KEY,
          order_id INTEGER NOT NULL,
          line_no INTEGER NOT NULL,
          FOREIGN KEY (order_id, line_no)
            REFERENCES order_lines(order_id, line_no)
            ON UPDATE CASCADE
        );
      ''';

      final result = parseSqlSchemaInIsolate(sql);

      expect(result.isSuccess, isTrue, reason: result.errorMessage);
      expect(result.warnings, isEmpty);
      final byName = {for (final t in result.tables) t.name: t};
      expect(
        byName.keys,
        containsAll(<String>[
          'customers',
          'orders',
          'order_lines',
          'order_line_refs',
        ]),
      );

      final ordersFk = byName['orders']!.foreignKeys;
      expect(ordersFk, hasLength(1));
      expect(ordersFk.single.table, 'customers');
      expect(ordersFk.single.from, 'customer_id');
      expect(ordersFk.single.to, 'id');
      expect(ordersFk.single.onDelete, 'CASCADE');

      final composite = byName['order_line_refs']!.foreignKeys;
      expect(composite, hasLength(2));
      expect(composite.every((fk) => fk.table == 'order_lines'), isTrue);
      expect(composite.map((fk) => fk.from).toList(), ['order_id', 'line_no']);
      expect(composite.map((fk) => fk.to).toList(), ['order_id', 'line_no']);
      expect(composite.every((fk) => fk.onUpdate == 'CASCADE'), isTrue);
    });

    test(
      'handles FTS5 virtual tables and shadow table dumps without aborting',
      () {
        const sql = '''
        CREATE TABLE docs (
          id INTEGER PRIMARY KEY,
          title TEXT
        );
        CREATE VIRTUAL TABLE docs_fts USING fts5(title, body);
        -- Dumps may also contain the generated shadow tables.
        CREATE TABLE 'docs_fts_data'(id INTEGER PRIMARY KEY, block BLOB);
        CREATE TABLE 'docs_fts_idx'(segid, term, pgno, PRIMARY KEY(segid, term)) WITHOUT ROWID;
        CREATE TABLE 'docs_fts_content'(id INTEGER PRIMARY KEY, c0, c1);
        CREATE TABLE 'docs_fts_docsize'(id INTEGER PRIMARY KEY, sz BLOB);
        CREATE TABLE 'docs_fts_config'(k PRIMARY KEY, v) WITHOUT ROWID;
        CREATE INDEX idx_docs_title ON docs(title);
      ''';

        final result = parseSqlSchemaInIsolate(sql);

        expect(result.isSuccess, isTrue, reason: result.errorMessage);
        final names = result.tables.map((t) => t.name).toList();
        expect(names, contains('docs'));
        expect(names, contains('docs_fts'));
        expect(result.warnings, isNotEmpty);
        expect(
          result.warnings.any((w) => w.toLowerCase().contains('duplicate')),
          isTrue,
        );
      },
    );

    test(
      'ignores comments, empty statements, semicolons in strings, and views',
      () {
        const sql = '''
        -- leading line comment with ; semicolon
        /* block comment with ; and 'quote' */
        CREATE TABLE users (
          id INTEGER PRIMARY KEY,
          name TEXT DEFAULT 'a;b',
          note TEXT DEFAULT ';;'
        );;

        CREATE VIEW active_users AS
          SELECT id, name FROM users WHERE name <> ';' ;;
        ;;;
      ''';

        final result = parseSqlSchemaInIsolate(sql);

        expect(result.isSuccess, isTrue, reason: result.errorMessage);
        expect(result.warnings, isEmpty);
        final byName = {for (final t in result.tables) t.name: t};
        expect(byName.keys, containsAll(<String>['users', 'active_users']));
        expect(byName['active_users']!.isView, isTrue);
        expect(
          byName['users']!.columns.map((c) => c.name),
          containsAll(<String>['id', 'name', 'note']),
        );
      },
    );

    test(
      'keeps trigger bodies containing BEGIN ... END and semicolons intact',
      () {
        const sql = '''
        CREATE TABLE items (
          id INTEGER PRIMARY KEY,
          name TEXT NOT NULL
        );
        CREATE TABLE audit (
          id INTEGER PRIMARY KEY,
          msg TEXT
        );
        CREATE TRIGGER trg_items_after_insert
        AFTER INSERT ON items
        BEGIN
          INSERT INTO audit(msg) VALUES (NEW.name || ';');
          UPDATE audit
            SET msg = CASE WHEN msg IS NULL THEN 'empty' ELSE msg END;
        END;
      ''';

        final result = parseSqlSchemaInIsolate(sql);

        expect(result.isSuccess, isTrue, reason: result.errorMessage);
        expect(result.warnings, isEmpty);
        expect(
          result.tables.map((t) => t.name),
          containsAll(<String>['items', 'audit']),
        );
      },
    );

    test(
      'skips data statements, transactions, and unsupported pragmas with warnings',
      () {
        const sql = '''
        BEGIN TRANSACTION;
        CREATE TABLE logs (id INTEGER PRIMARY KEY, body TEXT);
        INSERT INTO logs(id, body) VALUES (1, 'hello');
        UPDATE logs SET body = 'world' WHERE id = 1;
        DELETE FROM logs WHERE id = 1;
        PRAGMA writable_schema = ON;
        PRAGMA user_version = 3;
        COMMIT;
      ''';

        final result = parseSqlSchemaInIsolate(sql);

        expect(result.isSuccess, isTrue, reason: result.errorMessage);
        expect(result.tables.map((t) => t.name), contains('logs'));
        expect(
          result.warnings.any((w) => w.contains('Ignored 3 data statements')),
          isTrue,
        );
        expect(
          result.warnings.any((w) => w.contains('writable_schema')),
          isTrue,
        );
        expect(result.warnings.any((w) => w.contains('user_version')), isFalse);
      },
    );

    test('returns an error for empty SQL', () {
      final result = parseSqlSchemaInIsolate('   \n\t ');
      expect(result.isSuccess, isFalse);
      expect(result.tables, isEmpty);
      expect(result.errorMessage, contains('empty'));
    });

    test('returns an error for comment-only SQL', () {
      final result = parseSqlSchemaInIsolate('''
        -- nothing here
        /* still nothing */
      ''');
      expect(result.isSuccess, isFalse);
      expect(result.tables, isEmpty);
      expect(result.errorMessage, contains('No SQL statements'));
    });

    test('returns an error for invalid SQL without aborting the isolate', () {
      final result = parseSqlSchemaInIsolate('''
        CREATE TABLE broken (
        NOT VALID SQL AT ALL;
      ''');
      expect(result.isSuccess, isFalse);
      expect(result.tables, isEmpty);
      expect(result.warnings, isNotEmpty);
      expect(result.errorMessage, contains('No tables or views'));
    });

    test('returns an error when SQL creates no tables or views', () {
      final result = parseSqlSchemaInIsolate('SELECT 1;');
      expect(result.isSuccess, isFalse);
      expect(result.tables, isEmpty);
      expect(result.errorMessage, contains('No tables or views'));
    });
  });
}
