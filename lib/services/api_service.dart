import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

// Override for local dev: flutter run --dart-define=BASE_URL=http://10.0.2.2:8000/api/v1
const _baseUrl = String.fromEnvironment('BASE_URL', defaultValue: 'https://localapex.online/api/v1');

class ApiService {
  static final _storage = const FlutterSecureStorage();

  /// No request may hang forever. Without this a stalled connection leaves the
  /// caller awaiting a future that never completes, which shows up as a button
  /// stuck on its loading state with nothing in the logs.
  static const _timeout = Duration(seconds: 25);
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

  /// Called when the server rejects our token.
  ///
  /// Tokens last an hour. Nothing acted on a 401, so once one expired every
  /// screen failed in its own way - the dashboard silently kept showing stale
  /// numbers, and GBP connect reported "Could not retrieve connect URL" - and
  /// none of them said the session had ended. AuthProvider registers here and
  /// signs the user out, so an expired session looks like an expired session.
  static void Function()? onUnauthorized;

  // isAuthEndpoint distinguishes "this 401 came from login/firebaseLogin
  // itself" (wrong credentials - there was never a session to expire, so the
  // backend's real message belongs on screen) from "this 401 came from any
  // other authenticated call" (a token that genuinely did expire, where the
  // generic message is correct). Only login()/firebaseLogin() pass true.
  static Future<Map<String, dynamic>> _decode(http.Response r, {bool isAuthEndpoint = false}) async {
    // A 204, or any 2xx with a body of literal `null`, decodes to Dart null -
    // `null as Map<String, dynamic>` throws, so a genuinely successful call
    // with nothing to return (change-password included) would otherwise
    // surface to the caller as a crash instead of the success it actually
    // was. Gated on status now - a fatal error before Laravel even
    // bootstraps (a stale path in the PHP bridge file, once for real) skips
    // its own error rendering entirely and produces a genuinely empty 500,
    // which this used to read as "success, nothing to return" and hand the
    // caller a bare {} - a login that silently never returned an access
    // token, crashing one layer further in with a much less useful error.
    if (r.statusCode < 400 && (r.body.isEmpty || r.body == 'null')) return {};

    // A body that isn't JSON at all - empty (server never got far enough to
    // render one) or a proxy's own error page (Cloudflare's plain-text
    // "error code: 502" among them) in front of a request that never reached
    // Laravel. jsonDecode throws FormatException for both, which used to
    // reach the caller as a raw parse error ("FormatException: Unexpected
    // character...") instead of a message that says anything useful.
    dynamic body;
    try {
      body = r.body.isEmpty
          ? null
          : r.bodyBytes.length > 50 * 1024
              ? await compute(jsonDecode, r.body)
              : jsonDecode(r.body);
      if (body == null) throw const FormatException('empty body on an error response');
    } catch (_) {
      throw ApiException(
        r.statusCode >= 500
            ? 'The server had a problem. Try again in a moment.'
            : 'Something went wrong (${r.statusCode}). Try again.',
        r.statusCode,
      );
    }
    if (r.statusCode >= 400) {
      // 'detail' first: every handwritten error response in this API uses
      // that key ("Your plan covers 1 location...", "already set and cannot
      // be swapped..."), and this was checking 'message'/'error' instead -
      // neither of which those responses ever set - so every failure in the
      // app surfaced as a bare "Error 422" no matter how specific the backend
      // had actually been. 'message' stays as a fallback for Laravel's own
      // validation-exception shape, which does use that key.
      final msg = (body is Map)
          ? (body['detail'] ?? body['message'] ?? body['error'] ?? 'Error ${r.statusCode}')
          : 'Error ${r.statusCode}';
      if (r.statusCode == 401) {
        if (isAuthEndpoint) throw ApiException(msg.toString(), 401);
        onUnauthorized?.call();
        throw ApiException('Your session has expired. Please sign in again.', 401);
      }
      throw ApiException(msg.toString(), r.statusCode);
    }
    if (body is List) return {'data': body};
    return body as Map<String, dynamic>;
  }

  /// Cloudflare answers for the server when it cannot reach it. These codes
  /// mean the request never got to the server, so sending it again is safe
  /// for any call, payments included: 521 refused, 522 timed out connecting,
  /// 523 unreachable, 525 secure handshake failed, 526 bad certificate.
  static const _neverArrived = {521, 522, 523, 525, 526};

