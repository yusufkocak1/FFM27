import 'dart:math';

import '../model/player.dart';
import '../model/position.dart';
import '../model/ratings.dart';
import '../team/formation.dart';
import '../team/lineup.dart';
import '../team/team_strength.dart';
import 'match_event.dart';
import 'match_model.dart';
import 'match_result.dart';

class MatchSideState {
  MatchSideState(this.clubId, Lineup lineup, this.weights, {required this.aiControlled})
      : lineup = lineup.copy(),
        tactic = lineup.tactic {
    appeared.addAll(this.lineup.players);
    _refresh();
  }

  static const maxSubstitutions = 5;
  int substitutionLimit = maxSubstitutions;

  final String clubId;
  final Lineup lineup;
  final PositionWeights weights;
  final bool aiControlled;
  final SideStats stats = SideStats();
  final Set<Player> appeared = {};
  final Set<Player> substitutedOff = {};
  final Set<Player> booked = {};
  final List<Player> sentOff = [];
  final List<Injury> injuries = [];
  final List<Player> yellowCards = [];
  Tactic tactic;
  int substitutionsUsed = 0;
  late TeamStrength strength;
  int elapsed = 0;
  final Map<Player, int> enteredAt = {};
  late List<(Position, Player)> onPitch;

  List<LineupSlot> get slots => lineup.starters;

  Iterable<Player> get availableBench => lineup.bench.where((p) => !appeared.contains(p));

  bool get canSubstitute => substitutionsUsed < substitutionLimit && availableBench.isNotEmpty;

  Player? get keeper {
    for (final slot in slots) {
      if (slot.position == Position.gk) return slot.player;
    }
    return null;
  }

  void tire(int minute) {
    elapsed = minute;
    _refresh();
  }

  void _refresh() {
    strength = TeamStrength.of(slots, weights, minute: elapsed, enteredAt: enteredAt);
    onPitch = [for (final s in slots) (s.position, s.player)];
  }

  void substitute(Player out, Player incoming) {
    final slot = lineup.slotOf(out);
    if (slot == null) throw StateError('$out is not on the pitch');
    if (!availableBench.contains(incoming)) throw StateError('$incoming is not available on the bench');
    if (substitutionsUsed >= substitutionLimit) throw StateError('No substitutions left');
    slot.player = incoming;
    appeared.add(incoming);
    enteredAt[incoming] = elapsed;
    substitutedOff.add(out);
    substitutionsUsed++;
    _refresh();
  }

  void reassign(Player player, Position position) {
    final index = slots.indexWhere((s) => identical(s.player, player));
    slots[index] = LineupSlot(position, player, flank: slots[index].flank);
    _refresh();
  }

  void remove(Player player) {
    slots.removeWhere((s) => identical(s.player, player));
    _refresh();
  }

  Player? bestReplacement(Position position, [Flank? flank]) {
    Player? best;
    var bestRating = double.negativeInfinity;
    for (final candidate in availableBench) {
      final rating = weights.matchRating(candidate, position, flank);
      if (rating > bestRating) {
        best = candidate;
        bestRating = rating;
      }
    }
    return best;
  }
}

class MatchSimulation {
  MatchSimulation({
    required String homeClubId,
    required String awayClubId,
    required Lineup homeLineup,
    required Lineup awayLineup,
    required PositionWeights weights,
    required Random random,
    bool homeAiControlled = true,
    bool awayAiControlled = true,
    this.neutralVenue = false,
    this.knockout,
  })  : _random = random,
        home = MatchSideState(homeClubId, homeLineup, weights, aiControlled: homeAiControlled),
        away = MatchSideState(awayClubId, awayLineup, weights, aiControlled: awayAiControlled) {
    final firstAdded = 1 + random.nextInt(4);
    final secondAdded = 2 + random.nextInt(5);
    _ticks = [
      (0, 0, _Phase.kickOff),
      for (var m = 1; m <= 45; m++) (m, 0, _Phase.play),
      for (var a = 1; a <= firstAdded; a++) (45, a, _Phase.play),
      (45, firstAdded, _Phase.halfTime),
      (46, 0, _Phase.secondHalf),
      for (var m = 46; m <= 90; m++) (m, 0, _Phase.play),
      for (var a = 1; a <= secondAdded; a++) (90, a, _Phase.play),
      (90, secondAdded, _Phase.fullTime),
    ];
    for (final side in [home, away]) {
      if (side.aiControlled) {
        _plannedSubs[side] = [58 + random.nextInt(8), 68 + random.nextInt(8), 78 + random.nextInt(7)];
      }
    }
  }

