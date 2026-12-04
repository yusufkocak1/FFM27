import 'dart:math';

import '../model/club.dart';
import '../model/player.dart';
import '../model/position.dart';
import '../model/world.dart';
import 'club_development.dart';
import 'valuation.dart';

class GrowthReport {
  final Map<Player, double> ratingChange = {};
  final List<Player> retired = [];
  final List<Player> youth = [];
}

class PlayerGrowth {
  PlayerGrowth({required this.world, required this.random});

  final World world;
  final Random random;

  static const _physical = {'pace', 'physical'};

  static double meanChange(int age) => switch (age) {
        <= 18 => 1.0,
        <= 20 => 0.7,
        <= 22 => 0.45,
        <= 24 => 0.2,
        <= 28 => 0.0,
        <= 30 => -0.25,
        <= 32 => -0.55,
        _ => -0.9,
      };

  double _talent(Player player) {
    var hash = 17;
    for (final unit in player.id.codeUnits) {
      hash = (hash * 31 + unit) & 0x7fffffff;
    }
    return 0.5 + (hash % 1000) / 1000;
  }

  int _stochasticRound(double value) {
    final floor = value.floorToDouble();
    return (floor + (random.nextDouble() < value - floor ? 1 : 0)).toInt();
  }

  void ageSeason(GrowthReport report) {
    for (final player in world.players.values.toList()) {
      final age = player.ageOn(world.seasonStart);
      final club = world.clubs[player.clubId];
      final before = world.weights.best(player);
      final mean = meanChange(age);
      final factor = club == null
          ? (mean >= 0 ? 0.6 : 1.2)
          : mean >= 0
              ? DevelopmentRules.growthFactor(club, goalkeeper: player.isGoalkeeper)
              : DevelopmentRules.declineFactor(club);
      final talent = mean >= 0 ? _talent(player) : 1.0;
      for (final key in player.attributes.keys.toList()) {
        final physicalDecline = mean < 0 && _physical.contains(key) ? 1.5 : 1.0;
        final delta = mean * factor * talent * physicalDecline + 0.45 * _gaussian();
        player.attributes[key] = (player.attributes[key]! + _stochasticRound(delta)).clamp(1, 20);
      }
      final after = world.weights.best(player);
      player.value = Valuation.revalue(player.value, oldRating: before, oldAge: age, newRating: after, newAge: age + 1);
      report.ratingChange[player] = after - before;
    }
  }

  void retire(GrowthReport report, {String? protectedClubId}) {
    for (final player in world.players.values.toList()) {
      final age = player.ageOn(world.seasonStart);
      final free = player.clubId == World.freeAgentsId;
      var chance = age >= 40
          ? 1.0
          : age >= 34
              ? 0.2 + 0.18 * (age - 34)
              : 0.0;
      if (free && age >= 31) chance = max(chance, 0.5);
      if (player.clubId == protectedClubId && age < 38) chance *= 0.5;
      if (random.nextDouble() < chance) {
        world.removePlayer(player);
        report.retired.add(player);
      }
    }
  }

  void youthIntake(GrowthReport report, {required int seasonNumber}) {
    final names = _NamePool(world);
    var serial = 0;
    for (final club in world.clubs.values) {
      final count = DevelopmentRules.youthIntake(club, random);
      for (var i = 0; i < count; i++) {
        final player = _youthPlayer(club, names, 'y$seasonNumber-${club.id}-${serial++}');
        world.addPlayer(player);
        report.youth.add(player);
      }
    }
  }

  Player _youthPlayer(Club club, _NamePool names, String id) {
    final level = DevelopmentRules.level(club, Facility.youth);
    final target = 5 + 0.6 * level + 0.12 * club.reputation + 1.2 * _gaussian();
    final position = _randomPosition();
    final keys = world.weights.keysFor(position);
    final attributes = <String, int>{};
    for (final key in position.isGoalkeeper ? _goalkeeperKeys : _outfieldKeys) {
      final weighted = keys.contains(key) ? 0.8 : -1.5;
      attributes[key] = (target + weighted + 1.6 * _gaussian()).round().clamp(1, 20);
    }
    final age = 16 + random.nextInt(2);
    final birthDate = DateTime(world.seasonStart.year - age, world.seasonStart.month, world.seasonStart.day)
        .subtract(Duration(days: 1 + random.nextInt(364)));
    final nationality = random.nextDouble() < 0.85 ? club.country : null;
    final player = Player(
      id: id,
      name: names.next(nationality, random),
      birthDate: birthDate,
      nationality: nationality,
      clubId: club.id,
      positions: [position],
      foot: random.nextDouble() < 0.25 ? Foot.left : Foot.right,
      value: 0,
      wage: 0,
      contractUntil: DateTime(world.seasonStart.year + 3, 6, 30),
      attributes: attributes,
      youth: true,
    );
    final rating = world.weights.best(player);
    player
      ..value = Valuation.marketValue(rating, age)
      ..wage = Valuation.roundWage(Valuation.wage(rating, age) * 0.5);
    return player;
  }

  Position _randomPosition() {
    const weights = {
      Position.gk: 1.0,
      Position.cb: 2.0,
      Position.fb: 2.0,
      Position.dm: 1.0,
      Position.cm: 1.5,
      Position.am: 1.0,
      Position.w: 1.5,
      Position.st: 1.5,
    };
    var roll = random.nextDouble() * weights.values.reduce((a, b) => a + b);
    for (final entry in weights.entries) {
      roll -= entry.value;
      if (roll <= 0) return entry.key;
    }
    return Position.cm;
  }

  static const _outfieldKeys = [
    'finishing',
    'longShots',
    'passing',
    'crossing',
    'dribbling',
    'firstTouch',
    'heading',
    'tackling',
    'marking',
    'positioning',
    'vision',
    'composure',
    'pace',
    'physical',
  ];
  static const _goalkeeperKeys = [
    'reflexes',
    'handling',
    'oneOnOne',
    'aerial',
    'positioning',
    'distribution',
    'kicking',
    'leadership',
  ];

  double _gaussian() => sqrt(-2 * log(1 - random.nextDouble())) * cos(2 * pi * random.nextDouble());
}

class _NamePool {
  _NamePool(World world) {
    for (final player in world.players.values) {
      final parts = player.name.split(' ');
      if (parts.length < 2) continue;
      final key = player.nationality ?? '';
      _first.putIfAbsent(key, () => []).add(parts.first);
      _last.putIfAbsent(key, () => []).add(parts.sublist(1).join(' '));
    }
  }

  final Map<String, List<String>> _first = {};
  final Map<String, List<String>> _last = {};

  String next(String? nationality, Random random) {
    final key = _first.containsKey(nationality) ? nationality! : _first.keys.elementAt(random.nextInt(_first.length));
    final first = _first[key]!, last = _last[key]!;
    return '${first[random.nextInt(first.length)]} ${last[random.nextInt(last.length)]}';
  }
}
