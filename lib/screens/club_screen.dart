import 'package:ffm_core/ffm_core.dart';
import 'package:material_ui/material_ui.dart';

import '../game/format.dart';
import '../game/game_controller.dart';
import '../game/game_scope.dart';
import '../theme/app_theme.dart';
import '../widgets/club_badge.dart';
import '../widgets/section_card.dart';
import '../widgets/stars.dart';
import 'player_sheet.dart';

class ClubScreen extends StatelessWidget {
  const ClubScreen({super.key, required this.clubId});

  final String clubId;

  static Future<void> open(BuildContext context, String clubId, {GameController? controller}) {
    final shared = controller ?? GameScope.read(context);
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => GameScope(
          controller: shared,
          child: ClubScreen(clubId: clubId),
        ),
      ),
    );
  }

  static const groups = [
    ('Kaleciler', [Position.gk]),
    ('Defans', [Position.cb, Position.fb]),
    ('Orta saha', [Position.dm, Position.cm, Position.am]),
    ('Forvet', [Position.w, Position.st]),
  ];

  @override
  Widget build(BuildContext context) {
    final controller = GameScope.of(context);
    final career = controller.career!;
    final world = career.world;
    final club = world.clubs[clubId];
    if (club == null) return const Scaffold(body: Center(child: Text('Kulüp bulunamadı')));
    final theme = Theme.of(context);
    final own = clubId == career.userClubId;
    final league = world.leagues[club.leagueId];
    final season = career.leagues[club.leagueId];
    final row = season != null && season.nextRound > 1 ? season.table.row(clubId) : null;
    final position = row == null ? null : season!.table.positionOf(clubId);
    final squad = world.squad(clubId);
    final ratings = {for (final p in squad) p: bestRating(world, p)};
    final lineup = squad.isEmpty ? null : LineupPicker(world.weights).pickBest(squad);
    final starters = lineup?.starters.map((s) => s.player).toSet() ?? <Player>{};
    final value = squad.fold(0, (sum, p) => sum + p.value);
    final wages = squad.fold(0, (sum, p) => sum + p.wage);
    final average = squad.isEmpty ? 0.0 : ratings.values.reduce((a, b) => a + b) / squad.length;
    return AppBackground(
      child: Scaffold(
        appBar: AppBar(title: Text(club.name)),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        ClubBadge(name: club.name, size: 56, highlight: own),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(club.name, style: theme.textTheme.titleLarge),
                              Text(league?.name ?? '', style: theme.textTheme.bodyMedium),
                              const SizedBox(height: 4),
                              Stars(value: club.reputation / 4),
                            ],
                          ),
                        ),
                        if (position != null) Pill('$position. sıra'),
                      ],
                    ),
                    const SizedBox(height: 14),
                    if (club.manager != null) _info(Icons.person_outline, 'Teknik direktör', club.manager!.name),
                    if (club.stadium != null)
                      _info(
                        Icons.stadium_outlined,
                        'Stadyum',
                        '${club.stadium}${club.capacity != null ? ' · ${_thousands(club.capacity!)}' : ''}',
                      ),
                    if (club.city != null) _info(Icons.location_city_outlined, 'Şehir', club.city!),
                    if (row != null)
                      _info(
                        Icons.leaderboard,
                        'Bu sezon',
                        '${row.played} maç · ${row.won}G ${row.drawn}B ${row.lost}M · ${row.points} puan',
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: StatTile(icon: Icons.payments_outlined, label: 'Kadro değeri', value: money(value)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: StatTile(icon: Icons.bolt, label: 'Ortalama güç', value: average.toStringAsFixed(1)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: StatTile(icon: Icons.request_quote_outlined, label: 'Haftalık maaş', value: money(wages)),
                ),
              ],
            ),
            const SizedBox(height: 14),
            for (final (title, positions) in groups) ...[
              Builder(
                builder: (context) {
                  final players = [
                    for (final p in squad)
                      if (positions.contains(p.primaryPosition)) p,
                  ]..sort((a, b) => ratings[b]!.compareTo(ratings[a]!));
                  if (players.isEmpty) return const SizedBox.shrink();
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: SectionCard(
                      title: '$title (${players.length})',
                      children: [
                        for (final player in players)
                          ListTile(
                            dense: true,
                            leading: SizedBox(width: 36, child: Text(positionLabels[player.primaryPosition]!)),
                            title: Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    player.name,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontWeight: FontWeight.w700),
                                  ),
                                ),
                                if (starters.contains(player))
                                  const Padding(
                                    padding: EdgeInsets.only(left: 6),
                                    child: Icon(Icons.star, size: 14, color: AppColors.orange),
                                  ),
                              ],
                            ),
                            subtitle: Text(
                              '${ageOf(world, player)} yaş · ${money(player.value)} · ${player.contractUntil.year}'
                              '${career.market.listed.containsKey(player) ? ' · satış listesinde' : ''}',
                            ),
                            trailing: Pill(scoutedLabel(career, player)),
                            onTap: () => showPlayerSheet(context, controller, player),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _info(IconData icon, String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: AppColors.green),
        const SizedBox(width: 8),
        SizedBox(width: 110, child: Text(label)),
        Expanded(
          child: Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
        ),
      ],
    ),
  );

  String _thousands(int n) {
    final s = n.toString();
    final buffer = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) buffer.write('.');
      buffer.write(s[i]);
    }
    return buffer.toString();
  }
}
