import 'dart:convert';
import 'dart:math';

import 'package:ffm_core/ffm_core.dart';
import 'package:test/test.dart';

import 'career_seasons_test.dart' show playSeason;
import 'support.dart';

String encode(Career career) => jsonEncode(career.toSave());

Career reload(Career career) => Career.restore(jsonDecode(encode(career)) as Map<String, dynamic>, random: Random(99));

void playWeeks(Career career, int matches) {
  for (var i = 0; i < matches; i++) {
    final match = career.nextUserMatch();
    if (match == null) return;
    career.completeUserMatch(career.quickPlay(match));
  }
  career.nextUserMatch();
}

void main() {
  test('mid-season save restores the same state and keeps playing', () {
    final career = Career(world: loadWorld(), userClubId: 'fenerbahce', random: Random(5));
    playWeeks(career, 30);
    final pending = career.pending!;
    final saved = encode(career);
    final restored = reload(career);
    expect(encode(restored), saved);
    final next = restored.nextUserMatch()!;
    expect(next.week, pending.week);
    expect(next.opponentId, pending.opponentId);
    expect(restored.league.table.row('fenerbahce').points, career.league.table.row('fenerbahce').points);
    expect(restored.europe.prizeMoney, career.europe.prizeMoney);
    playSeason(restored);
    final summary = restored.endSeason();
    expect(summary.position, greaterThan(0));
  });

  test('save between seasons keeps the review and starts the next season', () {
    final career = Career(world: loadWorld(), userClubId: 'kasimpasa', random: Random(8));
    playSeason(career);
    career.endSeason();
    final saved = encode(career);
    final restored = reload(career);
    expect(encode(restored), saved);
    expect(restored.lastSummary!.position, career.lastSummary!.position);
    expect(restored.phase, career.phase);
    if (restored.phase == CareerPhase.unemployed) restored.takeJob(restored.lastSummary!.jobOffers.first);
    restored.startNextSeason();
    playWeeks(restored, 5);
    expect(restored.userMatches, hasLength(5));
  });
}
