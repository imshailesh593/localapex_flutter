import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

// Override for local dev: flutter run --dart-define=BASE_URL=http://10.0.2.2:8000/api/v1
const _baseUrl = String.fromEnvironment('BASE_URL', defaultValue: 'https://localapex.mavericinfotech.in/api/v1');

class ApiService {
  static final _storage = const FlutterSecureStorage();
  static String? _token;

  // ── Auth ───────────────────────────────────────────────────────────────────

  static Future<void> saveToken(String token) async {
    _token = token;
    await _storage.write(key: 'token', value: token);
  }

  static Future<String?> loadToken() async {
    _token ??= await _storage.read(key: 'token');
    return _token;
  }

  static Future<void> clearToken() async {
    _token = null;
    await _storage.delete(key: 'token');
    await _storage.delete(key: 'user');
  }

  static Future<void> saveUser(Map<String, dynamic> user) async {
    await _storage.write(key: 'user', value: jsonEncode(user));
  }

  static Future<Map<String, dynamic>?> loadUser() async {
    final s = await _storage.read(key: 'user');
    return s != null ? jsonDecode(s) as Map<String, dynamic> : null;
  }

  // ── HTTP helpers ───────────────────────────────────────────────────────────

  static Map<String, String> _headers({bool auth = true}) {
    final h = {'Content-Type': 'application/json'};
    if (auth && _token != null) h['Authorization'] = 'Bearer $_token';
    return h;
  }

  static Future<Map<String, dynamic>> _decode(http.Response r) async {
    final body = jsonDecode(r.body);
    if (r.statusCode >= 400) {
      final msg = (body is Map) ? (body['message'] ?? body['error'] ?? 'Error ${r.statusCode}') : 'Error ${r.statusCode}';
      throw ApiException(msg.toString(), r.statusCode);
    }
    if (body is List) return {'data': body};
    return body as Map<String, dynamic>;
  }

  static Future<Map<String, dynamic>> get(String path) async {
    await loadToken();
    final r = await http.get(Uri.parse('$_baseUrl$path'), headers: _headers());
    return _decode(r);
  }

  static Future<Map<String, dynamic>> post(String path, [Map<String, dynamic>? body]) async {
    await loadToken();
    final r = await http.post(Uri.parse('$_baseUrl$path'), headers: _headers(), body: body != null ? jsonEncode(body) : null);
    return _decode(r);
  }

  static Future<Map<String, dynamic>> patch(String path, Map<String, dynamic> body) async {
    await loadToken();
    final r = await http.patch(Uri.parse('$_baseUrl$path'), headers: _headers(), body: jsonEncode(body));
    return _decode(r);
  }

  static Future<void> delete(String path) async {
    await loadToken();
    await http.delete(Uri.parse('$_baseUrl$path'), headers: _headers());
  }

  // ── Auth endpoints ─────────────────────────────────────────────────────────

  static Future<Map<String, dynamic>> login(String email, String password) async {
    final r = await http.post(
      Uri.parse('$_baseUrl/auth/login'),
      headers: _headers(auth: false),
      body: jsonEncode({'email': email, 'password': password}),
    );
    return _decode(r);
  }

  static Future<Map<String, dynamic>> register(String name, String email, String password) async {
    final r = await http.post(
      Uri.parse('$_baseUrl/auth/register'),
      headers: _headers(auth: false),
      body: jsonEncode({'name': name, 'email': email, 'password': password}),
    );
    return _decode(r);
  }

  // ── Tenant / Profile ───────────────────────────────────────────────────────

  static Future<Map<String, dynamic>> getTenant() => get('/tenant/me');
  static Future<Map<String, dynamic>> updateTenant(Map<String, dynamic> data) => patch('/tenant/me', data);

  // ── Locations ──────────────────────────────────────────────────────────────

  static Future<List<dynamic>> getLocations() async {
    final r = await get('/locations');
    return r['data'] as List? ?? [];
  }

  static Future<Map<String, dynamic>> createLocation(Map<String, dynamic> data) => post('/locations', data);

  // ── Reviews ────────────────────────────────────────────────────────────────

  static Future<Map<String, dynamic>> getReviewStats() => get('/reviews/stats');
  static Future<List<dynamic>> getReviews({String? sentiment, String? status, int page = 1}) async {
    final q = <String>[];
    if (sentiment != null) q.add('sentiment=$sentiment');
    if (status != null) q.add('status=$status');
    q.add('page=$page');
    final r = await get('/reviews?${q.join('&')}');
    return r['data'] as List? ?? [];
  }

