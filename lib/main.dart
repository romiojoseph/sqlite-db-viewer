import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:window_manager/window_manager.dart';
import 'app/app.dart';
import 'core/utils/launch_file_resolver.dart';

void main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();

  final initialFilePath = resolveInitialFilePath(args);

  if (!kIsWeb && (Platform.isWindows || Platform.isLinux || Platform.isMacOS)) {
    final window = WindowManager.instance.getCurrent();
    if (window != null) {
      window.title = 'SQLite DB Viewer';
      window.titleBarStyle = TitleBarStyle.hidden;
      window.setSize(const Size(1280, 800).toNative(), false);
      window.minimumSize = const Size(960, 600).toNative();
      window.center();
      window.show();
      window.maximize();
      window.focus();
    }
  }

  runApp(SqliteApp(initialFilePath: initialFilePath));
}
