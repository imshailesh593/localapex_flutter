import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:localapex_app/services/api_service.dart';

/// Cloudflare answers 52x when it cannot reach the server. The app resends
/// only when that cannot repeat work the server already did.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  /// Runs [call] against a fake server that answers with [codes] in turn
  /// (then 200), and returns how many requests reached it.
  Future<(int, Object?)> run(List<int> codes, Future<Object?> Function() call) async {
    var hits = 0;
    final client = MockClient((req) async {
      final code = hits < codes.length ? codes[hits] : 200;
      hits++;
      return http.Response(code == 200 ? '{"ok":true}' : 'cloudflare', code);
    });
    Object? result;
    try {
      result = await http.runWithClient(call, () => client);
    } catch (e) {
      result = e;
    }
    return (hits, result);
  }

  test('a payment call that hit a 525 is resent and goes through', () async {
    final (hits, result) = await run([525, 525], () => ApiService.post('/billing/store/sync', {}));
    expect(hits, 3);
    expect(result, {'ok': true});
  });

  test('it gives up after three tries and shows the error', () async {
    final (hits, result) = await run([525, 525, 525, 525], () => ApiService.post('/billing/store/sync', {}));
    expect(hits, 3);
    expect(result, isA<ApiException>());
  });

  test('a write that may have reached the server (524) is not repeated', () async {
    final (hits, result) = await run([524], () => ApiService.post('/billing/verify-payment', {}));
    expect(hits, 1);
    expect(result, isA<ApiException>());
  });

  test('a read is retried on 524 too', () async {
    final (hits, result) = await run([524, 502], () => ApiService.get('/billing/plans'));
    expect(hits, 3);
    expect(result, {'ok': true});
  });

  test('sign-in is retried on 525', () async {
    final (hits, _) = await run([525], () => ApiService.firebaseLogin('token'));
    expect(hits, 2);
  });

  test('a real server error is not retried', () async {
    final (hits, result) = await run([500], () => ApiService.post('/billing/store/sync', {}));
    expect(hits, 1);
    expect(result, isA<ApiException>());
  });
}
