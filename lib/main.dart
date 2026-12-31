import 'package:flutter/material.dart';
import 'package:material_ui/material_ui.dart';
import '../models/sprite_project.dart';

class App extends StatelessWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Sprite Forge',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        fontFamily: 'SpaceGrotesk',
        scaffoldBackgroundColor: Colors.black,
        colorScheme: ColorScheme.dark(
          surface: Colors.surface,
          onSurface: Colors.text,
          primary: Colors.wineBright,
          onPrimary: Colors.white,
          secondary: Colors.rose,
          onSecondary: Colors.black,
          surfaceContainerLowest: Colors.ink,
          surfaceContainer: Colors.ink,
          surfaceContainerHigh: Colors.ink,
          surfaceContainerHighest: Colors.ink,
          outline: Colors.outline,
          onOutline: Colors.outline,
          surfaceContainerVariant: Colors.outline,
        ),
      ),
      home: const HomePage(),
    );
  }
}
