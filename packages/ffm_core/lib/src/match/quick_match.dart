import 'dart:math';

import '../model/player.dart';
import '../model/position.dart';
import '../model/ratings.dart';
import '../team/lineup.dart';
import '../team/team_strength.dart';
import 'match_event.dart';
import 'match_model.dart';
import 'match_result.dart';

class QuickMatch {
  static MatchResult simulate({
    required String homeClubId,
    required String awayClubId,
    required Lineup homeLineup,
    required Lineup awayLineup,
    required PositionWeights weights,
    required Random random,
    bool neutralVenue = false,
  }) {
    final homeStrength = TeamStrength.of(homeLineup.starters, weights);
    final awayStrength = TeamStrength.of(awayLineup.starters, weights);
    final homePitch = [for (final s in homeLineup.starters) (s.position, s.player)];
    final awayPitch = [for (final s in awayLineup.starters) (s.position, s.player)];
    final goals = <MatchEvent>[];
    final yellows = <Player>[];
    final reds = <Player>[];
    final injuries = <Injury>[];
    final score = {Side.home: 0, Side.away: 0};

    for (final side in Side.values) {
      final isHome = side == Side.home;
      final own = isHome ? homeStrength : awayStrength;
      final opponent = isHome ? awayStrength : homeStrength;
      final ownLineup = isHome ? homeLineup : awayLineup;
      final opponentLineup = isHome ? awayLineup : homeLineup;
      final pitch = isHome ? homePitch : awayPitch;
      final keeper = opponentLineup.starters.where((s) => s.position == Position.gk).firstOrNull?.player;
      final rate = MatchModel.shotRate(own, opponent, ownLineup.tactic, opponentLineup.tactic, home: isHome && !neutralVenue);

      void shot(ShotKind kind) {
        final shooter = kind == ShotKind.penalty ? MatchModel.pickPenaltyTaker(pitch) : MatchModel.pickShooter(pitch, kind, random);
        if (shooter == null || random.nextDouble() >= MatchModel.conversion(shooter, keeper, kind)) return;
        score[side] = score[side]! + 1;
        final assist = kind == ShotKind.penalty || random.nextDouble() > MatchModel.assistShare
            ? null
            : MatchModel.pickAssist(pitch, shooter, kind, random);
        goals.add(MatchEvent(
          minute: 1 + random.nextInt(90),
          type: kind == ShotKind.penalty ? MatchEventType.penaltyGoal : MatchEventType.goal,
          side: side,
          player: shooter,
          otherPlayer: assist,
          shotKind: kind,
        ));
      }

      for (var i = _poisson(random, MatchModel.expectedPlayMinutes * rate); i > 0; i--) {
        shot(MatchModel.pickShotKind(random));
      }
      for (var i = _poisson(random, MatchModel.expectedPlayMinutes * MatchModel.penaltyPerMinute * rate / MatchModel.shotsPerMinute); i > 0; i--) {
        shot(ShotKind.penalty);
      }
      final booked = <Player>{};
      for (var i = _poisson(random, MatchModel.expectedPlayMinutes * MatchModel.yellowPerMinute); i > 0; i--) {
        final player = MatchModel.pickCardPlayer(pitch, random);
        if (player == null) continue;
        if (!booked.add(player)) {
          if (random.nextDouble() < MatchModel.secondYellowShare && !reds.contains(player)) reds.add(player);
        } else {
          yellows.add(player);
        }
      }
      for (var i = _poisson(random, MatchModel.expectedPlayMinutes * MatchModel.redPerMinute); i > 0; i--) {
        final player = MatchModel.pickCardPlayer(pitch, random);
        if (player != null && !reds.contains(player)) reds.add(player);
      }
      for (var i = _poisson(random, MatchModel.expectedPlayMinutes * MatchModel.injuryPerMinute); i > 0; i--) {
        final player = MatchModel.pickInjuredPlayer(pitch, random);
        if (player != null) injuries.add(Injury(player, MatchModel.injuryWeeks(random)));
      }
    }
    goals.sort((a, b) => a.minute.compareTo(b.minute));
    return MatchResult(
      homeClubId: homeClubId,
      awayClubId: awayClubId,
      homeGoals: score[Side.home]!,
      awayGoals: score[Side.away]!,
      goals: goals,
      redCards: reds,
      yellowCards: yellows,
      injuries: injuries,
      appearances: {...homeLineup.players, ...awayLineup.players},
    );
  }

  static int _poisson(Random random, double lambda) {
    final limit = exp(-lambda);
    var product = random.nextDouble();
    var count = 0;
    while (product > limit) {
      product *= random.nextDouble();
      count++;
    }
    return count;
  }
}
