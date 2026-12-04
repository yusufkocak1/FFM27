import 'package:ffm_core/ffm_core.dart';
import 'package:material_ui/material_ui.dart';

import '../game/format.dart';
import '../game/game_controller.dart';
import '../game/game_scope.dart';
import '../theme/app_theme.dart';
import '../widgets/club_badge.dart';
import 'match_screen.dart';

class OverviewTab extends StatelessWidget {
  const OverviewTab({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = GameScope.of(context);
    final career = controller.career!;
    final next = controller.next;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
      children: [
        if (next != null) _NextMatchCard(match: next) else const _SeasonSummaryCard(),
        const SizedBox(height: 14),
        _UpcomingStrip(career: career),
        const SizedBox(height: 14),
        _StatGrid(career: career),
        const SizedBox(height: 14),
        _LeagueSnippet(career: career),
        const SizedBox(height: 14),
        _EuropeCard(career: career),
        const SizedBox(height: 14),
        _RecentResults(career: career),
      ],
    );
  }
}

class _NextMatchCard extends StatelessWidget {
  const _NextMatchCard({required this.match});

  final UserMatch match;

  @override
  Widget build(BuildContext context) {
    final controller = GameScope.of(context);
    final career = controller.career!;
    final world = career.world;
    final theme = Theme.of(context);
    final home = world.clubs[match.request.homeClubId]!, away = world.clubs[match.request.awayClubId]!;
    String position(String id) {
      final season = career.leagues[world.clubs[id]!.leagueId];
      if (season == null || season.nextRound <= 1) return '';
      final p = season.table.positionOf(id);
      return p == 0 ? '' : '$p.';
    }

    final knockout = match.request.knockout;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Sıradaki maç', textAlign: TextAlign.center, style: theme.textTheme.titleMedium),
            const SizedBox(height: 2),
            Text(
              match.label,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (knockout != null && knockout.homeCarry + knockout.awayCarry > 0)
              Text(
                'İlk maç: ${away.name} ${knockout.awayCarry} - ${knockout.homeCarry} ${home.name}',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall,
              ),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _TeamLabel(
                    name: home.name,
                    detail: position(home.id),
                    highlight: home.id == career.userClubId,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text('VS', style: theme.textTheme.headlineSmall?.copyWith(color: AppColors.orange)),
                ),
                Expanded(
                  child: _TeamLabel(
                    name: away.name,
                    detail: position(away.id),
                    highlight: away.id == career.userClubId,
                  ),
                ),
              ],
            ),
            if (match.request.neutralVenue)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text('Tarafsız saha', textAlign: TextAlign.center, style: theme.textTheme.bodySmall),
              ),
            const SizedBox(height: 16),
            ProgressLine(value: (match.week - 1) / Career.lastWeek),
            const SizedBox(height: 4),
            Text(
              'Hafta ${match.week} / ${Career.lastWeek} · sezon ilerlemesi',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            SegmentedButton<MatchMode>(
              segments: const [
                ButtonSegment(value: MatchMode.watch, icon: Icon(Icons.visibility_outlined), label: Text('İzle')),
                ButtonSegment(value: MatchMode.quick, icon: Icon(Icons.fast_forward), label: Text('Hızlı sonuç')),
              ],
              selected: {controller.matchMode},
              onSelectionChanged: (value) => controller.setMatchMode(value.first),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              icon: const Icon(Icons.sports_soccer),
              label: const Text('Maça çık'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => MatchScreen(match: match, controller: controller, mode: controller.matchMode),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TeamLabel extends StatelessWidget {
  const _TeamLabel({required this.name, required this.detail, required this.highlight});

  final String name;
  final String detail;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        ClubBadge(name: name, highlight: highlight),
        const SizedBox(height: 8),
        Text(
          name,
          textAlign: TextAlign.center,
          maxLines: 2,
          style: theme.textTheme.titleMedium?.copyWith(fontWeight: highlight ? FontWeight.w900 : FontWeight.w600),
        ),
        if (detail.isNotEmpty) Text('Ligde $detail', style: theme.textTheme.bodySmall),
      ],
    );
  }
}

