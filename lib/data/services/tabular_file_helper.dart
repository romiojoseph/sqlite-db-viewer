import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:parquet/parquet.dart';
import 'package:sqlite3/sqlite3.dart';

class TabularImportResult {
  final String dbPath;
  final String tempDirPath;

  const TabularImportResult({
    required this.dbPath,
    required this.tempDirPath,
  });
}

class TabularFileHelper {
  TabularFileHelper._();

  static const Set<String> _tabularExtensions = {
    '.csv',
    '.tsv',
    '.parquet',
  };

  static bool isTabularFile(String filePath) {
    final ext = _extension(filePath);
    return _tabularExtensions.contains(ext);
  }

  /// Converts a `.csv`, `.tsv`, or `.parquet` file into a temporary SQLite
  /// database so it can be viewed and queried with the standard UI.
  static Future<TabularImportResult> createTempDbFromTabularFile(
    String filePath,
  ) async {
    final ext = _extension(filePath);
    final tableName = _sanitizeIdentifier(
      _basenameWithoutExtension(filePath),
      fallback: 'data',
    );

    final tempDir = await Directory.systemTemp.createTemp('db_lens_tabular_');
    final dbPath = '${tempDir.path}${Platform.pathSeparator}$tableName.db';

    try {
      if (ext == '.parquet') {
        await _importParquet(filePath, dbPath, tableName);
      } else {
        final delimiter = ext == '.tsv' ? '\t' : ',';
        await _importDelimited(filePath, dbPath, tableName, delimiter);
      }
      return TabularImportResult(dbPath: dbPath, tempDirPath: tempDir.path);
    } catch (e) {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
      rethrow;
    }
  }

  /// Imports a `.csv`, `.tsv`, or `.parquet` file into an existing SQLite
  /// database at [dbPath], returning the created table name and row count.
  static Future<({String tableName, int rowsImported})> importTabularFile({
    required String dbPath,
    required String filePath,
  }) async {
    final ext = _extension(filePath);
    final baseName = _sanitizeIdentifier(
      _basenameWithoutExtension(filePath),
      fallback: 'imported_table',
    );
    final tableName = _resolveUniqueTableName(dbPath, baseName);

    final int rowsImported;
    if (ext == '.parquet') {
      rowsImported = await _importParquet(filePath, dbPath, tableName);
    } else {
      final delimiter = ext == '.tsv' ? '\t' : ',';
      rowsImported = await _importDelimited(
        filePath,
        dbPath,
        tableName,
        delimiter,
      );
    }
    return (tableName: tableName, rowsImported: rowsImported);
  }

  static String _resolveUniqueTableName(String dbPath, String baseName) {
    final db = sqlite3.open(dbPath, mode: OpenMode.readOnly);
    try {
      final existing = db
          .select("SELECT name FROM sqlite_master WHERE type='table';")
          .map((r) => (r['name'] as String).toLowerCase())
          .toSet();
      if (!existing.contains(baseName.toLowerCase())) return baseName;
      var suffix = 2;
      while (existing.contains('${baseName}_$suffix'.toLowerCase())) {
        suffix++;
      }
      return '${baseName}_$suffix';
    } finally {
      db.close();
    }
  }

  static Future<int> _importParquet(
    String filePath,
    String dbPath,
    String tableName,
  ) async {
    final bytes = await File(filePath).readAsBytes();
    final session = await Parquet.open(ParquetInput.bytes(bytes));
    ParquetTable table;
    try {
      table = await session.scan().collect();
    } finally {
      await session.close();
    }

    final parquetCols = table.columns;
    if (parquetCols.isEmpty) {
      final db = sqlite3.open(dbPath);
      try {
        db.execute('CREATE TABLE "$tableName" (empty TEXT);');
      } finally {
        db.close();
      }
      return 0;
    }

    final columns = _deduplicateColumns(
      parquetCols.map((c) => c.name).toList(),
    );

    final db = sqlite3.open(dbPath);
    try {
      final colDefs = columns.map((c) => '"$c"').join(', ');
      db.execute('CREATE TABLE "$tableName" ($colDefs);');

      final placeholders = List.filled(columns.length, '?').join(', ');
      final stmt = db.prepare(
        'INSERT INTO "$tableName" VALUES ($placeholders);',
      );

      db.execute('BEGIN TRANSACTION;');
      try {
        for (var r = 0; r < table.numRows; r++) {
          final values = parquetCols
              .map((col) => _parquetCellToSqlite(col, r))
              .toList();
          stmt.execute(values);
        }
        db.execute('COMMIT;');
      } catch (e) {
        db.execute('ROLLBACK;');
        rethrow;
      } finally {
        stmt.close();
      }
      return table.numRows;
    } finally {
      db.close();
    }
  }

