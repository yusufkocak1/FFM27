import 'dart:math';

import '../competition/league_season.dart';
import '../model/club.dart';
import '../model/player.dart';
import '../model/world.dart';
import 'valuation.dart';

class LeagueLink {
  const LeagueLink(this.upper, this.lower, this.places, {this.playoff = false});

  final String upper;
  final String lower;
  final int places;
  final bool playoff;
}

class Movement {
  const Movement({required this.clubId, required this.fromLeagueId, required this.toLeagueId, this.viaPlayoff = false});

  final String clubId;
  final String fromLeagueId;
  final String toLeagueId;
  final bool viaPlayoff;
}

abstract final class SeasonEndRules {
  static const links = [
    LeagueLink('tr1', 'tr2', 3, playoff: true),
    LeagueLink('en1', 'en2', 3, playoff: true),
    LeagueLink('en2', 'en3', 3, playoff: true),
    LeagueLink('en3', 'en4', 4, playoff: true),
    LeagueLink('es1', 'es2', 3, playoff: true),
    LeagueLink('it1', 'it2', 3, playoff: true),
    LeagueLink('de1', 'de2', 2),
    LeagueLink('de2', 'de3', 2),
    LeagueLink('fr1', 'fr2', 2),
  ];

  static const minSquad = 22;
  static const minGoalkeepers = 3;
  static const minUserSquad = 18;
  static const minUserGoalkeepers = 2;
}

class SeasonEnd {
  SeasonEnd({required this.world, required this.random});

  final World world;
  final Random random;

  List<Movement> promoteAndRelegate(Map<String, LeagueSeason> seasons) {
    final movements = <Movement>[];
    for (final link in SeasonEndRules.links) {
      final upper = seasons[link.upper], lower = seasons[link.lower];
      if (upper == null || lower == null) continue;
      final down = [for (final row in upper.table.standings.reversed.take(link.places)) row.clubId];
      final lowerOrder = [for (final row in lower.table.standings) row.clubId];
      final direct = link.playoff ? link.places - 1 : link.places;
      final up = lowerOrder.take(direct).toList();
      final upViaPlayoff = <String>[];
      if (link.playoff) {
        final contenders = lowerOrder.skip(direct).take(4).toList();
        upViaPlayoff.add(_playoffWinner(contenders));
      }
      for (final id in down) {
        movements.add(Movement(clubId: id, fromLeagueId: link.upper, toLeagueId: link.lower));
      }
      for (final id in [...up, ...upViaPlayoff]) {
        movements.add(Movement(
          clubId: id,
          fromLeagueId: link.lower,
          toLeagueId: link.upper,
          viaPlayoff: upViaPlayoff.contains(id),
        ));
      }
    }
    for (final move in movements) {
      world.leagues[move.fromLeagueId]!.clubIds.remove(move.clubId);
      world.leagues[move.toLeagueId]!.clubIds.add(move.clubId);
      world.clubs[move.clubId]!.leagueId = move.toLeagueId;
    }
    return movements;
  }

  String _playoffWinner(List<String> contenders) {
    var roll = random.nextDouble() * 10;
    for (final (i, id) in contenders.indexed) {
      roll -= 4 - i;
      if (roll <= 0) return id;
    }
    return contenders.first;
  }

  void adjustReputations(Map<String, LeagueSeason> seasons, List<Movement> movements) {
    for (final season in seasons.values) {
      final standings = season.table.standings;
      if (standings.isEmpty) continue;
      final champion = world.clubs[standings.first.clubId]!;
      champion.reputation = min(20, champion.reputation + (random.nextDouble() < 0.5 ? 1 : 0));
    }
    for (final move in movements) {
      final club = world.clubs[move.clubId]!;
      final up = world.leagues[move.toLeagueId]!.tier < world.leagues[move.fromLeagueId]!.tier;
      club.reputation = (club.reputation + (up ? 1 : -1)).clamp(1, 20);
    }
  }

  List<Player> expireContracts({required String userClubId, required DateTime newSeasonStart}) {
    final left = <Player>[];
    for (final player in world.players.values.toList()) {
      if (player.clubId == World.freeAgentsId || !player.contractUntil.isBefore(newSeasonStart)) continue;
      final age = player.ageOn(newSeasonStart);
      final renewChance = player.clubId == userClubId
          ? 0.0
          : age < 31
              ? 0.92
              : age < 34
                  ? 0.6
                  : 0.3;
      if (random.nextDouble() < renewChance) {
        final rating = world.weights.best(player);
        player
          ..contractUntil = DateTime(newSeasonStart.year + 1 + random.nextInt(3), 6, 30)
          ..wage = max(player.wage, Valuation.wage(rating, age));
      } else {
        if (player.clubId == userClubId) left.add(player);
        world.movePlayer(player, World.freeAgentsId);
      }
    }
    return left;
  }

