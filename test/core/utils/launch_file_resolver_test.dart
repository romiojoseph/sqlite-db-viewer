import 'dart:io';

import 'package:db_lens/core/utils/launch_file_resolver.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('db_lens_launch_args_');
  });

  tearDown(() async {
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  File createFile(String name, {String content = ''}) {
    final file = File('${tempDir.path}${Platform.pathSeparator}$name');
    file.writeAsStringSync(content);
    return file;
  }

  group('resolveInitialFilePath', () {
    test('returns a normal existing supported file path', () {
      final dbFile = createFile('sample.db');
      expect(resolveInitialFilePath([dbFile.path]), dbFile.path);
      expect(resolveInitialFilePath(['--some-flag', dbFile.path]), dbFile.path);
    });

    test('supports sqlite, parquet, and sql extensions', () {
      for (final name in ['sample.sqlite', 'sample.parquet', 'sample.sql']) {
        final file = createFile(name);
        expect(resolveInitialFilePath([file.path]), file.path, reason: name);
      }
    });

    test('trims surrounding quotes from paths containing spaces', () {
      final sqlFile = createFile('my schema file.sql', content: 'SELECT 1;');
      expect(resolveInitialFilePath(['"${sqlFile.path}"']), sqlFile.path);
      expect(resolveInitialFilePath(["  '${sqlFile.path}'  "]), sqlFile.path);
    });

    test('skips missing files and returns the first valid path', () {
      final dbFile = createFile('present.db');
      final missingPath = '${tempDir.path}${Platform.pathSeparator}missing.db';
      expect(resolveInitialFilePath([missingPath]), isNull);
      expect(resolveInitialFilePath([missingPath, dbFile.path]), dbFile.path);
    });

    test('rejects unsupported extensions and directories', () {
      final textFile = createFile('notes.txt');
      final fakeDbDir = Directory(
        '${tempDir.path}${Platform.pathSeparator}folder.db',
      )..createSync();
      expect(resolveInitialFilePath([textFile.path]), isNull);
      expect(resolveInitialFilePath([fakeDbDir.path]), isNull);
      expect(resolveInitialFilePath([]), isNull);
    });

    test('extension matching is case-insensitive', () {
      final upperFile = createFile('SAMPLE.DB');
      expect(resolveInitialFilePath([upperFile.path]), upperFile.path);
    });
  });
}
