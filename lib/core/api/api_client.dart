import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../errors/api_exception.dart';
import '../storage/session_storage.dart';
import 'api_endpoints.dart';
import '../../models/user_model.dart';
import '../../models/runner_model.dart';
import '../../models/runner_hub_helpers.dart';
import '../../models/community_model.dart';
import '../../models/volunteer_model.dart';
import '../../models/registration_models.dart';
import '../../providers/auth_provider.dart';

/// Centralized API Client targeting the NestJS backend
/// Shown when an admin account tries to use the app.
const kAdminNotInApp =
    'Admin accounts manage the event from the website admin console. Please sign in on the website.';

/// Staff roles (website console only). ORGANIZER is not an app role, so it is checked by name.
bool isStaffRoleName(Object? role) =>
    role == 'SUPER_ADMIN' || role == 'ORGANIZER';

class ApiClient {
  static final ApiClient _instance = ApiClient._internal();
  factory ApiClient() => _instance;
  ApiClient._internal();

  http.Client _httpClient = http.Client();

  /// Lets tests answer requests without a network.
  @visibleForTesting
  set httpClient(http.Client client) => _httpClient = client;

  /// Rows of a response that is either a plain list or an envelope such as
  /// `{communities: [...], page, hasMore}`.
  static List<Map<String, dynamic>> _rows(dynamic data, [String? key]) {
    final raw = data is List
        ? data
        : (data is Map && key != null ? data[key] : null);
    if (raw is! List) return [];
    return raw.whereType<Map>().map((e) => e.cast<String, dynamic>()).toList();
  }

  static Map<String, dynamic> _map(dynamic data) =>
      data is Map ? data.cast<String, dynamic>() : <String, dynamic>{};

  Future<Map<String, String>> _buildHeaders({bool requiresAuth = true}) async {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };

