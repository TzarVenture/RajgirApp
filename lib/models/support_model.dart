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
