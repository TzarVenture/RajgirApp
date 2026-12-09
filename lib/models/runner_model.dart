/// Runner and Race Models matching backend DTOs & Schema

class RaceCategory {
  final String? id;
  final String distance;
  final String title;
  final int fee;
  final int minAge;
  final String description;
  final String? terrain;
  final List<String> perks;
  final String startTime;
  final int cutoffMinutes;
  final int capacity;
  final bool isTimed;
  final bool isActive;
  final int? spotsLeft;
  final DateTime? registrationOpensAt;
  final DateTime? registrationClosesAt;
  final String registrationState; // 'OPEN' | 'NOT_YET_OPEN' | 'CLOSED'

  const RaceCategory({
    this.id,
    required this.distance,
    required this.title,
    required this.fee,
    required this.minAge,
    this.description = '',
    this.terrain,
    this.perks = const [],
    this.startTime = '05:30',
    this.cutoffMinutes = 180,
    this.capacity = 1000,
    this.isTimed = true,
    this.isActive = true,
    this.spotsLeft,
    this.registrationOpensAt,
    this.registrationClosesAt,
    this.registrationState = 'OPEN',
  });

  factory RaceCategory.fromJson(Map<String, dynamic> json) {
    final distance = json['distance'] as String? ?? '';
    final isTimed = json['isTimed'] as bool? ?? true;
    final opensRaw = json['registrationOpensAt'] as String?;
    final closesRaw = json['registrationClosesAt'] as String?;
    final rawPerks = json['perks'];
    final parsedPerks = rawPerks is List
        ? rawPerks.map((e) => e.toString().trim()).where((s) => s.isNotEmpty).toList()
        : const <String>[];
    return RaceCategory(
      id: json['id'] as String?,
      distance: distance,
      title: json['title'] as String? ?? distance,
      fee: (json['fee'] as num?)?.toInt() ?? 0,
      minAge: (json['minAge'] as num?)?.toInt() ?? 18,
      description: json['description'] as String? ??
          (isTimed
              ? 'RFID chip-timed race through the heritage hills of Rajgir.'
              : 'Scenic community fun run celebrating Rajgir heritage.'),
      terrain: (json['terrain'] as String?)?.trim(),
      perks: parsedPerks,
      startTime: json['startTime'] as String? ?? '05:30',
      cutoffMinutes: (json['cutoffMinutes'] as num?)?.toInt() ?? 180,
      capacity: (json['capacity'] as num?)?.toInt() ?? 1000,
      isTimed: isTimed,
      isActive: json['isActive'] as bool? ?? true,
      spotsLeft: (json['spotsLeft'] as num?)?.toInt(),
      registrationOpensAt: opensRaw != null ? DateTime.tryParse(opensRaw) : null,
      registrationClosesAt: closesRaw != null ? DateTime.tryParse(closesRaw) : null,
      registrationState: json['registrationState'] as String? ?? 'OPEN',
    );
  }

  bool get isSoldOut => spotsLeft != null && spotsLeft! <= 0;
  bool get isOpenForRegistration => isActive && registrationState == 'OPEN' && !isSoldOut;

  String get formattedCutoff {
    if (cutoffMinutes < 60) return '${cutoffMinutes}m';
    final h = cutoffMinutes ~/ 60;
    final m = cutoffMinutes % 60;
    return m == 0 ? '${h}h 00m' : '${h}h ${m}m';
  }

  String get formattedStartTime {
    final parts = startTime.split(':');
    if (parts.length != 2) return startTime;
    final h = int.tryParse(parts[0]) ?? 5;
    final m = parts[1];
    final suffix = h >= 12 ? 'PM' : 'AM';
    final h12 = h == 0 ? 12 : (h > 12 ? h - 12 : h);
    return '${h12.toString().padLeft(2, '0')}:$m $suffix';
  }
}

/// Holds the live backend race categories from GET /api/v1/events with
/// [kRaceCategories] as the initial/offline fallback.
class RaceCategoryCatalog {
  static List<RaceCategory> current = List<RaceCategory>.from(kRaceCategories);

  static void update(List<RaceCategory> live) {
    if (live.isNotEmpty) {
      current = List<RaceCategory>.from(live);
    }
  }
}