  /// Also retried for reads, which change nothing: here the server may have
  /// got the request, so a write is not repeated.
  static const _transientForReads = {502, 503, 504, 520, 524};

  /// Sends once, then up to twice more after 1 s and 3 s while Cloudflare
  /// reports the server unreachable. A few seconds of retry turns a passing
  /// blip at the host into nothing the customer ever sees.
  static Future<http.Response> _send(Future<http.Response> Function() request, {bool read = false}) async {
    const waits = [Duration(seconds: 1), Duration(seconds: 3)];
    for (var attempt = 0;; attempt++) {
      final r = await request();
      final retryable = _neverArrived.contains(r.statusCode) ||
          (read && _transientForReads.contains(r.statusCode));
      if (!retryable || attempt >= waits.length) return r;
      await Future.delayed(waits[attempt]);
    }
  }

  static Future<Map<String, dynamic>> get(String path) async {
    await loadToken();
    final r = await _send(() => http.get(Uri.parse('$_baseUrl$path'), headers: _headers()).timeout(_timeout), read: true);
    return _decode(r);
  }

  static Future<Map<String, dynamic>> post(String path, [Map<String, dynamic>? body, Duration timeout = _timeout]) async {
    await loadToken();
    final r = await _send(() => http.post(Uri.parse('$_baseUrl$path'), headers: _headers(), body: body != null ? jsonEncode(body) : null).timeout(timeout));
    return _decode(r);
  }

  static Future<Map<String, dynamic>> patch(String path, Map<String, dynamic> body) async {
    await loadToken();
    final r = await _send(() => http.patch(Uri.parse('$_baseUrl$path'), headers: _headers(), body: jsonEncode(body)).timeout(_timeout));
    return _decode(r);
  }

  static Future<Map<String, dynamic>> put(String path, Map<String, dynamic> body) async {
    await loadToken();
    final r = await _send(() => http.put(Uri.parse('$_baseUrl$path'), headers: _headers(), body: jsonEncode(body)).timeout(_timeout));
    return _decode(r);
  }

  static Future<void> delete(String path) async {
    await loadToken();
    await _send(() => http.delete(Uri.parse('$_baseUrl$path'), headers: _headers()).timeout(_timeout));
  }

  // ── Auth endpoints ─────────────────────────────────────────────────────────

  static Future<Map<String, dynamic>> login(String email, String password) async {
    final r = await _send(() => http.post(
      Uri.parse('$_baseUrl/auth/login'),
      headers: _headers(auth: false),
      body: jsonEncode({'email': email, 'password': password}),
    ).timeout(_timeout));
    return _decode(r, isAuthEndpoint: true);
  }

  static Future<Map<String, dynamic>> register(
    String name, String email, String password, {
    Map<String, dynamic>? installReferrer,
  }) async {
    final r = await _send(() => http.post(
      Uri.parse('$_baseUrl/auth/register'),
      headers: _headers(auth: false),
      body: jsonEncode({
        'name': name, 'email': email, 'password': password,
        ...?installReferrer,
      }),
    ).timeout(_timeout));
    return _decode(r);
  }

  /// Errors propagate so the caller can show the real reason - wrong current
  /// password is a 401 with its own detail text, distinct from a network
  /// failure, and collapsing both to "could not change password" would send
  /// someone re-typing a password that was never the problem.
  static Future<void> changePassword(String current, String next) async {
    await post('/auth/change-password', {'current_password': current, 'new_password': next});
  }

  /// Swaps a Firebase ID token for a LocalApex JWT. The backend creates the
  /// tenant and user on first sight, so this covers signup as well as sign-in.
  static Future<Map<String, dynamic>> firebaseLogin(String idToken) async {
    final r = await _send(() => http.post(
      Uri.parse('$_baseUrl/auth/firebase-login'),
      headers: _headers(auth: false),
      body: jsonEncode({'id_token': idToken}),
    ).timeout(_timeout));
    return _decode(r, isAuthEndpoint: true);
  }

  static Future<void> saveFcmToken(String token) => post('/auth/fcm-token', {'token': token});

  // ── Tenant / Profile ───────────────────────────────────────────────────────

  static Future<Map<String, dynamic>> getTenant() => get('/tenant/me');
  static Future<Map<String, dynamic>> updateTenant(Map<String, dynamic> data) => patch('/tenant/me', data);

