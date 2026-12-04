import 'dart:math';

import 'league_phase_templates.dart';

class LeaguePhaseMatch {
  LeaguePhaseMatch(this.homeClubId, this.awayClubId, this.matchday);

  final String homeClubId;
  final String awayClubId;
  final int matchday;

  bool involves(String clubId) => homeClubId == clubId || awayClubId == clubId;

  String opponentOf(String clubId) => homeClubId == clubId ? awayClubId : homeClubId;

  @override
  String toString() => 'MD$matchday $homeClubId - $awayClubId';
}

class DrawFailure implements Exception {
  const DrawFailure(this.message);

  final String message;

  @override
  String toString() => 'DrawFailure: $message';
}

class LeaguePhaseDraw {
  LeaguePhaseDraw(this.pots, this.countryOf, this.random, {this.maxPerCountry = 2, this.sameCountryAllowed = false})
      : _templates = pots.length == 4 ? twoPerPotTemplates : onePerPotTemplates,
        _matchdays = pots.length == 4 ? 8 : 6;

  final List<List<String>> pots;
  final String Function(String clubId) countryOf;
  final Random random;
  final int maxPerCountry;
  final bool sameCountryAllowed;

  static List<LeaguePhaseMatch> relaxed(List<List<String>> pots, String Function(String) countryOf, Random random) {
    for (final (limit, sameCountry) in [(2, false), (3, false), (99, true)]) {
      try {
        return LeaguePhaseDraw(pots, countryOf, random, maxPerCountry: limit, sameCountryAllowed: sameCountry).draw();
      } on DrawFailure {
        continue;
      }
    }
    throw const DrawFailure('no draw found');
  }

  final List<List<(int, int, int, int, int)>> _templates;
  late List<(int, int, int, int, int)> _template;
  final int _matchdays;

  late List<List<String>> _slots;
  late List<List<int>> _neighbours;
  late List<int> _country;
  late List<int> _slotClub;
  int _nodes = 0;

  int get _potSize => pots.first.length;

  List<LeaguePhaseMatch> draw({int restarts = 3, int nodeLimit = 5000}) {
    for (final template in List.of(_templates)..shuffle(random)) {
      _template = template;
      final matches = _drawWith(restarts, nodeLimit);
      if (matches != null) return matches;
    }
    throw const DrawFailure('no draw satisfies the country restrictions');
  }

  List<LeaguePhaseMatch>? _drawWith(int restarts, int nodeLimit) {
    final size = _potSize;
    _neighbours = List.generate(pots.length * size, (_) => <int>[]);
    for (final (hp, hs, ap, as_, _) in _template) {
      _neighbours[hp * size + hs].add(ap * size + as_);
      _neighbours[ap * size + as_].add(hp * size + hs);
    }
    final countryIds = <String, int>{};
    final clubs = [for (final pot in pots) ...pot];
    _country = [for (final c in clubs) countryIds.putIfAbsent(countryOf(c), () => countryIds.length)];
    final frequency = <int, int>{};
    for (final c in _country) {
      frequency.update(c, (v) => v + 1, ifAbsent: () => 1);
    }
    for (var attempt = 0; attempt < restarts; attempt++) {
      final order = List.generate(clubs.length, (i) => i)..shuffle(random);
      order.sort((a, b) => frequency[_country[b]]!.compareTo(frequency[_country[a]]!));
      _slotClub = List.filled(clubs.length, -1);
      _nodes = 0;
      if (_place(order, 0, nodeLimit)) {
        _slots = [
          for (var p = 0; p < pots.length; p++) [for (var s = 0; s < size; s++) clubs[_slotClub[p * size + s]]],
        ];
        return _build();
      }
    }
    return null;
  }

  bool _fits(int club, int slot) {
    final own = _country[club];
    for (final n in _neighbours[slot]) {
      if (_countIn(n, own) >= maxPerCountry) return false;
      final other = _slotClub[n];
      if (other >= 0 && _country[other] == own && !sameCountryAllowed) return false;
    }
    return true;
  }

  int _countIn(int slot, int country) {
    var count = 0;
    for (final n in _neighbours[slot]) {
      final other = _slotClub[n];
      if (other >= 0 && _country[other] == country) count++;
    }
    return count;
  }

  bool _place(List<int> order, int index, int nodeLimit) {
    if (index == order.length) return true;
    if (++_nodes > nodeLimit) return false;
    final club = order[index];
    final pot = club ~/ _potSize;
    final free = [
      for (var s = 0; s < _potSize; s++)
        if (_slotClub[pot * _potSize + s] < 0) pot * _potSize + s
    ]..shuffle(random);
    for (final slot in free) {
      if (!_fits(club, slot)) continue;
      _slotClub[slot] = club;
      if (_place(order, index + 1, nodeLimit)) return true;
      _slotClub[slot] = -1;
    }
    return false;
  }

  List<LeaguePhaseMatch> _build() {
    final reverseDays = random.nextBool(), flipVenues = random.nextBool();
    return [
      for (final (hp, hs, ap, as_, md) in _template)
        LeaguePhaseMatch(
          flipVenues ? _slots[ap][as_] : _slots[hp][hs],
          flipVenues ? _slots[hp][hs] : _slots[ap][as_],
          reverseDays ? _matchdays + 1 - md : md,
        ),
    ];
  }
}
