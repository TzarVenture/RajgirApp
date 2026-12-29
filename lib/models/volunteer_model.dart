/// Volunteer and Incident Models matching backend Volunteer Module

class ApiVolunteer {
  final String id;
  final String fullName;
  final String email;
  final String phone;
  final String tShirtSize;
  final String emergencyContactName;
  final String emergencyContactPhone;
  final List<String> availability;
  final String rolePreference;
  final String? languagesSpoken;
  final String? dietaryRestrictions;
  final bool? medicalCertification;
  final String? status;
  final String submittedAt;

  // Deployment
  final String? assignedRole;
  final String? assignedStation;
  final String? assignedSector;
  final String? supervisorName;
  final String? supervisorPhone;
  final String? shiftStart;
  final String? shiftEnd;
  final String dutyStatus; // OFF_DUTY | ON_DUTY | ON_BREAK
  final String? dutyStatusAt;
  final Map<String, dynamic> checklist;
  final String? rejectionNote;

  ApiVolunteer({
    this.rejectionNote,
    required this.id,
    required this.fullName,
    required this.email,
    required this.phone,
    required this.tShirtSize,
    required this.emergencyContactName,
    required this.emergencyContactPhone,
    this.availability = const [],
    required this.rolePreference,
    this.languagesSpoken,
    this.dietaryRestrictions,
    this.medicalCertification,
    this.status,
    required this.submittedAt,
    this.assignedRole,
    this.assignedStation,
    this.assignedSector,
    this.supervisorName,
    this.supervisorPhone,
    this.shiftStart,
    this.shiftEnd,
    this.dutyStatus = 'OFF_DUTY',
    this.dutyStatusAt,
    this.checklist = const {},
  });

  factory ApiVolunteer.fromJson(Map<String, dynamic> json) {
    List<String> parseList(dynamic raw) {
      if (raw == null || raw is! List) return [];
      return raw.map((e) => e.toString()).toList();
    }

    return ApiVolunteer(
      id: json['id'] as String? ?? '',
      fullName: json['fullName'] as String? ?? '',
      email: json['email'] as String? ?? '',
      phone: json['phone'] as String? ?? '',
      tShirtSize: json['tShirtSize'] as String? ?? '',
      emergencyContactName: json['emergencyContactName'] as String? ?? '',
      emergencyContactPhone: json['emergencyContactPhone'] as String? ?? '',
      availability: parseList(json['availability']),
      rolePreference: json['rolePreference'] as String? ?? '',
      languagesSpoken: json['languagesSpoken'] as String?,
      dietaryRestrictions: json['dietaryRestrictions'] as String?,
      medicalCertification: json['medicalCertification'] as bool?,
      status: json['status'] as String?,
      submittedAt: json['submittedAt'] as String? ?? '',
      assignedRole: json['assignedRole'] as String?,
      assignedStation: json['assignedStation'] as String?,
      assignedSector: json['assignedSector'] as String?,
      supervisorName: json['supervisorName'] as String?,
      supervisorPhone: json['supervisorPhone'] as String?,
      shiftStart: json['shiftStart'] as String?,
      shiftEnd: json['shiftEnd'] as String?,
      dutyStatus: json['dutyStatus'] as String? ?? 'OFF_DUTY',
      dutyStatusAt: json['dutyStatusAt'] as String?,
      rejectionNote: json['rejectionNote'] as String?,
      checklist: (json['checklist'] as Map<String, dynamic>?) ?? {},
    );
  }
}

class ApiAttendance {
  final String id;
  final String checkInAt;
  final String? checkOutAt;
  final String? station;

  ApiAttendance({
    required this.id,
    required this.checkInAt,
    this.checkOutAt,
    this.station,
  });

  factory ApiAttendance.fromJson(Map<String, dynamic> json) {
    return ApiAttendance(
      id: json['id'] as String? ?? '',
      checkInAt: json['checkInAt'] as String? ?? '',
      checkOutAt: json['checkOutAt'] as String?,
      station: json['station'] as String?,
    );
  }
}

class ApiIncident {
  final String id;
  final String type;
  final String severity; // LOW | MEDIUM | HIGH | CRITICAL
  final bool isSos;
  final String location;
  final String? runnerBib;
  final String description;
  final String status; // OPEN | ACKNOWLEDGED | RESOLVED
  final String? acknowledgedAt;
  final String? resolvedAt;
  final String? resolutionNote;
  final String createdAt;
  final String? volunteerId;

  ApiIncident({
    required this.id,
    required this.type,
    required this.severity,
    required this.isSos,
    required this.location,
    this.runnerBib,
    required this.description,
    required this.status,
    this.acknowledgedAt,
    this.resolvedAt,
    this.resolutionNote,
    required this.createdAt,
    this.volunteerId,
  });

  factory ApiIncident.fromJson(Map<String, dynamic> json) {
    return ApiIncident(
      id: json['id'] as String? ?? '',
      type: json['type'] as String? ?? 'OTHER',
      severity: json['severity'] as String? ?? 'LOW',
      isSos: json['isSos'] as bool? ?? false,
      location: json['location'] as String? ?? '',
      runnerBib: json['runnerBib'] as String?,
      description: json['description'] as String? ?? '',
      status: json['status'] as String? ?? 'OPEN',
      acknowledgedAt: json['acknowledgedAt'] as String?,
      resolvedAt: json['resolvedAt'] as String?,
      resolutionNote: json['resolutionNote'] as String?,
      createdAt: json['createdAt'] as String? ?? '',
      volunteerId: json['volunteerId'] as String?,
    );
  }
}

class ApiVolunteerDashboard {
  final ApiVolunteer volunteer;
  final List<ApiAttendance> attendance;
  final List<ApiIncident> incidents;
  final bool checkInOpen;

  /// Shifts the volunteer desk assigned (station, race, times, status).
  final List<Map<String, dynamic>> shifts;

  /// Unread messages from the volunteer desk.
  final int unreadMessages;

  /// Signed code for the badge QR that staff scanners verify; null until the server has a secret.
  final String? badgeCode;

  ApiVolunteerDashboard({
    required this.volunteer,
    required this.attendance,
    required this.incidents,
    required this.checkInOpen,
    this.shifts = const [],
    this.unreadMessages = 0,
    this.badgeCode,
  });

  factory ApiVolunteerDashboard.fromJson(Map<String, dynamic> json) {
    return ApiVolunteerDashboard(
      volunteer: ApiVolunteer.fromJson(
        json['volunteer'] as Map<String, dynamic>,
      ),
      attendance:
          (json['attendance'] as List<dynamic>?)
              ?.map((e) => ApiAttendance.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
      incidents:
          (json['incidents'] as List<dynamic>?)
              ?.map((e) => ApiIncident.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
      checkInOpen: json['checkInOpen'] as bool? ?? false,
      shifts: [
        for (final s in (json['shifts'] as List? ?? const []))
          if (s is Map) s.cast<String, dynamic>(),
      ],
      unreadMessages: (json['unreadMessages'] as num?)?.toInt() ?? 0,
      badgeCode: json['badgeCode'] as String?,
    );
  }
}
