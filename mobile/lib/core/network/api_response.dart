class ApiResponse<T> {
  final bool success;
  final String? message;
  final T? data;
  final DateTime? timestamp;

  const ApiResponse({
    required this.success,
    this.message,
    this.data,
    this.timestamp,
  });

  factory ApiResponse.fromJson(
    Map<String, dynamic> json,
    T Function(Object?) fromJsonT,
  ) {
    final rawData = json['data'];
    final rawTimestamp = json['timestamp'];
    return ApiResponse<T>(
      success: json['success'] as bool? ?? false,
      message: json['message'] as String?,
      data: rawData == null ? null : fromJsonT(rawData),
      timestamp: rawTimestamp is String ? DateTime.tryParse(rawTimestamp) : null,
    );
  }
}