    if (requiresAuth) {
      final token = await SessionStorage.getAccessToken();
      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }
    }

    return headers;
  }

  Future<Uri> _buildUri(
    String path, [
    Map<String, dynamic>? queryParameters,
  ]) async {
    final baseUrl = await SessionStorage.getApiBaseUrl();
    final cleanBase = baseUrl.endsWith('/')
        ? baseUrl.substring(0, baseUrl.length - 1)
        : baseUrl;
    final cleanPath = path.startsWith('/') ? path.substring(1) : path;
    final fullUrl = '$cleanBase/$cleanPath';
    return Uri.parse(fullUrl).replace(
      queryParameters: queryParameters?.map(
        (k, v) => MapEntry(k, v.toString()),
      ),
    );
  }

  Future<dynamic> _handleResponse(
    http.Response response, {
    bool retryOnAuth = true,
    bool authed = true,
  }) async {
    dynamic responseBody;
    try {
      if (response.body.isNotEmpty) {
        // JSON is always UTF-8, whatever the content-type header says.
        responseBody = jsonDecode(utf8.decode(response.bodyBytes));
      }
    } catch (_) {
      responseBody = response.body;
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return responseBody;
    }

    // Handle 401 Unauthorized token refresh (only for expired sessions; suspended/deleted
    // accounts also return 401 but refreshing cannot fix them).
    final authCode = responseBody is Map<String, dynamic>
        ? responseBody['code']
        : null;
    final refreshable =
        authCode == null ||
        authCode == 'SESSION_EXPIRED' ||
        authCode == 'AUTH_REQUIRED';
    if (response.statusCode == 401 && retryOnAuth && refreshable) {
      final refreshed = await _attemptTokenRefresh();
      if (refreshed) {
        // Token refreshed successfully; caller can retry
        throw ApiException(
          message: 'SESSION_REFRESHED',
          statusCode: 401,
          code: 'SESSION_REFRESHED',
        );
      }
      // The refresh could not reach a verdict (offline, timeout, sign-in service busy):
      // keep the session so the next try can succeed.
      if (_refreshTransient) {
        throw ApiException(
          message: 'Could not confirm your sign-in. Check your connection and try again.',
          statusCode: 503,
          code: 'AUTH_UNAVAILABLE',
        );
      }
    }

    // Extract error message
    String errorMessage = 'Request failed with status ${response.statusCode}';
    String? code;

    // An API 401 ends the session (same rule as the website). Other errors keep it.
    if (response.statusCode == 401 &&
        authed &&
        await SessionStorage.getRefreshToken() != null) {
      await SessionStorage.clearSession();
      AuthProvider().syncUser(null);
    }

    if (responseBody is Map<String, dynamic>) {
      final msg = responseBody['message'];
      if (msg is List) {
        errorMessage = msg.join(', ');
      } else if (msg is String) {
        errorMessage = msg;
      } else if (responseBody['error'] is String) {
        errorMessage = responseBody['error'];
      }
      if (responseBody['code'] is String) {
        code = responseBody['code'];
      }
    }

    // Rate limit (NestJS throttler): say it plainly, with the wait when the server gives one.
    // A 429 with its own code (e.g. ACCOUNT_LOCKED) already explains itself; keep that message.
    if (response.statusCode == 429 && code == null) {
      final wait = int.tryParse(response.headers['retry-after'] ?? '');
      errorMessage = wait != null && wait > 0 && wait <= 120
          ? 'Too many tries. Please wait $wait seconds and try again.'
          : 'Too many tries. Please wait a minute and try again.';
      code ??= 'TOO_MANY_REQUESTS';
    }

    throw ApiException(
      message: errorMessage,
      statusCode: response.statusCode,
      code: code,
      data: responseBody is Map<String, dynamic> ? responseBody : null,
    );
  }

  Future<bool>? _refreshing;

  /// Whether the last refresh failed for a reason other than an expired or revoked token.
  bool _refreshTransient = false;

  /// The server rotates refresh tokens, so requests that fail together must share one refresh:
  /// a second call with the already used token would end the session.
  Future<bool> _attemptTokenRefresh() =>
      _refreshing ??= _refreshTokens().whenComplete(() => _refreshing = null);

  Future<bool> _refreshTokens() async {
    _refreshTransient = false;
    try {
      final refreshToken = await SessionStorage.getRefreshToken();
      if (refreshToken == null || refreshToken.isEmpty) return false;

      final uri = await _buildUri(ApiEndpoints.authRefresh);
      final res = await _httpClient
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'refreshToken': refreshToken}),
          )
          .timeout(const Duration(seconds: 20));

      if (res.statusCode == 200 || res.statusCode == 201) {
        final body =
            jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
        final session = ApiSession.fromJson(
          body['session'] as Map<String, dynamic>,
        );
        await SessionStorage.saveSession(
          accessToken: session.accessToken,
          refreshToken: session.refreshToken,
        );
        return true;
      }
      // 400/401: the refresh token is spent or revoked. Anything else (5xx) is temporary.
      _refreshTransient = res.statusCode >= 500;
    } catch (_) {
      // Offline or timed out.
      _refreshTransient = true;
    }
    return false;
  }

  // ---------------------------------------------------------------------------
  // Base HTTP Methods
  // ---------------------------------------------------------------------------

  Future<dynamic> _sendWithRetry(
    Future<http.Response> Function() send, {
    required bool requiresAuth,
    required bool retried,
  }) async {
    try {
      final response = await send();
      return await _handleResponse(
        response,
        retryOnAuth: requiresAuth && !retried,
        authed: requiresAuth,
      );
    } on SocketException {
      throw ApiException(
        message: 'Cannot connect to backend server. Please check connection.',
      );
    } on TimeoutException {
      throw ApiException(
        message:
            'Connection timed out. Please check your internet and try again.',
      );
    } on http.ClientException catch (e) {
      throw ApiException(message: 'Network error: ${e.message}');
    }
  }

  Future<dynamic> get(
    String path, {
    Map<String, dynamic>? query,
    bool requiresAuth = true,
    bool retried = false,
  }) async {
    try {
      final uri = await _buildUri(path, query);
      final headers = await _buildHeaders(requiresAuth: requiresAuth);
      return await _sendWithRetry(
        () => _httpClient
            .get(uri, headers: headers)
            .timeout(const Duration(seconds: 20)),
        requiresAuth: requiresAuth,
        retried: retried,
      );
    } catch (e) {
      if (e is ApiException && e.code == 'SESSION_REFRESHED') {
        return get(
          path,
          query: query,
          requiresAuth: requiresAuth,
          retried: true,
        );
      }
      rethrow;
    }
  }

  Future<dynamic> post(
    String path, {
    dynamic body,
    Map<String, dynamic>? query,
    bool requiresAuth = true,
    bool retried = false,
  }) async {
    try {
      final uri = await _buildUri(path, query);
      final headers = await _buildHeaders(requiresAuth: requiresAuth);
      return await _sendWithRetry(
        () => _httpClient
            .post(
              uri,
              headers: headers,
              body: body != null ? jsonEncode(body) : null,
            )
            .timeout(const Duration(seconds: 25)),
        requiresAuth: requiresAuth,
        retried: retried,
      );
    } catch (e) {
      if (e is ApiException && e.code == 'SESSION_REFRESHED') {
        return post(
          path,
          body: body,
          query: query,
          requiresAuth: requiresAuth,
          retried: true,
        );
      }
      rethrow;
    }
  }

  Future<dynamic> patch(
    String path, {
    dynamic body,
    bool requiresAuth = true,
    bool retried = false,
  }) async {
    try {
      final uri = await _buildUri(path);
      final headers = await _buildHeaders(requiresAuth: requiresAuth);
      return await _sendWithRetry(
        () => _httpClient
            .patch(
              uri,
              headers: headers,
              body: body != null ? jsonEncode(body) : null,
            )
            .timeout(const Duration(seconds: 25)),
        requiresAuth: requiresAuth,
        retried: retried,
      );
    } catch (e) {
      if (e is ApiException && e.code == 'SESSION_REFRESHED') {
        return patch(
          path,
          body: body,
          requiresAuth: requiresAuth,
          retried: true,
        );
      }
      rethrow;
    }
  }

  Future<dynamic> put(
    String path, {
    dynamic body,
    bool requiresAuth = true,
    bool retried = false,
  }) async {
    try {
      final uri = await _buildUri(path);
      final headers = await _buildHeaders(requiresAuth: requiresAuth);
      return await _sendWithRetry(
        () => _httpClient
            .put(
              uri,
              headers: headers,
              body: body != null ? jsonEncode(body) : null,
            )
            .timeout(const Duration(seconds: 25)),
        requiresAuth: requiresAuth,
        retried: retried,
      );
    } catch (e) {
      if (e is ApiException && e.code == 'SESSION_REFRESHED') {
        return put(path, body: body, requiresAuth: requiresAuth, retried: true);
      }
      rethrow;
    }
  }

  /// A file only signed-in people may open, such as a certificate.
  Future<Uint8List> getBytes(String path, {bool retried = false}) async {
    final uri = await _buildUri(path);
    final headers = await _buildHeaders();
    late http.Response response;
    try {
      await _sendWithRetry(
        () async => response = await _httpClient
            .get(uri, headers: headers)
            .timeout(const Duration(seconds: 60)),
        requiresAuth: true,
        retried: retried,
      );
      return response.bodyBytes;
    } on ApiException catch (e) {
      if (e.code != 'SESSION_REFRESHED') rethrow;
      return getBytes(path, retried: true);
    }
  }

  Future<dynamic> delete(
    String path, {
    dynamic body,
    bool requiresAuth = true,
    bool retried = false,
  }) async {
    try {
      final uri = await _buildUri(path);
      final headers = await _buildHeaders(requiresAuth: requiresAuth);
      return await _sendWithRetry(
        () => _httpClient
            .delete(
              uri,
              headers: headers,
              body: body != null ? jsonEncode(body) : null,
            )
            .timeout(const Duration(seconds: 20)),
        requiresAuth: requiresAuth,
        retried: retried,
      );
    } catch (e) {
      if (e is ApiException && e.code == 'SESSION_REFRESHED') {
        return delete(
          path,
          body: body,
          requiresAuth: requiresAuth,
          retried: true,
        );
      }
      rethrow;
    }
  }

  // ---------------------------------------------------------------------------
  // Dedicated Service APIs
  // ---------------------------------------------------------------------------

  // Health & Public Events
  Future<bool> checkHealth() async {
    try {
      final data = await get(ApiEndpoints.health, requiresAuth: false);
      return data != null && data['status'] == 'ok';
    } catch (_) {
      return false;
    }
  }

  Future<List<RaceCategory>> getPublicEvents() async {
    final data = await get(ApiEndpoints.publicEvents, requiresAuth: false);
    if (data is! List) return RaceCategoryCatalog.current;
    final list = data
        .map((e) => RaceCategory.fromJson((e as Map).cast<String, dynamic>()))
        .where((c) => c.isActive)
        .toList();
    RaceCategoryCatalog.update(list);
    return list;
  }

  // Auth
  Future<Map<String, dynamic>> login({
    required String identifier,
    required String password,
  }) async {
    final data = await post(
      ApiEndpoints.authLogin,
      body: {'identifier': identifier, 'password': password},
      requiresAuth: false,
    );

    final session = ApiSession.fromJson(
      data['session'] as Map<String, dynamic>,
    );
    final user = ApiUser.fromJson(data['user'] as Map<String, dynamic>);

    // The admin console is website-only: staff accounts cannot use the app.
    if (isStaffRoleName((data['user'] as Map)['role'])) {
      // End the server session that login just opened.
      try {
        await _httpClient.post(
          await _buildUri(ApiEndpoints.authLogout),
          headers: {'Authorization': 'Bearer ${session.accessToken}'},
        );
      } catch (_) {}
      throw ApiException(message: kAdminNotInApp, code: 'ADMIN_WEB_ONLY');
    }

    await SessionStorage.saveSession(
      accessToken: session.accessToken,
      refreshToken: session.refreshToken,
      user: user,
    );
    AuthProvider().syncUser(user);

    return {'session': session, 'user': user};
  }

  Future<Map<String, dynamic>> checkAvailability({
    required String email,
    required String mobile,
  }) async {
    final data = await post(
      ApiEndpoints.authCheckAvailability,
      body: {'email': email.trim(), 'mobile': mobile.trim()},
      requiresAuth: false,
    );
    return (data as Map).cast<String, dynamic>();
  }

  Future<Map<String, dynamic>> signup({
    required String firstName,
    required String lastName,
    required String email,
    required String mobile,
    required String password,
  }) async {
    final data = await post(
      ApiEndpoints.authSignup,
      body: {
        'firstName': firstName,
        'lastName': lastName,
        'email': email,
        'mobile': mobile,
        'password': password,
      },
      requiresAuth: false,
    );

    final needsVerification = data['needsVerification'] as bool? ?? false;
    final user = ApiUser.fromJson(data['user'] as Map<String, dynamic>);

    if (data['session'] != null) {
      final session = ApiSession.fromJson(
        data['session'] as Map<String, dynamic>,
      );
      await SessionStorage.saveSession(
        accessToken: session.accessToken,
        refreshToken: session.refreshToken,
        user: user,
      );
      AuthProvider().syncUser(user);
      return {
        'needsVerification': needsVerification,
        'session': session,
        'user': user,
      };
    }

    return {
      'needsVerification': needsVerification,
      'session': null,
      'user': user,
    };
  }

  Future<ApiUser> getMe() async {
    final data = await get(ApiEndpoints.authMe);
    if (isStaffRoleName((data as Map)['role'])) {
      await logout();
      throw ApiException(message: kAdminNotInApp, code: 'ADMIN_WEB_ONLY');
    }
    final user = ApiUser.fromJson(data.cast<String, dynamic>());
    await SessionStorage.saveUser(user);
    AuthProvider().syncUser(user);
    return user;
  }

  Future<void> logout() async {
    try {
      await post(ApiEndpoints.authLogout);
    } catch (_) {}
    await SessionStorage.clearSession();
    AuthProvider().syncUser(null);
  }

  Future<void> forgotPassword(String email) async {
    await post(
      ApiEndpoints.authForgotPassword,
      body: {'email': email},
      requiresAuth: false,
    );
  }

  Future<void> resendVerification(String email) async {
    await post(
      ApiEndpoints.authResendVerification,
      body: {'email': email},
      requiresAuth: false,
    );
  }

  /// Backend requires the current password; other devices are signed out.
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    await post(
      ApiEndpoints.authChangePassword,
      body: {'currentPassword': currentPassword, 'newPassword': newPassword},
    );
  }

  /// Permanently deletes the account and all registrations (required by App Store / Play policy).
  Future<void> deleteAccount() async {
    await delete(ApiEndpoints.authDeleteAccount);
    await SessionStorage.clearSession();
    AuthProvider().syncUser(null);
  }

  // Runner
  Future<Map<String, dynamic>> registerRunner(
    Map<String, dynamic> runnerData,
  ) async {
    final data = await post(ApiEndpoints.runnerRegister, body: runnerData);
    // The account is now a runner: refresh the cached role so the runner tabs appear.
    try {
      await getMe();
    } catch (_) {}
    return data as Map<String, dynamic>;
  }

  Future<RunnerRegistration?> getRunnerMe({String? registrationNumber}) async {
    try {
      final data = await get(
        ApiEndpoints.runnerMe,
        query: _regQuery(registrationNumber),
      );
      if (data == null) return null;
      return RunnerRegistration.fromJson(data as Map<String, dynamic>);
    } catch (e) {
      if (e is ApiException && e.statusCode == 404) return null;
      rethrow;
    }
  }

  /// Returns primary + all registrations from GET /runners/me (supporting multi-race runners).
  Future<
    ({
      RunnerRegistration? registration,
      List<RunnerRegistration> registrations,
      bool raceNotChosen,
    })
  >
  getRunnerMeOverview() async {
    ({
      RunnerRegistration? registration,
      List<RunnerRegistration> registrations,
      bool raceNotChosen,
    })
    parse(Map<String, dynamic> map) {
      final primary = RunnerRegistration.fromJson(map);
      final rawList = map['registrations'];
      final list = rawList is List
          ? rawList
                .whereType<Map>()
                .map(
                  (e) => RunnerRegistration.fromJson(e.cast<String, dynamic>()),
                )
                .toList()
          : <RunnerRegistration>[primary];
      return (
        registration: primary,
        registrations: list.isEmpty ? [primary] : list,
        raceNotChosen: false,
      );
    }

    try {
      final data = await get(ApiEndpoints.runnerMe);
      runnerFromCache = false;
      if (data == null) {
        return (
          registration: null,
          registrations: <RunnerRegistration>[],
          raceNotChosen: false,
        );
      }
      final map = data as Map<String, dynamic>;
      try {
        await SessionStorage.saveRunnerCache(jsonEncode(map));
      } catch (_) {}
      return parse(map);
    } catch (e) {
      if (e is ApiException && e.statusCode == 404) {
        return (
          registration: null,
          registrations: <RunnerRegistration>[],
          raceNotChosen: e.code == 'RACE_NOT_CHOSEN',
        );
      }
      // No connection: show the last saved copy so the pass still opens.
      if (e is ApiException && e.statusCode == null) {
        final cached = await SessionStorage.getRunnerCache();
        if (cached != null) {
          runnerFromCache = true;
          return parse(jsonDecode(cached) as Map<String, dynamic>);
        }
      }
      rethrow;
    }
  }

  /// True when the last [getRunnerMeOverview] answer came from the saved copy (offline).
  static bool runnerFromCache = false;

  /// Returns the runner registration or indicates whether the runner has a saved draft (`RACE_NOT_CHOSEN`).
  Future<({RunnerRegistration? registration, bool raceNotChosen})>
  getRunnerMeStatus() async {
    try {
      final data = await get(ApiEndpoints.runnerMe);
      if (data == null) return (registration: null, raceNotChosen: false);
      return (
        registration: RunnerRegistration.fromJson(data as Map<String, dynamic>),
        raceNotChosen: false,
      );
    } catch (e) {
      if (e is ApiException && e.statusCode == 404) {
        return (registration: null, raceNotChosen: e.code == 'RACE_NOT_CHOSEN');
      }
      rethrow;
    }
  }

  /// Event name, race day and expo days staff set in the admin console. Updates
  /// [RunnerEventInfo]; on any failure the built-in defaults stay.
  Future<void> loadEventInfo() async {
    try {
      final data = await get(ApiEndpoints.contentEvent, requiresAuth: false);
      if (data is Map) RunnerEventInfo.apply(data.cast<String, dynamic>());
    } catch (_) {}
  }

  /// Race day: each paid race's location, Maps link, check-in window and arrival.
  Future<Map<String, dynamic>> getMyRaceDay() async =>
      ((await get(ApiEndpoints.raceDayMe)) as Map).cast<String, dynamic>();

  /// GPS check-in at the race location: status ARRIVED, ALREADY, TOO_FAR or IMPRECISE.
  Future<Map<String, dynamic>> raceDayCheckIn({
    required String registrationId,
    required double latitude,
    required double longitude,
    double? accuracyM,
  }) async => ((await post(
    ApiEndpoints.raceDayCheckIn,
    body: {
      'registrationId': registrationId,
      'latitude': latitude,
      'longitude': longitude,
      if (accuracyM != null) 'accuracyM': accuracyM,
    },
  )) as Map).cast<String, dynamic>();

  /// The race being paid for (GET runners/me/checkout). Null when nothing waits for payment.
  /// `registrationNumber` is set once it has been paid.
  Future<Map<String, dynamic>?> getRunnerCheckout({String? id}) async {
    try {
      final data = await get(
        ApiEndpoints.runnerCheckout,
        query: (id ?? '').isEmpty ? null : {'id': id},
      );
      return data == null ? null : (data as Map).cast<String, dynamic>();
    } catch (e) {
      if (e is ApiException && e.statusCode == 404) return null;
      rethrow;
    }
  }

  /// Saves the race to pay for. Paying creates the registration (pay-first flow), so this returns
  /// the checkout: `checkoutId`, `distance`, `raceTitle`.
  Future<Map<String, dynamic>> chooseRace({
    required String categoryDistance,
    List<String>? selectedAddons,
    String? couponCode,
    String? estimatedFinishTime,
  }) async {
    final data = await post(
      ApiEndpoints.runnerChooseRace,
      body: {
        'categoryDistance': categoryDistance,
        if (selectedAddons != null && selectedAddons.isNotEmpty)
          'selectedAddons': selectedAddons,
        if (couponCode != null && couponCode.trim().isNotEmpty)
          'couponCode': couponCode.trim(),
        if (estimatedFinishTime != null &&
            estimatedFinishTime.trim().isNotEmpty)
          'estimatedFinishTime': estimatedFinishTime.trim(),
      },
    );
    return (data as Map).cast<String, dynamic>();
  }

  /// [registrationNumber] says which race to give up when the runner has more than one.
  Future<void> revokeRace({String? registrationNumber}) async {
    await post(
      ApiEndpoints.runnerRevokeRace,
      body: {},
      query: _regQuery(registrationNumber),
    );
  }

  static Map<String, dynamic>? _regQuery(String? registrationNumber) =>
      (registrationNumber ?? '').isEmpty ? null : {'reg': registrationNumber};

  Future<Map<String, dynamic>> submitMyAppeal({
    required String categoryId,
    required String reason,
  }) async {
    final data = await post(
      ApiEndpoints.runnerMyAppeals,
      body: {'categoryId': categoryId, 'reason': reason.trim()},
    );
    return (data as Map).cast<String, dynamic>();
  }

  Future<List<Map<String, dynamic>>> getMyAppeals() async {
    final data = await get(ApiEndpoints.runnerMyAppeals);
    if (data is! List) return [];
    return data.map((e) => (e as Map).cast<String, dynamic>()).toList();
  }

  Future<RunnerRegistration> updateRunnerMedical(
    Map<String, dynamic> medicalData,
  ) async {
    final data = await patch(
      ApiEndpoints.runnerUpdateMedical,
      body: medicalData,
    );
    return RunnerRegistration.fromJson(data as Map<String, dynamic>);
  }

  Future<RunnerRegistration> updateRunnerProfile(
    Map<String, dynamic> profileData,
  ) async {
    final data = await patch(
      ApiEndpoints.runnerUpdateProfile,
      body: profileData,
    );
    return RunnerRegistration.fromJson(data as Map<String, dynamic>);
  }

  // Volunteer
  Future<Map<String, dynamic>> registerVolunteer(
    Map<String, dynamic> volunteerData,
  ) async {
    final data = await post(
      ApiEndpoints.volunteerRegister,
      body: volunteerData,
    );
    return data as Map<String, dynamic>;
  }

  Future<ApiVolunteerDashboard?> getVolunteerMe() async {
    try {
      final data = await get(ApiEndpoints.volunteerMe);
      if (data == null) return null;
      return ApiVolunteerDashboard.fromJson(data as Map<String, dynamic>);
    } catch (e) {
      if (e is ApiException && e.statusCode == 404) return null;
      rethrow;
    }
  }

  Future<ApiAttendance> volunteerCheckIn({
    double? latitude,
    double? longitude,
    double? accuracyM,
  }) async {
    final data = await post(
      ApiEndpoints.volunteerCheckIn,
      body: {
        if (latitude != null) 'latitude': latitude,
        if (longitude != null) 'longitude': longitude,
        if (accuracyM != null) 'accuracyM': accuracyM,
      },
    );
    return ApiAttendance.fromJson(data as Map<String, dynamic>);
  }

  Future<ApiAttendance> volunteerCheckOut() async {
    final data = await post(ApiEndpoints.volunteerCheckOut, body: {});
    return ApiAttendance.fromJson(data as Map<String, dynamic>);
  }

  Future<ApiVolunteer> setVolunteerDutyStatus(String status) async {
    final data = await patch(
      ApiEndpoints.volunteerStatus,
      body: {'status': status},
    );
    return ApiVolunteer.fromJson(data as Map<String, dynamic>);
  }

  Future<Map<String, dynamic>> updateVolunteerChecklist(
    String itemId,
    bool done,
  ) async {
    final data = await patch(
      ApiEndpoints.volunteerChecklist,
      body: {'itemId': itemId, 'done': done},
    );
    return data as Map<String, dynamic>;
  }

  Future<List<ApiIncident>> getVolunteerIncidents() async {
    final data = await get(ApiEndpoints.volunteerIncidents);
    if (data is! List) return [];
    return data
        .map((e) => ApiIncident.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<ApiIncident> reportVolunteerIncident(
    Map<String, dynamic> incidentData,
  ) async {
    final data = await post(
      ApiEndpoints.volunteerIncidents,
      body: incidentData,
    );
    return ApiIncident.fromJson(data as Map<String, dynamic>);
  }

  /// [reason] is required by the server (10 to 500 characters).
  // ---- Community training attendance (communities/:id/training)

  Future<Map<String, dynamic>> getTraining(String communityId) async =>
      _map(await get('communities/$communityId/training'));

  Future<Map<String, dynamic>> trainingCheckIn(
    String communityId, {
    required double latitude,
    required double longitude,
    required double accuracy,
  }) async => _map(
    await post(
      'communities/$communityId/training/check-in',
      body: {
        'latitude': latitude,
        'longitude': longitude,
        'accuracy': accuracy,
      },
    ),
  );

  Future<Map<String, dynamic>> getTrainingReport(
    String communityId, {
    int days = 30,
  }) async => _map(
    await get(
      'communities/$communityId/training/report',
      query: {'days': '$days'},
    ),
  );

  /// Replaces the weekly slots: each {weekday 0=Sun, start 'HH:mm', end, opensBeforeMin?, closesBeforeEndMin?}.
  Future<void> setTrainingSchedule(
    String communityId,
    List<Map<String, dynamic>> slots,
  ) async =>
      put('communities/$communityId/training/schedule', body: {'slots': slots});

  /// A one-off session: {date 'YYYY-MM-DD', start, end}. With [sessionId] it edits one.
  Future<void> saveTrainingSession(
    String communityId,
    Map<String, dynamic> body, {
    String? sessionId,
  }) async => sessionId == null
      ? post('communities/$communityId/training/sessions', body: body)
      : put(
          'communities/$communityId/training/sessions/$sessionId',
          body: body,
        );

  Future<void> cancelTrainingSession(
    String communityId,
    String sessionId,
    bool cancelled,
  ) async => patch(
    'communities/$communityId/training/sessions/$sessionId',
    body: {'cancelled': cancelled},
  );

  Future<void> deleteTrainingSession(
    String communityId,
    String sessionId,
  ) async => delete('communities/$communityId/training/sessions/$sessionId');

  Future<void> markTrainingAttendance(
    String communityId,
    String sessionId,
    String userId, {
    required bool present,
    required String reason,
  }) async => put(
    'communities/$communityId/training/sessions/$sessionId/members/$userId',
    body: {'present': present, 'reason': reason.trim()},
  );

  /// Tasks given to me, my station or my shifts (website: on the checklist page).
  Future<List<Map<String, dynamic>>> getVolunteerTasks() async {
    final data = await get('volunteers/me/tasks');
    return [
      for (final t in (data as List? ?? const []))
        (t as Map).cast<String, dynamic>(),
    ];
  }

  Future<void> setVolunteerTaskDone(
    String taskId,
    bool done, {
    String? note,
  }) async => patch(
    'volunteers/me/tasks/$taskId',
    body: {
      'done': done,
      if ((note ?? '').trim().isNotEmpty) 'note': note!.trim(),
    },
  );

  /// My shifts and check-ins for a month (YYYY-MM), with my correction requests.
  Future<Map<String, dynamic>> getVolunteerAttendance({String? month}) async =>
      ((await get(
        'volunteers/me/attendance',
        query: month == null ? null : {'month': month},
      )) as Map).cast<String, dynamic>();

  /// Ask the desk to fix a missed check-in ([shiftId]) or a check-in's times ([attendanceId]).
  Future<void> requestAttendanceCorrection({
    String? shiftId,
    String? attendanceId,
    required DateTime checkInAt,
    required DateTime checkOutAt,
    required String reason,
  }) async => post(
    'volunteers/me/attendance/requests',
    body: {
      if (attendanceId != null)
        'attendanceId': attendanceId
      else if (shiftId != null)
        'shiftId': shiftId,
      'checkInAt': checkInAt.toUtc().toIso8601String(),
      'checkOutAt': checkOutAt.toUtc().toIso8601String(),
      'reason': reason.trim(),
    },
  );

  Future<void> confirmVolunteerShift(String id) async =>
      post(ApiEndpoints.volunteerShiftConfirm(id), body: {});

  Future<void> declineVolunteerShift(String id, String reason) async =>
      post(ApiEndpoints.volunteerShiftDecline(id), body: {'reason': reason});

  /// Step back from volunteering (pending or approved); upcoming shifts are released.
  Future<void> withdrawVolunteer(String reason) async =>
      post(ApiEndpoints.volunteerWithdraw, body: {'reason': reason});

  /// Ask to volunteer again after withdrawing; the application goes back to review.
  Future<void> rejoinVolunteer() async =>
      post(ApiEndpoints.volunteerRejoin, body: {});

  /// The thread with the volunteer desk (marks it read).
  Future<List<Map<String, dynamic>>> getVolunteerMessages() async {
    final data = await get(ApiEndpoints.volunteerMessages);
    return [
      for (final m in ((data as Map)['messages'] as List? ?? const []))
        (m as Map).cast<String, dynamic>(),
    ];
  }

  Future<void> sendVolunteerMessage(String body) async =>
      post(ApiEndpoints.volunteerMessages, body: {'body': body});

  Future<ApiVolunteer> reappealVolunteer(String reason) async {
    final data = await post(
      ApiEndpoints.volunteerReappeal,
      body: {'reason': reason.trim()},
    );
    await getMe();
    return ApiVolunteer.fromJson(data as Map<String, dynamic>);
  }

  // Influencer
  Future<Map<String, dynamic>> registerInfluencer(
    InfluencerRegistrationDto dto,
  ) async {
    final data = await post(
      ApiEndpoints.influencerRegister,
      body: dto.toJson(),
    );
    return data as Map<String, dynamic>;
  }

  // Registrations (My Registration Status)
  Future<MyRegistration> getMyRegistration() async {
    final data = await get(ApiEndpoints.registrationMe);
    return MyRegistration.fromJson(data as Map<String, dynamic>);
  }

  // Group / Partner Tracks
  Future<Map<String, dynamic>> registerTeam(TeamRegistrationDto dto) async {
    final data = await post(ApiEndpoints.registerTeam, body: dto.toJson());
    return data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> registerCorporate(
    CorporateRegistrationDto dto,
  ) async {
    final data = await post(ApiEndpoints.registerCorporate, body: dto.toJson());
    return data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> registerSchool(SchoolRegistrationDto dto) async {
    final data = await post(ApiEndpoints.registerSchool, body: dto.toJson());
    return data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> registerSponsor(
    SponsorRegistrationDto dto,
  ) async {
    final data = await post(ApiEndpoints.registerSponsor, body: dto.toJson());
    return data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> registerVendor(VendorRegistrationDto dto) async {
    final data = await post(ApiEndpoints.registerVendor, body: dto.toJson());
    return data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> registerTourism(
    TourismRegistrationDto dto,
  ) async {
    final data = await post(ApiEndpoints.registerTourism, body: dto.toJson());
    return data as Map<String, dynamic>;
  }

  // Group portal (Team Captain / Corporate Manager / School Coordinator)
  Future<Map<String, dynamic>> getGroupDashboard() async {
    final data = await get(ApiEndpoints.groupDashboard);
    return data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> addManagedRunner(
    Map<String, dynamic> runner,
  ) async {
    final data = await post(ApiEndpoints.groupRunners, body: runner);
    return data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> updateManagedRunner(
    String runnerUserId,
    Map<String, dynamic> runner,
  ) async {
    final data = await patch(
      ApiEndpoints.groupRunnerById(runnerUserId),
      body: runner,
    );
    return data as Map<String, dynamic>;
  }

  Future<void> deleteManagedRunner(String runnerUserId) async {
    await delete(ApiEndpoints.groupRunnerById(runnerUserId));
  }

  Future<Map<String, dynamic>> submitQuotaAppeal({
    required int requestedQuota,
    required String reason,
  }) async {
    final data = await post(
      ApiEndpoints.groupQuotaAppeal,
      body: {'requestedQuota': requestedQuota, 'reason': reason},
    );
    return data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> updateGroupProfile(
    Map<String, dynamic> profile,
  ) async {
    final data = await patch(ApiEndpoints.groupProfile, body: profile);
    return data as Map<String, dynamic>;
  }

  // Partner portal (Sponsor / Vendor / Tourism Partner)
  Future<Map<String, dynamic>> getPartnerDashboard() async {
    final data = await get(ApiEndpoints.partnerDashboard);
    return data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> updatePartnerProfile(
    Map<String, dynamic> profile,
  ) async {
    final data = await patch(ApiEndpoints.partnerProfile, body: profile);
    return data as Map<String, dynamic>;
  }

  // Runner Payments (Razorpay)
  /// [checkoutId] picks the race to pay for; the latest checkout when empty.
  Future<Map<String, dynamic>> createRunnerPaymentOrder({
    String? checkoutId,
  }) async {
    final data = await post(
      ApiEndpoints.paymentsRunnerOrder,
      body: {},
      query: (checkoutId ?? '').isEmpty ? null : {'checkout': checkoutId},
    );
    return data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> verifyRunnerPayment({
    required String razorpayOrderId,
    required String razorpayPaymentId,
    required String razorpaySignature,
  }) async {
    final data = await post(
      ApiEndpoints.paymentsRunnerVerify,
      body: {
        'razorpay_order_id': razorpayOrderId,
        'razorpay_payment_id': razorpayPaymentId,
        'razorpay_signature': razorpaySignature,
      },
    );
    return data as Map<String, dynamic>;
  }

  // Support Tickets
  Future<Map<String, dynamic>> createSupportTicket({
    required String topic,
    String priority = 'NORMAL',
    required String subject,
    required String message,
  }) async {
    final data = await post(
      ApiEndpoints.supportTickets,
      body: {
        'topic': topic,
        'priority': priority,
        'subject': subject,
        'message': message,
      },
    );
    return data as Map<String, dynamic>;
  }

  Future<List<dynamic>> getMySupportTickets() async {
    final data = await get(ApiEndpoints.supportTicketsMe);
    return (data as List<dynamic>?) ?? [];
  }

  // Communities & Club Group Chat
  Future<({List<ClubCommunity> communities, bool hasMore})> listCommunities({
    String? query,
    int page = 1,
  }) async {
    final q = query?.trim() ?? '';
    final data = await get(
      ApiEndpoints.communities,
      query: {'page': page, if (q.isNotEmpty) 'q': q},
    );
    return (
      communities: _rows(
        data,
        'communities',
      ).map(ClubCommunity.fromJson).toList(),
      hasMore: data is Map && data['hasMore'] == true,
    );
  }

  Future<ClubCommunity> getCommunity(String communityId) async {
    final data = await get(ApiEndpoints.communityById(communityId));
    return ClubCommunity.fromJson(_map(data));
  }

  /// How many communities I may own, and any request for more.
  Future<CommunityQuota> getCommunityQuota() async =>
      CommunityQuota.fromJson(_map(await get(ApiEndpoints.communitiesQuota)));

  /// Sends the request, or edits it when one is still open.
  Future<void> saveCommunityQuotaAppeal({
    required int requested,
    required String reason,
    bool edit = false,
  }) async {
    final body = {'requested': requested, 'reason': reason.trim()};
    const path = ApiEndpoints.communitiesQuotaAppeal;
    await (edit ? patch(path, body: body) : post(path, body: body));
  }

  Future<void> withdrawCommunityQuotaAppeal() async {
    await delete(ApiEndpoints.communitiesQuotaAppeal);
  }

  /// My own registered runners, to choose from when creating a community.
  Future<List<RosterRunner>> getCommunityRoster() async => _rows(
    await get(ApiEndpoints.communitiesRoster),
    'runners',
  ).map(RosterRunner.fromJson).toList();

  /// My registered runners who are not in this community yet.
  Future<List<RosterRunner>> getEligibleRunners(String communityId) async =>
      _rows(
        await get(ApiEndpoints.communityEligibleRunners(communityId)),
        'runners',
      ).map(RosterRunner.fromJson).toList();

  Future<void> addCommunityMembers(
    String communityId,
    List<String> userIds,
  ) async {
    await post(
      ApiEndpoints.communityMembers(communityId),
      body: {'userIds': userIds},
    );
  }

  Future<void> setCommunityMemberRole(
    String communityId,
    String userId, {
    required bool admin,
  }) async {
    await patch(
      ApiEndpoints.communityRemoveMember(communityId, userId),
      body: {'role': admin ? 'ADMIN' : 'MEMBER'},
    );
  }

  Future<void> saveCommunityLimitAppeal(
    String communityId, {
    required int requestedLimit,
    required String reason,
    bool edit = false,
  }) async {
    final path = ApiEndpoints.communityLimitAppeal(communityId);
    final body = {'requestedLimit': requestedLimit, 'reason': reason.trim()};
    await (edit ? patch(path, body: body) : post(path, body: body));
  }

  Future<void> withdrawCommunityLimitAppeal(String communityId) async {
    await delete(ApiEndpoints.communityLimitAppeal(communityId));
  }

  Future<List<ClubCommunity>> getMyCommunities() async {
    final data = await get(ApiEndpoints.communitiesMine);
    if (data is! List) return [];
    return data
        .map((e) => ClubCommunity.fromJson((e as Map).cast<String, dynamic>()))
        .toList();
  }

  Future<ClubCommunity> createCommunity({
    required String name,
    required String description,
    required String city,
    required CommunityGround ground,
    String? focus,
    String visibility = 'PUBLIC',
    bool adminsOnlyPost = false,
    List<String> memberIds = const [],
  }) async {
    final data = await post(
      ApiEndpoints.communities,
      body: {
        'name': name.trim(),
        'description': description.trim(),
        'city': city.trim(),
        if (focus != null && focus.trim().isNotEmpty) 'focus': focus.trim(),
        'visibility': visibility,
        'adminsOnlyPost': adminsOnlyPost,
        if (memberIds.isNotEmpty) 'memberIds': memberIds,
        'ground': ground.toJson(),
      },
    );
    return ClubCommunity.fromJson((data as Map).cast<String, dynamic>());
  }

  /// Owner / group admin edits the community; only the given fields change.
  Future<void> updateCommunity(
    String communityId,
    Map<String, dynamic> changes,
  ) async {
    await patch(ApiEndpoints.communityById(communityId), body: changes);
  }

  Future<void> updateCommunityGround(
    String communityId,
    CommunityGround ground,
  ) async {
    await patch(
      ApiEndpoints.communityById(communityId),
      body: {'ground': ground.toJson()},
    );
  }

  Future<void> requestJoinCommunity(String communityId, {String? note}) async {
    await post(
      ApiEndpoints.communityJoinRequests(communityId),
      body: {if (note != null && note.trim().isNotEmpty) 'note': note.trim()},
    );
  }

  Future<void> leaveCommunity(String communityId) async {
    await post(ApiEndpoints.communityLeave(communityId), body: {});
  }

  Future<void> deleteCommunity(String communityId) async {
    await delete(ApiEndpoints.communityById(communityId));
  }

  Future<List<CommunityJoinRequest>> getCommunityJoinRequests(
    String communityId,
  ) async {
    final data = await get(ApiEndpoints.communityJoinRequests(communityId));
    if (data is! List) return [];
    return data
        .map(
          (e) =>
              CommunityJoinRequest.fromJson((e as Map).cast<String, dynamic>()),
        )
        .toList();
  }

  Future<void> decideCommunityJoinRequest(
    String requestId, {
    required bool approve,
  }) async {
    await post(
      approve
          ? ApiEndpoints.communityApproveRequest(requestId)
          : ApiEndpoints.communityRejectRequest(requestId),
      body: {},
    );
  }

  Future<List<CommunityMember>> getCommunityMembers(String communityId) async {
    final data = await get(ApiEndpoints.communityMembers(communityId));
    if (data is! List) return [];
    return data
        .map(
          (e) => CommunityMember.fromJson((e as Map).cast<String, dynamic>()),
        )
        .toList();
  }

  Future<void> removeCommunityMember(String communityId, String userId) async {
    await delete(ApiEndpoints.communityRemoveMember(communityId, userId));
  }

  Future<String> getChatTicket() async {
    final data = await post(ApiEndpoints.chatTicket, body: {});
    return (data as Map)['ticket'] as String;
  }

  /// One page of messages, oldest first. Pass the oldest loaded id as [before] for the page above.
  Future<({List<ChatMessage> messages, bool hasMore})> getChatMessages(
    String channelId, {
    String? before,
  }) async {
    final data = await get(
      ApiEndpoints.chatMessages(channelId),
      query: before != null ? {'before': before} : null,
    );
    final messages = _rows(data, 'messages').map(ChatMessage.fromJson).toList();
    messages.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return (
      messages: messages,
      hasMore: data is Map && data['hasMore'] == true,
    );
  }

  Future<void> deleteChatMessage(String messageId) async {
    await delete(ApiEndpoints.chatMessageById(messageId));
  }

  Future<void> markChatRead(String channelId) async {
    await post(ApiEndpoints.chatRead, body: {'channelId': channelId});
  }

  Future<({List<ChatChannel> channels, List<ChatChannel> directs})>
  getChatChannels() async {
    final data = await get(ApiEndpoints.chatChannels);
    final map = (data as Map?)?.cast<String, dynamic>() ?? const {};
    final rawChannels = (map['channels'] as List?) ?? const [];
    final rawDirects = (map['directs'] as List?) ?? const [];
    return (
      channels: rawChannels
          .map((e) => ChatChannel.fromJson((e as Map).cast<String, dynamic>()))
          .toList(),
      directs: rawDirects
          .map((e) => ChatChannel.fromJson((e as Map).cast<String, dynamic>()))
          .toList(),
    );
  }

  Future<int> getChatUnreadCount() async {
    final data = await get(ApiEndpoints.chatUnread);
    return ((data as Map?)?['unread'] as num?)?.toInt() ?? 0;
  }

  Future<List<ChatPerson>> searchChatPeople(String query) async {
    final data = await get(ApiEndpoints.chatPeople, query: {'q': query.trim()});
    if (data is! List) return [];
    return data
        .map((e) => ChatPerson.fromJson((e as Map).cast<String, dynamic>()))
        .toList();
  }

  Future<String> openDirectChat(String userId) async {
    final data = await post(ApiEndpoints.chatDirect, body: {'userId': userId});
    return (data as Map)['channelId'] as String;
  }

  Future<List<ChatPerson>> getBlockedChatPeople() async {
    final data = await get(ApiEndpoints.chatBlocks);
    if (data is! List) return [];
    return data
        .map((e) => ChatPerson.fromJson((e as Map).cast<String, dynamic>()))
        .toList();
  }

  Future<void> blockChatPerson(String userId) async {
    await post(ApiEndpoints.chatBlocks, body: {'userId': userId});
  }

  Future<void> unblockChatPerson(String userId) async {
    await delete(ApiEndpoints.chatUnblock(userId));
  }

  Future<void> clearDirectChat(String channelId) async {
    await post(ApiEndpoints.chatClear(channelId), body: {});
  }

  /// [reportedUserId] is needed for community chats; a direct chat always reports the other person.
  Future<void> reportChat(
    String channelId, {
    required String reason,
    String? description,
    String? reportedUserId,
  }) async {
    await post(
      ApiEndpoints.chatReport(channelId),
      body: {
        'reason': reason,
        if (description != null && description.trim().isNotEmpty)
          'description': description.trim(),
        if (reportedUserId != null) 'reportedUserId': reportedUserId,
      },
    );
  }

  // Notifications
  Future<({List<Map<String, dynamic>> items, int unreadCount})>
  getMyNotifications({String? category, int? limit}) async {
    final query = <String, dynamic>{
      if (category != null && category.isNotEmpty && category != 'ALL')
        'category': category,
      if (limit != null) 'limit': limit,
    };
    final data = await get(
      ApiEndpoints.notificationsMe,
      query: query.isEmpty ? null : query,
    );
    final map = (data as Map?)?.cast<String, dynamic>() ?? const {};
    final rawItems = (map['items'] as List?) ?? const [];
    return (
      items: rawItems.map((e) => (e as Map).cast<String, dynamic>()).toList(),
      unreadCount: (map['unreadCount'] as num?)?.toInt() ?? 0,
    );
  }

  Future<void> markNotificationRead(String id) async {
    await patch(ApiEndpoints.notificationRead(id), body: {});
  }

  Future<void> markAllNotificationsRead() async {
    await patch(ApiEndpoints.notificationsReadAll, body: {});
  }

  // User Profile Photo (Cloudflare R2)
  Future<String?> uploadUserAvatar(List<int> bytes, String filename) async {
    final body = await uploadFile(ApiEndpoints.userAvatar, bytes, filename);
    final url = body['avatarUrl'] as String?;
    await getMe();
    return url;
  }

  Future<void> deleteUserAvatar() async {
    await delete(ApiEndpoints.userAvatar);
    await getMe();
  }

  // Public Content (Results & Photos)
  Future<Map<String, dynamic>> getPublicResultsHighlights() async {
    final data = await get(ApiEndpoints.contentResults, requiresAuth: false);
    return (data as Map?)?.cast<String, dynamic>() ?? const {};
  }

  Future<List<Map<String, dynamic>>> searchPublicResults(String query) async {
    final q = query.trim();
    if (q.isEmpty) return [];
    final data = await get(
      ApiEndpoints.contentResultsSearch,
      query: {'q': q},
      requiresAuth: false,
    );
    final raw = (data as Map?)?['results'] as List? ?? const [];
    return raw.map((e) => (e as Map).cast<String, dynamic>()).toList();
  }

  Future<Map<String, dynamic>> getPublicLeaderboard(
    String distance, {
    int page = 1,
    String? q,
    String? gender,
    String? ageCategory,
  }) async {
    final query = <String, dynamic>{
      'page': page,
      if (q != null && q.trim().isNotEmpty) 'q': q.trim(),
      if (gender != null && gender.trim().isNotEmpty) 'gender': gender.trim(),
      if (ageCategory != null && ageCategory.trim().isNotEmpty)
        'ageCategory': ageCategory.trim(),
    };
    final data = await get(
      ApiEndpoints.contentLeaderboard(distance),
      query: query,
      requiresAuth: false,
    );
    return (data as Map?)?.cast<String, dynamic>() ?? const {};
  }

  Future<Map<String, dynamic>> getPublicResultEntry(String id) async {
    final data = await get(
      ApiEndpoints.contentResultEntry(id),
      requiresAuth: false,
    );
    return (data as Map?)?.cast<String, dynamic>() ?? const {};
  }

  Future<List<Map<String, dynamic>>> getPhotosByBib(String bib) async {
    final clean = bib.trim();
    if (clean.isEmpty) return [];
    final data = await get(
      ApiEndpoints.contentPhotosByBib(clean),
      requiresAuth: false,
    );
    final map = data as Map?;
    final raw = map?['items'] as List? ?? map?['photos'] as List? ?? const [];
    return raw.map((e) => (e as Map).cast<String, dynamic>()).toList();
  }

  // ── Sponsor Portal ────────────────────────────────────────────────────────
  Future<Map<String, dynamic>> getSponsorSubmissions() async {
    final data = await get(ApiEndpoints.sponsorSubmissions);
    return (data as Map?)?.cast<String, dynamic>() ?? const {};
  }

  Future<Map<String, dynamic>> createSponsorOffer(
    Map<String, dynamic> payload,
  ) async {
    final data = await post(ApiEndpoints.sponsorOffers, body: payload);
    return (data as Map?)?.cast<String, dynamic>() ?? const {};
  }

  Future<void> updateSponsorOffer(
    String id,
    Map<String, dynamic> payload,
  ) async {
    await patch(ApiEndpoints.sponsorOfferById(id), body: payload);
  }

  Future<void> updateSponsorGiveaway(
    String id,
    Map<String, dynamic> payload,
  ) async {
    await patch(ApiEndpoints.sponsorGiveawayById(id), body: payload);
  }

  Future<void> deleteSponsorOffer(String id) async {
    await delete(ApiEndpoints.sponsorOfferById(id));
  }

  Future<Map<String, dynamic>> createSponsorGiveaway(
    Map<String, dynamic> payload,
  ) async {
    final data = await post(ApiEndpoints.sponsorGiveaways, body: payload);
    return (data as Map?)?.cast<String, dynamic>() ?? const {};
  }

  Future<void> toggleSponsorGiveawayActive(String id, bool isActive) async {
    await patch(
      ApiEndpoints.sponsorGiveawayById(id),
      body: {'isActive': isActive},
    );
  }

  Future<void> deleteSponsorGiveaway(String id) async {
    await delete(ApiEndpoints.sponsorGiveawayById(id));
  }

  // ── Vendor Portal & Stall Payments ────────────────────────────────────────
  Future<Map<String, dynamic>> getVendorStalls() async {
    final data = await get(ApiEndpoints.vendorStalls);
    return (data as Map?)?.cast<String, dynamic>() ?? const {};
  }

  Future<List<Map<String, dynamic>>> getVendorOrders() async {
    final data = await get(ApiEndpoints.vendorOrders);
    if (data is List) {
      return data.map((e) => (e as Map).cast<String, dynamic>()).toList();
    }
    final items = (data as Map?)?['orders'] as List? ?? const [];
    return items.map((e) => (e as Map).cast<String, dynamic>()).toList();
  }

  // Sponsor deal: terms, checklist, messages and payment requests (partners/sponsor/deal).
  Future<Map<String, dynamic>> getSponsorDeal() async =>
      ((await get('partners/sponsor/deal')) as Map).cast<String, dynamic>();

  Future<void> sendSponsorMessage(String body) async =>
      post('partners/sponsor/deal/messages', body: {'body': body});

  Future<void> acceptSponsorTerms(String termsId, {String? note}) async => post(
    'partners/sponsor/deal/terms/$termsId/accept',
    body: {if ((note ?? '').trim().isNotEmpty) 'note': note!.trim()},
  );

  Future<void> requestSponsorTermsChanges(String termsId, String note) async =>
      post(
        'partners/sponsor/deal/terms/$termsId/request-changes',
        body: {'note': note},
      );

  Future<void> updateSponsorDeliverable(
    String id, {
    String? status,
    String? proofUrl,
    String? version,
  }) async => patch(
    'partners/sponsor/deal/deliverables/$id',
    body: {
      if (status != null) 'status': status,
      if (proofUrl != null) 'proofUrl': proofUrl,
      if (version != null) 'version': version,
    },
  );

  /// Appeal a rejected offer / giveaway, or ask to change an approved one. [kind] is offer or giveaway.
  Future<void> appealSponsorItem(String kind, String id, String reason) async =>
      post('partners/sponsor/items/$kind/$id/appeal', body: {'reason': reason});

  Future<Map<String, dynamic>> createSponsorPaymentOrder(
    String paymentId,
  ) async => ((await post(
    'payments/sponsor/order',
    body: {'paymentId': paymentId},
  )) as Map).cast<String, dynamic>();

  Future<Map<String, dynamic>> verifySponsorPayment({
    required String orderId,
    required String paymentId,
    required String signature,
  }) async => ((await post(
    'payments/sponsor/verify',
    body: {
      'razorpay_order_id': orderId,
      'razorpay_payment_id': paymentId,
      'razorpay_signature': signature,
    },
  )) as Map).cast<String, dynamic>();

  // Vendor product list (must be approved before a stall can be paid for) and expo-desk messages.
  Future<Map<String, dynamic>> getVendorProducts() async =>
      ((await get('partners/vendor/products')) as Map).cast<String, dynamic>();

  Future<void> createVendorProduct(Map<String, dynamic> product) async =>
      post('partners/vendor/products', body: product);

  Future<void> updateVendorProduct(
    String id,
    Map<String, dynamic> product,
  ) async => patch('partners/vendor/products/$id', body: product);

  Future<void> deleteVendorProduct(String id) async =>
      delete('partners/vendor/products/$id');

  /// Sends the product list for review; [stallId] optionally reserves a stall meanwhile.
  Future<void> submitVendorProducts({String? stallId}) async => post(
    'partners/vendor/products/submit',
    body: {if (stallId != null) 'stallId': stallId},
  );

  Future<Map<String, dynamic>> getVendorMessages() async =>
      ((await get('partners/vendor/messages')) as Map).cast<String, dynamic>();

  Future<void> sendVendorMessage(String body) async =>
      post('partners/vendor/messages', body: {'body': body});

  // ── Vendor Stall Interests & Cancellations (origin/main PR #31) ──────────
  Future<Map<String, dynamic>> getVendorInterests() async =>
      _map(await get('partners/vendor/interests'));

  Future<Map<String, dynamic>> expressVendorStallInterest(
    String stallId, {
    required List<String> productIds,
    String? note,
  }) async => _map(
    await post(
      'partners/vendor/stalls/$stallId/interest',
      body: {
        'productIds': productIds,
        if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
      },
    ),
  );

  Future<Map<String, dynamic>> withdrawVendorInterest(String interestId) async =>
      _map(
        await post('partners/vendor/interests/$interestId/withdraw', body: {}),
      );

  Future<Map<String, dynamic>> cancelVendorStall(
    String stallId, {
    String? reason,
  }) async => _map(
    await post(
      'partners/vendor/stalls/$stallId/cancel',
      body: {
        if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
      },
    ),
  );

  Future<Map<String, dynamic>> createVendorStallAppeal({
    required int requestedLimit,
    required String reason,
  }) async => _map(
    await post(
      'partners/vendor/appeals',
      body: {'requestedLimit': requestedLimit, 'reason': reason.trim()},
    ),
  );

  /// Sponsor deal checklist (GET /partners/sponsor/deal/checklist).
  Future<Map<String, dynamic>> getSponsorChecklist() async =>
      _map(await get('partners/sponsor/deal/checklist'));

  /// Sponsor payments ledger (GET /partners/sponsor/payments).
  Future<List<Map<String, dynamic>>> getSponsorPayments() async {
    final data = await get('partners/sponsor/payments');
    if (data is List) {
      return data.map((e) => (e as Map).cast<String, dynamic>()).toList();
    }
    final items =
        (data as Map?)?['payments'] as List? ??
        (data)?['items'] as List? ??
        const [];
    return items.map((e) => (e as Map).cast<String, dynamic>()).toList();
  }

  /// Self-update volunteer profile details (PATCH /volunteers/me).
  Future<Map<String, dynamic>> updateVolunteerMe(
    Map<String, dynamic> body,
  ) async => _map(await patch('volunteers/me', body: body));

  Future<Map<String, dynamic>> createVendorStallOrder(String stallId) async {
    final data = await post(
      ApiEndpoints.paymentsVendorStallOrder,
      body: {'stallId': stallId},
    );
    return (data as Map?)?.cast<String, dynamic>() ?? const {};
  }

  Future<Map<String, dynamic>> verifyVendorStallPayment({
    required String orderId,
    required String paymentId,
    required String signature,
  }) async {
    final data = await post(
      ApiEndpoints.paymentsVendorStallVerify,
      body: {
        'razorpay_order_id': orderId,
        'razorpay_payment_id': paymentId,
        'razorpay_signature': signature,
      },
    );
    return (data as Map?)?.cast<String, dynamic>() ?? const {};
  }

  // ── Tourism Marketplace (Public, Guest, Partner) ──────────────────────────
  Future<List<Map<String, dynamic>>> getTourismPackages({String? kind}) async {
    final data = await get(
      ApiEndpoints.tourismPackages,
      query: (kind != null && kind.isNotEmpty) ? {'kind': kind} : null,
    );
    if (data is List) {
      return data.map((e) => (e as Map).cast<String, dynamic>()).toList();
    }
    final map = data as Map?;
    final items =
        map?['items'] as List? ?? map?['packages'] as List? ?? const [];
    return items.map((e) => (e as Map).cast<String, dynamic>()).toList();
  }

  Future<Map<String, dynamic>> getTourismPackageDetail(String id) async {
    final data = await get(ApiEndpoints.tourismPackageById(id));
    return (data as Map?)?.cast<String, dynamic>() ?? const {};
  }

  Future<Map<String, dynamic>> getTourismPartner(String id) async =>
      _map(await get(ApiEndpoints.tourismPartnerById(id)));

  Future<Map<String, dynamic>> getTourismBooking(String id) async =>
      _map(await get(ApiEndpoints.tourismBookingById(id)));

  Future<void> reviewTourismBooking(
    String id, {
    required int rating,
    String? comment,
  }) async {
    final text = comment?.trim() ?? '';
    await post(
      ApiEndpoints.tourismBookingReview(id),
      body: {'rating': rating, if (text.isNotEmpty) 'comment': text},
    );
  }

  Future<Map<String, dynamic>> getTourismPartnerDetails() async =>
      _map(await get(ApiEndpoints.tourismPartnerDetails));

  Future<void> updateTourismPartnerDetails(Map<String, dynamic> payload) async {
    await patch(ApiEndpoints.tourismPartnerDetails, body: payload);
  }

  Future<void> uploadTourismPartnerDocument(
    String type,
    List<int> bytes,
    String filename,
  ) async {
    await uploadFile(
      ApiEndpoints.tourismPartnerDocuments,
      bytes,
      filename,
      query: {'type': type},
    );
  }

  Future<void> deleteTourismPartnerDocument(String id) async {
    await delete('${ApiEndpoints.tourismPartnerDocuments}/$id');
  }

  Future<void> requestTourismPartnerVerification() async {
    await post(ApiEndpoints.tourismPartnerVerification, body: {});
  }

  Future<Map<String, dynamic>> getTourismPartnerReviews() async =>
      _map(await get(ApiEndpoints.tourismPartnerReviews));

  /// Owner reports a guest review to the organisers (tourism/reviews/:id/report).
  Future<void> reportTourismReview(String id, String reason) async =>
      post('tourism/reviews/$id/report', body: {'reason': reason});

  /// Adds a message to the conversation under a review (owner, guest or staff).
  /// The guest deletes their own review, with its replies.
  Future<void> deleteTourismReview(String id) async =>
      delete('tourism/reviews/$id');

  Future<void> replyTourismReview(String id, String body) async =>
      post('tourism/reviews/$id/replies', body: {'body': body.trim()});

  /// Edits your own reply (shown as "edited").
  Future<void> editTourismReviewReply(String replyId, String body) async =>
      patch('tourism/replies/$replyId', body: {'body': body.trim()});

  Future<void> deleteTourismReviewReply(String replyId) async =>
      delete('tourism/replies/$replyId');

  /// Owner reports a reply to the organisers.
  Future<void> reportTourismReviewReply(String replyId, String reason) async =>
      post('tourism/replies/$replyId/report', body: {'reason': reason});

  /// The saved package: editing a live one can send it back to review.
  Future<Map<String, dynamic>> updateTourismPartnerPackage(
    String id,
    Map<String, dynamic> payload,
  ) async {
    final data = await patch(
      ApiEndpoints.tourismPartnerPackageById(id),
      body: payload,
    );
    return (data as Map?)?.cast<String, dynamic>() ?? const {};
  }

  Future<Map<String, dynamic>> createTourismBooking(
    Map<String, dynamic> payload,
  ) async {
    final data = await post(ApiEndpoints.tourismBookings, body: payload);
    return (data as Map?)?.cast<String, dynamic>() ?? const {};
  }

  Future<List<Map<String, dynamic>>> getMyTourismBookings() async {
    final data = await get(ApiEndpoints.tourismBookingsMe);
    if (data is List) {
      return data.map((e) => (e as Map).cast<String, dynamic>()).toList();
    }
    final items = (data as Map?)?['bookings'] as List? ?? const [];
    return items.map((e) => (e as Map).cast<String, dynamic>()).toList();
  }

  /// Whether the organisers now owe the guest a refund.
  Future<bool> cancelMyTourismBooking(String id, {String? note}) async =>
      _map(
        await post(
          ApiEndpoints.tourismBookingCancel(id),
          body: {
            if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
          },
        ),
      )['refundDue'] ==
      true;

  /// The start line (name, latitude, longitude) and the lists behind the filters.
  Future<Map<String, dynamic>> getTourismMeta() async =>
      _map(await get('tourism/meta'));

  Future<Map<String, dynamic>> createTourismOrder(String bookingId) async {
    final data = await post(
      ApiEndpoints.paymentsTourismOrder,
      body: {'bookingId': bookingId},
    );
    return (data as Map?)?.cast<String, dynamic>() ?? const {};
  }

  Future<Map<String, dynamic>> verifyTourismPayment({
    required String orderId,
    required String paymentId,
    required String signature,
  }) async {
    final data = await post(
      ApiEndpoints.paymentsTourismVerify,
      body: {
        'razorpay_order_id': orderId,
        'razorpay_payment_id': paymentId,
        'razorpay_signature': signature,
      },
    );
    return (data as Map?)?.cast<String, dynamic>() ?? const {};
  }

  Future<List<Map<String, dynamic>>> getTourismPartnerPackages() async =>
      _rows(await get(ApiEndpoints.tourismPartnerPackages), 'packages');

  Future<Map<String, dynamic>> createTourismPartnerPackage(
    Map<String, dynamic> payload,
  ) async {
    final data = await post(ApiEndpoints.tourismPartnerPackages, body: payload);
    return (data as Map?)?.cast<String, dynamic>() ?? const {};
  }

  Future<void> submitTourismPartnerPackage(String id) async {
    await post(ApiEndpoints.tourismPartnerPackageSubmit(id), body: {});
  }

  Future<void> withdrawTourismPartnerPackage(String id) async {
    await post(ApiEndpoints.tourismPartnerPackageWithdraw(id), body: {});
  }

  Future<void> deleteTourismPartnerPackage(String id) async {
    await delete(ApiEndpoints.tourismPartnerPackageById(id));
  }

  Future<List<Map<String, dynamic>>> getTourismPartnerBookings() async {
    final data = await get(ApiEndpoints.tourismPartnerBookings);
    if (data is List) {
      return data.map((e) => (e as Map).cast<String, dynamic>()).toList();
    }
    return const [];
  }

  Future<void> acceptTourismBooking(String id, {String? note}) async {
    await post(
      ApiEndpoints.tourismPartnerBookingAccept(id),
      body: {if (note != null && note.trim().isNotEmpty) 'note': note.trim()},
    );
  }

  Future<void> declineTourismBooking(String id, String reason) async {
    await post(
      ApiEndpoints.tourismPartnerBookingDecline(id),
      body: {'reason': reason},
    );
  }

  Future<void> checkInTourismBooking(String id) async {
    await post(ApiEndpoints.tourismPartnerBookingCheckIn(id), body: {});
  }

  Future<void> noShowTourismBooking(String id) async {
    await post(ApiEndpoints.tourismPartnerBookingNoShow(id), body: {});
  }

  Future<void> partnerCancelTourismBooking(String id, String reason) async {
    await post(
      ApiEndpoints.tourismPartnerBookingCancel(id),
      body: {'reason': reason},
    );
  }

  // ── Admin: Sponsors, Stalls & Tourism ─────────────────────────────────────
  // Public media (albums, videos, press) - same data as the website /media page
  Future<Map<String, dynamic>> _publicMap(
    String path, [
    Map<String, dynamic>? query,
  ]) async {
    final data = await get(path, query: query, requiresAuth: false);
    return data is Map ? data.cast<String, dynamic>() : <String, dynamic>{};
  }

  /// What the website's media page shows, including the community spotlights.
  Future<Map<String, dynamic>> getMediaHighlights() =>
      _publicMap(ApiEndpoints.contentMedia);
  Future<Map<String, dynamic>> getMediaAlbums({
    String section = 'EVENT',
    int page = 1,
  }) => _publicMap(ApiEndpoints.contentAlbums, {
    'section': section,
    'page': page,
  });
  Future<Map<String, dynamic>> getMediaAlbum(String slug) =>
      _publicMap(ApiEndpoints.contentAlbum(slug));
  Future<Map<String, dynamic>> getMediaVideos({
    String section = 'EVENT',
    int page = 1,
  }) => _publicMap(ApiEndpoints.contentVideos, {
    'section': section,
    'page': page,
  });
  Future<Map<String, dynamic>> getPressReleases({int page = 1}) =>
      _publicMap(ApiEndpoints.contentPress, {'page': page});
  Future<Map<String, dynamic>> getPressRelease(String slug) =>
      _publicMap(ApiEndpoints.contentPressItem(slug));
  Future<Map<String, dynamic>> getPressKit() =>
      _publicMap(ApiEndpoints.contentPressKit);

  // Multipart uploads (certificates, photos, videos and press files)
  Future<Map<String, dynamic>> uploadFile(
    String path,
    List<int> bytes,
    String filename, {
    Map<String, dynamic>? query,
    Map<String, String> fields = const {},
    bool retried = false,
  }) async {
    final uri = await _buildUri(path, query);
    final token = await SessionStorage.getAccessToken();
    final req = http.MultipartRequest('POST', uri);
    if (token != null && token.isNotEmpty) {
      req.headers['Authorization'] = 'Bearer $token';
    }
    req.fields.addAll(fields);
    req.files.add(
      http.MultipartFile.fromBytes('file', bytes, filename: filename),
    );
    try {
      final body = await _sendWithRetry(
        () async => http.Response.fromStream(
          await _httpClient
              .send(req)
              .timeout(Duration(seconds: bytes.length > 5 << 20 ? 300 : 60)),
        ),
        requiresAuth: true,
        retried: retried,
      );
      return _map(body);
    } on ApiException catch (e) {
      if (e.code != 'SESSION_REFRESHED') rethrow;
      return uploadFile(
        path,
        bytes,
        filename,
        query: query,
        fields: fields,
        retried: true,
      );
    }
  }

  Future<Map<String, dynamic>> uploadVendorFssaiDocument(
    List<int> bytes,
    String filename,
  ) => uploadFile(ApiEndpoints.vendorFssaiDocument, bytes, filename);
  Future<void> deleteVendorFssaiDocument() async =>
      delete(ApiEndpoints.vendorFssaiDocument);
  Future<Map<String, dynamic>> uploadTourismPackagePhoto(
    String id,
    List<int> bytes,
    String filename,
  ) => uploadFile(
    '${ApiEndpoints.tourismPartnerPackageById(id)}/photo',
    bytes,
    filename,
  );
  Future<void> deleteTourismPackagePhoto(String id) async =>
      delete('${ApiEndpoints.tourismPartnerPackageById(id)}/photo');

  /// POST groups/runners/bulk: up to 200 managed runners in one call (all-or-nothing on the server).
  Future<Map<String, dynamic>> bulkAddManagedRunners(
    List<Map<String, dynamic>> runners,
  ) async {
    final data = await post(
      ApiEndpoints.groupRunnersBulk,
      body: {'runners': runners},
    );
    return data is Map ? data.cast<String, dynamic>() : <String, dynamic>{};
  }

  // ---------------------------------------------------------------------------
  // Member Feed
  // ---------------------------------------------------------------------------

  Future<Map<String, dynamic>> getFeed({
    String? filter,
    String? cursor,
    String? authorId,
  }) async {
    final query = <String, dynamic>{
      if (filter != null && filter.isNotEmpty) 'filter': filter,
      if (cursor != null && cursor.isNotEmpty) 'cursor': cursor,
      if (authorId != null && authorId.isNotEmpty) 'authorId': authorId,
    };
    return _map(await get(ApiEndpoints.feed, query: query));
  }

  Future<Map<String, dynamic>> getFeedPost(String id) async =>
      _map(await get(ApiEndpoints.feedPost(id)));

  Future<Map<String, dynamic>> createFeedPost({
    String? body,
    List<String>? mediaIds,
    String? videoUrl,
  }) async => _map(
    await post(
      ApiEndpoints.feed,
      body: {
        if (body != null && body.trim().isNotEmpty) 'body': body.trim(),
        if (mediaIds != null && mediaIds.isNotEmpty) 'mediaIds': mediaIds,
        if (videoUrl != null && videoUrl.trim().isNotEmpty)
          'videoUrl': videoUrl.trim(),
      },
    ),
  );

  Future<Map<String, dynamic>> uploadFeedMedia(
    List<int> bytes,
    String filename, {
    int? width,
    int? height,
  }) => uploadFile(
    ApiEndpoints.feedMedia,
    bytes,
    filename,
    fields: {
      if (width != null) 'width': '$width',
      if (height != null) 'height': '$height',
    },
  );

  Future<void> discardFeedMedia(String id) async =>
      delete(ApiEndpoints.feedMediaById(id));

  Future<Map<String, dynamic>> updateFeedPost(String id, String body) async =>
      _map(await patch(ApiEndpoints.feedPost(id), body: {'body': body}));

  Future<void> deleteFeedPost(String id) async =>
      delete(ApiEndpoints.feedPost(id));

  Future<Map<String, dynamic>> setFeedLike(String id, bool liked) async => _map(
    liked
        ? await put(ApiEndpoints.feedLike(id))
        : await delete(ApiEndpoints.feedLike(id)),
  );

  Future<Map<String, dynamic>> setFeedSave(String id, bool saved) async => _map(
    saved
        ? await put(ApiEndpoints.feedSave(id))
        : await delete(ApiEndpoints.feedSave(id)),
  );

  Future<Map<String, dynamic>> shareFeedPost(String id) async =>
      _map(await post(ApiEndpoints.feedShare(id)));

  Future<Map<String, dynamic>> getFeedComments(
    String postId, {
    String? cursor,
  }) async => _map(
    await get(
      ApiEndpoints.feedComments(postId),
      query: {if (cursor != null && cursor.isNotEmpty) 'cursor': cursor},
    ),
  );

  Future<Map<String, dynamic>> getFeedReplies(
    String postId,
    String commentId, {
    String? cursor,
  }) async => _map(
    await get(
      ApiEndpoints.feedReplies(postId, commentId),
      query: {if (cursor != null && cursor.isNotEmpty) 'cursor': cursor},
    ),
  );

  Future<Map<String, dynamic>> addFeedComment(
    String postId,
    String body, {
    String? parentId,
  }) async => _map(
    await post(
      ApiEndpoints.feedComments(postId),
      body: {'body': body, if (parentId != null) 'parentId': parentId},
    ),
  );

  Future<Map<String, dynamic>> deleteFeedComment(String commentId) async =>
      _map(await delete(ApiEndpoints.feedCommentById(commentId)));

  Future<void> reportFeedPost(
    String postId, {
    required String reason,
    String? details,
  }) async {
    await post(
      ApiEndpoints.feedReport(postId),
      body: {
        'reason': reason,
        if (details != null && details.trim().isNotEmpty)
          'details': details.trim(),
      },
    );
  }

  // ---------------------------------------------------------------------------
  // Runner Connections (RUNNER only)
  // ---------------------------------------------------------------------------

  Future<Map<String, dynamic>> getConnectionsSummary() async =>
      _map(await get(ApiEndpoints.connectionsSummary));

  Future<Map<String, dynamic>> searchRunners(String q) async =>
      _map(await get(ApiEndpoints.connectionsSearch, query: {'q': q.trim()}));

  Future<Map<String, dynamic>> getConnectionSuggestions() async =>
      _map(await get(ApiEndpoints.connectionsSuggestions));

  Future<Map<String, dynamic>> getConnectionsList(
    String kind, {
    String? cursor,
  }) async => _map(
    await get(
      switch (kind) {
        'requests' => ApiEndpoints.connectionsRequests,
        'sent' => ApiEndpoints.connectionsSent,
        _ => ApiEndpoints.connectionsList,
      },
      query: {if (cursor != null && cursor.isNotEmpty) 'cursor': cursor},
    ),
  );

  Future<Map<String, dynamic>> getBlockedRunners() async =>
      _map(await get(ApiEndpoints.connectionsBlocked));

  Future<Map<String, dynamic>> sendConnectionRequest(String userId) async =>
      _map(await put(ApiEndpoints.connectionsUser(userId)));

  Future<Map<String, dynamic>> acceptConnectionRequest(String userId) async =>
      _map(await put(ApiEndpoints.connectionsRequestUser(userId)));

  Future<Map<String, dynamic>> declineConnectionRequest(String userId) async =>
      _map(await delete(ApiEndpoints.connectionsRequestUser(userId)));

  Future<Map<String, dynamic>> disconnectRunner(String userId) async =>
      _map(await delete(ApiEndpoints.connectionsUser(userId)));

  Future<Map<String, dynamic>> blockRunner(String userId) async =>
      _map(await put(ApiEndpoints.connectionsBlockUser(userId)));

  Future<Map<String, dynamic>> unblockRunner(String userId) async =>
      _map(await delete(ApiEndpoints.connectionsBlockUser(userId)));

  // ---------------------------------------------------------------------------
  // 24-hour Statuses (RUNNER only)
  // ---------------------------------------------------------------------------

  Future<Map<String, dynamic>> getStatuses() async =>
      _map(await get(ApiEndpoints.statuses));

  Future<Map<String, dynamic>> createTextStatus({
    required String body,
    String background = 'red',
  }) async => _map(
    await post(
      ApiEndpoints.statuses,
      body: {'body': body.trim(), 'background': background},
    ),
  );

  Future<Map<String, dynamic>> createMediaStatus({
    required List<int> bytes,
    required String filename,
    String? body,
    String background = 'ink',
  }) => uploadFile(
    ApiEndpoints.statuses,
    bytes,
    filename,
    fields: {
      if (body != null && body.trim().isNotEmpty) 'body': body.trim(),
      'background': background,
    },
  );

  Future<Map<String, dynamic>> updateStatus(
    String id, {
    required String body,
    String? background,
  }) async => _map(
    await patch(
      ApiEndpoints.statusById(id),
      body: {
        'body': body.trim(),
        if (background != null) 'background': background,
      },
    ),
  );

  Future<void> deleteStatus(String id) async =>
      delete(ApiEndpoints.statusById(id));

  Future<void> markStatusSeen(String id) async =>
      put(ApiEndpoints.statusView(id));

  Future<Map<String, dynamic>> getStatusViewers(String id) async =>
      _map(await get(ApiEndpoints.statusViewers(id)));

  Future<void> reportStatus(
    String id, {
    required String reason,
    String? details,
  }) async {
    await post(
      ApiEndpoints.statusReport(id),
      body: {
        'reason': reason,
        if (details != null && details.trim().isNotEmpty)
          'details': details.trim(),
      },
    );
  }

  // ---------------------------------------------------------------------------
  // Influencer Referrals & Payouts (INFLUENCER only)
  // ---------------------------------------------------------------------------

  Future<Map<String, dynamic>> resubmitInfluencerApplication() async =>
      _map(await post(ApiEndpoints.influencerResubmit));

  Future<Map<String, dynamic>> getInfluencerReferrals() async =>
      _map(await get(ApiEndpoints.influencerReferrals));

  Future<Map<String, dynamic>> requestInfluencerReferrals({
    String? note,
  }) async => _map(
    await post(
      ApiEndpoints.influencerReferralRequest,
      body: {
        if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
      },
    ),
  );

  Future<Map<String, dynamic>> createInfluencerReferralLink({
    required String label,
    String? code,
    String? destination,
  }) async => _map(
    await post(
      ApiEndpoints.influencerReferralLinks,
      body: {
        'label': label.trim(),
        if (code != null && code.trim().isNotEmpty) 'code': code.trim(),
        if (destination != null && destination.trim().isNotEmpty)
          'destination': destination.trim(),
      },
    ),
  );

  Future<Map<String, dynamic>> updateInfluencerReferralLink(
    String id, {
    String? label,
    String? destination,
    bool? isActive,
  }) async => _map(
    await patch(
      ApiEndpoints.influencerReferralLinkById(id),
      body: {
        if (label != null) 'label': label.trim(),
        if (destination != null) 'destination': destination.trim(),
        if (isActive != null) 'isActive': isActive,
      },
    ),
  );

  Future<void> deleteInfluencerReferralLink(String id) async =>
      delete(ApiEndpoints.influencerReferralLinkById(id));

  Future<Map<String, dynamic>> getInfluencerPayoutDetails() async =>
      _map(await get(ApiEndpoints.influencerPayoutDetails));

  Future<Map<String, dynamic>> saveInfluencerPayoutDetails(
    Map<String, dynamic> body,
  ) async => _map(await put(ApiEndpoints.influencerPayoutDetails, body: body));

  Future<void> deleteInfluencerPayoutDetails() async =>
      delete(ApiEndpoints.influencerPayoutDetails);

  Future<Map<String, dynamic>> getInfluencerPayments() async =>
      _map(await get(ApiEndpoints.influencerPayments));
}
