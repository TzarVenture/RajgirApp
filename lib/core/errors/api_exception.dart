/// Structured API Exception representing backend responses
class ApiException implements Exception {
  final String message;
  final int? statusCode;
  final String? code;

  /// Raw error body from the backend (e.g. `email` for EMAIL_NOT_VERIFIED).
  final Map<String, dynamic>? data;

  ApiException({required this.message, this.statusCode, this.code, this.data});

  @override
  String toString() => message;
}

/// Something the person can put right. The message is shown to them as it is.
class InputProblem implements Exception {
  final String message;
  const InputProblem(this.message);

  @override
  String toString() => message;
}