  // ── Locations ──────────────────────────────────────────────────────────────

  static Future<List<dynamic>> getLocations() async {
    final r = await get('/locations');
    return r['data'] as List? ?? [];
  }

  static Future<Map<String, dynamic>> createLocation(Map<String, dynamic> data) => post('/locations', data);

  /// Every location with its visibility figures attached: local rank, review
  /// counts, response rate, and Google's views/searches/directions.
  ///
  /// The app had no way to show a local rank at all - the only per-listing
  /// numbers it fetched were insights and keywords, so the one question an
  /// owner asks first, "where do I come up", had no answer on mobile.
  ///
  /// Returns an empty list rather than throwing, so a build running against an
  /// API without this route degrades to the old dashboard instead of failing.
  static Future<List<dynamic>> getLocationsOverview() async {
    try {
      final r = await get('/locations/overview');
      return r['data'] as List? ?? [];
    } catch (_) {
      return [];
    }
  }

  // ── Reviews ────────────────────────────────────────────────────────────────

  /// Rating and totals averaged across every business the account owns
  /// unless [locationId] is given - a 4.9 next to a 3.1 for two different
  /// shops means nothing blended together.
  static Future<Map<String, dynamic>> getReviewStats({String? locationId}) =>
      get('/reviews/stats${locationId != null ? '?location_id=$locationId' : ''}');

  /// How many locations the plan covers, and how many are in use. Returns null
  /// rather than throwing, so an older API that lacks the route does not take
  /// the whole dashboard down with it.
  /// The free look at one business for an account with no plan.
  static Future<Map<String, dynamic>> getPreview({String? locationId}) =>
      get(locationId == null ? '/preview' : '/preview?location_id=${Uri.encodeQueryComponent(locationId)}');

  static Future<Map<String, dynamic>?> getLocationAllowance() async {
    try {
      return await get('/locations/allowance');
    } catch (_) {
      return null;
    }
  }

