import 'package:ffm_core/ffm_core.dart';
import 'package:material_ui/material_ui.dart';

import '../game/format.dart';
import '../game/game_scope.dart';

class StatsTab extends StatelessWidget {
  const StatsTab({super.key});

  @override
  Widget build(BuildContext context) {
    final career = GameScope.of(context).career!;
    final world = career.world;
    final theme = Theme.of(context);
    final season = career.league;
    final scorers = season.topScorers(limit: 15);
    final assists = season.playerStats.entries.where((e) => e.value.assists > 0).toList()
      ..sort((a, b) => b.value.assists.compareTo(a.value.assists));
    final squad = world.squad(career.userClubId).toSet();
    final own = season.playerStats.entries.where((e) => squad.contains(e.key)).toList()
      ..sort((a, b) {
        final c = b.value.goals.compareTo(a.value.goals);
        return c != 0 ? c : b.value.appearances.compareTo(a.value.appearances);
      });
    Widget line(int i, Player player, String value, {bool club = true}) => ListTile(
      dense: true,
      leading: Text('${i + 1}.'),
      title: Text(player.name),
      subtitle: club ? Text(clubName(world, player.clubId)) : null,
      trailing: Text(value, style: theme.textTheme.titleMedium),
    );
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
      children: [
        Text('Gol krallığı · ${season.league.name}', style: theme.textTheme.titleMedium),
        if (scorers.isEmpty) const Text('Henüz gol yok.'),
        for (final (i, e) in scorers.indexed) line(i, e.key, '${e.value.goals}'),
        const SizedBox(height: 12),
        Text('Asist', style: theme.textTheme.titleMedium),
        for (final (i, e) in assists.take(10).indexed) line(i, e.key, '${e.value.assists}'),
        const SizedBox(height: 12),
        Text('${career.club.name} (lig)', style: theme.textTheme.titleMedium),
        for (final (i, e) in own.indexed)
          line(i, e.key, '${e.value.appearances} maç · ${e.value.goals} gol · ${e.value.assists} asist', club: false),
      ],
    );
  }
}