const List<RaceCategory> kRaceCategories = [
  RaceCategory(
    distance: '42.2 KM',
    title: 'Full Heritage Marathon',
    fee: 1999,
    minAge: 18,
    description: 'Challenging scenic course through Ratnagiri Hills and ancient stupas.',
  ),
  RaceCategory(
    distance: '21.1 KM',
    title: 'Half Marathon',
    fee: 1499,
    minAge: 18,
    description: 'Fast-paced endurance race along historic landmarks.',
  ),
  RaceCategory(
    distance: '10 KM',
    title: 'Rajgir Hill Challenge',
    fee: 999,
    minAge: 15,
    description: 'Exciting hill course for fitness enthusiasts and competitive runners.',
  ),
  RaceCategory(
    distance: '5 KM',
    title: 'Heritage Dream Run',
    fee: 699,
    minAge: 10,
    description: 'Scenic community run celebrating history, culture, and wellness.',
  ),
  RaceCategory(
    distance: '3 KM',
    title: 'Family & Kids Fun Run',
    fee: 499,
    minAge: 5,
    description: 'Open for families, juniors, and first-time participants.',
  ),
];

class AddonItem {
  final String id;
  final String title;
  final int price;

  const AddonItem({
    required this.id,
    required this.title,
    required this.price,
  });

