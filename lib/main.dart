import 'package:material_ui/material_ui.dart';

import 'game/game_controller.dart';
import 'game/game_scope.dart';
import 'screens/home_screen.dart';
import 'screens/start_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final controller = GameController()..load();
  runApp(Ffm27App(controller: controller));
}

class Ffm27App extends StatelessWidget {
  const Ffm27App({super.key, required this.controller});

  final GameController controller;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FFM27',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1B7F3B), brightness: Brightness.dark),
        useMaterial3: true,
      ),
      home: GameScope(
        controller: controller,
        child: ListenableBuilder(
          listenable: controller,
          builder: (context, _) {
            final Widget page;
            if (controller.error != null && !controller.loaded) {
              page = Scaffold(body: Center(child: Text('Veri yüklenemedi: ${controller.error}')));
            } else if (!controller.loaded) {
              page = const _Splash();
            } else if (controller.career == null) {
              page = const StartScreen();
            } else {
              page = const HomeScreen();
            }
            return Stack(
              children: [
                page,
                if (controller.busy)
                  const ColoredBox(
                    color: Color(0x88000000),
                    child: Center(child: CircularProgressIndicator()),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Splash extends StatelessWidget {
  const _Splash();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('FFM27', style: TextStyle(fontSize: 40, fontWeight: FontWeight.bold)),
            SizedBox(height: 24),
            CircularProgressIndicator(),
            SizedBox(height: 12),
            Text('Dünya yükleniyor…'),
          ],
        ),
      ),
    );
  }
}
