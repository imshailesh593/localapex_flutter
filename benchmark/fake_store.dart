import 'package:localapex_app/services/subscription_service.dart';

/// The app's rupee prices (the website's are lower), written the way a store writes them.
final fakeStore = FakeStore(StoreCatalog({
  for (final (tier, month, year, perMonth) in [('starter', 279, 2799, 233), ('growth', 549, 5499, 458), ('pro', 1399, 13999, 1166)])
    tier: StorePlan(
      monthly: StoreOffer(price: '₹${_comma(month)}', amount: month.toDouble()),
      yearly: StoreOffer(price: '₹${_comma(year)}', amount: year.toDouble(), perMonth: '₹$perMonth'),
    ),
}, {
  for (final (key, price) in [
    ('graphic_pack_10', 209), ('graphic_pack_30', 549), ('graphic_pack_100', 1649),
    ('video_pack_5', 699), ('video_pack_15', 1799), ('video_pack_50', 5499),
  ])
    key: StoreOffer(price: '₹${_comma(price)}', amount: price.toDouble()),
}));

String _comma(int n) => n < 1000 ? '$n' : '${n ~/ 1000},${'${n % 1000}'.padLeft(3, '0')}';
