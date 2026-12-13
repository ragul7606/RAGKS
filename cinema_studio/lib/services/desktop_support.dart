import 'dart:convert';
import 'dart:io';

import 'package:local_notifier/local_notifier.dart';
import 'package:path_provider/path_provider.dart';

import '../data/models/project_model.dart';

/// Stores the most recent edit project in the user's local application data.
class ProjectLocalStore {
  ProjectLocalStore._();

  static Future<File> _file() async {
    final root = await getApplicationSupportDirectory();
    final folder = Directory('${root.path}${Platform.pathSeparator}RAGKS Studio');
    if (!await folder.exists()) await folder.create(recursive: true);
    return File('${folder.path}${Platform.pathSeparator}autosave.json');
  }

  static Future<ProjectModel?> load() async {
    try {
      final file = await _file();
      if (!await file.exists()) return null;
      return ProjectModel.fromJsonString(await file.readAsString());
    } catch (_) {
      // A damaged or incompatible autosave must never prevent the editor opening.
      return null;
    }
  }

  static Future<void> save(ProjectModel project) async {
    final file = await _file();
    final temporary = File('${file.path}.tmp');
    await temporary.writeAsString(jsonEncode(project.toJson()), flush: true);
    if (await file.exists()) await file.delete();
    await temporary.rename(file.path);
  }
}

/// Windows toast notifications. On other platforms these methods are no-ops.
class StudioNotifications {
  StudioNotifications._();
  static bool _ready = false;

  static Future<void> initialize() async {
    if (!Platform.isWindows || _ready) return;
    await LocalNotifier.instance.initialize(
      appName: 'RAGKS Studio',
      shortcutPolicy: ShortcutPolicy.requireCreate,
    );
    _ready = true;
  }

  static void show(String title, String body) {
    if (!Platform.isWindows || !_ready) return;
    LocalNotification(title: title, body: body).show();
  }
}
