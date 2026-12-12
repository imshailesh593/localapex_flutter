import 'package:flutter_test/flutter_test.dart';

import 'package:localapex_app/utils/insights_math.dart';

void main() {
  Map<String, dynamic> metric(String name, int days, int Function(int day) value) => {
        'metric': name,
        'daily': [
          for (var i = 0; i < days; i++)
            {'date': DateTime(2026, 11, 1).add(Duration(days: i)).toIso8601String().split('T').first, 'value': value(i)}
        ],
      };

  test('views from phones and computers, Search and Maps, are added together', () {
    final bars = viewsBars([
      metric('BUSINESS_IMPRESSIONS_DESKTOP_SEARCH', 7, (_) => 0),
      metric('BUSINESS_IMPRESSIONS_MOBILE_SEARCH', 7, (_) => 10),
      metric('BUSINESS_IMPRESSIONS_MOBILE_MAPS', 7, (_) => 5),
      metric('CALL_CLICKS', 7, (_) => 100),
    ], periodDays: 7);
    expect(bars.map((b) => b.views), List.filled(7, 15));
  });

  test('a month is drawn as whole weeks, each the sum of its days', () {
    final bars = viewsBars([metric('BUSINESS_IMPRESSIONS_MOBILE_MAPS', 30, (_) => 3)], periodDays: 30);
    expect(bars.length, 4);
    expect(bars.map((b) => b.views).toSet(), {21});
    expect(bars.last.to, DateTime(2026, 11, 30));
  });

  test('days Google has not counted yet do not look like a drop', () {
    final bars = viewsBars([metric('BUSINESS_IMPRESSIONS_MOBILE_MAPS', 30, (d) => d < 26 ? 4 : 0)], periodDays: 30);
    expect(bars.last.views, 28);
    expect(bars.last.to, DateTime(2026, 11, 26));
  });

  test('a business with no views has no bars, not a division by zero', () {
    expect(viewsBars([], periodDays: 30), isEmpty);
    expect(viewsBars([metric('BUSINESS_IMPRESSIONS_MOBILE_MAPS', 30, (_) => 0)], periodDays: 30), isEmpty);
    expect(shares(0, 0), isNull);
  });

  test('shares always add up to 100 and match their numbers', () {
    expect(shares(1906, 1506), (56, 44));
    expect(shares(5, 0), (100, 0));
    expect(shares(0, 5), (0, 100));
  });
}
