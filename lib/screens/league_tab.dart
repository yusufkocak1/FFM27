import 'package:material_ui/material_ui.dart';

import 'fixtures_tab.dart';
import 'stats_tab.dart';
import 'tables_tab.dart';

class LeagueTab extends StatelessWidget {
  const LeagueTab({super.key});

  @override
  Widget build(BuildContext context) {
    return const DefaultTabController(
      length: 3,
      child: Column(
        children: [
          TabBar(
            tabs: [
              Tab(text: 'Tablo'),
              Tab(text: 'Fikstür'),
              Tab(text: 'İstatistik'),
            ],
          ),
          Expanded(child: TabBarView(children: [TablesTab(), FixturesTab(), StatsTab()])),
        ],
      ),
    );
  }
}
