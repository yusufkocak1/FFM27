import '../model/player.dart';

enum MatchEventType {
  kickOff,
  halfTime,
  secondHalf,
  fullTime,
  goal,
  penaltyGoal,
  penaltyMiss,
  save,
  miss,
  yellowCard,
  redCard,
  injury,
  substitution,
  tacticChange,
  extraTimeStart,
  extraTimeHalfTime,
  penaltyShootoutStart,
  shootoutGoal,
  shootoutMiss,
}

enum ShotKind { closeRange, header, longShot, oneOnOne, penalty }

enum Side {
  home,
  away;

  Side get other => this == home ? away : home;
}

class MatchEvent {
  const MatchEvent({
    required this.minute,
    required this.type,
    this.addedTime = 0,
    this.side,
    this.player,
    this.otherPlayer,
    this.shotKind,
    this.injuryWeeks,
    this.secondYellow = false,
  });

  final int minute;
  final int addedTime;
  final MatchEventType type;
  final Side? side;
  final Player? player;
  final Player? otherPlayer;
  final ShotKind? shotKind;
  final int? injuryWeeks;
  final bool secondYellow;

  bool get isGoal => type == MatchEventType.goal || type == MatchEventType.penaltyGoal;

  String get clock => addedTime > 0 ? "$minute+$addedTime'" : "$minute'";
}
