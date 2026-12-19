import 'package:sqlite3/sqlite3.dart';
import '../../../data/models/db_table.dart';
import '../../../data/services/sqlite_service.dart';

class SqlSchemaParseResult {
  final List<DbTable> tables;
  final List<String> warnings;
  final String? errorMessage;

  const SqlSchemaParseResult({
    required this.tables,
    this.warnings = const [],
    this.errorMessage,
  });

  bool get isSuccess => errorMessage == null;
}

class SqlSchemaSubmission {
  final String sql;
  final SqlSchemaParseResult result;

  const SqlSchemaSubmission({required this.sql, required this.result});
}

const _supportedSchemaPragmas = {
  'application_id',
  'auto_vacuum',
  'cache_size',
  'case_sensitive_like',
  'cell_size_check',
  'checkpoint_fullfsync',
  'default_synchronous',
  'defer_foreign_keys',
  'encoding',
  'foreign_keys',
  'fullfsync',
  'ignore_check_constraints',
  'journal_mode',
  'legacy_alter_table',
  'locking_mode',
  'mmap_size',
  'page_size',
  'query_only',
  'recursive_triggers',
  'release',
  'reverse_unordered_selects',
  'secure_delete',
  'synchronous',
  'temp_store',
  'threads',
  'trusted_schema',
  'user_version',
  'wal_autocheckpoint',
};

final _createDdlPattern = RegExp(
  r'^CREATE\s+(?:(?:TEMP|TEMPORARY)\s+)?(?:UNIQUE\s+INDEX|(?:VIRTUAL\s+)?TABLE|VIEW|INDEX|TRIGGER)\b',
  caseSensitive: false,
);

final _pragmaPattern = RegExp(
  r'^PRAGMA\s+(?:[A-Za-z0-9_]+\.)?([A-Za-z0-9_]+)',
  caseSensitive: false,
);

const _dataKeywords = {'INSERT', 'UPDATE', 'DELETE', 'REPLACE'};
const _transactionKeywords = {
  'BEGIN',
  'COMMIT',
  'END',
  'ROLLBACK',
  'SAVEPOINT',
  'RELEASE',
};

String _statementPreview(String statement) {
  final singleLine = statement.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (singleLine.length <= 80) return singleLine;
  return '${singleLine.substring(0, 77)}...';
}

List<String> _splitSqlStatements(String sql) {
  final statements = <String>[];
  final current = StringBuffer();
  final currentWord = StringBuffer();

  var inSingleQuotes = false;
  var inDoubleQuotes = false;
  var inBackticks = false;
  var inBrackets = false;
  var beginEndDepth = 0;

  // 0: awaiting CREATE, 1: after CREATE, 2: after TEMP/TEMPORARY,
  // 3: trigger statement, 4: non-trigger statement.
  var triggerState = 0;

  void resetStatementState() {
    beginEndDepth = 0;
    triggerState = 0;
  }

  void flushWord() {
    if (currentWord.isEmpty) return;
    final word = currentWord.toString().toUpperCase();
    currentWord.clear();

    if (triggerState == 0) {
      triggerState = word == 'CREATE' ? 1 : 4;
    } else if (triggerState == 1) {
      if (word == 'TEMP' || word == 'TEMPORARY') {
        triggerState = 2;
      } else if (word == 'TRIGGER') {
        triggerState = 3;
      } else {
        triggerState = 4;
      }
    } else if (triggerState == 2) {
      triggerState = word == 'TRIGGER' ? 3 : 4;
    }

    if (triggerState == 3) {
      if (word == 'BEGIN' || word == 'CASE') {
        beginEndDepth++;
      } else if (word == 'END' && beginEndDepth > 0) {
        beginEndDepth--;
      }
    }
  }

  void flushStatement() {
    final statement = current.toString().trim();
    if (statement.isNotEmpty) {
      statements.add(statement);
    }
    current.clear();
    resetStatementState();
  }

  for (var i = 0; i < sql.length; i++) {
    final char = sql[i];
    final nextChar = i + 1 < sql.length ? sql[i + 1] : '';

    if (inSingleQuotes) {
      current.write(char);
      if (char == "'") {
        if (nextChar == "'") {
          current.write(nextChar);
          i++;
        } else {
          inSingleQuotes = false;
        }
      }
      continue;
    }

    if (inDoubleQuotes) {
      current.write(char);
      if (char == '"') {
        if (nextChar == '"') {
          current.write(nextChar);
          i++;
        } else {
          inDoubleQuotes = false;
        }
      }
      continue;
    }

    if (inBackticks) {
      current.write(char);
      if (char == '`') {
        inBackticks = false;
      }
      continue;
    }

    if (inBrackets) {
      current.write(char);
      if (char == ']') {
        inBrackets = false;
      }
      continue;
    }

    if (char == '-' && nextChar == '-') {
      flushWord();
      i += 2;
      while (i < sql.length && sql[i] != '\n' && sql[i] != '\r') {
        i++;
      }
      current.write(' ');
      continue;
    }

    if (char == '/' && nextChar == '*') {
      flushWord();
      i += 2;
      while (i + 1 < sql.length && !(sql[i] == '*' && sql[i + 1] == '/')) {
        i++;
      }
      i++;
      current.write(' ');
      continue;
    }

    if (char == "'") {
      flushWord();
      inSingleQuotes = true;
      current.write(char);
      continue;
    }

    if (char == '"') {
      flushWord();
      inDoubleQuotes = true;
      current.write(char);
      continue;
    }

    if (char == '`') {
      flushWord();
      inBackticks = true;
      current.write(char);
      continue;
    }

    if (char == '[') {
      flushWord();
      inBrackets = true;
      current.write(char);
      continue;
    }

    if (char == ';') {
      flushWord();
      if (triggerState != 3 || beginEndDepth == 0) {
        flushStatement();
      } else {
        current.write(';');
      }
      continue;
    }

    if (RegExp(r'[A-Za-z0-9_]').hasMatch(char)) {
      currentWord.write(char);
    } else {
      flushWord();
    }
    current.write(char);
  }

  flushWord();
  flushStatement();
  return statements;
}

