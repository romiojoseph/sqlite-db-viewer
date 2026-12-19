import 'dart:io';

import '../constants/app_constants.dart';

/// Extracts the first valid supported file path from command-line arguments.
///
/// Windows passes file paths as plain arguments, but paths containing spaces
/// can arrive with surrounding quotes when launched from custom shortcuts or
/// scripts. Non-file arguments, missing files, and unsupported extensions are
/// skipped.
String? resolveInitialFilePath(List<String> args) {
  for (final rawArg in args) {
    final path = _stripSurroundingQuotes(rawArg);
    if (path.isEmpty) continue;
    if (!_hasSupportedExtension(path)) continue;
    if (!File(path).existsSync()) continue;
    return path;
  }
  return null;
}

String _stripSurroundingQuotes(String value) {
  var result = value.trim();
  while (result.length >= 2) {
    final startsDouble = result.startsWith('"');
    final endsDouble = result.endsWith('"');
    final startsSingle = result.startsWith("'");
    final endsSingle = result.endsWith("'");
    if ((startsDouble && endsDouble) || (startsSingle && endsSingle)) {
      result = result.substring(1, result.length - 1).trim();
    } else {
      break;
    }
  }
  if (result.startsWith('"')) {
    result = result.substring(1).trim();
  }
  if (result.endsWith('"')) {
    result = result.substring(0, result.length - 1).trim();
  }
  return result;
}

bool _hasSupportedExtension(String path) {
  final normalized = path.replaceAll('/', r'\');
  final lastSeparator = normalized.lastIndexOf(r'\');
  final fileName = lastSeparator >= 0
      ? normalized.substring(lastSeparator + 1)
      : normalized;
  final dotIndex = fileName.lastIndexOf('.');
  if (dotIndex < 0 || dotIndex == fileName.length - 1) return false;
  final extension = fileName.substring(dotIndex + 1).toLowerCase();
  return AppConstants.supportedDbExtensions.contains(extension);
}
