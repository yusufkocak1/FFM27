import 'dart:math';

import '../model/player.dart';
import '../model/position.dart';
import '../team/formation.dart';
import '../team/team_strength.dart';
import 'match_event.dart';

class MatchModel {
  static const shotsPerMinute = 0.128;
  static const strengthExponent = 2.6;
  static const homeAdvantage = 1.16;
  static const penaltyPerMinute = 0.0015;
  static const yellowPerMinute = 0.021;
  static const redPerMinute = 0.0004;
  static const injuryPerMinute = 0.0016;
  static const assistShare = 0.72;
  static const secondYellowShare = 0.3;
  static const playerAdjustment = 0.11;
  static const expectedPlayMinutes = 96.5;

  static const shotKindShares = {
    ShotKind.closeRange: 0.48,
    ShotKind.header: 0.2,
    ShotKind.longShot: 0.22,
    ShotKind.oneOnOne: 0.1,
  };

  static const baseConversion = {
    ShotKind.closeRange: 0.12,
    ShotKind.header: 0.085,
    ShotKind.longShot: 0.035,
    ShotKind.oneOnOne: 0.34,
    ShotKind.penalty: 0.76,
  };

  static const onTargetShare = 0.36;

  static const _tacticOwn = {Tactic.attacking: 1.18, Tactic.balanced: 1.0, Tactic.defensive: 0.8};
  static const _tacticConceded = {Tactic.attacking: 1.12, Tactic.balanced: 1.0, Tactic.defensive: 0.86};

  static const _shooterWeight = {
    Position.st: 3.4,
    Position.w: 2.5,
    Position.am: 2.4,
    Position.cm: 1.4,
    Position.dm: 0.7,
    Position.fb: 0.6,
    Position.cb: 0.6,
    Position.gk: 0.0,
  };
  static const _headerWeight = {
    Position.st: 4.0,
    Position.w: 1.0,
    Position.am: 1.0,
    Position.cm: 1.0,
    Position.dm: 1.0,
    Position.fb: 0.6,
    Position.cb: 2.5,
    Position.gk: 0.0,
  };
  static const _assistWeight = {
    Position.am: 3.0,
    Position.w: 3.0,
    Position.cm: 2.0,
    Position.st: 1.5,
    Position.fb: 1.5,
    Position.dm: 1.0,
    Position.cb: 0.3,
    Position.gk: 0.05,
  };
  static const _cardWeight = {
    Position.cb: 2.0,
    Position.dm: 2.2,
    Position.fb: 1.6,
    Position.cm: 1.4,
    Position.am: 0.9,
    Position.w: 0.8,
    Position.st: 0.9,
    Position.gk: 0.2,
  };

  static double shotRate(TeamStrength own, TeamStrength opponent, Tactic ownTactic, Tactic opponentTactic,
      {required bool home}) {
    final attack = own.attack * 0.6 + own.midfield * 0.4;
    final defence = opponent.defence * 0.65 + opponent.midfield * 0.35;
    var rate = shotsPerMinute * pow(attack / defence, strengthExponent);
    rate *= _tacticOwn[ownTactic]! * _tacticConceded[opponentTactic]!;
    if (home) rate *= homeAdvantage;
    return rate;
  }

  static double possessionShare(TeamStrength home, TeamStrength away) {
    final h = pow(home.midfield, 2.0), a = pow(away.midfield, 2.0);
    return (h * homeAdvantage) / (h * homeAdvantage + a);
  }

  static double shooterSkill(Player p, ShotKind kind) => switch (kind) {
        ShotKind.closeRange => p.attribute('finishing') * 0.7 + p.attribute('composure') * 0.3,
        ShotKind.header => p.attribute('heading').toDouble(),
        ShotKind.longShot => p.attribute('longShots').toDouble(),
        ShotKind.oneOnOne => p.attribute('finishing') * 0.5 + p.attribute('composure') * 0.5,
        ShotKind.penalty => p.attribute('finishing') * 0.5 + p.attribute('composure') * 0.5,
      };

  static double keeperSkill(Player? keeper, ShotKind kind) {
    if (keeper == null || !keeper.isGoalkeeper) return 3;
    return switch (kind) {
      ShotKind.closeRange => keeper.attribute('reflexes') * 0.7 + keeper.attribute('positioning') * 0.3,
      ShotKind.header => keeper.attribute('aerial') * 0.6 + keeper.attribute('positioning') * 0.4,
      ShotKind.longShot => keeper.attribute('positioning') * 0.5 + keeper.attribute('reflexes') * 0.5,
      ShotKind.oneOnOne => keeper.attribute('oneOnOne').toDouble(),
      ShotKind.penalty => keeper.attribute('reflexes') * 0.5 + keeper.attribute('oneOnOne') * 0.5,
    };
  }