/// Top-level worker safe to run inside [compute]. Parses schema DDL entirely
/// in an in-memory SQLite database and never creates files on disk.
SqlSchemaParseResult parseSqlSchemaInIsolate(String sql) {
  final trimmed = sql.trim();
  if (trimmed.isEmpty) {
    return const SqlSchemaParseResult(
      tables: [],
      errorMessage: 'SQL is empty. Paste SQLite schema SQL to visualize.',
    );
  }

  final statements = _splitSqlStatements(trimmed);
  if (statements.isEmpty) {
    return const SqlSchemaParseResult(
      tables: [],
      errorMessage:
          'No SQL statements found. Paste at least one CREATE TABLE or CREATE VIEW statement.',
    );
  }

  Database? db;
  try {
    db = sqlite3.openInMemory();
    final warnings = <String>[];
    var ignoredDataStatements = 0;

    for (final statement in statements) {
      final trimmedStatement = statement.trimLeft();
      if (trimmedStatement.isEmpty) continue;

      final firstWordMatch = RegExp(
        r'^([A-Za-z]+)\b',
      ).firstMatch(trimmedStatement);
      final firstWord = firstWordMatch?.group(1)?.toUpperCase() ?? '';

      if (_dataKeywords.contains(firstWord)) {
        ignoredDataStatements++;
        continue;
      }

      if (_transactionKeywords.contains(firstWord)) {
        continue;
      }

      if (firstWord == 'PRAGMA') {
        final pragmaMatch = _pragmaPattern.firstMatch(trimmedStatement);
        final pragmaName = pragmaMatch?.group(1);
        if (pragmaName == null) {
          warnings.add(
            'Skipped malformed PRAGMA: ${_statementPreview(trimmedStatement)}',
          );
          continue;
        }
        if (!_supportedSchemaPragmas.contains(pragmaName.toLowerCase())) {
          warnings.add('Skipped unsupported PRAGMA "$pragmaName".');
          continue;
        }
        try {
          db.execute(trimmedStatement);
        } catch (e) {
          warnings.add('Skipped PRAGMA "$pragmaName": $e');
        }
        continue;
      }

      if (firstWord == 'CREATE' &&
          _createDdlPattern.hasMatch(trimmedStatement)) {
        try {
          db.execute(trimmedStatement);
        } catch (e) {
          final message = e.toString();
          final preview = _statementPreview(trimmedStatement);
          final isDuplicate = message.toLowerCase().contains('already exists');
          if (isDuplicate) {
            warnings.add('Skipped duplicate statement "$preview".');
          } else {
            warnings.add('Skipped statement "$preview": $message');
          }
        }
        continue;
      }

      warnings.add(
        'Skipped unsupported statement: ${_statementPreview(trimmedStatement)}',
      );
    }

    if (ignoredDataStatements > 0) {
      warnings.add(
        'Ignored $ignoredDataStatements data statement${ignoredDataStatements == 1 ? '' : 's'}; only schema DDL is visualized.',
      );
    }

    final tables = extractTablesFromOpenDatabase(db);
    if (tables.isEmpty) {
      final detail = warnings.isNotEmpty ? ' ${warnings.first}' : '';
      return SqlSchemaParseResult(
        tables: const [],
        warnings: List<String>.unmodifiable(warnings),
        errorMessage:
            'No tables or views were created from the provided SQL.$detail',
      );
    }

    return SqlSchemaParseResult(
      tables: tables,
      warnings: List<String>.unmodifiable(warnings),
    );
  } catch (e) {
    return SqlSchemaParseResult(
      tables: const [],
      errorMessage: 'Failed to parse SQL schema: $e',
    );
  } finally {
    db?.close();
  }
}