class _UpcomingStrip extends StatelessWidget {
  const _UpcomingStrip({required this.career});

  final Career career;

  @override
  Widget build(BuildContext context) {
    final season = career.league;
    final id = career.userClubId;
    final weeks = career.leagueWeeks[season.league.id]!;
    final upcoming = [
      for (final f in season.fixtures)
        if (f.round >= season.nextRound && (f.homeClubId == id || f.awayClubId == id)) f,
    ]..sort((a, b) => a.round.compareTo(b.round));
    if (upcoming.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return SizedBox(
      height: 84,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: upcoming.length.clamp(0, 10),
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final f = upcoming[i];
          final home = f.homeClubId == id;
          final opponent = clubName(career.world, home ? f.awayClubId : f.homeClubId);
          final first = i == 0;
          final fg = first ? Colors.white : theme.colorScheme.onSurface;
          return Container(
            width: 66,
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: first ? AppColors.green : theme.cardTheme.color,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                Text('Hf ${weeks[f.round - 1]}', style: TextStyle(fontSize: 12, color: fg.withValues(alpha: 0.75))),
                Text(
                  opponent.length > 3 ? opponent.substring(0, 3).toUpperCase() : opponent.toUpperCase(),
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: fg),
                ),
                Text(home ? 'İç saha' : 'Deplasman', style: TextStyle(fontSize: 10, color: fg.withValues(alpha: 0.75))),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _StatGrid extends StatelessWidget {
  const _StatGrid({required this.career});

  final Career career;

  @override
  Widget build(BuildContext context) {
    final played = career.league.nextRound > 1;
    final row = career.league.table.row(career.userClubId);
    final position = career.league.table.positionOf(career.userClubId);
    final form = career.userMatches.reversed.take(5).map((m) => outcomeOf(career, m)).toList().reversed.join(' ');
    Widget pair(Widget a, Widget b) => Row(
      children: [
        Expanded(child: a),
        const SizedBox(width: 12),
        Expanded(child: b),
      ],
    );
    return Column(
      children: [
        pair(
          StatTile(icon: Icons.leaderboard_outlined, label: 'Lig sırası', value: played ? '$position.' : '-'),
          StatTile(icon: Icons.stars_outlined, label: 'Puan', value: '${row.points}', accent: true),
        ),
        const SizedBox(height: 12),
        pair(
          StatTile(icon: Icons.sports_soccer, label: 'Gol', value: '${row.goalsFor} - ${row.goalsAgainst}'),
          StatTile(icon: Icons.trending_up, label: 'Form', value: form.isEmpty ? '-' : form, accent: true),
        ),
      ],
    );
  }
}

class _SeasonSummaryCard extends StatelessWidget {
  const _SeasonSummaryCard();

  @override
  Widget build(BuildContext context) {
    final controller = GameScope.of(context);
    final career = controller.career!;
    final world = career.world;
    final theme = Theme.of(context);
    final standings = career.league.table.standings;
    final position = career.league.table.positionOf(career.userClubId);
    final scorer = career.league.topScorers(limit: 1);
    return Card(
      color: theme.colorScheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Sezon bitti', style: theme.textTheme.headlineSmall),
            const SizedBox(height: 8),
            Text('${career.club.name} ${career.league.league.name}\'i $position. sırada bitirdi.'),
            Text('Şampiyon: ${clubName(world, standings.first.clubId)}'),
            for (final entry in career.europe.winners.entries)
              if (entry.value != null) Text('${entry.key.displayName}: ${clubName(world, entry.value!)}'),
            if (scorer.isNotEmpty) Text('Gol kralı: ${scorer.first.key.name} (${scorer.first.value.goals})'),
            const SizedBox(height: 12),
            const Text('Sezon geçişi (transfer, yaşlanma, küme düşme) bir sonraki aşamada gelecek.'),
            const SizedBox(height: 12),
            FilledButton(onPressed: controller.quitCareer, child: const Text('Yeni kariyer başlat')),
          ],
        ),
      ),
    );
  }
}

class _LeagueSnippet extends StatelessWidget {
  const _LeagueSnippet({required this.career});

  final Career career;

