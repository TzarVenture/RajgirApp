/// Registration Models for Influencer, Group and Partner tracks

class MyRegistration {
  final bool registered;
  final String? role;
  final String? status;
  final Map<String, dynamic>? profile;

  MyRegistration({
    required this.registered,
    this.role,
    this.status,
    this.profile,
  });

  factory MyRegistration.fromJson(Map<String, dynamic> json) {
    return MyRegistration(
      registered: json['registered'] as bool? ?? false,
      role: json['role'] as String?,
      status: json['status'] as String?,
      profile: json['profile'] as Map<String, dynamic>?,
    );
  }
}

/// Name, email and mobile are NOT sent: the backend takes them from the signed-in account.
class InfluencerRegistrationDto {
  final String? stageName;
  final String city;
  final String country;
  final String primaryPlatform;
  final String profileUrl;
  final String followerCount;
  final String? engagementRate;
  final String targetNiche;
  final String collaborationDeliverables;

  InfluencerRegistrationDto({
    this.stageName,
    required this.city,
    this.country = 'India',
    required this.primaryPlatform,
    required this.profileUrl,
    required this.followerCount,
    this.engagementRate,
    required this.targetNiche,
    required this.collaborationDeliverables,
  });

  Map<String, dynamic> toJson() => {
        if (stageName != null) 'stageName': stageName,
        'city': city,
        'country': country,
        'primaryPlatform': primaryPlatform,
        'profileUrl': profileUrl,
        'followerCount': followerCount,
        if (engagementRate != null) 'engagementRate': engagementRate,
        'targetNiche': targetNiche,
        'collaborationDeliverables': collaborationDeliverables,
      };
}

class TeamRegistrationDto {
  final String teamName;
  final String? clubAffiliation;
  final String city;
  final int estimatedMembers;
  final String? notes;

  TeamRegistrationDto({
    required this.teamName,
    this.clubAffiliation,
    required this.city,
    this.estimatedMembers = 5,
    this.notes,
  });

  Map<String, dynamic> toJson() => {
        'teamName': teamName,
        if (clubAffiliation != null) 'clubAffiliation': clubAffiliation,
        'city': city,
        'estimatedMembers': estimatedMembers,
        if (notes != null) 'notes': notes,
      };
}

class CorporateRegistrationDto {
  final String companyName;
  final String? gstin;
  final String officialEmailDomain;
  final String designation;
  final int estimatedPasses;
  final String? csrFocus;
  final String? billingAddress;

  CorporateRegistrationDto({
    required this.companyName,
    this.gstin,
    required this.officialEmailDomain,
    required this.designation,
    required this.estimatedPasses,
    this.csrFocus,
    this.billingAddress,
  });

  Map<String, dynamic> toJson() => {
        'companyName': companyName,
        if (gstin != null) 'gstin': gstin,
        'officialEmailDomain': officialEmailDomain,
        'designation': designation,
        'estimatedPasses': estimatedPasses,
        if (csrFocus != null) 'csrFocus': csrFocus,
        if (billingAddress != null) 'billingAddress': billingAddress,
      };
}

class SchoolRegistrationDto {
  final String schoolName;
  final String boardAffiliation;
  final String city;
  final String teacherInCharge;
  final String teacherDesignation;
  final int estimatedStudents;
  final bool parentalConsentAgreed;

  SchoolRegistrationDto({
    required this.schoolName,
    required this.boardAffiliation,
    required this.city,
    required this.teacherInCharge,
    required this.teacherDesignation,
    required this.estimatedStudents,
    this.parentalConsentAgreed = true,
  });

  Map<String, dynamic> toJson() => {
        'schoolName': schoolName,
        'boardAffiliation': boardAffiliation,
        'city': city,
        'teacherInCharge': teacherInCharge,
        'teacherDesignation': teacherDesignation,
        'estimatedStudents': estimatedStudents,
        'parentalConsentAgreed': parentalConsentAgreed,
      };
}

class SponsorRegistrationDto {
  final String brandName;
  final String industry;
  final String tierInterest;
  final String budgetBand;
  final String? brandWebsite;
  final String? proposalDeliverables;

  SponsorRegistrationDto({
    required this.brandName,
    required this.industry,
    required this.tierInterest,
    required this.budgetBand,
    this.brandWebsite,
    this.proposalDeliverables,
  });

  Map<String, dynamic> toJson() => {
        'brandName': brandName,
        'industry': industry,
        'tierInterest': tierInterest,
        'budgetBand': budgetBand,
        if (brandWebsite != null) 'brandWebsite': brandWebsite,
        if (proposalDeliverables != null) 'proposalDeliverables': proposalDeliverables,
      };
}

class VendorRegistrationDto {
  final String businessName;
  final String stallCategory;
  final String stallSize;
  final String? fssaiNumber;
  final bool electricPowerRequired;
  final String? categoryOther;

  VendorRegistrationDto({
    this.categoryOther,
    required this.businessName,
    required this.stallCategory,
    required this.stallSize,
    this.fssaiNumber,
    this.electricPowerRequired = false,
  });

  Map<String, dynamic> toJson() => {
        'businessName': businessName,
        'stallCategory': stallCategory,
        'stallSize': stallSize,
        if (categoryOther != null) 'categoryOther': categoryOther,
        if (fssaiNumber != null) 'fssaiNumber': fssaiNumber,
        'electricPowerRequired': electricPowerRequired,
      };
}

class TourismRegistrationDto {
  final String businessName;
  final String serviceType;
  final String location;
  final String? distanceFromStartLine;
  final String inventoryCapacity;
  final String? discountOffering;

  TourismRegistrationDto({
    required this.businessName,
    required this.serviceType,
    required this.location,
    this.distanceFromStartLine,
    required this.inventoryCapacity,
    this.discountOffering,
  });

  Map<String, dynamic> toJson() => {
        'businessName': businessName,
        'serviceType': serviceType,
        'location': location,
        if (distanceFromStartLine != null) 'distanceFromStartLine': distanceFromStartLine,
        'inventoryCapacity': inventoryCapacity,
        if (discountOffering != null) 'discountOffering': discountOffering,
      };
}
