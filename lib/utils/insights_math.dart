/// Turns the server's per-metric daily rows into what the Insights chart shows.
library;

import 'wire.dart';

/// One bar: the days it covers and the views in them.
class ViewsBar {
  final DateTime from, to;
  final int views;
  const ViewsBar(this.from, this.to, this.views);
}

/// Google reports views as four separate figures: Search and Maps, each on
/// phones and on computers. The chart used to draw only one of them, so a shop
/// found mostly on phones saw an empty chart under a large total.
Map<DateTime, int> dailyViews(List<dynamic> metrics) {
  final days = <DateTime, int>{};
  for (final m in metrics) {
    if (m is! Map || !'${m['metric']}'.startsWith('BUSINESS_IMPRESSIONS')) continue;
    for (final d in (m['daily'] as List? ?? const [])) {
      final date = DateTime.tryParse('${(d as Map)['date']}');
      if (date != null) days[date] = (days[date] ?? 0) + asInt(d['value']);
    }
  }
  return days;
}

/// A bar a day for a week, or a bar a week for anything longer.
///
/// Google is a few days behind, and sends zeros for days it has not counted
/// yet. Those are left off the end, so the chart never finishes on a drop that
/// did not happen. Weeks are counted back from the last reported day, and a
/// part week at the start is left out, so every bar covers the same time.
List<ViewsBar> viewsBars(List<dynamic> metrics, {required int periodDays}) {
  final days = dailyViews(metrics).entries.toList()..sort((a, b) => a.key.compareTo(b.key));
  while (days.isNotEmpty && days.last.value == 0) {
    days.removeLast();
  }
  if (days.isEmpty) return const [];
  if (periodDays <= 7) return [for (final d in days) ViewsBar(d.key, d.key, d.value)];

  final bars = <ViewsBar>[];
  for (var end = days.length; end >= 7; end -= 7) {
    final week = days.sublist(end - 7, end);
    bars.insert(0, ViewsBar(week.first.key, week.last.key, week.fold(0, (sum, d) => sum + d.value)));
  }
  return bars.isEmpty ? [for (final d in days) ViewsBar(d.key, d.key, d.value)] : bars;
}

/// Shares of a whole that always add up to 100, or null when there is nothing to share.
(int, int)? shares(int a, int b) {
  if (a + b <= 0) return null;
  final first = (a / (a + b) * 100).round();
  return (first, 100 - first);
}