  static Future<int> _importDelimited(
    String filePath,
    String dbPath,
    String tableName,
    String delimiter,
  ) async {
    final content = await File(filePath).readAsString(encoding: utf8);
    final parsedRows = _parseDelimited(content, delimiter);

    if (parsedRows.isEmpty) {
      final db = sqlite3.open(dbPath);
      try {
        db.execute('CREATE TABLE "$tableName" (empty TEXT);');
      } finally {
        db.close();
      }
      return 0;
    }

    final headerRow = parsedRows.first;
    final columns = _deduplicateColumns(headerRow);
    final dataRows = parsedRows.skip(1);

    final db = sqlite3.open(dbPath);
    try {
      final colDefs = columns.map((c) => '"$c" TEXT').join(', ');
      db.execute('CREATE TABLE "$tableName" ($colDefs);');

      final placeholders = List.filled(columns.length, '?').join(', ');
      final stmt = db.prepare(
        'INSERT INTO "$tableName" VALUES ($placeholders);',
      );

      var count = 0;
      db.execute('BEGIN TRANSACTION;');
      try {
        for (final row in dataRows) {
          final padded = List<Object?>.generate(
            columns.length,
            (i) => i < row.length ? row[i] : null,
          );
          stmt.execute(padded);
          count++;
        }
        db.execute('COMMIT;');
      } catch (e) {
        db.execute('ROLLBACK;');
        rethrow;
      } finally {
        stmt.close();
      }
      return count;
    } finally {
      db.close();
    }
  }

  static List<List<String>> _parseDelimited(String input, String delimiter) {
    final rows = <List<String>>[];
    var currentRow = <String>[];
    final field = StringBuffer();
    var inQuotes = false;
    final delimCode = delimiter.codeUnitAt(0);

    for (var i = 0; i < input.length; i++) {
      final code = input.codeUnitAt(i);

      if (inQuotes) {
        if (code == 0x22) {
          // '"'
          if (i + 1 < input.length && input.codeUnitAt(i + 1) == 0x22) {
            field.writeCharCode(0x22);
            i++;
          } else {
            inQuotes = false;
          }
        } else {
          field.writeCharCode(code);
        }
      } else {
        if (code == 0x22) {
          inQuotes = true;
        } else if (code == delimCode) {
          currentRow.add(field.toString());
          field.clear();
        } else if (code == 0x0D) {
          // '\r'
          if (i + 1 < input.length && input.codeUnitAt(i + 1) == 0x0A) {
            i++;
          }
          currentRow.add(field.toString());
          field.clear();
          rows.add(currentRow);
          currentRow = <String>[];
        } else if (code == 0x0A) {
          // '\n'
          currentRow.add(field.toString());
          field.clear();
          rows.add(currentRow);
          currentRow = <String>[];
        } else {
          field.writeCharCode(code);
        }
      }
    }

    if (field.isNotEmpty || currentRow.isNotEmpty) {
      currentRow.add(field.toString());
      rows.add(currentRow);
    }

    return rows;
  }