  final Random _random;
  final MatchSideState home;
  final MatchSideState away;
  final bool neutralVenue;
  final KnockoutContext? knockout;
  final List<MatchEvent> events = [];
  bool _extraTime = false;
  int? _homePenalties;
  int? _awayPenalties;
  final Map<MatchSideState, List<int>> _plannedSubs = {};
  late final List<(int, int, _Phase)> _ticks;

  bool get inExtraTime => _extraTime;
  int _tick = 0;

  bool get isFinished => _tick >= _ticks.length;

  int get minute => _tick == 0 ? 0 : _ticks[_tick - 1].$1;

  int get homeGoals => home.stats.goals;

  int get awayGoals => away.stats.goals;

  MatchSideState side(Side s) => s == Side.home ? home : away;

  List<MatchEvent> step() {
    if (isFinished) return const [];
    final (minute, added, phase) = _ticks[_tick++];
    final produced = <MatchEvent>[];
    void emit(MatchEvent e) {
      produced.add(e);
      events.add(e);
    }

    switch (phase) {
      case _Phase.kickOff:
        emit(MatchEvent(minute: 0, type: MatchEventType.kickOff));
      case _Phase.halfTime:
        emit(MatchEvent(minute: minute, addedTime: added, type: MatchEventType.halfTime));
      case _Phase.secondHalf:
        emit(MatchEvent(minute: 45, type: MatchEventType.secondHalf));
      case _Phase.fullTime:
        _endOfPlay(minute, added, emit);
      case _Phase.extraTimeHalf:
        emit(MatchEvent(minute: minute, type: MatchEventType.extraTimeHalfTime));
      case _Phase.play:
        _playMinute(minute, added, emit);
    }
    return produced;
  }

  void _endOfPlay(int minute, int added, void Function(MatchEvent) emit) {
    final rule = knockout;
    final level = rule != null && rule.isLevel(homeGoals, awayGoals);
    if (level && !_extraTime) {
      _extraTime = true;
      home.substitutionLimit++;
      away.substitutionLimit++;
      _ticks.insertAll(_tick, [
        for (var m = 91; m <= 105; m++) (m, 0, _Phase.play),
        (105, 0, _Phase.extraTimeHalf),
        for (var m = 106; m <= 120; m++) (m, 0, _Phase.play),
        (120, 0, _Phase.fullTime),
      ]);
      emit(MatchEvent(minute: minute, addedTime: added, type: MatchEventType.extraTimeStart));
      return;
    }
    if (level) {
      emit(MatchEvent(minute: 120, type: MatchEventType.penaltyShootoutStart));
      final kicks = MatchModel.shootout(
        MatchModel.penaltyOrder(home.onPitch),
        MatchModel.penaltyOrder(away.onPitch),
        home.keeper,
        away.keeper,
        _random,
      );
      _homePenalties = 0;
      _awayPenalties = 0;
      for (final (side, taker, scored) in kicks) {
        if (scored) side == Side.home ? _homePenalties = _homePenalties! + 1 : _awayPenalties = _awayPenalties! + 1;
        emit(MatchEvent(
            minute: 120,
            type: scored ? MatchEventType.shootoutGoal : MatchEventType.shootoutMiss,
            side: side,
            player: taker));
      }
    }
    emit(MatchEvent(minute: minute, addedTime: added, type: MatchEventType.fullTime));
  }

  int? get homePenalties => _homePenalties;

  int? get awayPenalties => _awayPenalties;

  void playToEnd() {
    while (!isFinished) {
      step();
    }
  }

  void substitute(Side s, Player out, Player incoming) {
    side(s).substitute(out, incoming);
    events.add(
        MatchEvent(minute: minute, type: MatchEventType.substitution, side: s, player: incoming, otherPlayer: out));
  }

  void setTactic(Side s, Tactic tactic) {
    side(s).tactic = tactic;
    events.add(MatchEvent(minute: minute, type: MatchEventType.tacticChange, side: s));
  }