  factory AddonItem.fromJson(Map<String, dynamic> json) {
    return AddonItem(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? '',
      price: (json['price'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {'id': id, 'title': title, 'price': price};
}

const List<AddonItem> kAvailableAddons = [
  AddonItem(
    id: 'hoodie',
    title: 'Official Rajgir Marathon Finisher Hoodie',
    price: 899,
  ),
  AddonItem(
    id: 'transit_patna',
    title: 'Patna Junction AC Shuttle (Round-Trip)',
    price: 350,
  ),
  AddonItem(
    id: 'transit_gaya',
    title: 'Gaya Airport/Jn. AC Shuttle (Round-Trip)',
    price: 300,
  ),
  AddonItem(
    id: 'pasta_party',
    title: 'Carb-Load Pasta Dinner Buffet (Race Eve)',
    price: 450,
  ),
];

class PriceQuote {
  final RaceCategory category;
  final List<AddonItem> addons;
  final int gross;
  final int discount;
  final int net;
  final String? coupon;

  PriceQuote({
    required this.category,
    required this.addons,
    required this.gross,
    required this.discount,
    required this.net,
    this.coupon,
  });

  static PriceQuote calculate(
    String distance, {
    List<RaceCategory>? categories,
    List<String> selectedAddonIds = const [],
    String? couponCode,
  }) {
    final pool = (categories != null && categories.isNotEmpty) ? categories : RaceCategoryCatalog.current;
    final cat = pool.firstWhere(
      (c) => c.distance == distance,
      orElse: () => pool.first,
    );

    final selected = kAvailableAddons
        .where((a) => selectedAddonIds.contains(a.id))
        .toList();

    final addonSum = selected.fold<int>(0, (sum, a) => sum + a.price);
    final gross = cat.fee + addonSum;

    final coupon = (couponCode ?? '').trim().toUpperCase();
    int discount = 0;
    if (coupon == 'RAJGIR100') {
      discount = (gross * 0.10).round();
    } else if (coupon == 'EARLYBIRD') {
      discount = 200;
    }

    final net = (gross - discount) > 0 ? (gross - discount) : 1;

    return PriceQuote(
      category: cat,
      addons: selected,
      gross: gross,
      discount: discount,
      net: net,
      coupon: discount > 0 ? coupon : null,
    );
  }
}

class ApiSplit {
  final String label;
  final double distanceKm;
  final int elapsedSeconds;

  ApiSplit({
    required this.label,
    required this.distanceKm,
    required this.elapsedSeconds,
  });

  factory ApiSplit.fromJson(Map<String, dynamic> json) {
    return ApiSplit(
      label: json['label'] as String? ?? '',
      distanceKm: (json['distanceKm'] as num?)?.toDouble() ?? 0.0,
      elapsedSeconds: (json['elapsedSeconds'] as num?)?.toInt() ?? 0,
    );
  }

  String get formattedTime {
    final hours = elapsedSeconds ~/ 3600;
    final minutes = (elapsedSeconds % 3600) ~/ 60;
    final seconds = elapsedSeconds % 60;
    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
    }
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }
}

class RaceResult {
  final String status;
  final int? gunTimeSeconds;
  final int? netTimeSeconds;
  final int? overallRank;
  final int? genderRank;
  final int? categoryRank;
  final String? ageCategory;
  final List<ApiSplit> splits;
  final String? publishedAt;

  RaceResult({
    required this.status,
    this.gunTimeSeconds,
    this.netTimeSeconds,
    this.overallRank,
    this.genderRank,
    this.categoryRank,
    this.ageCategory,
    this.splits = const [],
    this.publishedAt,
  });

  factory RaceResult.fromJson(Map<String, dynamic> json) {
    return RaceResult(
      status: json['status'] as String? ?? 'FINISHED',
      gunTimeSeconds: (json['gunTimeSeconds'] as num?)?.toInt(),
      netTimeSeconds: (json['netTimeSeconds'] as num?)?.toInt(),
      overallRank: (json['overallRank'] as num?)?.toInt(),
      genderRank: (json['genderRank'] as num?)?.toInt(),
      categoryRank: (json['categoryRank'] as num?)?.toInt(),
      ageCategory: json['ageCategory'] as String?,
      splits: (json['splits'] as List<dynamic>?)
              ?.map((s) => ApiSplit.fromJson(s as Map<String, dynamic>))
              .toList() ??
          [],
      publishedAt: json['publishedAt'] as String?,
    );
  }

  String formatSeconds(int? seconds) {
    if (seconds == null) return '--:--';
    final hours = seconds ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;
    final sec = seconds % 60;
    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${sec.toString().padLeft(2, '0')}';
    }
    return '${minutes.toString().padLeft(2, '0')}:${sec.toString().padLeft(2, '0')}';
  }
}

class RunnerRegistration {
  final String id;
  final String registrationNumber;
  final String distance;
  final String raceTitle;
  final int baseFee;
  final String firstName;
  final String lastName;
  final String email;
  final String phone;
  final String dateOfBirth;
  final int ageOnRaceDay;
  final String gender;
  final String bibName;
  final String bloodGroup;
  final String tshirtSize;
  final String emergencyName;
  final String emergencyRelation;
  final String emergencyPhone;
  final String? medicalNotes;
  final String city;
  final String state;
  final String pincode;
  final String? country;
  final String? runningClub;
  final List<AddonItem> selectedAddons;
  final int grossAmount;
  final int? discountAmount;
  final int netAmount;
  final String? couponCode;
  final String? paymentStatus;
  final String? qrCodeToken;
  final bool waiverAgreed;
  final String createdAt;
  final String? estimatedFinishTime;
  final String? bibNumber;
  final String? startWave;
  final String? kitCollectedAt;
  final String? kitCollectedBy;
  final String? medicalUpdatedAt;
  final RaceCategory? raceCategory;
  final RaceResult? result;

  RunnerRegistration({
    required this.id,
    required this.registrationNumber,
    required this.distance,
    required this.raceTitle,
    required this.baseFee,
    required this.firstName,
    required this.lastName,
    required this.email,
    required this.phone,
    required this.dateOfBirth,
    required this.ageOnRaceDay,
    required this.gender,
    required this.bibName,
    required this.bloodGroup,
    required this.tshirtSize,
    required this.emergencyName,
    required this.emergencyRelation,
    required this.emergencyPhone,
    this.medicalNotes,
    required this.city,
    required this.state,
    required this.pincode,
    this.country,
    this.runningClub,
    this.selectedAddons = const [],
    required this.grossAmount,
    this.discountAmount,
    required this.netAmount,
    this.couponCode,
    this.paymentStatus,
    this.qrCodeToken,
    required this.waiverAgreed,
    required this.createdAt,
    this.estimatedFinishTime,
    this.bibNumber,
    this.startWave,
    this.kitCollectedAt,
    this.kitCollectedBy,
    this.medicalUpdatedAt,
    this.raceCategory,
    this.result,
  });

  String get fullName => '$firstName $lastName'.trim();

  factory RunnerRegistration.fromJson(Map<String, dynamic> json) {
    List<AddonItem> parseAddons(dynamic raw) {
      if (raw == null || raw is! List) return [];
      return raw.map((item) => AddonItem.fromJson(item as Map<String, dynamic>)).toList();
    }

    return RunnerRegistration(
      id: json['id'] as String? ?? '',
      registrationNumber: json['registrationNumber'] as String? ?? '',
      distance: json['distance'] as String? ?? '',
      raceTitle: json['raceTitle'] as String? ?? '',
      baseFee: (json['baseFee'] as num?)?.toInt() ?? 0,
      firstName: json['firstName'] as String? ?? '',
      lastName: json['lastName'] as String? ?? '',
      email: json['email'] as String? ?? '',
      phone: json['phone'] as String? ?? '',
      dateOfBirth: json['dateOfBirth'] as String? ?? '',
      ageOnRaceDay: (json['ageOnRaceDay'] as num?)?.toInt() ?? 0,
      gender: json['gender'] as String? ?? '',
      bibName: json['bibName'] as String? ?? '',
      bloodGroup: json['bloodGroup'] as String? ?? '',
      tshirtSize: json['tshirtSize'] as String? ?? '',
      emergencyName: json['emergencyName'] as String? ?? '',
      emergencyRelation: json['emergencyRelation'] as String? ?? '',
      emergencyPhone: json['emergencyPhone'] as String? ?? '',
      medicalNotes: json['medicalNotes'] as String?,
      city: json['city'] as String? ?? '',
      state: json['state'] as String? ?? '',
      pincode: json['pincode'] as String? ?? '',
      country: json['country'] as String?,
      runningClub: json['runningClub'] as String?,
      selectedAddons: parseAddons(json['selectedAddons']),
      grossAmount: (json['grossAmount'] as num?)?.toInt() ?? 0,
      discountAmount: (json['discountAmount'] as num?)?.toInt(),
      netAmount: (json['netAmount'] as num?)?.toInt() ?? 0,
      couponCode: json['couponCode'] as String?,
      paymentStatus: json['paymentStatus'] as String?,
      qrCodeToken: json['qrCodeToken'] as String?,
      waiverAgreed: json['waiverAgreed'] as bool? ?? true,
      createdAt: json['createdAt'] as String? ?? '',
      estimatedFinishTime: json['estimatedFinishTime'] as String?,
      bibNumber: json['bibNumber'] as String?,
      startWave: json['startWave'] as String?,
      kitCollectedAt: json['kitCollectedAt'] as String?,
      kitCollectedBy: json['kitCollectedBy'] as String?,
      medicalUpdatedAt: json['medicalUpdatedAt'] as String?,
      raceCategory: json['raceCategory'] != null
          ? RaceCategory.fromJson(json['raceCategory'] as Map<String, dynamic>)
          : null,
      result: json['result'] != null ? RaceResult.fromJson(json['result'] as Map<String, dynamic>) : null,
    );
  }
}

/// Saved runner details when the user registered with "Choose my race later" (`raceLater: true`).
class RunnerDraft {
  final String id;
  final String firstName;
  final String lastName;
  final String email;
  final String phone;
  final String dateOfBirth;
  final String gender;
  final String bibName;
  final String bloodGroup;
  final String tshirtSize;
  final String emergencyName;
  final String emergencyRelation;
  final String emergencyPhone;
  final String? medicalNotes;
  final String city;
  final String state;
  final String pincode;
  final String? country;
  final String? runningClub;
  final String createdAt;

  const RunnerDraft({
    required this.id,
    required this.firstName,
    required this.lastName,
    required this.email,
    required this.phone,
    required this.dateOfBirth,
    required this.gender,
    required this.bibName,
    required this.bloodGroup,
    required this.tshirtSize,
    required this.emergencyName,
    required this.emergencyRelation,
    required this.emergencyPhone,
    this.medicalNotes,
    required this.city,
    required this.state,
    required this.pincode,
    this.country,
    this.runningClub,
    required this.createdAt,
  });

  String get fullName => '$firstName $lastName'.trim();

  factory RunnerDraft.fromJson(Map<String, dynamic> json) {
    return RunnerDraft(
      id: json['id'] as String? ?? '',
      firstName: json['firstName'] as String? ?? '',
      lastName: json['lastName'] as String? ?? '',
      email: json['email'] as String? ?? '',
      phone: json['phone'] as String? ?? '',
      dateOfBirth: json['dateOfBirth'] as String? ?? '',
      gender: json['gender'] as String? ?? '',
      bibName: json['bibName'] as String? ?? '',
      bloodGroup: json['bloodGroup'] as String? ?? '',
      tshirtSize: json['tshirtSize'] as String? ?? '',
      emergencyName: json['emergencyName'] as String? ?? '',
      emergencyRelation: json['emergencyRelation'] as String? ?? '',
      emergencyPhone: json['emergencyPhone'] as String? ?? '',
      medicalNotes: json['medicalNotes'] as String?,
      city: json['city'] as String? ?? '',
      state: json['state'] as String? ?? '',
      pincode: json['pincode'] as String? ?? '',
      country: json['country'] as String?,
      runningClub: json['runningClub'] as String?,
      createdAt: json['createdAt'] as String? ?? '',
    );
  }
}

/// Unified state for the Runner Hub: either a full [registration] or a [draft] awaiting race selection.
class RunnerPortalState {
  final RunnerRegistration? registration;
  final RunnerDraft? draft;

  const RunnerPortalState({this.registration, this.draft});

  bool get hasRegistration => registration != null;
  bool get isAwaitingRace => registration == null && draft != null;
}
