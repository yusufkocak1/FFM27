import 'dart:io';
import 'dart:math';

import 'package:ffm_core/ffm_core.dart';

void main(List<String> args) {
  final sw = Stopwatch()..start();
  final world = World.parse(File('../../assets/data/world.json').readAsStringSync());
  final clubId = args.isNotEmpty ? args[0] : 'galatasaray';
  final career = Career(world: world, userClubId: clubId, random: Random(args.length > 1 ? int.parse(args[1]) : 1));
  print('Yükleme: ${sw.elapsedMilliseconds} ms');
  sw.reset();
  String name(String id) => world.clubs[id]!.name;
  while (true) {
    final match = career.nextUserMatch();
    if (match == null) break;
    final result = career.quickPlay(match);
    career.completeUserMatch(result);
    print(
        'H${match.week.toString().padLeft(2)}  ${match.label.padRight(34)} ${name(result.homeClubId)} ${result.homeGoals}-${result.awayGoals} ${name(result.awayClubId)}');
  }
  print('Sezon: ${sw.elapsedMilliseconds} ms');
  final standings = career.league.table.standings;
  print(
      '${career.club.name} ${standings.indexWhere((r) => r.clubId == clubId) + 1}. sırada, şampiyon ${name(standings.first.clubId)}');
  career.europe.winners.forEach((type, id) => print('${type.displayName}: ${id == null ? '-' : name(id)}'));
}