  @override
  Widget build(BuildContext context) {
    final standings = career.league.table.standings;
    final index = standings.indexWhere((r) => r.clubId == career.userClubId);
    final start = (index - 2).clamp(0, (standings.length - 5).clamp(0, standings.length));
    final rows = standings.skip(start).take(5).toList();
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(career.league.league.name, style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            for (final (i, row) in rows.indexed)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  children: [
                    SizedBox(width: 28, child: Text('${start + i + 1}.')),
                    Expanded(
                      child: Text(
                        clubName(career.world, row.clubId),
                        style: TextStyle(
                          fontWeight: row.clubId == career.userClubId ? FontWeight.bold : FontWeight.normal,
                        ),
                      ),
                    ),
                    SizedBox(width: 36, child: Text('${row.played}', textAlign: TextAlign.right)),
                    SizedBox(
                      width: 44,
                      child: Text(
                        '${row.goalDifference > 0 ? '+' : ''}${row.goalDifference}',
                        textAlign: TextAlign.right,
                      ),
                    ),
                    SizedBox(
                      width: 40,
                      child: Text(
                        '${row.points}',
                        textAlign: TextAlign.right,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _EuropeCard extends StatelessWidget {
  const _EuropeCard({required this.career});

  final Career career;

  @override
  Widget build(BuildContext context) {
    final competition = career.europeanCompetitionOf(career.userClubId);
    final theme = Theme.of(context);
    final String status;
    if (competition == null) {
      status = 'Bu sezon Avrupa kupalarında yer almıyorsun.';
    } else {
      final id = career.userClubId;
      final stage = competition.furthestStage[id];
      final eliminated = competition.eliminatedBy[id];
      final table = competition.table;
      if (competition.winner == id) {
        status = 'Şampiyon oldun!';
      } else if (eliminated != null) {
        status = '${stage?.displayName ?? ''} turunda ${clubName(career.world, eliminated)} karşısında elendin.';
      } else if (stage == null) {
        status = '${Stage.qualifying.displayName} oynayacaksın.';
      } else if (stage == Stage.leaguePhase && table != null) {
        final position = table.positionOf(id);
        status = 'Lig aşamasında $position. sıradasın (${table.row(id).points} puan).';
      } else {
        status = '${stage.displayName} turundasın.';
      }
    }
    return Card(
      child: ListTile(
        leading: const Icon(Icons.emoji_events_outlined),
        title: Text(competition?.type.displayName ?? 'Avrupa', style: theme.textTheme.titleMedium),
        subtitle: Text(status),
      ),
    );
  }
}

class _RecentResults extends StatelessWidget {
  const _RecentResults({required this.career});

  final Career career;

  @override
  Widget build(BuildContext context) {
    final recent = career.userMatches.reversed.take(5).toList();
    if (recent.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Son maçlar', style: theme.textTheme.titleMedium),
            for (final played in recent) ResultRow(career: career, played: played),
          ],
        ),
      ),
    );
  }
}

class ResultRow extends StatelessWidget {
  const ResultRow({super.key, required this.career, required this.played});

  final Career career;
  final PlayedUserMatch played;

  @override
  Widget build(BuildContext context) {
    final result = played.result;
    final outcome = outcomeOf(career, played);
    final color = switch (outcome) {
      'G' => AppColors.win,
      'M' => AppColors.loss,
      _ => AppColors.draw,
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Container(
            width: 26,
            height: 26,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(8)),
            child: Text(
              outcome,
              style: const TextStyle(color: Color(0xFFFFFFFF), fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '${clubName(career.world, result.homeClubId)} ${score(result)} ${clubName(career.world, result.awayClubId)}',
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Text(
            played.match.stage == null ? 'Lig' : played.match.competitionName,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

String outcomeOf(Career career, PlayedUserMatch played) {
  final result = played.result;
  final userHome = played.match.userIsHome;
  final scored = userHome ? result.homeGoals : result.awayGoals;
  final conceded = userHome ? result.awayGoals : result.homeGoals;
  if (result.wentToPenalties) return result.penaltyWinnerClubId == career.userClubId ? 'G' : 'M';
  return scored > conceded ? 'G' : (scored < conceded ? 'M' : 'B');
}