  void _playMinute(int minute, int added, void Function(MatchEvent) emit) {
    if (added == 0 && minute % 5 == 0) {
      home.tire(minute);
      away.tire(minute);
    }
    final share = MatchModel.possessionShare(home.strength, away.strength);
    (_random.nextDouble() < (neutralVenue ? share / MatchModel.homeAdvantage : share) ? home : away)
        .stats
        .possessionMinutes++;

    for (final s in Side.values) {
      final own = side(s), opponent = side(s.other);
      if (own.onPitch.isEmpty) continue;
      final rate = MatchModel.shotRate(own.strength, opponent.strength, own.tactic, opponent.tactic,
          home: s == Side.home && !neutralVenue);
      if (_random.nextDouble() < rate) _shot(s, MatchModel.pickShotKind(_random), minute, added, emit);
      if (_random.nextDouble() < MatchModel.penaltyPerMinute * rate / MatchModel.shotsPerMinute) {
        _shot(s, ShotKind.penalty, minute, added, emit);
      }
      if (_random.nextDouble() < MatchModel.yellowPerMinute) _yellow(s, minute, added, emit);
      if (_random.nextDouble() < MatchModel.redPerMinute) _red(s, minute, added, emit, secondYellow: false);
      if (_random.nextDouble() < MatchModel.injuryPerMinute) _injury(s, minute, added, emit);
    }
    for (final s in Side.values) {
      if (side(s).aiControlled && added == 0) _aiDecisions(s, minute, emit);
    }
  }

  void _shot(Side s, ShotKind kind, int minute, int added, void Function(MatchEvent) emit) {
    final own = side(s), opponent = side(s.other);
    final shooter = kind == ShotKind.penalty
        ? MatchModel.pickPenaltyTaker(own.onPitch)
        : MatchModel.pickShooter(own.onPitch, kind, _random);
    if (shooter == null) return;
    own.stats.shots++;
    final keeper = opponent.keeper;
    final scored = _random.nextDouble() < MatchModel.conversion(shooter, keeper, kind);
    if (scored) {
      own.stats.shotsOnTarget++;
      own.stats.goals++;
      final assist = kind == ShotKind.penalty || _random.nextDouble() > MatchModel.assistShare
          ? null
          : MatchModel.pickAssist(own.onPitch, shooter, kind, _random);
      emit(MatchEvent(
        minute: minute,
        addedTime: added,
        type: kind == ShotKind.penalty ? MatchEventType.penaltyGoal : MatchEventType.goal,
        side: s,
        player: shooter,
        otherPlayer: assist,
        shotKind: kind,
      ));
      return;
    }
    final onTarget =
        kind == ShotKind.penalty ? _random.nextDouble() < 0.6 : _random.nextDouble() < MatchModel.onTargetShare;
    if (onTarget) own.stats.shotsOnTarget++;
    emit(MatchEvent(
      minute: minute,
      addedTime: added,
      type: kind == ShotKind.penalty
          ? MatchEventType.penaltyMiss
          : (onTarget ? MatchEventType.save : MatchEventType.miss),
      side: s,
      player: shooter,
      otherPlayer: onTarget ? keeper : null,
      shotKind: kind,
    ));
  }

  void _yellow(Side s, int minute, int added, void Function(MatchEvent) emit) {
    final own = side(s);
    final player = MatchModel.pickCardPlayer(own.onPitch, _random);
    if (player == null) return;
    if (own.booked.contains(player)) {
      if (_random.nextDouble() < MatchModel.secondYellowShare) {
        _sendOff(s, player, minute, added, emit, secondYellow: true);
      }
      return;
    }
    own.booked.add(player);
    own.yellowCards.add(player);
    own.stats.yellowCards++;
    emit(MatchEvent(minute: minute, addedTime: added, type: MatchEventType.yellowCard, side: s, player: player));
  }

  void _red(Side s, int minute, int added, void Function(MatchEvent) emit, {required bool secondYellow}) {
    final player = MatchModel.pickCardPlayer(side(s).onPitch, _random);
    if (player != null) _sendOff(s, player, minute, added, emit, secondYellow: secondYellow);
  }

  void _sendOff(Side s, Player player, int minute, int added, void Function(MatchEvent) emit,
      {required bool secondYellow}) {
    final own = side(s);
    final wasKeeper = identical(player, own.keeper);
    own.stats.redCards++;
    own.sentOff.add(player);
    own.remove(player);
    emit(MatchEvent(
        minute: minute,
        addedTime: added,
        type: MatchEventType.redCard,
        side: s,
        player: player,
        secondYellow: secondYellow));
    if (wasKeeper) _replaceKeeper(s, minute, added, emit);
  }

