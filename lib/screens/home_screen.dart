import 'package:material_ui/material_ui.dart';

import '../game/game_scope.dart';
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
    return Scaffold(
      appBar: AppBar(
        title: Text('${career.club.name} · ${titles[tab]}'),
        actions: [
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
