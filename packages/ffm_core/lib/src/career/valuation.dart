import 'dart:math';

abstract final class Valuation {
  static double _logValue(double rating, int age) =>
      4.53 + 0.764 * rating - 0.093 * (age - 27) - 0.11 * max(age - 29, 0) - 0.0155 * max(23 - age, 0);

  static double _logWage(double rating, int age) =>
      2.06 + 0.503 * rating - 0.079 * (age - 27) + 0.029 * max(age - 29, 0);

  static const _softCap = 120000000;

  static num _compress(num value) => value <= _softCap ? value : _softCap + (value - _softCap) * 0.5;

  static num _expand(num value) => value <= _softCap ? value : _softCap + (value - _softCap) * 2;

  static int marketValue(double rating, int age) => roundMoney(_compress(exp(_logValue(rating, age))));

  static int wage(double rating, int age) => roundWage(exp(_logWage(rating, age)));

  static int revalue(int current,
      {required double oldRating, required int oldAge, required double newRating, required int newAge}) {
    final ratio = exp(_logValue(newRating, newAge) - _logValue(oldRating, oldAge));
    return roundMoney(_compress(_expand(max(current, 10000)) * ratio));
  }

  static int roundMoney(num amount) {
    final step = amount < 100000
        ? 5000
        : amount < 1000000
            ? 25000
            : amount < 10000000
                ? 100000
                : 500000;
    return max(step, (amount / step).round() * step);
  }

  static int roundWage(num amount) => max(500, (amount / 500).round() * 500);
}
