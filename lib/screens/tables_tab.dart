import 'package:ffm_core/ffm_core.dart';
import 'package:material_ui/material_ui.dart';

import '../game/format.dart';
import '../game/game_scope.dart';
import 'club_screen.dart';

class TablesTab extends StatefulWidget {
  const TablesTab({super.key});

  @override
  State<TablesTab> createState() => _TablesTabState();
}

class _TablesTabState extends State<TablesTab> {
  String? selected;

  @override
  Widget build(BuildContext context) {
    final career = GameScope.of(context).career!;
    final world = career.world;
    final leagueIds = [career.club.leagueId, ...career.leagues.keys.where((id) => id != career.club.leagueId)];
    final options = <String, String>{
      for (final id in leagueIds) id: world.leagues[id]!.name,
      for (final type in CompetitionType.values) 'eu:${type.id}': type.displayName,
    };
    final current = selected ?? career.club.leagueId;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: DropdownButton<String>(
            underline: const SizedBox.shrink(),
            style: Theme.of(context).textTheme.titleMedium,
            isExpanded: true,
            value: current,
            items: [for (final e in options.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
            onChanged: (value) => setState(() => selected = value),
          ),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Card(
              clipBehavior: Clip.antiAlias,
              child: current.startsWith('eu:')
                  ? _EuropeView(
                      career: career,
                      competition: career.europe.competitions.values.firstWhere((c) => 'eu:${c.type.id}' == current),
                    )
                  : _LeagueTableView(career: career, season: career.leagues[current]!),
            ),
          ),
        ),
      ],
    );
  }
}

class _TableHeader extends StatelessWidget {
  const _TableHeader();

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelSmall;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Row(
        children: [
          const SizedBox(width: 28),
          Expanded(child: Text('Takım', style: style)),
          for (final label in ['O', 'G', 'B', 'M', 'AV', 'P'])
            SizedBox(
              width: 32,
              child: Text(label, textAlign: TextAlign.right, style: style),
            ),
        ],
      ),
    );
  }
}

class _TableLine extends StatelessWidget {
  const _TableLine({
    required this.position,
    required this.name,
    required this.values,
    required this.highlight,
    required this.clubId,
    this.zone,
  });

  final int position;
  final String name;
  final List<int> values;
  final bool highlight;
  final String clubId;
  final Color? zone;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final weight = highlight ? FontWeight.bold : FontWeight.normal;
    return InkWell(
      onTap: () => ClubScreen.open(context, clubId),
      child: Container(
        color: highlight ? theme.colorScheme.primaryContainer.withValues(alpha: 0.5) : null,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        child: Row(
          children: [
            Container(width: 3, height: 18, color: zone ?? const Color(0x00000000)),
            SizedBox(width: 25, child: Text('$position', textAlign: TextAlign.center)),
            Expanded(
              child: Text(
                name,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontWeight: weight),
              ),
            ),
            for (final (i, v) in values.indexed)
              SizedBox(
                width: 32,
                child: Text(
                  i == 4 && v > 0 ? '+$v' : '$v',
                  textAlign: TextAlign.right,
                  style: TextStyle(fontWeight: i == values.length - 1 ? FontWeight.bold : weight),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _LeagueTableView extends StatelessWidget {
  const _LeagueTableView({required this.career, required this.season});

  final Career career;
  final LeagueSeason season;

  @override
  Widget build(BuildContext context) {
    final standings = season.table.standings;
    return ListView(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
          child: Text(
            '${season.nextRound - 1}/${season.rounds}. hafta oynandı',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
        const _TableHeader(),
        for (final (i, row) in standings.indexed)
          _TableLine(
            position: i + 1,
            name: clubName(career.world, row.clubId),
            values: [row.played, row.won, row.drawn, row.lost, row.goalDifference, row.points],
            highlight: row.clubId == career.userClubId,
            clubId: row.clubId,
          ),
      ],
    );
  }
}

class _EuropeView extends StatelessWidget {
  const _EuropeView({required this.career, required this.competition});

  final Career career;
  final EuropeanCompetition competition;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final world = career.world;
    final table = competition.table;
    final children = <Widget>[];
    for (final stage in [
      Stage.finalMatch,
      Stage.semiFinal,
      Stage.quarterFinal,
      Stage.roundOf16,
      Stage.knockoutPlayoff,
    ]) {
      final ties = competition.knockoutTies[stage];
      if (ties == null) continue;
      children.add(_section(theme, stage.displayName));
      children.addAll([for (final tie in ties) _TieLine(tie: tie, world: world, userClubId: career.userClubId)]);
    }
    if (table != null) {
      children.add(_section(theme, 'Lig aşaması'));
      children.add(const _TableHeader());
      for (final (i, row) in table.standings.indexed) {
        children.add(
          _TableLine(
            position: i + 1,
            name: clubName(world, row.clubId),
            values: [row.played, row.won, row.drawn, row.lost, row.goalDifference, row.points],
            highlight: row.clubId == career.userClubId,
            clubId: row.clubId,
            zone: i < 8 ? const Color(0xFF2E7D32) : (i < 24 ? const Color(0xFFF9A825) : null),
          ),
        );
      }
    }
    if (competition.qualifyingTies.isNotEmpty) {
      children.add(_section(theme, Stage.qualifying.displayName));
      children.addAll([
        for (final tie in competition.qualifyingTies) _TieLine(tie: tie, world: world, userClubId: career.userClubId),
      ]);
    }
    if (competition.winner != null) {
      children.insert(
        0,
        ListTile(
          leading: const Icon(Icons.emoji_events),
          title: Text('Şampiyon: ${clubName(world, competition.winner!)}'),
        ),
      );
    }
    return ListView(children: children);
  }

  Widget _section(ThemeData theme, String title) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 14, 12, 4),
    child: Text(title, style: theme.textTheme.titleMedium),
  );
}

class _TieLine extends StatelessWidget {
  const _TieLine({required this.tie, required this.world, required this.userClubId});

  final Tie tie;
  final World world;
  final String userClubId;

  @override
  Widget build(BuildContext context) {
    final first = tie.firstLeg, second = tie.secondLeg;
    final String detail;
    if (first == null) {
      detail = 'oynanmadı';
    } else if (tie.singleMatch) {
      detail = score(first);
    } else if (second == null) {
      detail = '${first.homeGoals}-${first.awayGoals}';
    } else {
      detail =
          '${first.homeGoals}-${first.awayGoals}, ${second.awayGoals}-${second.homeGoals}'
          '${second.wentToPenalties ? ' (pen. ${second.awayPenalties}-${second.homePenalties})' : ''}';
    }
    final winner = tie.isDecided ? tie.winner : null;
    final involved = tie.firstLegHome == userClubId || tie.firstLegAway == userClubId;
    TextStyle style(String id) => TextStyle(fontWeight: id == winner ? FontWeight.bold : FontWeight.normal);
    return Container(
      color: involved ? Theme.of(context).colorScheme.primaryContainer.withValues(alpha: 0.5) : null,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              onTap: () => ClubScreen.open(context, tie.firstLegHome),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Text(
                  clubName(world, tie.firstLegHome),
                  textAlign: TextAlign.right,
                  style: style(tie.firstLegHome),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ),
          SizedBox(width: 120, child: Text(detail, textAlign: TextAlign.center)),
          Expanded(
            child: InkWell(
              onTap: () => ClubScreen.open(context, tie.firstLegAway),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Text(
                  clubName(world, tie.firstLegAway),
                  style: style(tie.firstLegAway),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
