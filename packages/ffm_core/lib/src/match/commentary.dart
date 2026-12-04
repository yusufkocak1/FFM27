import 'dart:math';

import 'match_event.dart';

class Commentary {
  Commentary({required this.homeName, required this.awayName, Random? random}) : _random = random ?? Random();

  final String homeName;
  final String awayName;
  final Random _random;

  String _team(Side? side) => side == Side.away ? awayName : homeName;

  String _pick(List<String> options) => options[_random.nextInt(options.length)];

  String describe(MatchEvent e, {int? homeGoals, int? awayGoals}) {
    final player = e.player?.name ?? '';
    final other = e.otherPlayer?.name;
    final score = homeGoals == null ? '' : ' ($homeName $homeGoals-$awayGoals $awayName)';
    final text = switch (e.type) {
      MatchEventType.kickOff => 'Hakem düdüğü çaldı, maç başladı!',
      MatchEventType.halfTime => 'İlk yarı sona erdi.$score',
      MatchEventType.secondHalf => 'İkinci yarı başladı.',
      MatchEventType.fullTime => 'Maç sona erdi.$score',
      MatchEventType.goal => '${_goalLine(e, player)}${other != null ? ' Asist: $other.' : ''}$score',
      MatchEventType.penaltyGoal => 'Penaltı! $player topun başında... GOL! ${_team(e.side)} farkı değiştiriyor.$score',
      MatchEventType.penaltyMiss => 'Penaltı! $player vuruyor... kaçtı!',
      MatchEventType.save => _pick([
          '$player şut çekti, ${other ?? 'kaleci'} kurtardı.',
          '$player çok sert vurdu ama ${other ?? 'kaleci'} gole izin vermedi.',
          '$player denedi, ${other ?? 'kaleci'} köşeden çıkardı.',
        ]),
      MatchEventType.miss => _missLine(e, player),
      MatchEventType.yellowCard => '$player sarı kart gördü.',
      MatchEventType.redCard => e.secondYellow
          ? '$player ikinci sarıdan kırmızı kart gördü! ${_team(e.side)} 10 kişi kaldı.'
          : 'Kırmızı kart! $player oyundan atıldı.',
      MatchEventType.injury => '$player sakatlandı. (${e.injuryWeeks} hafta)',
      MatchEventType.substitution => 'Oyuncu değişikliği (${_team(e.side)}): $player girdi, $other çıktı.',
      MatchEventType.tacticChange => '${_team(e.side)} taktik değiştirdi.',
      MatchEventType.extraTimeStart => 'Normal süre eşitlikle bitti, uzatmalara gidiyoruz!',
      MatchEventType.extraTimeHalfTime => 'Uzatmaların ilk yarısı sona erdi.',
      MatchEventType.penaltyShootoutStart => 'Kazanan penaltılarla belli olacak!',
      MatchEventType.shootoutGoal => 'Penaltı atışı: $player (${_team(e.side)}) GOL.',
      MatchEventType.shootoutMiss => 'Penaltı atışı: $player (${_team(e.side)}) kaçırdı!',
    };
    return e.type == MatchEventType.kickOff ? text : '${e.clock} $text';
  }

  String _goalLine(MatchEvent e, String player) => switch (e.shotKind) {
        ShotKind.header => _pick(['GOL! $player kafayla ağları sarstı!', 'GOL! Ortaya $player yükseldi, top ağlarda!']),
        ShotKind.longShot =>
          _pick(['GOL! $player uzaktan füzeyi gönderdi!', 'GOL! Ceza sahası dışından $player, muhteşem!']),
        ShotKind.oneOnOne => _pick(
            ['GOL! $player kaleciyle karşı karşıya kaldı ve affetmedi!', 'GOL! $player kaleciyi geçti ve boş kaleye!']),
        _ => _pick(['GOL! $player topu ağlara gönderdi!', 'GOL! $player ceza sahası içinde fırsatı değerlendirdi!']),
      };

  String _missLine(MatchEvent e, String player) => switch (e.shotKind) {
        ShotKind.header => '$player kafayla vurdu, top üstten auta gitti.',
        ShotKind.longShot => '$player uzaktan denedi, top yandan dışarıda.',
        ShotKind.oneOnOne => 'Büyük fırsat! $player kaleciyle karşı karşıya ama dışarı vurdu!',
        _ => _pick(['$player vurdu, top direğin yanından auta çıktı.', '$player şutunu çekti, savunma bloke etti.']),
      };
}
