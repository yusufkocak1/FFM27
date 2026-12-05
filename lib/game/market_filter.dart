import 'package:ffm_core/ffm_core.dart';

import 'format.dart';

enum MarketSort {
  rating('Güç'),
  value('Değer'),
  age('Yaş'),
  wage('Maaş');

  const MarketSort(this.label);

  final String label;
}

class MarketFilter {
  static const minAgeLimit = 15;
  static const maxAgeLimit = 42;

  String query = '';
  Position? position;
  int minAge = minAgeLimit;
  int maxAge = maxAgeLimit;
  int minRating = 0;
  int maxPrice = 0;
  bool freeOnly = false;
  bool endingContract = false;
  Foot? foot;
  String? leagueId;
  MarketSort sort = MarketSort.rating;
  bool ascending = false;
  final Map<String, (int, int)> attributes = {};

  int get activeCount =>
      (position != null ? 1 : 0) +
      (minAge != minAgeLimit || maxAge != maxAgeLimit ? 1 : 0) +
      (minRating > 0 ? 1 : 0) +
      (maxPrice > 0 ? 1 : 0) +
      (freeOnly ? 1 : 0) +
      (endingContract ? 1 : 0) +
      (foot != null ? 1 : 0) +
      (leagueId != null ? 1 : 0) +
      attributes.length;

  void reset() {
    position = null;
    minAge = minAgeLimit;
    maxAge = maxAgeLimit;
    minRating = 0;
    maxPrice = 0;
    freeOnly = false;
    endingContract = false;
    foot = null;
    leagueId = null;
    sort = MarketSort.rating;
    ascending = false;
    attributes.clear();
  }
}

class MarketSearch {
  final Map<String, double> _ratings = {};
  String? _season;

  List<Player> run(Career career, MarketFilter filter) {
    final world = career.world;
    if (_season != world.season) {
      _ratings.clear();
      _season = world.season;
    }
    final exact = DevelopmentRules.scoutingError(career.club) < 0.6;
    final needle = filter.query.trim().toLowerCase();
    final results = <(Player, double)>[];
    for (final player in world.players.values) {
      if (player.clubId == career.userClubId) continue;
      if (filter.freeOnly && player.clubId != World.freeAgentsId) continue;
      if (filter.position != null && !player.positions.contains(filter.position)) continue;
      if (filter.maxPrice > 0 && player.value > filter.maxPrice) continue;
      if (needle.isNotEmpty && !player.name.toLowerCase().contains(needle)) continue;
      if (filter.foot != null && player.foot != filter.foot) continue;
      if (filter.endingContract && !contractEnding(career, player)) continue;
      final age = ageOf(world, player);
      if (age < filter.minAge || age > filter.maxAge) continue;
      if (filter.leagueId != null && world.clubs[player.clubId]?.leagueId != filter.leagueId) continue;
      if (!_hasAttributes(player, filter, exact)) continue;
      final rating = _ratings.putIfAbsent(player.id, () {
        final (low, high) = scoutedRating(career, player);
        return (low + high) / 2;
      });
      if (rating < filter.minRating) continue;
      results.add((player, rating));
    }
    int compare((Player, double) a, (Player, double) b) => switch (filter.sort) {
      MarketSort.rating => a.$2.compareTo(b.$2),
      MarketSort.value => a.$1.value.compareTo(b.$1.value),
      MarketSort.age => ageOf(world, a.$1).compareTo(ageOf(world, b.$1)),
      MarketSort.wage => a.$1.wage.compareTo(b.$1.wage),
    };
    results.sort((a, b) => filter.ascending ? compare(a, b) : compare(b, a));
    return [for (final (player, _) in results) player];
  }

  bool _hasAttributes(Player player, MarketFilter filter, bool exact) {
    for (final entry in filter.attributes.entries) {
      final value = player.attributes[entry.key];
      if (value == null) return false;
      final shown = exact ? value : (value / 3).round() * 3;
      if (shown < entry.value.$1 || shown > entry.value.$2) return false;
    }
    return true;
  }
}
