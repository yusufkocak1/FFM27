import 'package:ffm_core/ffm_core.dart';
import 'package:material_ui/material_ui.dart' hide TableRow;

import '../game/format.dart';
import '../game/game_scope.dart';
import '../theme/app_theme.dart';
import '../widgets/section_card.dart';
import 'club_screen.dart';
import 'player_sheet.dart';

enum _Category {
  goals('Gol', 'gol'),
  assists('Asist', 'asist'),
  involvement('Gol+Asist', 'katkı'),
  appearances('Maç', 'maç'),
  yellow('Sarı kart', 'sarı'),
  red('Kırmızı kart', 'kırmızı');

  const _Category(this.label, this.unit);

  final String label;
  final String unit;

  int value(PlayerSeasonStats s) => switch (this) {
    goals => s.goals,
    assists => s.assists,
    involvement => s.goals + s.assists,
    appearances => s.appearances,
    yellow => s.yellowCards,
    red => s.redCards,
  };
}

enum _Section { players, teams, mine }

class StatsTab extends StatefulWidget {
  const StatsTab({super.key});

  @override
  State<StatsTab> createState() => _StatsTabState();
}

class _StatsTabState extends State<StatsTab> {
  _Section section = _Section.players;
  _Category category = _Category.goals;
  String? leagueId;

