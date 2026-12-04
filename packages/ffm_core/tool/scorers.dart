import 'dart:io';
import 'dart:math';

import 'package:ffm_core/ffm_core.dart';

void main(List<String> args) {
  final world = World.parse(File('../../assets/data/world.json').readAsStringSync());
  for (final leagueId in args.isEmpty ? ['tr1'] : args) {
    for (var seed = 0; seed < 3; seed++) {
      final season = LeagueSeason(world: world, league: world.leagues[leagueId]!, availability: Availability(), random: Random(seed))..playToEnd();
      final top = season.topScorers(limit: 5);
      print('$leagueId #$seed: ${top.map((e) => '${e.key.name} ${e.value.goals}/${e.value.assists}a').join(', ')}');
    }
  }
}
