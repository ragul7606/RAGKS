import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/engine/editor_controller.dart';
import 'core/theme/studio_theme.dart';
import 'presentation/screens/master_editor_screen.dart';
import 'services/desktop_support.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: StudioTheme.panelSurface,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: StudioTheme.panelSurface,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  final savedProject = await ProjectLocalStore.load();
  try {
    await StudioNotifications.initialize();
  } catch (_) {
    // Notifications are optional; a missing Windows shortcut must not block startup.
  }

  runApp(
    ProviderScope(
      overrides: savedProject == null
          ? const []
          : [
              editorControllerProvider.overrideWith(
                (ref) => EditorController(initialProject: savedProject),
              ),
            ],
      child: const CinemaStudioApp(),
    ),
  );
}

class CinemaStudioApp extends ConsumerWidget {
  const CinemaStudioApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen<EditorState>(editorControllerProvider, (previous, next) {
      if (previous?.project.toJsonString() != next.project.toJsonString()) {
        unawaited(ProjectLocalStore.save(next.project));
      }
    });

    return MaterialApp(
      title: 'RAGKS Studio',
      debugShowCheckedModeBanner: false,
      theme: StudioTheme.buildTheme(),
      home: const _StudioStartup(),
    );
  }
}

/// Lightweight branded startup screen; the editor itself is unchanged.
class _StudioStartup extends StatefulWidget {
  const _StudioStartup();

  @override
  State<_StudioStartup> createState() => _StudioStartupState();
}

class _StudioStartupState extends State<_StudioStartup> {
  bool _showEditor = false;

  @override
  void initState() {
    super.initState();
    Future<void>.delayed(const Duration(milliseconds: 850), () {
      if (mounted) setState(() => _showEditor = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_showEditor) return const MasterEditorScreen();
    return Scaffold(
      backgroundColor: StudioTheme.scaffoldBg,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 76,
              height: 76,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: StudioTheme.panelSurface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: StudioTheme.amberGold, width: 1.5),
              ),
              child: const Text(
                'R',
                style: TextStyle(
                  color: StudioTheme.amberGold,
                  fontSize: 42,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'RAGKS STUDIO',
              style: TextStyle(
                color: StudioTheme.textPrimary,
                fontSize: 17,
                fontWeight: FontWeight.w800,
                letterSpacing: 2.2,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'CINEMA EDITOR',
              style: TextStyle(
                color: StudioTheme.textMuted,
                fontSize: 10,
                letterSpacing: 2.0,
              ),
            ),
            const SizedBox(height: 24),
            const SizedBox(
              width: 110,
              child: LinearProgressIndicator(
                minHeight: 2,
                color: StudioTheme.amberGold,
                backgroundColor: StudioTheme.panelElevated,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
