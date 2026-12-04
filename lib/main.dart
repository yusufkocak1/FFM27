import 'package:material_ui/material_ui.dart';

import 'game/game_controller.dart';
import 'game/game_scope.dart';
import 'screens/home_screen.dart';
import 'screens/start_screen.dart';
import 'theme/app_theme.dart';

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
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) => MaterialApp(
        title: 'FFM27',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: controller.themeMode,
        home: GameScope(
          controller: controller,
          child: ListenableBuilder(
            listenable: controller,
            builder: (context, _) {
              final Widget page;
              if (controller.error != null && !controller.loaded) {
                page = AppBackground(
                  child: Scaffold(body: Center(child: Text('Veri yüklenemedi: ${controller.error}'))),
                );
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
                      color: Color(0x55000000),
                      child: Center(child: _BusyCard()),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _BusyCard extends StatelessWidget {
  const _BusyCard();

  @override
  Widget build(BuildContext context) {
    return const Card(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 28, vertical: 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 14),
            Text('Simülasyon sürüyor…', style: TextStyle(fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}

class _Splash extends StatelessWidget {
  const _Splash();

  @override
  Widget build(BuildContext context) {
    return const AppBackground(
      child: Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Headline(dark: 'FFM27', accent: 'Fast Football Manager', size: 40, align: TextAlign.center),
              SizedBox(height: 28),
              CircularProgressIndicator(),
              SizedBox(height: 12),
              Text('Dünya yükleniyor…'),
            ],
          ),
        ),
      ),
    );
  }
}
