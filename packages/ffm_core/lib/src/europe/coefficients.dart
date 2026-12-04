import 'dart:math';

import '../model/world.dart';
import 'uefa_rules.dart';

class Coefficients {
  Coefficients(
      {required Map<String, List<double>> associations,
      required Map<String, List<double>> clubs,
      required this.clubCountry})
      : _associations = associations,
        _clubs = clubs;

  factory Coefficients.initial(World world) {
    final clubCountry = <String, String>{};
    for (final club in world.clubs.values) {
      final country = club.country;
      if (country != null) clubCountry[club.id] = country;
    }
    return Coefficients(
      associations: {
        for (final e in UefaRules.associationSeeds.entries)
          e.key: List.filled(seasons, e.value / seasons, growable: true)
      },
      clubs: {
        for (final club in world.clubs.values)
          club.id: List.filled(
              seasons, (UefaRules.clubSeeds[club.id] ?? min(30.0, 0.6 * pow(1.22, club.reputation))) / seasons,
              growable: true)
      },
      clubCountry: clubCountry,
    );
  }

  factory Coefficients.fromJson(Map<String, dynamic> json) {
    List<double> doubles(Object? list) => [for (final v in list as List) (v as num).toDouble()];
    final coefficients = Coefficients(
      associations: {for (final e in (json['associations'] as Map).entries) e.key as String: doubles(e.value)},
      clubs: {for (final e in (json['clubs'] as Map).entries) e.key as String: doubles(e.value)},
      clubCountry: Map<String, String>.from(json['clubCountry'] as Map),
    );
    coefficients.lastSeasonAssociation = {
      for (final e in (json['lastSeasonAssociation'] as Map).entries) e.key as String: (e.value as num).toDouble(),
    };
    for (final e in (json['seasonPoints'] as Map? ?? const {}).entries) {
      coefficients._seasonClubPoints[e.key as String] = (e.value as num).toDouble();
    }
    for (final e in (json['seasonEntrants'] as Map? ?? const {}).entries) {
      coefficients._seasonEntrants[e.key as String] = Set<String>.from(e.value as List);
    }
    return coefficients;
  }

  Map<String, dynamic> toJson() => {
        'associations': _associations,
        'clubs': _clubs,
        'clubCountry': clubCountry,
        'lastSeasonAssociation': lastSeasonAssociation,
        'seasonPoints': _seasonClubPoints,
        'seasonEntrants': {for (final e in _seasonEntrants.entries) e.key: e.value.toList()},
      };

  static const seasons = 5;

  final Map<String, List<double>> _associations;
  final Map<String, List<double>> _clubs;
  final Map<String, String> clubCountry;
  final Map<String, double> _seasonClubPoints = {};
  final Map<String, Set<String>> _seasonEntrants = {};
  Map<String, double> lastSeasonAssociation = {};

  double association(String country) => (_associations[country] ?? const []).fold(0.0, (a, b) => a + b);

  double club(String clubId) {
    final own = (_clubs[clubId] ?? const []).fold(0.0, (a, b) => a + b);
    final country = clubCountry[clubId];
    return max(own, country == null ? 0 : 0.2 * association(country));
  }

  List<String> associationRanking() {
    final countries = _associations.keys.toList()
      ..sort((a, b) {
        final c = association(b).compareTo(association(a));
        return c != 0 ? c : a.compareTo(b);
      });
    return countries;
  }

  List<String> byClubCoefficient(Iterable<String> clubIds) => clubIds.toList()
    ..sort((a, b) {
      final c = club(b).compareTo(club(a));
      return c != 0 ? c : a.compareTo(b);
    });

  void registerEntrant(String clubId) {
    final country = clubCountry[clubId];
    if (country != null) _seasonEntrants.putIfAbsent(country, () => {}).add(clubId);
  }

  void addPoints(String clubId, double points) {
    _seasonClubPoints[clubId] = (_seasonClubPoints[clubId] ?? 0) + points;
  }

  double seasonPoints(String clubId) => _seasonClubPoints[clubId] ?? 0;

  void closeSeason() {
    final seasonAssociation = <String, double>{};
    for (final entry in _seasonEntrants.entries) {
      final total = entry.value.fold(0.0, (sum, id) => sum + (_seasonClubPoints[id] ?? 0));
      seasonAssociation[entry.key] = total / entry.value.length;
    }
    for (final country in _associations.keys) {
      _push(_associations[country]!, seasonAssociation[country] ?? 0);
    }
    for (final clubId in _clubs.keys) {
      _push(_clubs[clubId]!, _seasonClubPoints[clubId] ?? 0);
    }
    lastSeasonAssociation = seasonAssociation;
    _seasonClubPoints.clear();
    _seasonEntrants.clear();
  }

  static void _push(List<double> history, double value) {
    history.add(value);
    while (history.length > seasons) {
      history.removeAt(0);
    }
  }
}
