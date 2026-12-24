/// User Models matching backend User schema
enum ApiRole {
  RUNNER,
  VOLUNTEER,
  INFLUENCER,
  TEAM_CAPTAIN,
  CORPORATE_MANAGER,
  SCHOOL_COORDINATOR,
  SPONSOR,
  VENDOR,
  TOURISM_PARTNER,
  SUPER_ADMIN,
}

enum AccountStatus { PENDING_ONBOARDING, PENDING_APPROVAL, ACTIVE, SUSPENDED }

class ApiUser {
  final String id;
  final String email;
  final String? phone;
  final String firstName;
  final String lastName;
  final String fullName;
  final ApiRole? role;
  final AccountStatus status;
  final bool emailVerified;
  final String? avatarUrl;

  /// The account still uses the temporary password it was created with.
  final bool mustChangePassword;

  bool get isAdmin => role == ApiRole.SUPER_ADMIN;

  ApiUser({
    required this.id,
    required this.email,
    this.phone,
    this.firstName = '',
    this.lastName = '',
    required this.fullName,
    this.role,
    required this.status,
    required this.emailVerified,
    this.avatarUrl,
    this.mustChangePassword = false,
  });

  factory ApiUser.fromJson(Map<String, dynamic> json) {
    ApiRole? parseRole(String? r) {
      if (r == null) return null;
      try {
        return ApiRole.values.firstWhere((e) => e.name == r);
      } catch (_) {
        return null;
      }
    }

    AccountStatus parseStatus(String? s) {
      if (s == null) return AccountStatus.PENDING_ONBOARDING;
      try {
        return AccountStatus.values.firstWhere((e) => e.name == s);
      } catch (_) {
        return AccountStatus.PENDING_ONBOARDING;
      }
    }

    return ApiUser(
      id: json['id'] as String? ?? '',
      email: json['email'] as String? ?? '',
      phone: json['phone'] as String?,
      firstName: json['firstName'] as String? ?? '',
      lastName: json['lastName'] as String? ?? '',
      fullName:
          json['fullName'] as String? ??
          json['full_name'] as String? ??
          '${json['firstName'] ?? ''} ${json['lastName'] ?? ''}'.trim(),
      role: parseRole(json['role'] as String?),
      status: parseStatus(json['status'] as String?),
      emailVerified: json['emailVerified'] as bool? ?? false,
      avatarUrl: json['avatarUrl'] as String?,
      mustChangePassword: json['mustChangePassword'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'email': email,
      'phone': phone,
      'firstName': firstName,
      'lastName': lastName,
      'fullName': fullName,
      'role': role?.name,
      'status': status.name,
      'emailVerified': emailVerified,
      if (avatarUrl != null) 'avatarUrl': avatarUrl,
      if (mustChangePassword) 'mustChangePassword': true,
    };
  }
}

class ApiSession {
  final String accessToken;
  final String refreshToken;
  final int expiresAt;

  ApiSession({
    required this.accessToken,
    required this.refreshToken,
    required this.expiresAt,
  });

  factory ApiSession.fromJson(Map<String, dynamic> json) {
    return ApiSession(
      accessToken: json['accessToken'] as String? ?? '',
      refreshToken: json['refreshToken'] as String? ?? '',
      expiresAt: (json['expiresAt'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'accessToken': accessToken,
      'refreshToken': refreshToken,
      'expiresAt': expiresAt,
    };
  }
}
