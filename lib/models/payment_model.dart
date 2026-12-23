class PaymentPrefill {
  final String name;
  final String email;
  final String contact;

  PaymentPrefill({
    required this.name,
    required this.email,
    required this.contact,
  });

  factory PaymentPrefill.fromJson(Map<String, dynamic> json) {
    return PaymentPrefill(
      name: json['name'] as String? ?? '',
      email: json['email'] as String? ?? '',
      contact: json['contact'] as String? ?? '',
    );
  }
}

class RunnerOrderResponse {
  final String orderId;
  final int amountPaise;
  final String currency;
  final String keyId;
  final String registrationNumber;
  final PaymentPrefill prefill;

  RunnerOrderResponse({
    required this.orderId,
    required this.amountPaise,
    required this.currency,
    required this.keyId,
    required this.registrationNumber,
    required this.prefill,
  });

  factory RunnerOrderResponse.fromJson(Map<String, dynamic> json) {
    return RunnerOrderResponse(
      orderId: json['orderId'] as String? ?? '',
      amountPaise: (json['amountPaise'] as num?)?.toInt() ?? 0,
      currency: json['currency'] as String? ?? 'INR',
      keyId: json['keyId'] as String? ?? '',
      registrationNumber: json['registrationNumber'] as String? ?? '',
      prefill: PaymentPrefill.fromJson(
        (json['prefill'] as Map?)?.cast<String, dynamic>() ?? {},
      ),
    );
  }

  static const int gstRatePercent = 18;

  static int gstShareOfInclusive(int inclusiveAmount) {
    return ((inclusiveAmount * gstRatePercent) / (100 + gstRatePercent))
        .round();
  }
}
