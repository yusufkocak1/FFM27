import 'dart:io';
import 'dart:math';

import 'package:ffm_core/ffm_core.dart';

void main(List<String> args) {
  if (args.length < 2) {
    stderr.writeln('Kullanım: dart run bin/watch_match.dart <ev-sahibi-id> <deplasman-id> [tohum] [dakika-başı-ms]');
    exit(64);
  }
  final world = World.parse(File('../../assets/data/world.json').readAsStringSync());
  final homeClub = world.clubs[args[0]], awayClub = world.clubs[args[1]];
  if (homeClub == null || awayClub == null) {
    stderr.writeln('Kulüp bulunamadı. Örnek kimlikler: ${world.leagues['tr1']!.clubIds.take(6).join(', ')}');
    exit(64);
  }
  final random = Random(args.length > 2 ? int.parse(args[2]) : DateTime.now().millisecondsSinceEpoch);
  final delay = Duration(milliseconds: args.length > 3 ? int.parse(args[3]) : 0);
  final picker = LineupPicker(world.weights);
  final home = picker.pickBest(world.squad(homeClub.id)), away = picker.pickBest(world.squad(awayClub.id));

  for (final (club, lineup) in [(homeClub, home), (awayClub, away)]) {
    print('${club.name} (${lineup.formation}) - ${TeamStrength.of(lineup.starters, world.weights)}');
    print('  ${lineup.starters.map((s) => '${s.position.code} ${s.player.name}').join(', ')}');
  }
  print('');

  final sim = MatchSimulation(
    homeClubId: homeClub.id,
    awayClubId: awayClub.id,
    homeLineup: home,
    awayLineup: away,
    weights: world.weights,
    random: random,
  );
  final commentary = Commentary(homeName: homeClub.name, awayName: awayClub.name, random: random);
  while (!sim.isFinished) {
    for (final event in sim.step()) {
      final withScore = event.isGoal || event.type == MatchEventType.halfTime || event.type == MatchEventType.fullTime;
      print(commentary.describe(event, homeGoals: withScore ? sim.homeGoals : null, awayGoals: sim.awayGoals));
    }
    if (delay > Duration.zero) sleep(delay);
  }
  final h = sim.home.stats, a = sim.away.stats;
  final possession = (100 * h.possessionMinutes / (h.possessionMinutes + a.possessionMinutes)).round();
  print('\nİstatistik        ${homeClub.name.padRight(16)} ${awayClub.name}');
  print('Topla oynama      ${'$possession%'.padRight(16)} ${100 - possession}%');
  print('Şut (isabetli)    ${'${h.shots} (${h.shotsOnTarget})'.padRight(16)} ${a.shots} (${a.shotsOnTarget})');
  print('Sarı / kırmızı    ${'${h.yellowCards} / ${h.redCards}'.padRight(16)} ${a.yellowCards} / ${a.redCards}');
}