  @override
  Widget build(BuildContext context) {
    final controller = GameScope.of(context);
    final career = controller.career!;
    final world = career.world;
    final theme = Theme.of(context);
    final id = career.leagues.containsKey(leagueId) ? leagueId! : career.club.leagueId;
    final season = career.leagues[id]!;
    final leagues = [
      for (final e in career.leagues.entries)
        if (e.value.playerStats.isNotEmpty || e.key == career.club.leagueId) e.key,
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
      children: [
        SegmentedButton<_Section>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: _Section.players, label: Text('Oyuncular')),
            ButtonSegment(value: _Section.teams, label: Text('Takımlar')),
            ButtonSegment(value: _Section.mine, label: Text('Takımım')),
          ],
          selected: {section},
          onSelectionChanged: (s) => setState(() => section = s.first),
        ),
        const SizedBox(height: 10),
        if (section != _Section.mine && leagues.length > 1)
          DropdownButton<String>(
            value: id,
            isExpanded: true,
            items: [for (final l in leagues) DropdownMenuItem(value: l, child: Text(world.leagues[l]?.name ?? l))],
            onChanged: (v) => setState(() => leagueId = v),
          ),
        if (section == _Section.players) ..._players(context, season),
        if (section == _Section.teams) ..._teams(context, season),
        if (section == _Section.mine) ..._mine(context),
        const SizedBox(height: 4),
        Text('Kaynak: ${season.league.name}', style: theme.textTheme.bodySmall),
      ],
    );
  }

  List<Widget> _players(BuildContext context, LeagueSeason season) {
    final controller = GameScope.of(context);
    final world = controller.career!.world;
    final theme = Theme.of(context);
    final entries = season.playerStats.entries.where((e) => category.value(e.value) > 0).toList()
      ..sort((a, b) {
        final c = category.value(b.value).compareTo(category.value(a.value));
        if (c != 0) return c;
        return b.value.goals.compareTo(a.value.goals);
      });
    return [
      Wrap(
        spacing: 6,
        children: [
          for (final c in _Category.values)
            ChoiceChip(label: Text(c.label), selected: c == category, onSelected: (_) => setState(() => category = c)),
        ],
      ),
      const SizedBox(height: 8),
      if (entries.isEmpty) const Padding(padding: EdgeInsets.all(12), child: Text('Henüz veri yok.')),
      for (final (i, e) in entries.take(25).indexed)
        ListTile(
          dense: true,
          leading: SizedBox(width: 28, child: Text('${i + 1}.')),
          title: Text(e.key.name, style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text(
            '${clubName(world, e.key.clubId)} · ${e.value.appearances} maç · ${e.value.goals} gol · ${e.value.assists} asist',
          ),
          trailing: Text('${category.value(e.value)}', style: theme.textTheme.titleMedium),
          onTap: () => showPlayerSheet(context, controller, e.key),
        ),
    ];
  }

  List<Widget> _teams(BuildContext context, LeagueSeason season) {
    final controller = GameScope.of(context);
    final world = controller.career!.world;
    final theme = Theme.of(context);
    final rows = season.table.standings.where((r) => r.played > 0).toList();
    if (rows.isEmpty) return [const Padding(padding: EdgeInsets.all(12), child: Text('Henüz maç oynanmadı.'))];
    final results = season.results;
    final goals = results.fold(0, (sum, r) => sum + r.homeGoals + r.awayGoals);
    final homeWins = results.where((r) => r.homeGoals > r.awayGoals).length;
    final awayWins = results.where((r) => r.homeGoals < r.awayGoals).length;
    final draws = results.length - homeWins - awayWins;
    final cleanSheets = results.fold(0, (sum, r) => sum + (r.homeGoals == 0 ? 1 : 0) + (r.awayGoals == 0 ? 1 : 0));
    MatchResult? highest, widest;
    for (final r in results) {
      if (highest == null || r.homeGoals + r.awayGoals > highest.homeGoals + highest.awayGoals) highest = r;
      if (widest == null || (r.homeGoals - r.awayGoals).abs() > (widest.homeGoals - widest.awayGoals).abs()) widest = r;
    }
    String match(MatchResult r) =>
        '${clubName(world, r.homeClubId)} ${r.homeGoals}-${r.awayGoals} ${clubName(world, r.awayClubId)}';
    Widget board(String title, List<TableRow> sorted, String Function(TableRow) value) => SectionCard(
      title: title,
      children: [
        for (final (i, r) in sorted.take(5).indexed)
          ListTile(
            dense: true,
            leading: SizedBox(width: 28, child: Text('${i + 1}.')),
            title: Text(clubName(world, r.clubId), style: const TextStyle(fontWeight: FontWeight.w700)),
            trailing: Text(value(r), style: theme.textTheme.titleMedium),
            onTap: () => ClubScreen.open(context, r.clubId, controller: controller),
          ),
      ],
    );
    List<TableRow> sortedBy(num Function(TableRow) key, {bool descending = true}) =>
        [...rows]..sort((a, b) => descending ? key(b).compareTo(key(a)) : key(a).compareTo(key(b)));
    final played = results.length;
    return [
      SectionCard(
        title: 'Lig özeti',
        children: [
          _fact('Oynanan maç', '$played'),
          _fact('Toplam gol', '$goals (maç başı ${(goals / played).toStringAsFixed(2)})'),
          _fact('Ev sahibi / Beraberlik / Deplasman', '$homeWins / $draws / $awayWins'),
          _fact('Gol yemeden biten', '$cleanSheets'),
          if (highest != null) _fact('En çok gollü maç', match(highest)),
          if (widest != null) _fact('En farklı skor', match(widest)),
        ],
      ),
      const SizedBox(height: 12),
      board('En golcü takımlar', sortedBy((r) => r.goalsFor), (r) => '${r.goalsFor}'),
      const SizedBox(height: 12),
      board('En az gol yiyenler', sortedBy((r) => r.goalsAgainst, descending: false), (r) => '${r.goalsAgainst}'),
      const SizedBox(height: 12),
      board('En iyi averaj', sortedBy((r) => r.goalDifference), (r) => '${r.goalDifference}'),
      const SizedBox(height: 12),
      board('En çok galibiyet', sortedBy((r) => r.won), (r) => '${r.won}'),
    ];
  }

  Widget _fact(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: Text(label)),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      ],
    ),
  );

  List<Widget> _mine(BuildContext context) {
    final controller = GameScope.of(context);
    final career = controller.career!;
    final world = career.world;
    final theme = Theme.of(context);
    final season = career.league;
    final row = season.table.row(career.userClubId);
    final squad = world.squad(career.userClubId).toSet();
    final own = season.playerStats.entries.where((e) => squad.contains(e.key)).toList()
      ..sort((a, b) {
        final c = b.value.appearances.compareTo(a.value.appearances);
        return c != 0 ? c : b.value.goals.compareTo(a.value.goals);
      });
    final recent = [
      for (final r in season.results)
        if (r.homeClubId == career.userClubId || r.awayClubId == career.userClubId) r,
    ];
    final form = recent.reversed.take(5).map((r) {
      final home = r.homeClubId == career.userClubId;
      final diff = home ? r.homeGoals - r.awayGoals : r.awayGoals - r.homeGoals;
      return diff > 0 ? 'G' : (diff == 0 ? 'B' : 'M');
    }).toList();
    Color formColor(String f) => f == 'G' ? AppColors.win : (f == 'B' ? AppColors.draw : AppColors.loss);
    final perMatch = row.played == 0 ? 0.0 : row.goalsFor / row.played;
    final againstPerMatch = row.played == 0 ? 0.0 : row.goalsAgainst / row.played;
    final tired = world.squad(career.userClubId).where((p) => p.condition < 70).length;
    return [
      SectionCard(
        title: career.club.name,
        children: [
          _fact('Sıra', '${season.table.positionOf(career.userClubId)}. · ${row.points} puan'),
          _fact('Maç', '${row.played} · ${row.won}G ${row.drawn}B ${row.lost}M'),
          _fact('Atılan / yenen gol', '${row.goalsFor} / ${row.goalsAgainst}'),
          _fact('Maç başı gol', '${perMatch.toStringAsFixed(2)} atılan · ${againstPerMatch.toStringAsFixed(2)} yenen'),
          _fact('Yorgun oyuncu (%70 altı)', '$tired'),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 2),
            child: Row(
              children: [
                const Text('Son 5 maç  '),
                for (final f in form)
                  Container(
                    margin: const EdgeInsets.only(right: 4),
                    width: 22,
                    height: 22,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: formColor(f), borderRadius: BorderRadius.circular(6)),
                    child: Text(
                      f,
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
      const SizedBox(height: 12),
      SectionCard(
        title: 'Oyuncu istatistikleri',
        children: [
          if (own.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Text('Henüz maç oynanmadı.')),
          for (final e in own)
            ListTile(
              dense: true,
              title: Text(e.key.name, style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(
                '${e.value.appearances} maç · ${e.value.goals} gol · ${e.value.assists} asist'
                '${e.value.yellowCards > 0 ? ' · ${e.value.yellowCards} sarı' : ''}'
                '${e.value.redCards > 0 ? ' · ${e.value.redCards} kırmızı' : ''}',
              ),
              trailing: Text(
                '%${e.key.condition.round()}',
                style: theme.textTheme.titleSmall?.copyWith(color: conditionColor(e.key.condition)),
              ),
              onTap: () => showPlayerSheet(context, controller, e.key),
            ),
        ],
      ),
    ];
  }
}
