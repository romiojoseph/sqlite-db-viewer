import 'dart:typed_data';
import 'package:db_lens/core/utils/byte_formatter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ByteFormatter.toSqlHex', () {
    test('formats bytes as an uppercase SQL hex literal', () {
      expect(
        ByteFormatter.toSqlHex(Uint8List.fromList([0x00, 0x0A, 0xFF])),
        "x'000AFF'",
      );
    });

    test('returns an empty literal for empty bytes', () {
      expect(ByteFormatter.toSqlHex(Uint8List(0)), "x''");
    });

    test('keeps every byte when maxBytes is not exceeded', () {
      expect(
        ByteFormatter.toSqlHex(
          Uint8List.fromList([0x01, 0x02, 0x03]),
          maxBytes: 3,
        ),
        "x'010203'",
      );
    });

    test('places the truncation marker outside the quoted literal', () {
      expect(
        ByteFormatter.toSqlHex(
          Uint8List.fromList([0x01, 0x02, 0x03]),
          maxBytes: 2,
        ),
        "x'0102'...",
      );
    });
  });

  group('ByteFormatter.toHexSnippet', () {
    test('formats bytes with a 0x prefix', () {
      expect(
        ByteFormatter.toHexSnippet(Uint8List.fromList([0x00, 0x0A, 0xFF])),
        '0x000AFF',
      );
    });

    test('truncates long values', () {
      expect(
        ByteFormatter.toHexSnippet(
          Uint8List.fromList([0x01, 0x02, 0x03]),
          maxBytes: 2,
        ),
        '0x0102...',
      );
    });
  });
}
