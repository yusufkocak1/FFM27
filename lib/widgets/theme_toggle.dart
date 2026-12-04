import 'package:material_ui/material_ui.dart';

import '../game/game_controller.dart';

class ThemeToggle extends StatelessWidget {
  const ThemeToggle({super.key, required this.controller});

  final GameController controller;

  @override
  Widget build(BuildContext context) {
    final light = controller.themeMode == ThemeMode.light;
    return IconButton(
      tooltip: light ? 'Koyu tema' : 'Açık tema',
      icon: Icon(light ? Icons.dark_mode_outlined : Icons.light_mode_outlined),
      onPressed: controller.toggleTheme,
    );
  }
}
