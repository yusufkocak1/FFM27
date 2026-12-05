import 'package:material_ui/material_ui.dart';

import '../game/format.dart';
import '../game/game_scope.dart';
import 'club_screen.dart';
import 'overview_tab.dart';

class FixturesTab extends StatelessWidget {
  const FixturesTab({super.key});

  @override
  Widget build(BuildContext context) {
    final career = GameScope.of(context).career!;
    final world = career.world;
    final theme = Theme.of(context);
    final season = career.league;
    final upcoming = [
      for (final f in season.fixtures)
        if (f.round >= season.nextRound && (f.homeClubId == career.userClubId || f.awayClubId == career.userClubId)) f,
    ]..sort((a, b) => a.round.compareTo(b.round));
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
      children: [
        Text('Oynanan maçlar', style: theme.textTheme.titleMedium),
        if (career.userMatches.isEmpty) const Text('Henüz maç oynanmadı.'),
        for (final played in career.userMatches) ResultRow(career: career, played: played),
        const SizedBox(height: 16),
        Text('Kalan lig maçları', style: theme.textTheme.titleMedium),
        for (final fixture in upcoming)
          ListTile(
            dense: true,
            leading: Text('${fixture.round}.'),
            title: Text('${clubName(world, fixture.homeClubId)} - ${clubName(world, fixture.awayClubId)}'),
            subtitle: Text('Hafta ${career.leagueWeeks[season.league.id]![fixture.round - 1]}'),
            trailing: Icon(fixture.homeClubId == career.userClubId ? Icons.home : Icons.directions_bus, size: 18),
            onTap: () => ClubScreen.open(
              context,
              fixture.homeClubId == career.userClubId ? fixture.awayClubId : fixture.homeClubId,
            ),
          ),
      ],
    );
  }
}