  List<Player> fillSquads({required String userClubId}) {
    final free = [...world.freeAgents]..sort((a, b) => world.weights.best(b).compareTo(world.weights.best(a)));
    final clubs = world.clubs.values.toList()..sort((a, b) => b.reputation.compareTo(a.reputation));
    final userSignings = <Player>[];
    for (final club in clubs) {
      final user = club.id == userClubId;
      final minSize = user ? SeasonEndRules.minUserSquad : SeasonEndRules.minSquad;
      final minKeepers = user ? SeasonEndRules.minUserGoalkeepers : SeasonEndRules.minGoalkeepers;
      final squad = world.squad(club.id);
      var goalkeepers = squad.where((p) => p.isGoalkeeper).length;
      var size = squad.length;
      final level = _clubLevel(club);
      while (size < minSize || goalkeepers < minKeepers) {
        final needKeeper = goalkeepers < minKeepers;
        final index = free.indexWhere(
          (p) => p.isGoalkeeper == needKeeper && world.weights.best(p) <= level + 1.5,
        );
        final player = index >= 0 ? free.removeAt(index) : _filler(club, keeper: needKeeper, level: level - 1.5);
        if (index < 0) world.addPlayer(player);
        world.movePlayer(player, club.id);
        final age = player.ageOn(world.seasonStart);
        player
          ..contractUntil = DateTime(world.seasonStart.year + 1 + random.nextInt(2), 6, 30)
          ..wage = Valuation.wage(world.weights.best(player), age);
        size++;
        if (player.isGoalkeeper) goalkeepers++;
        if (user) userSignings.add(player);
      }
    }
    return userSignings;
  }

  void trimFreeAgents({int keep = 1200}) {
    final free = [...world.freeAgents]..sort((a, b) => world.weights.best(b).compareTo(world.weights.best(a)));
    for (final player in free.skip(keep)) {
      world.removePlayer(player);
    }
  }

  double _clubLevel(Club club) {
    final ratings = world.squad(club.id).map(world.weights.best).toList()..sort((a, b) => b.compareTo(a));
    final top = ratings.take(14).toList();
    return top.isEmpty ? 8 : top.reduce((a, b) => a + b) / top.length;
  }

  int _fillerSerial = 0;

  Player _filler(Club club, {required bool keeper, required double level}) {
    final template = [
      for (final p in world.players.values)
        if (p.isGoalkeeper == keeper && (world.weights.best(p) - level).abs() < 1) p,
    ];
    final base = template.isEmpty
        ? world.players.values.firstWhere((p) => p.isGoalkeeper == keeper)
        : template[random.nextInt(template.length)];
    final age = 20 + random.nextInt(10);
    return Player(
      id: 'f${world.season}-${_fillerSerial++}-${club.id}',
      name: '${base.name.split(' ').first} ${_surname()}',
      birthDate: DateTime(world.seasonStart.year - age, world.seasonStart.month, world.seasonStart.day)
          .subtract(Duration(days: 1 + random.nextInt(364))),
      nationality: club.country,
      clubId: World.freeAgentsId,
      positions: List.of(base.positions),
      foot: base.foot,
      value: Valuation.marketValue(world.weights.best(base), age),
      wage: 0,
      contractUntil: DateTime(world.seasonStart.year + 1, 6, 30),
      attributes: {
        for (final e in base.attributes.entries) e.key: (e.value + random.nextInt(3) - 1).clamp(1, 20),
      },
    );
  }

  String _surname() {
    final players = world.players.values.toList();
    final parts = players[random.nextInt(players.length)].name.split(' ');
    return parts.length > 1 ? parts.last : parts.first;
  }
}

class BoardVerdict {
  const BoardVerdict({
    required this.expected,
    required this.actual,
    required this.confidence,
    required this.change,
    required this.fired,
    required this.message,
  });

  final int expected;
  final int actual;
  final int confidence;
  final int change;
  final bool fired;
  final String message;
}

abstract final class Board {
  static const initialConfidence = 60;
  static const firingThreshold = 20;

  static BoardVerdict evaluate({
    required int expected,
    required int actual,
    required int leagueSize,
    required int confidence,
    required bool relegated,
    required bool promoted,
    required bool champion,
    required int financialResult,
    required bool europeanTrophy,
  }) {
    var change = ((expected - actual) * 60 / leagueSize).round();
    if (relegated) change -= 35;
    if (promoted) change += 20;
    if (champion) change += 25;
    if (europeanTrophy) change += 30;
    if (financialResult < 0) change -= 5;
    final next = (confidence + change).clamp(0, 100);
    final fired = next < firingThreshold;
    final String message;
    if (fired) {
      message = 'Yönetim güvenini kaybetti ve görevine son verdi.';
    } else if (change >= 15) {
      message = 'Yönetim sezondan çok memnun.';
    } else if (change >= 0) {
      message = 'Yönetim beklentilerin karşılandığını düşünüyor.';
    } else if (next < 40) {
      message = 'Yönetim ciddi şekilde endişeli. Gelecek sezon sonuç gerekiyor.';
    } else {
      message = 'Yönetim beklentilerin altında kalındığını düşünüyor.';
    }
    return BoardVerdict(
      expected: expected,
      actual: actual,
      confidence: next,
      change: change,
      fired: fired,
      message: message,
    );
  }
}
