import '../utils/tourism.dart' show Json;
import 'api_client.dart';
import 'api_endpoints.dart';

List<Json> _list(dynamic data) => [
  if (data is List)
    for (final row in data)
      if (row is Map) row.cast<String, dynamic>(),
];

Json _one(dynamic data) =>
    data is Map ? data.cast<String, dynamic>() : <String, dynamic>{};

/// Text the server treats as "not given" when it is empty.
Json _filled(Json body) =>
    {...body}..removeWhere((_, v) => v == null || (v is String && v.isEmpty));

/// The rest of the admin console: race day, partners, money and the public content.
extension AdminApi on ApiClient {
  /// Every row of a paged list, a page at a time.
  Future<List<Json>> _everyPage(String path, String key) async {
    final rows = <Json>[];
    while (true) {
      final page = _one(
        await get(path, query: {'limit': 500, 'offset': rows.length}),
      );
      final more = _list(page[key]);
      rows.addAll(more);
      final total = (page['total'] as num?)?.toInt() ?? 0;
      if (more.isEmpty || rows.length >= total) return rows;
    }
  }

  // ── Runners, bibs and kits ────────────────────────────────────────────────
  Future<List<Json>> getAdminRunners() => _everyPage('runners', 'runners');

  Future<void> setAdminBib(String registration, String bib) =>
      patch('runners/$registration/bib', body: {'bibNumber': bib});

  /// How many runners got a bib number.
  Future<int> autoAllotAdminBibs() async =>
      (_one(await post('runners/bibs/auto-allot', body: {}))['assignedCount']
              as num?)
          ?.toInt() ??
      0;

  Future<Json> bulkAllotAdminBibs(List<Json> items) async =>
      _one(await post('runners/bibs/bulk-allot', body: {'items': items}));

  /// [collectedBy] is `SELF` or the name of the person who came for the kit.
  Future<void> setAdminKitCollected(String registration, String collectedBy) =>
      post(
        'runners/$registration/kit-collected',
        body: {'collectedBy': collectedBy},
      );

  Future<void> undoAdminKitCollected(String registration) =>
      delete('runners/$registration/kit-collected');

  // ── Volunteers and incidents ──────────────────────────────────────────────
  Future<List<Json>> getAdminVolunteers() =>
      _everyPage('volunteers', 'volunteers');

  Future<void> approveAdminVolunteer(String id) =>
      post('volunteers/$id/approve', body: {});

  Future<void> rejectAdminVolunteer(String id, String note) =>
      post('volunteers/$id/reject', body: _filled({'note': note}));

  /// An empty value clears that part of the assignment.
  Future<void> assignAdminVolunteer(String id, Json assignment) =>
      patch('volunteers/$id/assignment', body: assignment);

  Future<List<Json>> getAdminIncidents() async => _list(await get('incidents'));

  Future<void> updateAdminIncident(String id, String status, [String? note]) =>
      patch(
        'incidents/$id',
        body: _filled({'status': status, 'resolutionNote': note}),
      );

  Future<List<Json>> getAdminCreators() =>
      _everyPage('influencers', 'influencers');

  // ── Accounts ──────────────────────────────────────────────────────────────
  Future<void> updateAdminUser(String id, Json body) =>
      patch(ApiEndpoints.adminUserById(id), body: body);

  Future<List<Json>> getAdminPermissions() async =>
      _list(await get('admin/permissions'));

  Future<void> updateAdminPermissions(String id, Json body) =>
      patch('admin/permissions/$id', body: body);

  // ── Money ─────────────────────────────────────────────────────────────────
  /// [query] is `range` (7d, 30d, 90d, 12m, all) or `from` and `to` as YYYY-MM-DD.
  Future<Json> getAdminPaymentAnalytics(Map<String, String> query) async =>
      _one(await get('admin/payments/analytics', query: query));

  Future<void> createAdminPayment(Json body) =>
      post(ApiEndpoints.adminPayments, body: _filled(body));

  // ── Support and site text ─────────────────────────────────────────────────
  Future<void> createAdminSupportTicket(Json body) =>
      post(ApiEndpoints.adminSupport, body: body);

  Future<List<Json>> getAdminCms() async => _list(await get('admin/cms'));

  Future<void> saveAdminCms(Json body) => post('admin/cms', body: body);

  // ── Sponsors ──────────────────────────────────────────────────────────────
  Future<void> deleteAdminSponsorOffer(String id) =>
      delete('admin/sponsor-offers/$id');

  Future<void> deleteAdminSponsorGiveaway(String id) =>
      delete('admin/sponsor-giveaways/$id');

  // ── Vendors and stalls ────────────────────────────────────────────────────
  Future<void> allocateAdminStall(String vendorId, Json body) => patch(
    ApiEndpoints.adminVendorStall(vendorId),
    body: {...body}..removeWhere((_, v) => v == null),
  );

  Future<void> unassignAdminStall(String id, {required bool refund}) => post(
    ApiEndpoints.adminStallUnassign(id),
    body: {
      'refund': refund,
      if (refund) 'reason': 'Cancelled by the organisers',
    },
  );

  Future<void> deleteAdminStall(String id) =>
      delete(ApiEndpoints.adminStallById(id));

  Future<List<Json>> getAdminStallOrders() async =>
      _list(await get(ApiEndpoints.adminStallOrders));

  Future<void> refundAdminStallOrder(String id, Json body) =>
      patch(ApiEndpoints.adminStallOrderRefund(id), body: _filled(body));

