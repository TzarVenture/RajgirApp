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
import '../../models/community_model.dart';
import '../../models/volunteer_model.dart';
import '../../models/registration_models.dart';
import '../../providers/auth_provider.dart';

/// Centralized API Client targeting the NestJS backend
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

    throw ApiException(
      message: errorMessage,
      statusCode: response.statusCode,
      code: code,
      data: responseBody is Map<String, dynamic> ? responseBody : null,
    );
  }

  Future<bool>? _refreshing;

  /// The server rotates refresh tokens, so requests that fail together must share one refresh:
  /// a second call with the already used token would end the session.
  Future<bool> _attemptTokenRefresh() =>
      _refreshing ??= _refreshTokens().whenComplete(() => _refreshing = null);

  Future<bool> _refreshTokens() async {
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
    } catch (_) {
      // Failed to refresh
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
    final user = ApiUser.fromJson(data as Map<String, dynamic>);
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

  Future<RunnerRegistration> chooseRace({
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
    final full = await getRunnerMe();
    if (full != null) return full;
    return RunnerRegistration.fromJson(data as Map<String, dynamic>);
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
  }) async {
    final data = await post(
      ApiEndpoints.volunteerCheckIn,
      body: {
        if (latitude != null) 'latitude': latitude,
        if (longitude != null) 'longitude': longitude,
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
  Future<Map<String, dynamic>> createRunnerPaymentOrder({
    String? registrationNumber,
  }) async {
    final data = await post(
      ApiEndpoints.paymentsRunnerOrder,
      body: {},
      query: _regQuery(registrationNumber),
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

  // ---------------------------------------------------------------------------
  // Admin Console APIs (SUPER_ADMIN)
  // ---------------------------------------------------------------------------

  Future<Map<String, dynamic>> getAdminOverview() async {
    final data = await get(ApiEndpoints.adminOverview);
    return (data as Map?)?.cast<String, dynamic>() ?? const {};
  }

  Future<Map<String, dynamic>> getAdminAppealsSummary() async {
    final data = await get(ApiEndpoints.adminAppealsSummary);
    return (data as Map?)?.cast<String, dynamic>() ?? const {};
  }

  Future<({List<Map<String, dynamic>> items, int unreadCount})> getAdminFeed({
    int limit = 40,
  }) async {
    final data = await get(
      ApiEndpoints.notificationsAdminFeed,
      query: {'limit': limit},
    );
    final map = (data as Map?)?.cast<String, dynamic>() ?? const {};
    final raw = (map['items'] as List?) ?? const [];
    return (
      items: raw.map((e) => (e as Map).cast<String, dynamic>()).toList(),
      unreadCount: (map['unreadCount'] as num?)?.toInt() ?? 0,
    );
  }

  Future<void> markAdminFeedReadAll() async {
    await patch(ApiEndpoints.notificationsAdminFeedReadAll, body: {});
  }

  Future<List<Map<String, dynamic>>> getAdminUsers({int limit = 200}) async {
    final data = await get(ApiEndpoints.adminUsers, query: {'limit': limit});
    if (data is! List) return [];
    return data.map((e) => (e as Map).cast<String, dynamic>()).toList();
  }

  Future<Map<String, dynamic>> createAdminUser(
    Map<String, dynamic> payload,
  ) async {
    final data = await post(ApiEndpoints.adminUsers, body: payload);
    return (data as Map?)?.cast<String, dynamic>() ?? const {};
  }

  Future<void> setAdminUserStatus(String userId, String status) async {
    await patch(ApiEndpoints.adminUserStatus(userId), body: {'status': status});
  }

  Future<void> deleteAdminUser(String userId) async {
    await delete(ApiEndpoints.adminUserById(userId));
  }

  Future<List<Map<String, dynamic>>> getAdminEvents() async {
    final data = await get(ApiEndpoints.adminEvents);
    if (data is! List) return [];
    return data.map((e) => (e as Map).cast<String, dynamic>()).toList();
  }

  Future<Map<String, dynamic>> upsertAdminEvent(
    Map<String, dynamic> payload,
  ) async {
    final data = await post(ApiEndpoints.adminEvents, body: payload);
    return (data as Map?)?.cast<String, dynamic>() ?? const {};
  }

  Future<void> deleteAdminEvent(String id) async {
    await delete(ApiEndpoints.adminEventById(id));
  }

  Future<List<Map<String, dynamic>>> getAdminRunnerAppeals() async {
    final data = await get(ApiEndpoints.adminRunnerAppeals);
    if (data is! List) return [];
    return data.map((e) => (e as Map).cast<String, dynamic>()).toList();
  }

  Future<void> reviewAdminRunnerAppeal(
    String id, {
    required String decision,
    int? hoursValid,
    String? note,
  }) async {
    await post(
      ApiEndpoints.adminReviewRunnerAppeal(id),
      body: {
        'decision': decision.toLowerCase(),
        if (hoursValid != null) 'hoursValid': hoursValid,
        if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
      },
    );
  }

  Future<List<Map<String, dynamic>>> getAdminVolunteerAppeals() async =>
      _rows(await get(ApiEndpoints.adminVolunteerAppeals));

  Future<void> reviewAdminVolunteerAppeal(
    String id,
    String decision, {
    String? note,
  }) async {
    final text = note?.trim() ?? '';
    await post(
      '${ApiEndpoints.adminVolunteerAppeals}/$id/review',
      body: {'decision': decision, if (text.isNotEmpty) 'note': text},
    );
  }

  Future<List<Map<String, dynamic>>> getAdminQuotaAppeals() async {
    final data = await get(ApiEndpoints.adminQuotaAppeals);
    if (data is! List) return [];
    return data.map((e) => (e as Map).cast<String, dynamic>()).toList();
  }

  Future<void> reviewAdminQuotaAppeal(
    String type,
    String id, {
    required String decision,
    int? approvedQuota,
  }) async {
    await post(
      ApiEndpoints.adminReviewQuotaAppeal(type, id),
      body: {
        'decision': decision.toLowerCase(),
        if (approvedQuota != null) 'approvedQuota': approvedQuota,
      },
    );
  }

  /// Every application, with the group it came from in `type` (the server groups them by kind).
  Future<List<Map<String, dynamic>>> getAdminApplications() async {
    final data = await get(ApiEndpoints.adminApplications);
    if (data is List) return _rows(data);
    const types = {
      'corporates': 'corporate',
      'schools': 'school',
      'sponsors': 'sponsor',
      'vendors': 'vendor',
      'tourism': 'tourism',
      'teams': 'team',
    };
    return [
      for (final e in types.entries)
        for (final row in _rows(data, e.key)) {...row, 'type': e.value},
    ];
  }

  Future<void> reviewAdminApplication(
    String type,
    String id, {
    required String decision,
  }) async {
    if (type.toLowerCase() == 'influencer') {
      await post(
        ApiEndpoints.adminReviewInfluencer(id),
        body: {'decision': decision.toLowerCase()},
      );
    } else {
      await post(
        ApiEndpoints.adminReviewApplication(type, id),
        body: {'decision': decision.toLowerCase()},
      );
    }
  }

  Future<List<Map<String, dynamic>>> getAdminCommunities({
    String? filter,
  }) async {
    final data = await get(
      ApiEndpoints.adminCommunities,
      query: filter != null && filter != 'all' ? {'filter': filter} : null,
    );
    return _rows(data, 'communities');
  }

  Future<List<Map<String, dynamic>>> getAdminCommunityQuotaAppeals({
    String status = 'pending',
  }) async {
    final data = await get(
      ApiEndpoints.adminCommunityQuotaAppeals,
      query: {'status': status},
    );
    return _rows(data, 'appeals');
  }

  Future<void> reviewAdminCommunityQuotaAppeal(
    String userId, {
    required String decision,
    int? approvedLimit,
    String? note,
  }) async {
    await post(
      ApiEndpoints.adminReviewCommunityQuotaAppeal(userId),
      body: {
        'decision': decision.toLowerCase(),
        if (approvedLimit != null) 'approvedLimit': approvedLimit,
        if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
      },
    );
  }

  Future<void> reviewAdminCommunityLimitAppeal(
    String communityId, {
    required String decision,
    int? approvedLimit,
    String? note,
  }) async {
    await post(
      ApiEndpoints.adminReviewCommunityLimitAppeal(communityId),
      body: {
        'decision': decision.toLowerCase(),
        if (approvedLimit != null) 'approvedLimit': approvedLimit,
        if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
      },
    );
  }

  Future<void> setAdminCommunityFrozen(
    String communityId,
    bool freeze, {
    String? reason,
  }) async {
    await post(
      freeze
          ? ApiEndpoints.adminFreezeCommunity(communityId)
          : ApiEndpoints.adminUnfreezeCommunity(communityId),
      body: freeze ? {'reason': reason ?? 'Frozen by admin'} : {},
    );
  }

  Future<void> deleteAdminCommunity(
    String communityId, {
    String? reason,
  }) async {
    await post(
      ApiEndpoints.adminDeleteCommunity(communityId),
      body: {'reason': reason ?? 'Removed by admin'},
    );
  }

  Future<List<Map<String, dynamic>>> getAdminChatReports({
    String? status,
  }) async {
    final data = await get(
      ApiEndpoints.adminChatReports,
      query: {
        'limit': 50,
        if (status != null && status != 'ALL') 'status': status,
      },
    );
    return _rows(data, 'reports');
  }

  Future<void> resolveAdminChatReport(
    String reportId, {
    required String status,
    String? actionTaken,
    String? adminNotes,
  }) async {
    await patch(
      ApiEndpoints.adminResolveChatReport(reportId),
      body: {
        'status': status,
        if (actionTaken != null) 'actionTaken': actionTaken,
        if (adminNotes != null && adminNotes.trim().isNotEmpty)
          'adminNotes': adminNotes.trim(),
      },
    );
  }

  Future<List<Map<String, dynamic>>> getAdminSupportTickets() async {
    final data = await get(ApiEndpoints.adminSupport);
    if (data is! List) return [];
    return data.map((e) => (e as Map).cast<String, dynamic>()).toList();
  }

  Future<void> updateAdminSupportTicket(
    String id,
    Map<String, dynamic> payload,
  ) async {
    await patch(ApiEndpoints.adminSupportById(id), body: payload);
  }

  Future<List<Map<String, dynamic>>> getAdminPayments({int limit = 100}) async {
    final data = await get(ApiEndpoints.adminPayments, query: {'limit': limit});
    if (data is! List) return [];
    return data.map((e) => (e as Map).cast<String, dynamic>()).toList();
  }

  Future<void> updateAdminPaymentStatus(String id, String status) async {
    await patch(ApiEndpoints.adminPaymentStatus(id), body: {'status': status});
  }

  Future<List<Map<String, dynamic>>> getAdminCampaigns() async {
    final data = await get(ApiEndpoints.adminNotifications);
    if (data is! List) return [];
    return data.map((e) => (e as Map).cast<String, dynamic>()).toList();
  }

  Future<Map<String, dynamic>> createAdminCampaign(
    Map<String, dynamic> payload,
  ) async {
    final data = await post(ApiEndpoints.adminNotifications, body: payload);
    return (data as Map?)?.cast<String, dynamic>() ?? const {};
  }

  Future<void> sendAdminCampaign(String id) async {
    await post(ApiEndpoints.adminSendNotification(id), body: {});
  }

  Future<List<Map<String, dynamic>>> getAdminAuditLogs({
    int limit = 100,
  }) async {
    final data = await get(
      ApiEndpoints.adminAuditLogs,
      query: {'limit': limit},
    );
    if (data is! List) return [];
    return data.map((e) => (e as Map).cast<String, dynamic>()).toList();
  }

  Future<List<Map<String, dynamic>>> getAdminSettings() async {
    final data = await get(ApiEndpoints.adminSettings);
    if (data is! List) return [];
    return data.map((e) => (e as Map).cast<String, dynamic>()).toList();
  }

  Future<void> upsertAdminSetting(Map<String, dynamic> setting) async {
    await post(ApiEndpoints.adminSettings, body: setting);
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

  /// An empty [reply] removes the reply.
  Future<void> replyTourismReview(String id, String reply) async {
    await post(
      '${ApiEndpoints.tourismPartnerReviews}/$id/reply',
      body: {'reply': reply.trim()},
    );
  }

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
  Future<Map<String, dynamic>> getAdminSponsorSubmissions() async {
    final data = await get(ApiEndpoints.adminSponsorSubmissions);
    return (data as Map?)?.cast<String, dynamic>() ?? const {};
  }

  Future<void> reviewAdminSponsorOffer(
    String id,
    String decision, {
    String? note,
  }) async {
    await post(
      ApiEndpoints.adminReviewSponsorOffer(id),
      body: {
        'decision': decision.toLowerCase(),
        if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
      },
    );
  }

  Future<void> reviewAdminSponsorGiveaway(
    String id,
    String decision, {
    String? note,
    bool? isActive,
  }) async {
    await post(
      ApiEndpoints.adminReviewSponsorGiveaway(id),
      body: {
        'decision': decision.toLowerCase(),
        if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
        if (isActive != null) 'isActive': isActive,
      },
    );
  }

  Future<List<Map<String, dynamic>>> getAdminStalls() async {
    final data = await get(ApiEndpoints.adminStalls);
    if (data is List) {
      return data.map((e) => (e as Map).cast<String, dynamic>()).toList();
    }
    return const [];
  }

  Future<void> releaseAdminStalls(Map<String, dynamic> payload) async {
    await post(ApiEndpoints.adminStallsRelease, body: payload);
  }

  Future<void> setAdminStallStatus(String id, String status) async {
    await patch(ApiEndpoints.adminStallStatus(id), body: {'status': status});
  }

  Future<void> setAdminVendorCompliance(
    String vendorId,
    bool verified, {
    String? note,
  }) async {
    await patch(
      ApiEndpoints.adminVendorCompliance(vendorId),
      body: {
        'verified': verified,
        if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
      },
    );
  }

  Future<List<Map<String, dynamic>>> getAdminTourismPackages() async {
    final data = await get(ApiEndpoints.adminTourismPackages);
    if (data is List) {
      return data.map((e) => (e as Map).cast<String, dynamic>()).toList();
    }
    return const [];
  }

  Future<void> reviewAdminTourismPackage(
    String id,
    String decision, {
    String? note,
  }) async {
    await post(
      ApiEndpoints.adminTourismPackageReview(id),
      body: {
        'decision': decision.toLowerCase(),
        if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
      },
    );
  }

  Future<void> featureAdminTourismPackage(String id, bool featured) async {
    await post(
      ApiEndpoints.adminTourismPackageFeature(id),
      body: {'featured': featured},
    );
  }

  Future<List<Map<String, dynamic>>> getAdminTourismBookings() async {
    final data = await get(ApiEndpoints.adminTourismBookings);
    if (data is List) {
      return data.map((e) => (e as Map).cast<String, dynamic>()).toList();
    }
    return const [];
  }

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
}
