import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/theme/studio_theme.dart';
import 'presentation/screens/master_editor_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: StudioTheme.panelSurface,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: StudioTheme.panelSurface,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );
  runApp(const ProviderScope(child: CinemaStudioApp()));
}

class CinemaStudioApp extends StatelessWidget {
  const CinemaStudioApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Cinema Studio Editor',
      debugShowCheckedModeBanner: false,
      theme: StudioTheme.buildTheme(),
      home: const MasterEditorScreen(),
    );
  }
}