  static double conversion(Player shooter, Player? keeper, ShotKind kind) {
    final edge = shooterSkill(shooter, kind) - keeperSkill(keeper, kind);
    return (baseConversion[kind]! * exp(playerAdjustment * edge)).clamp(0.005, 0.95);
  }

  static ShotKind pickShotKind(Random random) {
    var roll = random.nextDouble();
    for (final entry in shotKindShares.entries) {
      roll -= entry.value;
      if (roll <= 0) return entry.key;
    }
    return ShotKind.closeRange;
  }

  static Player? pickShooter(List<(Position, Player)> onPitch, ShotKind kind, Random random) {
    final table = kind == ShotKind.header ? _headerWeight : _shooterWeight;
    return _weighted(onPitch, random, (position, player) {
      return table[position]! * pow(shooterSkill(player, kind) / 10, 1.5);
    });
  }

  static Player? pickAssist(List<(Position, Player)> onPitch, Player scorer, ShotKind kind, Random random) {
    return _weighted(onPitch, random, (position, player) {
      if (identical(player, scorer)) return 0;
      final skill = (kind == ShotKind.header
              ? player.attribute('crossing')
              : (player.attribute('passing') + player.attribute('vision')) / 2) /
          10;
      return _assistWeight[position]! * skill * skill;
    });
  }

  static Player? pickPenaltyTaker(List<(Position, Player)> onPitch) {
    Player? best;
    var bestSkill = -1.0;
    for (final (_, player) in onPitch) {
      final skill = shooterSkill(player, ShotKind.penalty);
      if (skill > bestSkill && !player.isGoalkeeper) {
        best = player;
        bestSkill = skill;
      }
    }
    return best;
  }

  static Player? pickCardPlayer(List<(Position, Player)> onPitch, Random random) => _weighted(
      onPitch, random, (position, player) => _cardWeight[position]! * (22 - player.attribute('composure')) / 10);

  static Player? pickInjuredPlayer(List<(Position, Player)> onPitch, Random random) => _weighted(
      onPitch, random, (position, player) => position == Position.gk ? 0.3 : (22 - player.attribute('physical')) / 10);

  static int injuryWeeks(Random random) {
    final roll = random.nextDouble();
    if (roll < 0.45) return 1;
    if (roll < 0.7) return 2;
    if (roll < 0.85) return 3 + random.nextInt(2);
    if (roll < 0.96) return 5 + random.nextInt(4);
    return 10 + random.nextInt(15);
  }

  static List<Player> penaltyOrder(Iterable<(Position, Player)> onPitch) {
    final players = [for (final (_, p) in onPitch) p]..sort((a, b) {
        if (a.isGoalkeeper != b.isGoalkeeper) return a.isGoalkeeper ? 1 : -1;
        return shooterSkill(b, ShotKind.penalty).compareTo(shooterSkill(a, ShotKind.penalty));
      });
    return players;
  }

  static List<(Side, Player, bool)> shootout(
      List<Player> homeTakers, List<Player> awayTakers, Player? homeKeeper, Player? awayKeeper, Random random) {
    final kicks = <(Side, Player, bool)>[];
    var home = 0, away = 0;
    for (var round = 0;; round++) {
      for (final side in Side.values) {
        final takers = side == Side.home ? homeTakers : awayTakers;
        if (takers.isEmpty) continue;
        final taker = takers[round % takers.length];
        final keeper = side == Side.home ? awayKeeper : homeKeeper;
        final scored = random.nextDouble() < conversion(taker, keeper, ShotKind.penalty);
        if (scored) side == Side.home ? home++ : away++;
        kicks.add((side, taker, scored));
        if (round < 5) {
          final homeLeft = 5 - round - 1;
          final awayLeft = side == Side.home ? 5 - round : 5 - round - 1;
          if (home > away + awayLeft || away > home + homeLeft) return kicks;
        }
      }
      if (round >= 4 && home != away) return kicks;
    }
  }

  static Player? _weighted(List<(Position, Player)> items, Random random, double Function(Position, Player) weight) {
    var total = 0.0;
    final weights = <double>[];
    for (final (position, player) in items) {
      final w = max(0.0, weight(position, player));
      weights.add(w);
      total += w;
    }
    if (total <= 0) return null;
    var roll = random.nextDouble() * total;
    for (var i = 0; i < items.length; i++) {
      roll -= weights[i];
      if (roll <= 0) return items[i].$2;
    }
    return items.last.$2;
  }
}
