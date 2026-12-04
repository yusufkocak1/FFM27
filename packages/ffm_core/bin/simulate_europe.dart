import 'dart:io';
import 'dart:math';

import 'package:ffm_core/ffm_core.dart';

void main(List<String> args) {
  final world = World.parse(File('../../assets/data/world.json').readAsStringSync());
  final seasons = args.isNotEmpty ? int.parse(args[0]) : 1;
  final seed = args.length > 1 ? int.parse(args[1]) : DateTime.now().millisecondsSinceEpoch;
  final focus = args.length > 2 ? args[2] : 'Türkiye';
  final random = Random(seed);
  final coefficients = Coefficients.initial(world);
  var holders = <CompetitionType, String?>{};
  var rankings = DomesticRankings.estimate(world, random);
  String name(String id) => world.clubs[id]!.name;
  String money(int amount) => '€${(amount / 1e6).toStringAsFixed(1)}M';

  for (var year = 1; year <= seasons; year++) {
    final europe = EuropeanSeason(
        world: world, coefficients: coefficients, domesticRankings: rankings, random: random, holders: holders);
    print('════════ Avrupa sezonu $year ════════');
    if (europe.performanceSpotCountries.isNotEmpty) {
      print('Avrupa performans kontenjanı: ${europe.performanceSpotCountries.join(', ')}');
    }
    print('\n$focus temsilcileri');
    for (final type in CompetitionType.values) {
      for (final (list, path) in [
        (europe.qualification.direct[type]!, 'lig aşaması'),
        (europe.qualification.qualifying[type]!, 'eleme turu')
      ]) {
        for (final id in list.where((id) => coefficients.clubCountry[id] == focus)) {
          print('  ${name(id).padRight(24)} ${type.displayName} ($path) · ${europe.qualification.reasons[id]}');
        }
      }
    }
    europe.playToEnd();

    for (final type in CompetitionType.values) {
      final competition = europe[type];
      print('\n── ${type.displayName} ──');
      for (final tie in competition.qualifyingTies
          .where((t) => [t.firstLegHome, t.firstLegAway].any((id) => coefficients.clubCountry[id] == focus))) {
        print('  Eleme: ${_tie(tie, name)}');
      }
      print('  Lig aşaması (ilk 8 doğrudan son 16, 9-24 play-off)');
      for (final (i, row) in competition.table!.standings.indexed) {
        final mine = coefficients.clubCountry[row.clubId] == focus;
        if (i >= 8 && !mine && i != 23 && i != 24) continue;
        final gd = row.goalDifference > 0 ? '+${row.goalDifference}' : '${row.goalDifference}';
        print(
            '  ${'${i + 1}'.padLeft(2)}. ${name(row.clubId).padRight(24)} ${row.won}G ${row.drawn}B ${row.lost}M  ${gd.padLeft(3)}  ${row.points} P${mine ? '  ◄' : ''}');
      }
      for (final stage in [
        Stage.knockoutPlayoff,
        Stage.roundOf16,
        Stage.quarterFinal,
        Stage.semiFinal,
        Stage.finalMatch
      ]) {
        print('  ${stage.displayName}');
        for (final tie in competition.knockoutTies[stage]!) {
          print('    ${_tie(tie, name)}');
        }
      }
      print('  🏆 ${name(competition.winner!)}');
    }

    print('\n$focus kulüplerinin Avrupa geliri');
    final prizes = europe.prizeMoney.entries.where((e) => coefficients.clubCountry[e.key] == focus).toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    for (final e in prizes) {
      print(
          '  ${name(e.key).padRight(24)} ${money(e.value)}  (sezon katsayı puanı ${coefficients.seasonPoints(e.key).toStringAsFixed(1)})');
    }

    holders = europe.close();
    final ranking = coefficients.associationRanking();
    print('\nÜlke sıralaması (5 yıllık katsayı)');
    for (final (i, country) in ranking.indexed) {
      if (i < 10 || country == focus)
        print(
            '  ${'${i + 1}'.padLeft(2)}. ${country.padRight(16)} ${coefficients.association(country).toStringAsFixed(3)}');
    }
    print('');

    final known = <String, List<String>>{};
    for (final league
        in world.leagues.values.where((l) => l.tier == 1 && UefaRules.associationSeeds.containsKey(l.country))) {
      final season = LeagueSeason(world: world, league: league, availability: Availability(), random: random)
        ..playToEnd();
      known[league.country!] = DomesticRankings.fromTable(season.table);
    }
    rankings = DomesticRankings.estimate(world, random, known: known);
  }
}

String _tie(Tie tie, String Function(String) name) {
  final first = tie.firstLeg!, second = tie.secondLeg;
  final legs = second == null
      ? '${first.homeGoals}-${first.awayGoals}'
      : '${first.homeGoals}-${first.awayGoals}, ${second.awayGoals}-${second.homeGoals}';
  final last = second ?? first;
  final extra =
      last.wentToPenalties ? ' pen. ${last.homePenalties}-${last.awayPenalties}' : (last.extraTime ? ' uzt.' : '');
  final total = second == null ? '' : ' (toplam ${tie.goalsFor(tie.firstLegHome)}-${tie.goalsFor(tie.firstLegAway)})';
  return '${name(tie.firstLegHome)} - ${name(tie.firstLegAway)}  $legs$total$extra  → ${name(tie.winner!)}';
}
