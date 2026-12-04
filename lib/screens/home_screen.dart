import 'package:material_ui/material_ui.dart';

import '../game/game_scope.dart';
import '../theme/app_theme.dart';
import '../widgets/theme_toggle.dart';
import 'fixtures_tab.dart';
import 'overview_tab.dart';
import 'squad_tab.dart';
import 'stats_tab.dart';
import 'tables_tab.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int tab = 0;

  @override
  Widget build(BuildContext context) {
    final controller = GameScope.of(context);
    final career = controller.career!;
    const titles = ['Ana sayfa', 'Kadro', 'Puan durumu', 'Fikstür', 'İstatistik'];
    final theme = Theme.of(context);
    final week = career.isFinished ? 'Sezon sonu' : 'Hafta ${career.week}';
    return AppBackground(
      child: Scaffold(
        appBar: AppBar(
          toolbarHeight: 64,
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(tab == 0 ? career.club.name : titles[tab], style: theme.textTheme.titleLarge),
              Row(
                children: [
                  Icon(Icons.location_on_outlined, size: 15, color: theme.colorScheme.primary),
                  const SizedBox(width: 3),
                  Text(
                    '${career.league.league.name} · $week',
                    style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  ),
                ],
              ),
            ],
          ),
          actions: [
            ThemeToggle(controller: controller),
            PopupMenuButton<String>(
              onSelected: (value) async {
                if (value == 'quit' && await _confirmQuit(context)) controller.quitCareer();
              },
              itemBuilder: (_) => const [PopupMenuItem(value: 'quit', child: Text('Kariyeri bitir'))],
            ),
          ],
        ),
        body: IndexedStack(
          index: tab,
          children: const [OverviewTab(), SquadTab(), TablesTab(), FixturesTab(), StatsTab()],
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: tab,
          onDestinationSelected: (i) => setState(() => tab = i),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Ana sayfa'),
            NavigationDestination(icon: Icon(Icons.groups_outlined), selectedIcon: Icon(Icons.groups), label: 'Kadro'),
            NavigationDestination(
              icon: Icon(Icons.table_rows_outlined),
              selectedIcon: Icon(Icons.table_rows),
              label: 'Tablo',
            ),
            NavigationDestination(
              icon: Icon(Icons.calendar_month_outlined),
              selectedIcon: Icon(Icons.calendar_month),
              label: 'Fikstür',
            ),
            NavigationDestination(
              icon: Icon(Icons.bar_chart_outlined),
              selectedIcon: Icon(Icons.bar_chart),
              label: 'İstatistik',
            ),
          ],
        ),
      ),
    );
  }

  Future<bool> _confirmQuit(BuildContext context) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Kariyeri bitir'),
          content: const Text('Bu kariyer silinip takım seçimine dönülecek. Emin misin?'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Vazgeç')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Bitir')),
          ],
        ),
      ) ??
      false;
}
