import 'coefficients.dart';
import 'uefa_rules.dart';

class Qualification {
  Qualification._(this.direct, this.qualifying, this.reasons);

  factory Qualification.build({
    required Map<String, List<String>> domesticRankings,
    required Coefficients coefficients,
    Map<CompetitionType, String?> holders = const {},
    List<String> performanceSpotCountries = const [],
  }) {
    final direct = {for (final c in CompetitionType.values) c: <String>[]};
    final qualifying = {for (final c in CompetitionType.values) c: <String>[]};
    final reasons = <String, String>{};
    final assigned = <String>{};
    final pointer = <String, int>{};
    final countries = [
      for (final c in coefficients.associationRanking())
        if (domesticRankings.containsKey(c)) c
    ];
    final protectedHolders = <String>{};

    void assign(String clubId, CompetitionType competition, {required bool isDirect, required String reason}) {
      assigned.add(clubId);
      (isDirect ? direct : qualifying)[competition]!.add(clubId);
      reasons[clubId] = reason;
    }

    String? next(String country, {required bool consumesHolder}) {
      final ranking = domesticRankings[country]!;
      while ((pointer[country] ?? 0) < ranking.length) {
        final position = pointer[country] ?? 0;
        final clubId = ranking[position];
        if (!assigned.contains(clubId)) {
          pointer[country] = position + 1;
          return clubId;
        }
        if (consumesHolder && protectedHolders.contains(clubId)) {
          pointer[country] = position + 1;
          protectedHolders.remove(clubId);
          return null;
        }
        pointer[country] = position + 1;
      }
      return null;
    }

    String reasonFor(String country, String clubId) => '$country ${domesticRankings[country]!.indexOf(clubId) + 1}.';

    void holder(CompetitionType won, CompetitionType entry) {
      final clubId = holders[won];
      if (clubId == null || assigned.contains(clubId)) return;
      assign(clubId, entry, isDirect: true, reason: '${won.displayName} şampiyonu');
      if (entry == CompetitionType.championsLeague) protectedHolders.add(clubId);
    }

    holder(CompetitionType.championsLeague, CompetitionType.championsLeague);
    holder(CompetitionType.europaLeague, CompetitionType.championsLeague);
    holder(CompetitionType.conferenceLeague, CompetitionType.europaLeague);

    void slots(CompetitionType competition, List<AccessSlot> list, {required bool isDirect}) {
      for (final slot in list) {
        for (var rank = slot.fromRank; rank <= slot.toRank && rank <= countries.length; rank++) {
          final country = countries[rank - 1];
          for (var i = 0; i < slot.clubs; i++) {
            final clubId = next(country, consumesHolder: isDirect && competition == CompetitionType.championsLeague);
            if (clubId != null) assign(clubId, competition, isDirect: isDirect, reason: reasonFor(country, clubId));
          }
        }
      }
    }

    int entries(String country) => assigned.where((id) => coefficients.clubCountry[id] == country).length;

    String? peek(String country) {
      final ranking = domesticRankings[country]!;
      for (var i = pointer[country] ?? 0; i < ranking.length; i++) {
        if (!assigned.contains(ranking[i])) return ranking[i];
      }
      return null;
    }

    String? fill() {
      for (var extra = 0; extra < 40; extra++) {
        String? best;
        for (final (i, country) in countries.indexed) {
          if (entries(country) >= maxEntries(i + 1) + extra) continue;
          final clubId = peek(country);
          if (clubId != null && (best == null || coefficients.club(clubId) > coefficients.club(best))) best = clubId;
        }
        if (best != null) {
          final country = coefficients.clubCountry[best]!;
          while (next(country, consumesHolder: false) != best) {}
          return best;
        }
      }
      return null;
    }

    var previousTies = 0;
    final overflow = <String>[];
    for (final competition in CompetitionType.values) {
      final access = UefaRules.accessLists[competition]!;
      slots(competition, access.direct, isDirect: true);
      if (competition == CompetitionType.championsLeague) {
        for (final country in performanceSpotCountries.take(UefaRules.europeanPerformanceSpots)) {
          if (!domesticRankings.containsKey(country)) continue;
          final clubId = next(country, consumesHolder: false);
          if (clubId != null) assign(clubId, competition, isDirect: true, reason: '${reasonFor(country, clubId)} (Avrupa performans kontenjanı)');
        }
      }
      for (final clubId in overflow) {
        qualifying[competition]!.add(clubId);
      }
      overflow.clear();
      slots(competition, access.qualifying, isDirect: false);

      final directList = direct[competition]!;
      var needed = CompetitionType.leaguePhaseClubs - directList.length - previousTies;
      while (needed < 0) {
        final weakest = coefficients.byClubCoefficient(directList.where((id) => !reasons[id]!.contains('şampiyonu'))).last;
        directList.remove(weakest);
        qualifying[competition]!.add(weakest);
        needed++;
      }
      final entrants = coefficients.byClubCoefficient(qualifying[competition]!);
      while (entrants.length < 2 * needed) {
        final clubId = fill();
        if (clubId == null) break;
        assigned.add(clubId);
        reasons[clubId] = reasonFor(coefficients.clubCountry[clubId]!, clubId);
        entrants.add(clubId);
      }
      final ordered = coefficients.byClubCoefficient(entrants);
      qualifying[competition] = ordered.take(2 * needed).toList();
      overflow.addAll(ordered.skip(2 * needed));
      previousTies = needed;
    }
    for (final clubId in overflow) {
      assigned.remove(clubId);
      reasons.remove(clubId);
    }
    return Qualification._(direct, qualifying, reasons);
  }

  static int maxEntries(int associationRank) => switch (associationRank) {
        <= 5 => 7,
        6 => 6,
        <= 15 => 5,
        _ => 4,
      };

  final Map<CompetitionType, List<String>> direct;
  final Map<CompetitionType, List<String>> qualifying;
  final Map<String, String> reasons;

  Set<String> get allClubs => {
        for (final c in CompetitionType.values) ...[...direct[c]!, ...qualifying[c]!]
      };
}
