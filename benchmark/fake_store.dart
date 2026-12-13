import 'package:localapex_app/services/subscription_service.dart';

/// The website's rupee prices, written the way a store writes them.
final fakeStore = FakeStore(StoreCatalog({
  for (final (tier, month, year, perMonth) in [('starter', 199, 1990, 165), ('growth', 399, 3990, 332), ('pro', 999, 9990, 832)])
    tier: StorePlan(
      monthly: StoreOffer(price: '₹${_comma(month)}', amount: month.toDouble()),
      yearly: StoreOffer(price: '₹${_comma(year)}', amount: year.toDouble(), perMonth: '₹$perMonth'),
    ),
}, {
  for (final (key, price) in [
    ('graphic_pack_10', 149), ('graphic_pack_30', 399), ('graphic_pack_100', 1199),
    ('video_pack_5', 499), ('video_pack_15', 1299), ('video_pack_50', 3999),
  ])
    key: StoreOffer(price: '₹${_comma(price)}', amount: price.toDouble()),
}));

String _comma(int n) => n < 1000 ? '$n' : '${n ~/ 1000},${'${n % 1000}'.padLeft(3, '0')}';
