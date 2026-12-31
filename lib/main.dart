import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'home_screen.dart';
import 'services/library_controller.dart';
import 'services/storage.dart';
import 'theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
      systemNavigationBarColor: AppColors.ink,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );
  runApp(const SpriteForgeApp());
}

class SpriteForgeApp extends StatefulWidget {
  const SpriteForgeApp({super.key, this.storage});

  /// Optional storage override for tests and previews.
  final ProjectStorage? storage;

  @override
  State<SpriteForgeApp> createState() => _SpriteForgeAppState();
}

class _SpriteForgeAppState extends State<SpriteForgeApp> {
  late final LibraryController _library;

  @override
  void initState() {
    super.initState();
    _library = LibraryController(storage: widget.storage);
  }

  @override
  void dispose() {
    _library.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = buildTheme();
    return MaterialApp(
      title: 'Sprite Forge',
      debugShowCheckedModeBanner: false,
      theme: theme,
      darkTheme: theme,
      themeMode: ThemeMode.dark,
      home: HomeScreen(library: _library),
    );
  }
}