  static List<String> _deduplicateColumns(List<String> raw) {
    final seen = <String, int>{};
    final result = <String>[];
    for (var i = 0; i < raw.length; i++) {
      final base = _sanitizeIdentifier(raw[i], fallback: 'col_${i + 1}');
      final count = seen[base] ?? 0;
      seen[base] = count + 1;
      result.add(count == 0 ? base : '${base}_${count + 1}');
    }
    return result;
  }

  static String _extension(String filePath) {
    final name = filePath.split(Platform.pathSeparator).last;
    final dot = name.lastIndexOf('.');
    return dot == -1 ? '' : name.substring(dot).toLowerCase();
  }

  static String _basenameWithoutExtension(String filePath) {
    final name = filePath.split(Platform.pathSeparator).last;
    final dot = name.lastIndexOf('.');
    return dot == -1 ? name : name.substring(0, dot);
  }

  static String _sanitizeIdentifier(String name, {required String fallback}) {
    final trimmed = name.trim().replaceAll('"', '_');
    return trimmed.isEmpty ? fallback : trimmed;
  }

  static Object? _parquetCellToSqlite(ParquetColumn col, int rowIndex) {
    final raw = col.value(rowIndex);
    if (col is Int96Column && raw is Uint8List && raw.length == 12) {
      return _decodeInt96Timestamp(raw);
    }
    // UTF-8 annotated BYTE_ARRAY columns already arrive as String. Some writers
    // omit the annotation, so recover text for those only when the payload is
    // valid, printable UTF-8; genuine binary data (images, hashes, ...) must
    // stay a BLOB.
    if (col is BinaryColumn && !col.isUtf8 && raw is Uint8List) {
      final text = _tryDecodePrintableUtf8(raw);
      if (text != null) return text;
    }
    return _toSqliteValue(raw);
  }

  /// Returns [bytes] decoded as text when they are valid UTF-8 without control
  /// characters, or `null` when they should be treated as binary data.
  static String? _tryDecodePrintableUtf8(Uint8List bytes) {
    if (bytes.isEmpty) return null;
    final String text;
    try {
      text = utf8.decode(bytes);
    } on FormatException {
      return null;
    }
    for (final codeUnit in text.codeUnits) {
      final isControl = codeUnit < 0x20 || codeUnit == 0x7F;
      final isAllowedWhitespace =
          codeUnit == 0x09 || codeUnit == 0x0A || codeUnit == 0x0D;
      if (isControl && !isAllowedWhitespace) return null;
    }
    return text;
  }

  /// Decodes a legacy INT96 timestamp (nanoseconds of day + Julian day).
  ///
  /// INT96 timestamps are UTC by convention. The returned text keeps
  /// microsecond precision and omits the fractional part when it is zero.
  static String _decodeInt96Timestamp(Uint8List bytes) {
    final bd = ByteData.sublistView(bytes);
    final nanosOfDay = bd.getUint64(0, Endian.little);
    final julianDay = bd.getInt32(8, Endian.little);
    const julianEpoch = 2440588; // 1970-01-01
    final micros =
        (julianDay - julianEpoch) * 86400 * 1000000 + nanosOfDay ~/ 1000;
    final dt = DateTime.fromMicrosecondsSinceEpoch(micros, isUtc: true);
    String two(int n) => n.toString().padLeft(2, '0');
    final base =
        '${dt.year}-${two(dt.month)}-${two(dt.day)} '
        '${two(dt.hour)}:${two(dt.minute)}:${two(dt.second)}';
    final fractionMicros = dt.millisecond * 1000 + dt.microsecond;
    if (fractionMicros == 0) return base;
    final fraction = fractionMicros
        .toString()
        .padLeft(6, '0')
        .replaceFirst(RegExp(r'0+$'), '');
    return '$base.$fraction';
  }

  static Object? _toSqliteValue(dynamic value) {
    if (value == null ||
        value is int ||
        value is double ||
        value is String ||
        value is Uint8List) {
      return value;
    }
    if (value is bool) return value ? 1 : 0;
    if (value is DateTime) return value.toIso8601String();
    if (value is List || value is Map) return jsonEncode(value);
    return value.toString();
  }
}