  // ── Tourism ───────────────────────────────────────────────────────────────
  Future<void> updateAdminTourismPackage(String id, Json body) =>
      patch('${ApiEndpoints.adminTourismPackages}/$id', body: body);

  Future<void> deleteAdminTourismPackage(String id) =>
      delete('${ApiEndpoints.adminTourismPackages}/$id');

  Future<void> updateAdminTourismBooking(String id, Json body) =>
      patch('${ApiEndpoints.adminTourismBookings}/$id', body: body);

  Future<void> cancelAdminTourismBooking(String id, String reason) => post(
    ApiEndpoints.adminTourismBookingCancel(id),
    body: {'reason': reason},
  );

  Future<void> refundAdminTourismBooking(String id, Json body) =>
      post(ApiEndpoints.adminTourismBookingRefunded(id), body: _filled(body));

  Future<List<Json>> getAdminTourismPartners() async =>
      _list(await get('admin/tourism/partners'));

  Future<void> verifyAdminTourismPartner(
    String id,
    bool verified,
    String note,
  ) => post(
    'admin/tourism/partners/$id/verification',
    body: _filled({'verified': verified, 'note': note}),
  );

  Future<List<Json>> getAdminTourismReviews() async =>
      _list(await get('admin/tourism/reviews'));

  Future<void> setAdminTourismReviewHidden(
    String id,
    bool hidden, [
    String? reason,
  ]) => post(
    'admin/tourism/reviews/$id/visibility',
    body: _filled({'hidden': hidden, 'reason': reason}),
  );

  // ── Results ───────────────────────────────────────────────────────────────
  Future<List<Json>> getAdminResultRaces() async =>
      _list(await get('admin/content/results/races'));

  Future<Json> getAdminResults(
    String raceId, {
    String q = '',
    String status = '',
    int page = 1,
  }) async => _one(
    await get(
      'admin/content/results/races/$raceId',
      query: {
        'page': page,
        if (q.isNotEmpty) 'q': q,
        if (status.isNotEmpty) 'status': status,
      },
    ),
  );

  /// With [check] nothing is saved: the server only reports the problems.
  Future<Json> importAdminResults(
    String raceId,
    List<Map<String, String>> rows, {
    required bool check,
    required bool ranks,
  }) async => _one(
    await post(
      'admin/content/results/races/$raceId/import',
      body: {'rows': rows, 'dryRun': check, 'calculateRanks': ranks},
    ),
  );

  Future<Json> rankAdminResults(String raceId) async =>
      _one(await post('admin/content/results/races/$raceId/ranks', body: {}));

  Future<void> releaseAdminResults(
    String raceId, {
    required bool publish,
    String? note,
    bool notify = false,
  }) => post(
    'admin/content/results/races/$raceId/release',
    body: {
      'action': publish ? 'publish' : 'unpublish',
      if (publish) 'note': note,
      if (publish) 'notifyRunners': notify,
    },
  );

  Future<void> saveAdminResult(String registration, Json body) =>
      put('admin/content/results/entries/$registration', body: body);

  Future<void> deleteAdminResult(String registration) =>
      delete('admin/content/results/entries/$registration');

  // ── Albums, videos, press ─────────────────────────────────────────────────
  Future<List<Json>> getAdminAlbums() async =>
      _list(await get('admin/content/albums'));

  Future<Json> getAdminAlbum(String id) async =>
      _one(await get('admin/content/albums/$id'));

  Future<Json> createAdminAlbum(Json body) async =>
      _one(await post('admin/content/albums', body: body));

  Future<void> updateAdminAlbum(String id, Json body) =>
      patch('admin/content/albums/$id', body: body);

  Future<void> setAdminAlbumStatus(String id, String status) =>
      post('admin/content/albums/$id/status', body: {'status': status});

  Future<void> deleteAdminAlbum(String id) =>
      delete('admin/content/albums/$id');

  Future<void> orderAdminAlbum(String id, List<String> itemIds) =>
      post('admin/content/albums/$id/order', body: {'itemIds': itemIds});

  Future<Json> tagAdminAlbum(String id, List<Map<String, String>> rows) async =>
      _one(
        await post('admin/content/albums/$id/bib-tags', body: {'rows': rows}),
      );

  Future<void> updateAdminItem(String id, Json body) =>
      patch('admin/content/items/$id', body: body);

  Future<void> deleteAdminItem(String id) => delete('admin/content/items/$id');

  /// [kind] is `videos`, `community` or `press-kit`.
  Future<List<Json>> getAdminItems(String kind) async =>
      _list(await get('admin/content/$kind'));

  Future<void> addAdminLink(String kind, Json body) =>
      post('admin/content/$kind', body: _filled(body));

  Future<List<Json>> getAdminPress() async =>
      _list(await get('admin/content/press'));

  Future<Json> getAdminPressRelease(String id) async =>
      _one(await get('admin/content/press/$id'));

  Future<Json> createAdminPress(Json body) async =>
      _one(await post('admin/content/press', body: body));

  Future<void> updateAdminPress(String id, Json body) =>
      patch('admin/content/press/$id', body: body);

  /// [publishedAt] in the future schedules the release.
  Future<void> setAdminPressStatus(
    String id,
    String status, [
    String? publishedAt,
  ]) => post(
    'admin/content/press/$id/status',
    body: _filled({'status': status, 'publishedAt': publishedAt}),
  );

  Future<void> deleteAdminPress(String id) => delete('admin/content/press/$id');

  /// [file] is `cover` or `attachment`.
  Future<void> deleteAdminPressFile(String id, String file) =>
      delete('admin/content/press/$id/$file');
}
