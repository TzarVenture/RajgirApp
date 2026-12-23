import 'user_model.dart';

class SupportTopicOption {
  final String id;
  final String label;

  const SupportTopicOption({required this.id, required this.label});
}

class SupportTicket {
  final String id;
  final String ticketNumber;
  final String category;
  final String subject;
  final String message;
  final String priority;
  final String status;
  final String? resolutionNote;
  final String createdAt;
  final String updatedAt;

  SupportTicket({
    required this.id,
    required this.ticketNumber,
    required this.category,
    required this.subject,
    required this.message,
    required this.priority,
    required this.status,
    this.resolutionNote,
    required this.createdAt,
    required this.updatedAt,
  });

  factory SupportTicket.fromJson(Map<String, dynamic> json) {
    return SupportTicket(
      id: json['id'] as String? ?? '',
      ticketNumber: json['ticketNumber'] as String? ?? '',
      category: json['category'] as String? ?? 'OTHER',
      subject: json['subject'] as String? ?? '',
      message: json['message'] as String? ?? '',
      priority: json['priority'] as String? ?? 'NORMAL',
      status: json['status'] as String? ?? 'OPEN',
      resolutionNote: json['resolutionNote'] as String?,
      createdAt: json['createdAt'] as String? ?? '',
      updatedAt: json['updatedAt'] as String? ?? '',
    );
  }
}

class CreatedTicketResponse {
  final String ticketNumber;
  final String status;
  final String priority;
  final String subject;
  final String createdAt;
  final String expectedResolution;

  CreatedTicketResponse({
    required this.ticketNumber,
    required this.status,
    required this.priority,
    required this.subject,
    required this.createdAt,
    required this.expectedResolution,
  });

  factory CreatedTicketResponse.fromJson(Map<String, dynamic> json) {
    return CreatedTicketResponse(
      ticketNumber: json['ticketNumber'] as String? ?? '',
      status: json['status'] as String? ?? 'OPEN',
      priority: json['priority'] as String? ?? 'NORMAL',
      subject: json['subject'] as String? ?? '',
      createdAt: json['createdAt'] as String? ?? '',
      expectedResolution:
          json['expectedResolution'] as String? ?? 'Within 24 hours',
    );
  }
}

List<SupportTopicOption> supportTopicsForRole(ApiRole? role) {
  switch (role) {
    case ApiRole.VOLUNTEER:
      return const [
        SupportTopicOption(
          id: 'SHIFT_ASSIGNMENT',
          label: 'Shift & Station Assignment',
        ),
        SupportTopicOption(
          id: 'CHECKIN_ISSUE',
          label: 'Check-In / Duty Status Issue',
        ),
        SupportTopicOption(
          id: 'CREW_KIT',
          label: 'Volunteer Kit & Accreditation',
        ),
        SupportTopicOption(
          id: 'INCIDENT_ESCALATION',
          label: 'Incident / Course Escalation',
        ),
        SupportTopicOption(id: 'OTHER', label: 'Other Volunteer Inquiry'),
      ];
    case ApiRole.INFLUENCER:
      return const [
        SupportTopicOption(
          id: 'MEDIA_PASS',
          label: 'Media & Creator Accreditation Pass',
        ),
        SupportTopicOption(
          id: 'BRAND_KIT',
          label: 'Official Brand Kit & Assets',
        ),
        SupportTopicOption(
          id: 'DELIVERABLES',
          label: 'Campaign Deliverables & Briefing',
        ),
        SupportTopicOption(id: 'OTHER', label: 'Other Creator Inquiry'),
      ];
    case ApiRole.TEAM_CAPTAIN:
      return const [
        SupportTopicOption(
          id: 'ROSTER_UPLOAD',
          label: 'Squad Roster & Runner Management',
        ),
        SupportTopicOption(
          id: 'QUOTA_APPEAL',
          label: '50+ Runner Quota Appeal',
        ),
        SupportTopicOption(
          id: 'RUNNER_LOGIN',
          label: 'Runner Login / Password Issue',
        ),
        SupportTopicOption(
          id: 'KIT_PICKUP',
          label: 'Group Bib & Expo Kit Pickup',
        ),
        SupportTopicOption(id: 'OTHER', label: 'Other Club Inquiry'),
      ];
    case ApiRole.CORPORATE_MANAGER:
      return const [
        SupportTopicOption(
          id: 'ROSTER_UPLOAD',
          label: 'Employee Roster & Onboarding',
        ),
        SupportTopicOption(
          id: 'GST_BILLING',
          label: 'GST Invoice & Corporate Billing',
        ),
        SupportTopicOption(
          id: 'QUOTA_APPEAL',
          label: '50+ Employee Quota Appeal',
        ),
        SupportTopicOption(
          id: 'KIT_PICKUP',
          label: 'Corporate Expo Kit Collection',
        ),
        SupportTopicOption(id: 'OTHER', label: 'Other Corporate Inquiry'),
      ];
    case ApiRole.SCHOOL_COORDINATOR:
      return const [
        SupportTopicOption(
          id: 'STUDENT_UPLOAD',
          label: 'Student Roster Management',
        ),
        SupportTopicOption(
          id: 'CONSENT',
          label: 'Guardian Consent & Age Eligibility',
        ),
        SupportTopicOption(
          id: 'QUOTA_APPEAL',
          label: '50+ Student Quota Appeal',
        ),
        SupportTopicOption(
          id: 'KIT_PICKUP',
          label: 'School Contingent Kit Pickup',
        ),
        SupportTopicOption(id: 'OTHER', label: 'Other School Inquiry'),
      ];
    case ApiRole.SPONSOR:
    case ApiRole.VENDOR:
    case ApiRole.TOURISM_PARTNER:
      return const [
        SupportTopicOption(
          id: 'PARTNER_APPROVAL',
          label: 'Application & Approval Status',
        ),
        SupportTopicOption(
          id: 'STALL_LOGISTICS',
          label: 'Expo Stall / Brand Deliverables',
        ),
        SupportTopicOption(
          id: 'BILLING_INVOICE',
          label: 'Billing & GST Documentation',
        ),
        SupportTopicOption(id: 'OTHER', label: 'Other Partner Inquiry'),
      ];
    default:
      return const [
        SupportTopicOption(
          id: 'BIB_EXPO',
          label: 'Bib Allotment & Expo Kit Pickup',
        ),
        SupportTopicOption(
          id: 'PAYMENT_INVOICE',
          label: 'Payment, Razorpay & GST Invoice',
        ),
        SupportTopicOption(
          id: 'CATEGORY_CHANGE',
          label: 'Race Category & Profile Correction',
        ),
        SupportTopicOption(
          id: 'MEDICAL_SAFETY',
          label: 'Medical & Emergency Contact Update',
        ),
        SupportTopicOption(id: 'OTHER', label: 'General Helpdesk Inquiry'),
      ];
  }
}
