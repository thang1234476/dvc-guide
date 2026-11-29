import '../../../../core/constants/app_strings.dart';

/// Một dòng trong danh sách lịch sử chat (lấy từ GET /api/v1/conversations).
/// Không chứa toàn bộ tin nhắn: tin nhắn chỉ tải khi mở cuộc trò chuyện.
class ConversationSummary {
  const ConversationSummary({
    required this.id,
    required this.tieuDe,
    required this.taoLuc,
    required this.capNhatLuc,
    this.thuTucId,
    this.soTinNhan,
    this.tinNhanCuoi,
  });

  final String id;
  final String tieuDe;
  final int? thuTucId;
  final DateTime taoLuc;
  final DateTime capNhatLuc;

  /// null nếu server chưa trả `messageCount`.
  final int? soTinNhan;
  final String? tinNhanCuoi;

  factory ConversationSummary.fromJson(Map<String, dynamic> json) {
    final title = (json['title'] as String?)?.trim();
    return ConversationSummary(
      id: json['id'] as String,
      tieuDe: (title == null || title.isEmpty) ? AppStrings.newConversation : title,
      thuTucId: (json['procedureId'] as num?)?.toInt(),
      taoLuc: parseServerDate(json['createdAt']),
      capNhatLuc: parseServerDate(json['updatedAt']),
      soTinNhan: (json['messageCount'] as num?)?.toInt(),
      tinNhanCuoi: json['lastMessage'] as String?,
    );
  }
}

/// Server trả Instant dạng ISO-8601 (hoặc số giây nếu cấu hình khác).
DateTime parseServerDate(Object? value) {
  if (value is num) {
    return DateTime.fromMillisecondsSinceEpoch((value * 1000).round());
  }
  return DateTime.tryParse('$value')?.toLocal() ?? DateTime.now();
}