  static Future<Map<String, dynamic>> setManagedLocations(List<String> ids) =>
      put('/locations/managed', {'ids': ids});
  static Future<List<dynamic>> getReviews({
    String? sentiment,
    String? status,
    String? locationId,
    int page = 1,
    int perPage = 20,
  }) async {
    final q = <String>['per_page=$perPage'];
    if (sentiment != null) q.add('sentiment=$sentiment');
    if (status != null) q.add('status=$status');
    if (locationId != null) q.add('location_id=$locationId');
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

  /// app=1 tells the callback to return to localapex://gmb rather than the
  /// website, which the browser has no session for.
  /// Errors deliberately propagate.
  ///
  /// This used to swallow every failure and return null, so the screen could
  /// only ever say "Could not retrieve connect URL" - which is true of an
  /// expired session, a 503 from missing Google credentials, and a dead network
  /// alike, and tells nobody which. The caller shows what actually happened.
  static Future<String?> getGmbConnectUrl() async {
    final r = await get('/gmb/connect?app=1');
    return r['connect_url'] as String?;
  }

  static Future<Map<String, dynamic>> syncGbpReviews(String locationId) =>
      post('/gbp/locations/$locationId/reviews/sync');

  static Future<List<dynamic>> getGbpReviews(String locationId) async {
    final r = await get('/gbp/locations/$locationId/reviews');
    return r['data'] as List? ?? [];
  }

  /// What people typed to find this business, split into those who already
  /// knew the name and those who did not.
  static Future<Map<String, dynamic>?> getSearchKeywords(String locationId) async {
    try {
      return await get('/gbp/locations/$locationId/keywords');
    } catch (_) {
      // A business with no keyword data yet is normal, and must not take the
      // dashboard down with it.
      return null;
    }
  }

  static Future<Map<String, dynamic>> getGbpInsights(String locationId, {int days = 90}) =>
      get('/gbp/locations/$locationId/insights?days=$days');

  static Future<Map<String, dynamic>> getSeoAudit(String locationId) =>
      get('/gbp/locations/$locationId/seo-audit');

  static Future<Map<String, dynamic>> emailSeoAudit(String locationId, {String? email}) =>
      post('/gbp/locations/$locationId/seo-audit/email', {if (email != null) 'email': email});

  // ── Competitors ────────────────────────────────────────────────────────────

  /// Competitors for one business, or every competitor on the account when
  /// [locationId] is left out.
  ///
  /// A competing dentist three towns over from a business that only has one
  /// location is not a competitor at all - "who is nearby" only means
  /// anything relative to a specific address, so a leaderboard that never
  /// passed this scored every business the account owns against a leaderboard
  /// built for whichever one happened to import first.
  static Future<List<dynamic>> getCompetitors({String? locationId}) async {
    final q = locationId != null ? '?location_id=$locationId' : '';
    final r = await get('/competitors$q');
    return r['data'] as List? ?? [];
  }

  /// Nearby businesses in the same category, from Google Places.
  ///
  /// Errors propagate: this call depends on the server's Places key, and a
  /// swallowed failure here would look identical to "you have no competitors",
  /// which is a very different thing to tell someone.
  static Future<List<dynamic>> discoverCompetitors(String locationId) async {
    final r = await get('/competitors/discover?location_id=$locationId');
    return r['data'] as List? ?? [];
  }

  static Future<Map<String, dynamic>> bulkAddCompetitors(
    String locationId,
    List<Map<String, dynamic>> competitors,
  ) =>
      post('/competitors/bulk-add', {
        'location_id': locationId,
        'competitors': competitors,
      });

  static Future<void> deleteCompetitor(String id) => delete('/competitors/$id');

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

  static Future<void> markNotificationRead(String id) => patch('/notifications/$id/read', {});

  // ── Billing ────────────────────────────────────────────────────────────────

  /// The plan ladder as the `plans` table defines it.
  ///
  /// This used to read /billing/plans, which returns a map keyed by plan_key
  /// for the Razorpay checkout, not a list - so the cast produced an empty
  /// list every time. Nothing called it, and the plan screen carried its own
  /// hardcoded copy of the prices instead, which had drifted a full repricing
  /// out of date. /billing/all-plans is the same source the website reads.
  static Future<List<dynamic>> getAllPlans() async {
    final r = await get('/billing/all-plans');
    return r['data'] as List? ?? [];
  }

  /// What the tenant is using against what the plan allows.
  static Future<Map<String, dynamic>?> getBillingUsage() async {
    try {
      return await get('/billing/usage');
    } catch (_) {
      return null;
    }
  }

  static Future<Map<String, dynamic>> getVideoAddons() =>
      get('/billing/video-addons');

  static Future<Map<String, dynamic>> getGraphicPacks() => get('/billing/graphic-packs');

  /// Has the backend re-read this tenant's App Store / Google Play
  /// subscription from RevenueCat and set the plan from it. Called right after
  /// a purchase or restore, so the plan unlocks without waiting for the
  /// webhook.
  static Future<Map<String, dynamic>> syncStoreSubscription() =>
      post('/billing/store/sync');

  // ── Account deletion ───────────────────────────────────────────────────────

  /// What deleting this account would do: whether it takes the whole business
  /// with it, and whether a store subscription needs cancelling separately.
  static Future<Map<String, dynamic>> getAccountDeletionPreview() =>
      get('/auth/account/deletion-preview');

  /// Unlike [delete], this reads the response: a deletion that did not happen
  /// must not look like one that did.
  static Future<Map<String, dynamic>> deleteAccount() async {
    await loadToken();
    final r = await http
        .delete(
          Uri.parse('$_baseUrl/auth/account'),
          headers: _headers(),
          body: jsonEncode({'confirm': 'DELETE'}),
        )
        .timeout(_timeout);
    return _decode(r);
  }

  // ── Rank tracking ──────────────────────────────────────────────────────────

  /// Every keyword the account tracks, each with its latest check.
  static Future<List<dynamic>> getRankTrackers() async => (await get('/rank-tracker'))['data'] as List? ?? [];

  /// Newest first, up to 30 checks.
  static Future<List<dynamic>> getRankHistory(String trackerId) async =>
      (await get('/rank-tracker/$trackerId/history'))['data'] as List? ?? [];

  static Future<Map<String, dynamic>> addRankTracker(String locationId, String keyword) =>
      post('/rank-tracker', {'location_id': locationId, 'keyword': keyword});

  /// Counts against the plan's monthly checks; the weekly ones do not.
  static Future<Map<String, dynamic>> checkRank(String trackerId) => post('/rank-tracker/$trackerId/check');

  static Future<void> deleteRankTracker(String trackerId) => delete('/rank-tracker/$trackerId');

  // ── Business details printed on graphics ───────────────────────────────────

  static Future<Map<String, dynamic>> _profile(Future<Map<String, dynamic>> request) async =>
      Map<String, dynamic>.from((await request)['profile'] as Map);

  static Future<Map<String, dynamic>> getBusinessProfile(String locationId) =>
      _profile(get('/creatives/business/$locationId'));

  static Future<Map<String, dynamic>> saveBusinessProfile(String locationId, Map<String, dynamic> data) =>
      _profile(put('/creatives/business/$locationId', data));

  /// `profile`, and `found`: what the Google listing had.
  static Future<Map<String, dynamic>> importBusinessProfile(String locationId) =>
      post('/creatives/business/$locationId/import');

  static Future<Map<String, dynamic>> uploadBusinessLogo(String locationId, Uint8List bytes, String fileName) async {
    await loadToken();
    final request = http.MultipartRequest('POST', Uri.parse('$_baseUrl/creatives/business/$locationId/logo'))
      ..headers.addAll({'Accept': 'application/json', if (_token != null) 'Authorization': 'Bearer $_token'})
      ..files.add(http.MultipartFile.fromBytes('logo', bytes, filename: fileName));
    final sent = await request.send().timeout(const Duration(seconds: 60));
    return _profile(_decode(await http.Response.fromStream(sent)));
  }

  static Future<Map<String, dynamic>> deleteBusinessLogo(String locationId) async {
    await delete('/creatives/business/$locationId/logo');
    return getBusinessProfile(locationId);
  }

  // ── Creative Studio ────────────────────────────────────────────────────────

  static Future<Map<String, dynamic>> getCreatives({String? type, String? locationId}) {
    final params = <String, String>{};
    if (type != null && type.isNotEmpty) params['type'] = type;
    if (locationId != null && locationId.isNotEmpty) params['location_id'] = locationId;
    final qs = params.isEmpty ? '' : '?${Uri(queryParameters: params).query}';
    return get('/creatives$qs');
  }

  static Future<Map<String, dynamic>> getCreativeSuggestions({String? locationId}) {
    final qs = (locationId != null && locationId.isNotEmpty) ? '?location_id=$locationId' : '';
    return get('/creatives/suggestions$qs');
  }

  static Future<Map<String, dynamic>> saveCreativeContext(Map<String, dynamic> body) =>
      patch('/creatives/context', body);

  static Future<Map<String, dynamic>> generateGraphic(Map<String, dynamic> body) =>
      post('/creatives/graphics', body, const Duration(seconds: 120));

  static Future<Map<String, dynamic>> generateVideoScript(Map<String, dynamic> body) =>
      post('/creatives/video-scripts', body);

  static Future<Map<String, dynamic>> requestVideoGeneration(Map<String, dynamic> body) =>
      post('/creatives/videos', body);

  static Future<void> deleteCreative(String id) =>
      delete('/creatives/$id');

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

  // ── Review requests (WhatsApp) ─────────────────────────────────────────────

  /// Queue for one location: the contacts, the rendered message and the wa.me
  /// link for each. WhatsApp has no send API, so the owner taps send.
  // ── Saved contacts ─────────────────────────────────────────────────────────

  /// The tenant's saved contact book, so asking for reviews stops meaning
  /// retyping every customer's number.
  static Future<List<dynamic>> getContacts({String? q}) async {
    final r = await get('/contacts${q != null && q.isNotEmpty ? '?q=${Uri.encodeQueryComponent(q)}' : ''}');
    return r['data'] as List? ?? [];
  }

  /// Saves contacts. `source` records that these came from the phone's own
  /// address book rather than being typed in.
  static Future<Map<String, dynamic>> saveContacts(
    List<Map<String, String>> contacts, {
    String source = 'manual',
  }) =>
      post('/contacts', {'contacts': contacts, 'source': source});

  static Future<void> deleteContact(String id) => delete('/contacts/$id');

  static Future<Map<String, dynamic>> getReviewRequests(String locationId) =>
      get('/review-requests?location_id=$locationId');

  static Future<Map<String, dynamic>> addReviewRequests(
    String locationId,
    List<Map<String, String>> contacts,
  ) =>
      post('/review-requests', {'location_id': locationId, 'contacts': contacts});

  static Future<Map<String, dynamic>> markRequestSent(String id, String message) =>
      post('/review-requests/$id/sent', {'message': message});

  static Future<Map<String, dynamic>> skipRequest(String id) =>
      post('/review-requests/$id/skip');

  static Future<void> deleteRequest(String id) => delete('/review-requests/$id');

  static Future<Map<String, dynamic>> saveRequestTemplate(String template) =>
      post('/review-requests/template', {'template': template});

  // ── Autopilot ──────────────────────────────────────────────────────────────

  static Future<Map<String, dynamic>> getAutopilot(String locationId) =>
      get('/gbp/locations/$locationId/autopilot');

  static Future<Map<String, dynamic>> updateAutopilot(
    String locationId,
    Map<String, dynamic> settings,
  ) =>
      patch('/gbp/locations/$locationId/autopilot', settings);

  /// What the engine actually did, which is the proof the service is working.
  static Future<List<dynamic>> getAutopilotLogs(String locationId) async {
    final r = await get('/gbp/locations/$locationId/autopilot/logs');
    return r['data'] as List? ?? [];
  }

  static Future<Map<String, dynamic>> runAutopilotNow(String locationId) =>
      post('/gbp/locations/$locationId/autopilot/run');

  /// Drafted actions waiting for approval - pending by default.
  static Future<List<dynamic>> getAutopilotSuggestions(String locationId, {String status = 'pending'}) async {
    final r = await get('/gbp/locations/$locationId/autopilot/suggestions?status=$status');
    return r['data'] as List? ?? [];
  }

  static Future<Map<String, dynamic>> approveAutopilotSuggestion(String locationId, String id) =>
      post('/gbp/locations/$locationId/autopilot/suggestions/$id/approve');

  static Future<Map<String, dynamic>> rejectAutopilotSuggestion(String locationId, String id) =>
      post('/gbp/locations/$locationId/autopilot/suggestions/$id/reject');

  // ── Citations ──────────────────────────────────────────────────────────────

  static Future<List<dynamic>> getCitations({String? locationId}) async {
    final r = await get(locationId != null ? '/citations?location_id=$locationId' : '/citations');
    return r['data'] as List? ?? [];
  }

  /// One citation per platform, each with the link to that specific listing.
  static Future<Map<String, dynamic>> createCitation(Map<String, dynamic> data) =>
      post('/citations', data);

  static Future<Map<String, dynamic>> checkCitationNap(String id) =>
      post('/citations/$id/check');

  static Future<void> deleteCitation(String id) => delete('/citations/$id');

  // ── Q&A ────────────────────────────────────────────────────────────────────

  static Future<List<dynamic>> getQa({String? locationId}) async {
    final r = await get(locationId != null ? '/qa?location_id=$locationId' : '/qa');
    return r['data'] as List? ?? [];
  }

  static Future<Map<String, dynamic>> suggestQaAnswer(String id) =>
      post('/qa/$id/suggest-answer');

  static Future<Map<String, dynamic>> updateQa(String id, Map<String, dynamic> data) =>
      patch('/qa/$id', data);

  // ── Reports ────────────────────────────────────────────────────────────────

  static Future<Map<String, dynamic>> getLocationReport(String locationId) =>
      get('/reports/location/$locationId');

  static Future<Map<String, dynamic>> sendReportDigest() => post('/reports/send-digest');

  // ── Campaigns ─────────────────────────────────────────────────────────────

  static Future<Map<String, dynamic>> createCampaign(Map<String, dynamic> data) =>
      post('/campaigns', data);

  static Future<void> cancelCampaign(String id) => delete('/campaigns/$id');

  // ── Activity ───────────────────────────────────────────────────────────────

  static Future<List<dynamic>> getActivity({int limit = 50}) async {
    final r = await get('/activity?limit=$limit');
    return r['data'] as List? ?? [];
  }
}

class ApiException implements Exception {
  final String message;
  final int statusCode;
  const ApiException(this.message, this.statusCode);

  bool get isUnauthorized => statusCode == 401;

  /// The server answers 402 when a feature is not in the tenant's plan, which
  /// is a sales moment rather than a fault. Screens show what the feature does
  /// and how to get it instead of rendering it as an error.
  bool get needsUpgrade => statusCode == 402;

  @override
  String toString() => message;
}
