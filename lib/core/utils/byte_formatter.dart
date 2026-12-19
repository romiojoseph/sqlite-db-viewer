import 'dart:typed_data';

class ByteFormatter {
  ByteFormatter._();

  static String formatSize(int bytes) {
    if (bytes < 1024) {
      return '$bytes B';
    } else if (bytes < 1024 * 1024) {
      final kb = (bytes / 1024).toStringAsFixed(1);
      return '$kb KB';
    } else if (bytes < 1024 * 1024 * 1024) {
      final mb = (bytes / (1024 * 1024)).toStringAsFixed(2);
      return '$mb MB';
    } else {
      final gb = (bytes / (1024 * 1024 * 1024)).toStringAsFixed(2);
      return '$gb GB';
    }
  }

  /// Formats [bytes] as a SQL hex literal such as `x'0AFF'`.
  ///
  /// At most [maxBytes] bytes are included. When the value is longer, the
  /// `...` marker is appended *outside* the quotes so the quoted part itself
  /// stays a valid SQL literal (the result as a whole is a preview, not a
  /// standalone valid statement).
  static String toSqlHex(Uint8List bytes, {int maxBytes = 16}) {
    final length = bytes.length < maxBytes ? bytes.length : maxBytes;
    final literal = "x'${_hexDigits(bytes, length)}'";
    return bytes.length > maxBytes ? '$literal...' : literal;
  }

  /// Formats [bytes] as a compact `0x...` hex snippet for display.
  static String toHexSnippet(Uint8List bytes, {int maxBytes = 16}) {
    final length = bytes.length < maxBytes ? bytes.length : maxBytes;
    final digits = _hexDigits(bytes, length);
    return bytes.length > maxBytes ? '0x$digits...' : '0x$digits';
  }

  static String _hexDigits(Uint8List bytes, int length) {
    final buffer = StringBuffer();
    for (var i = 0; i < length; i++) {
      buffer.write(bytes[i].toRadixString(16).padLeft(2, '0').toUpperCase());
    }
    return buffer.toString();
  }

  static bool isImageBlob(Uint8List bytes) {
    if (bytes.length < 4) return false;

    if (bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF) {
      return true;
    }

    if (bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47) {
      return true;
    }

    if (bytes[0] == 0x47 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x38) {
      return true;
    }

    if (bytes.length >= 12 &&
        bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50) {
      return true;
    }

    return false;
  }

  static String getImageType(Uint8List bytes) {
    if (bytes.length < 4) return 'BLOB';
    if (bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF) {
      return 'JPEG';
    }
    if (bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47) {
      return 'PNG';
    }
    if (bytes[0] == 0x47 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x38) {
      return 'GIF';
    }
    if (bytes.length >= 12 &&
        bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50) {
      return 'WEBP';
    }
    return 'BLOB';
  }
}
