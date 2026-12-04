import 'package:ffm_core/ffm_core.dart';
import 'package:material_ui/material_ui.dart';

import '../game/format.dart';
import '../game/game_scope.dart';
import '../theme/app_theme.dart';
import '../widgets/section_card.dart';
import '../widgets/stars.dart';

class SeasonEndCard extends StatelessWidget {
  const SeasonEndCard({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = GameScope.of(context);
    final career = controller.career!;
    final theme = Theme.of(context);
    final position = career.league.table.positionOf(career.userClubId);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Headline(dark: 'Sezon', accent: 'tamamlandı', size: 30),
            const SizedBox(height: 8),
            Text('${career.club.name} ligi $position. sırada bitirdi.', style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            const Text(
              'Sezonu kapatınca küme düşme/çıkma, yaşlanma, emeklilik, altyapıdan gelenler ve yönetim '
              'değerlendirmesi işlenir.',
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              icon: const Icon(Icons.flag),
              label: const Text('Sezonu kapat'),
              onPressed: controller.endSeason,
            ),
          ],
        ),
      ),
    );
  }
}

class SeasonReview extends StatelessWidget {
  const SeasonReview({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = GameScope.of(context);
    final career = controller.career!;
    final summary = career.lastSummary!;
    final world = career.world;
    final theme = Theme.of(context);
    final verdict = summary.verdict;
    final move = summary.movementOf(summary.clubId);
    final fired = career.phase == CareerPhase.unemployed;
    final ownYouth = summary.growth.youth.where((p) => p.clubId == career.userClubId).toList();
    final squad = world.squad(career.userClubId).toSet();
    final improved = summary.growth.ratingChange.entries.where((e) => squad.contains(e.key)).toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final retired = summary.growth.retired.where((p) => p.clubId == career.userClubId).toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Headline(dark: summary.season, accent: 'sezon raporu', size: 30),
                const SizedBox(height: 12),
                _line(
                  Icons.leaderboard,
                  '${world.leagues[summary.leagueId]!.name}: ${summary.position}. / ${summary.leagueSize}',
                ),
                _line(Icons.emoji_events, 'Şampiyon: ${clubName(world, summary.championId)}'),
                if (move != null)
                  _line(
                    world.leagues[move.toLeagueId]!.tier < world.leagues[move.fromLeagueId]!.tier
                        ? Icons.trending_up
                        : Icons.trending_down,
                    '${world.leagues[move.toLeagueId]!.name} ligine '
                    '${world.leagues[move.toLeagueId]!.tier < world.leagues[move.fromLeagueId]!.tier ? 'yükseldin${move.viaPlayoff ? ' (play-off)' : ''}' : 'düştün'}',
                  ),
                if (summary.europe != null) _line(Icons.public, summary.europe!),
                if (summary.topScorer != null)
                  _line(Icons.sports_soccer, 'Gol kralı: ${summary.topScorer!.$1.name} (${summary.topScorer!.$2})'),
                _line(Icons.account_balance_wallet, 'Mali sonuç: ${signedMoney(summary.financialResult)}'),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Yönetim', style: theme.textTheme.titleMedium),
                const SizedBox(height: 6),
                Text(
                  verdict.message,
                  style: TextStyle(fontWeight: FontWeight.w700, color: fired ? AppColors.loss : null),
                ),
                Text(
                  'Beklenti ${verdict.expected}. sıra · güven %${verdict.confidence} (${verdict.change >= 0 ? '+' : ''}${verdict.change})',
                ),
              ],
            ),
          ),
        ),
        if (summary.jobOffers.isNotEmpty) ...[
          const SizedBox(height: 14),
          SectionCard(
            title: fired ? 'İş teklifleri' : 'Seni isteyen kulüpler',
            children: [
              for (final id in summary.jobOffers)
                ListTile(
                  title: Text(clubName(world, id), style: const TextStyle(fontWeight: FontWeight.w800)),
                  subtitle: Text(world.leagues[world.clubs[id]!.leagueId]!.name),
                  trailing: Stars(value: world.clubs[id]!.reputation / 4),
                  onTap: () async {
                    final ok = await showDialog<bool>(
                      context: context,
                      builder: (context) => AlertDialog(
                        title: Text(clubName(world, id)),
                        content: Text(
                          fired
                              ? 'Bu teklifi kabul edip yeni kulübünle sezona başlamak ister misin?'
                              : '${career.club.name} ile yolları ayırıp bu kulübe geçmek ister misin?',
                        ),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Vazgeç')),
                          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Kabul et')),
                        ],
                      ),
                    );
                    if (ok == true) controller.takeJob(id);
                  },
                ),
            ],
          ),
        ],
        const SizedBox(height: 14),
        if (!fired)
          FilledButton.icon(
            icon: const Icon(Icons.play_arrow),
            label: Text('${world.season} sezonuna başla'),
            onPressed: controller.startNextSeason,
          )
        else
          OutlinedButton(onPressed: controller.quitCareer, child: const Text('Ana menüye dön')),
        const SizedBox(height: 14),
        if (summary.leftOnFree.isNotEmpty)
          SectionCard(
            title: 'Sözleşmesi bitip ayrılanlar',
            children: [for (final p in summary.leftOnFree) ListTile(dense: true, title: Text(p.name))],
          ),
        if (summary.emergencySignings.isNotEmpty) ...[
          const SizedBox(height: 14),
          SectionCard(
            title: 'Yönetimin kadroyu tamamlamak için aldıkları',
            children: [for (final p in summary.emergencySignings) ListTile(dense: true, title: Text(p.name))],
          ),
        ],
        if (ownYouth.isNotEmpty) ...[
          const SizedBox(height: 14),
          SectionCard(
            title: 'Altyapıdan gelenler',
            children: [
              for (final p in ownYouth)
                ListTile(
                  dense: true,
                  title: Text(p.name),
                  subtitle: Text('${positionLabels[p.primaryPosition]} · ${ageOf(world, p)} yaş'),
                  trailing: RatingChip(bestRating(world, p)),
                ),
            ],
          ),
        ],
        if (improved.isNotEmpty) ...[
          const SizedBox(height: 14),
          SectionCard(
            title: 'Gelişim',
            children: [
              for (final e in [...improved.take(4), ...improved.reversed.take(3)])
                ListTile(
                  dense: true,
                  title: Text(e.key.name),
                  trailing: Text(
                    '${e.value >= 0 ? '+' : ''}${e.value.toStringAsFixed(1)}',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: e.value >= 0 ? AppColors.green : AppColors.loss,
                    ),
                  ),
                ),
            ],
          ),
        ],
        if (retired.isNotEmpty) ...[
          const SizedBox(height: 14),
          SectionCard(
            title: 'Futbolu bırakanlar',
            children: [for (final p in retired) ListTile(dense: true, title: Text(p.name))],
          ),
        ],
      ],
    );
  }

  Widget _line(IconData icon, String text) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      children: [
        Icon(icon, size: 18, color: AppColors.green),
        const SizedBox(width: 8),
        Expanded(
          child: Text(text, style: const TextStyle(fontWeight: FontWeight.w600)),
        ),
      ],
    ),
  );
}