  static Future<Map<String, dynamic>> getReviewTrend({int days = 30}) => get('/reviews/trend?days=$days');
  static Future<Map<String, dynamic>> getSentimentSummary() => get('/reviews/sentiment-summary');
  static Future<Map<String, dynamic>> generateReply(String reviewId) => post('/reviews/$reviewId/ai-reply');
  static Future<Map<String, dynamic>> sendReply(String reviewId, String body) =>
      post('/reviews/$reviewId/reply', {'body': body});

  // ── GBP (requires Google API approval) ────────────────────────────────────

  static Future<String?> getGmbConnectUrl() async {
    try {
      final r = await get('/gmb/connect');
      return r['connect_url'] as String?;
    } catch (_) {
      return null;
    }
  }

  static Future<Map<String, dynamic>> syncGbpReviews(String locationId) =>
      post('/gbp/locations/$locationId/reviews/sync');

  static Future<List<dynamic>> getGbpReviews(String locationId) async {
    final r = await get('/gbp/locations/$locationId/reviews');
    return r['data'] as List? ?? [];
  }

  static Future<Map<String, dynamic>> getGbpInsights(String locationId, {int days = 90}) =>
      get('/gbp/locations/$locationId/insights?days=$days');

  static Future<Map<String, dynamic>> getSeoAudit(String locationId) =>
      get('/gbp/locations/$locationId/profile');

  // ── Competitors ────────────────────────────────────────────────────────────

  static Future<List<dynamic>> getCompetitors() async {
    final r = await get('/competitors');
    return r['data'] as List? ?? [];
  }

  // ── Citations ──────────────────────────────────────────────────────────────

  static Future<Map<String, dynamic>> getCitationSummary() => get('/citations/summary');

  // ── Reports ────────────────────────────────────────────────────────────────

  static Future<Map<String, dynamic>> getOverviewReport() => get('/insights/summary');

  // ── Campaigns ─────────────────────────────────────────────────────────────

  static Future<List<dynamic>> getCampaigns() async {
    final r = await get('/campaigns');
    return r['data'] as List? ?? [];
  }

  // ── Notifications ──────────────────────────────────────────────────────────

  static Future<List<dynamic>> getNotifications() async {
    final r = await get('/notifications');
    return r['data'] as List? ?? [];
  }

  static Future<void> markAllRead() => post('/notifications/mark-all-read');

  // ── Billing ────────────────────────────────────────────────────────────────

  static Future<List<dynamic>> getPlans() async {
    final r = await get('/billing/plans');
    return r['data'] as List? ?? [];
  }

  // ── Invoices / purchases ───────────────────────────────────────────────────

  static Future<List<dynamic>> getInvoices() async {
    final r = await get('/invoices');
    return r['data'] as List? ?? [];
  }

  static Future<Map<String, dynamic>> getInvoice(String id) => get('/invoices/$id');

  static Future<Map<String, dynamic>> resendInvoice(String id) =>
      post('/invoices/$id/resend');

  /// Absolute URL of the rendered invoice, for in-app WebView or share sheet.
  static String invoiceViewUrl(String id) => '$_baseUrl/invoices/$id/view';

  // ── Support tickets / disputes ─────────────────────────────────────────────

  static Future<List<dynamic>> getTickets() async {
    final r = await get('/support/tickets');
    return r['data'] as List? ?? [];
  }

  static Future<Map<String, dynamic>> getTicket(String id) => get('/support/tickets/$id');

  static Future<Map<String, dynamic>> createTicket({
    required String subject,
    required String message,
    String? type,
    String? invoiceId,
    String? priority,
  }) =>
      post('/support/tickets', {
        'subject': subject,
        'message': message,
        if (type != null) 'type': type,
        if (invoiceId != null) 'invoice_id': invoiceId,
        if (priority != null) 'priority': priority,
      });

  static Future<Map<String, dynamic>> replyToTicket(String id, String message) =>
      post('/support/tickets/$id/reply', {'message': message});

  static Future<Map<String, dynamic>> closeTicket(String id) =>
      post('/support/tickets/$id/close');
}

class ApiException implements Exception {
  final String message;
  final int statusCode;
  const ApiException(this.message, this.statusCode);

  bool get isUnauthorized => statusCode == 401;

  @override
  String toString() => message;
}
