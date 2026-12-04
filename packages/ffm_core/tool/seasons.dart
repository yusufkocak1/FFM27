import 'dart:io';
import 'dart:math';

import 'package:ffm_core/ffm_core.dart';

void main(List<String> args) {
  final world = World.parse(File('../../assets/data/world.json').readAsStringSync());
  final clubId = args.isNotEmpty ? args.first : 'fenerbahce';
  final career = Career(world: world, userClubId: clubId, random: Random(7));
  for (var s = 0; s < 5; s++) {
    final watch = Stopwatch()..start();
    while (true) {
      final match = career.nextUserMatch();
      if (match == null) break;
      career.completeUserMatch(career.quickPlay(match));
    }
    for (final p in world.squad(career.userClubId)) {
      if (p.contractUntil.year <= world.seasonStart.year + 1 && p.ageOn(world.seasonStart) < 33) {
        career.market.renew(p, wage: career.market.renewalDemand(p), years: 2);
      }
    }
    final totals = career.finances.totals();
    final summary = career.endSeason();
    double avg(Iterable<Player> ps) => ps.map(world.weights.best).fold(0.0, (a, b) => a + b) / ps.length;
    final tr1 = world.leagues['tr1']!.clubIds;
    final top = [
      for (final id in tr1)
        (world.squad(id).map(world.weights.best).toList()..sort((a, b) => b.compareTo(a)))
                .take(11)
                .fold(0.0, (a, b) => a + b) /
            11
    ]..sort((a, b) => b.compareTo(a));
    final en1 = world.leagues['en1']!.clubIds;
    final enTop = [
      for (final id in en1)
        (world.squad(id).map(world.weights.best).toList()..sort((a, b) => b.compareTo(a)))
                .take(11)
                .fold(0.0, (a, b) => a + b) /
            11
    ]..sort((a, b) => b.compareTo(a));
    print(
        '${summary.season} ${career.club.name}: ${summary.position}/${summary.leagueSize} (exp ${summary.verdict.expected}) '
        'conf ${summary.verdict.confidence} champ ${world.clubs[summary.championId]!.name} ${summary.europe ?? ''} '
        '${watch.elapsedMilliseconds}ms');
    print(
        '  balance ${(career.finances.balance / 1e6).toStringAsFixed(1)}M result ${(summary.financialResult / 1e6).toStringAsFixed(1)}M '
        '${totals.entries.map((e) => '${e.key.name}:${(e.value / 1e6).toStringAsFixed(1)}').join(' ')}');
    print(
        '  players ${world.players.length} free ${world.freeAgents.length} avg ${avg(world.players.values).toStringAsFixed(2)} '
        'tr1 top11 best ${top.first.toStringAsFixed(2)} median ${top[top.length ~/ 2].toStringAsFixed(2)} '
        'en1 best ${enTop.first.toStringAsFixed(2)} median ${enTop[enTop.length ~/ 2].toStringAsFixed(2)} '
        'youth ${summary.growth.youth.length} retired ${summary.growth.retired.length} transfers ${career.market.history.length} '
        'moves ${summary.movements.where((m) => m.fromLeagueId == 'tr1' || m.toLeagueId == 'tr1').map((m) => '${m.clubId}>${m.toLeagueId}').join(',')}');
    if (career.phase == CareerPhase.unemployed) {
      print('  FIRED, offers ${summary.jobOffers}');
      career.takeJob(summary.jobOffers.first);
    }
    career.startNextSeason();
  }
}