  void _replaceKeeper(Side s, int minute, int added, void Function(MatchEvent) emit) {
    final own = side(s);
    final outfield = own.slots.where((slot) => slot.position != Position.gk).toList();
    if (outfield.isEmpty) return;
    outfield.sort((a, b) =>
        own.weights.rating(a.player, a.position, a.flank).compareTo(own.weights.rating(b.player, b.position, b.flank)));
    final weakest = outfield.first.player;
    final benchKeeper = own.availableBench.where((p) => p.isGoalkeeper).firstOrNull;
    if (benchKeeper != null && own.substitutionsUsed < own.substitutionLimit) {
      own.substitute(weakest, benchKeeper);
      own.reassign(benchKeeper, Position.gk);
      emit(MatchEvent(
          minute: minute,
          addedTime: added,
          type: MatchEventType.substitution,
          side: s,
          player: benchKeeper,
          otherPlayer: weakest));
    } else {
      own.reassign(weakest, Position.gk);
    }
  }

  void _injury(Side s, int minute, int added, void Function(MatchEvent) emit) {
    final own = side(s);
    final player = MatchModel.pickInjuredPlayer(own.onPitch, _random);
    if (player == null) return;
    final weeks = MatchModel.injuryWeeks(_random);
    own.injuries.add(Injury(player, weeks));
    emit(MatchEvent(
        minute: minute, addedTime: added, type: MatchEventType.injury, side: s, player: player, injuryWeeks: weeks));
    final slot = own.lineup.slotOf(player)!;
    final replacement = own.canSubstitute ? own.bestReplacement(slot.position, slot.flank) : null;
    if (replacement != null) {
      own.substitute(player, replacement);
      emit(MatchEvent(
          minute: minute,
          addedTime: added,
          type: MatchEventType.substitution,
          side: s,
          player: replacement,
          otherPlayer: player));
    } else {
      own.remove(player);
    }
  }

  void _aiDecisions(Side s, int minute, void Function(MatchEvent) emit) {
    final own = side(s);
    final goalDifference = s == Side.home ? homeGoals - awayGoals : awayGoals - homeGoals;
    if (minute >= 70 && goalDifference < 0 && own.tactic != Tactic.attacking) {
      own.tactic = Tactic.attacking;
      emit(MatchEvent(minute: minute, type: MatchEventType.tacticChange, side: s));
    } else if (minute >= 80 && goalDifference > 0 && own.tactic != Tactic.defensive) {
      own.tactic = Tactic.defensive;
      emit(MatchEvent(minute: minute, type: MatchEventType.tacticChange, side: s));
    }
    final planned = _plannedSubs[own]!;
    if (planned.isEmpty || planned.first != minute || !own.canSubstitute) return;
    planned.removeAt(0);
    LineupSlot? weakest;
    var weakestRating = double.infinity;
    for (final slot in own.slots) {
      if (slot.position == Position.gk) continue;
      final rating = own.weights.matchRating(slot.player, slot.position, slot.flank) + _random.nextDouble() * 1.5;
      if (rating < weakestRating) {
        weakest = slot;
        weakestRating = rating;
      }
    }
    if (weakest == null) return;
    final replacement = own.bestReplacement(weakest.position);
    if (replacement == null) return;
    final out = weakest.player;
    own.substitute(out, replacement);
    emit(MatchEvent(minute: minute, type: MatchEventType.substitution, side: s, player: replacement, otherPlayer: out));
  }

  MatchResult result() => MatchResult(
        homeClubId: home.clubId,
        awayClubId: away.clubId,
        homeGoals: homeGoals,
        awayGoals: awayGoals,
        goals: [
          for (final e in events)
            if (e.isGoal) e
        ],
        redCards: [...home.sentOff, ...away.sentOff],
        yellowCards: [...home.yellowCards, ...away.yellowCards],
        injuries: [...home.injuries, ...away.injuries],
        appearances: {...home.appeared, ...away.appeared},
        events: List.unmodifiable(events),
        home: home.stats,
        away: away.stats,
        extraTime: _extraTime,
        homePenalties: _homePenalties,
        awayPenalties: _awayPenalties,
      );
}

enum _Phase { kickOff, play, halfTime, secondHalf, fullTime, extraTimeHalf }
