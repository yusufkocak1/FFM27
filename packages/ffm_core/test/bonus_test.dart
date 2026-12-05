import 'dart:convert';
import 'dart:math';

import 'package:ffm_core/ffm_core.dart';
import 'package:test/test.dart';

import 'support.dart';

void main() {
  test('the budget bonus raises transfer and wage budgets by 25% only when enabled', () {
    final plain = Career(world: loadWorld(), userClubId: 'kasimpasa', random: Random(3));
    final boosted = Career(world: loadWorld(), userClubId: 'kasimpasa', random: Random(3), budgetBonus: true);
    expect(boosted.finances.balance, closeTo(plain.finances.balance * 1.25, 1));
    expect(boosted.market.wageCeiling(), closeTo(plain.market.wageCeiling() * 1.25, 1));
    final restored = Career.restore(jsonDecode(jsonEncode(boosted.toSave())) as Map<String, dynamic>);
    expect(restored.budgetBonus, isTrue);
    expect(restored.market.wageCeiling(), boosted.market.wageCeiling());
    final plainRestored = Career.restore(jsonDecode(jsonEncode(plain.toSave())) as Map<String, dynamic>);
    expect(plainRestored.budgetBonus, isFalse);
  });
}
