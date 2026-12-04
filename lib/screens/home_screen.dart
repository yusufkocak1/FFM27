import 'package:material_ui/material_ui.dart';

import '../game/format.dart';
import '../game/game_scope.dart';
import '../theme/app_theme.dart';
import '../widgets/theme_toggle.dart';
import 'club_tab.dart';
import 'league_tab.dart';
import 'overview_tab.dart';
import 'squad_tab.dart';
import 'transfer_tab.dart';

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
    const titles = ['Ana sayfa', 'Kadro', 'Transfer', 'Kulüp', 'Lig'];
    final theme = Theme.of(context);
    final week = career.isFinished ? 'Sezon sonu' : '${dateLabel(career.date)} · Hafta ${career.week}';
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
                    '${career.world.season} · $week',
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
          children: const [OverviewTab(), SquadTab(), TransferTab(), ClubTab(), LeagueTab()],
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: tab,
          onDestinationSelected: (i) => setState(() => tab = i),
          destinations: [
            const NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home),
              label: 'Ana sayfa',
            ),
            const NavigationDestination(
              icon: Icon(Icons.groups_outlined),
              selectedIcon: Icon(Icons.groups),
              label: 'Kadro',
            ),
            NavigationDestination(
              icon: Badge(
                isLabelVisible: career.market.incoming.isNotEmpty,
                label: Text('${career.market.incoming.length}'),
                child: const Icon(Icons.swap_horiz),
              ),
              label: 'Transfer',
            ),
            const NavigationDestination(
              icon: Icon(Icons.account_balance_outlined),
              selectedIcon: Icon(Icons.account_balance),
              label: 'Kulüp',
            ),
            const NavigationDestination(
              icon: Icon(Icons.emoji_events_outlined),
              selectedIcon: Icon(Icons.emoji_events),
              label: 'Lig',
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
