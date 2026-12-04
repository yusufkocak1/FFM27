import 'dart:io';
import 'dart:math';

import 'package:ffm_core/ffm_core.dart';

void main(List<String> args) {
  final world = World.parse(File('../../assets/data/world.json').readAsStringSync());
  final leagueId = args.isNotEmpty ? args[0] : 'tr1';
  final league = world.leagues[leagueId];
  if (league == null) {
    stderr.writeln('Lig bulunamadı. Mevcut ligler: ${world.leagues.keys.join(', ')}');
    exit(64);
  }
  final seed = args.length > 1 ? int.parse(args[1]) : DateTime.now().millisecondsSinceEpoch;
  final season = LeagueSeason(world: world, league: league, availability: Availability(), random: Random(seed))
    ..playToEnd();

  print('${league.name} ${world.season}\n');
  print(' #  Takım                     O   G   B   M   AG  YG   AV    P');
  for (final (i, row) in season.table.standings.indexed) {
    final name = world.clubs[row.clubId]!.name;
    final cells = [row.played, row.won, row.drawn, row.lost, row.goalsFor, row.goalsAgainst]
        .map((v) => '$v'.padLeft(3))
        .join(' ');
    final gd = (row.goalDifference > 0 ? '+${row.goalDifference}' : '${row.goalDifference}').padLeft(4);
    print('${'${i + 1}'.padLeft(2)}  ${name.padRight(24)} $cells $gd ${'${row.points}'.padLeft(4)}');
  }
  print('\nGol krallığı');
  for (final (i, entry) in season.topScorers().indexed) {
    final club = world.clubs[entry.key.clubId]!.name;
    print('${'${i + 1}'.padLeft(2)}. ${entry.key.name} ($club) ${entry.value.goals} gol, ${entry.value.assists} asist');
  }
}
