class AppNotification {
  final String id;
  final String title;
  final String message;
  final String type;
  final Map<String, dynamic> data;
  final DateTime? createdAt;
  final DateTime? readAt;

  const AppNotification({
    required this.id,
    required this.title,
    required this.message,
    required this.type,
    this.data = const {},
    this.createdAt,
    this.readAt,
  });

  bool get isRead => readAt != null;

  int? get bookingId {
    final value = data['booking_id'];
    if (value is int) return value;
    return int.tryParse('$value');
  }

  factory AppNotification.fromJson(Map<String, dynamic> json) {
    final rawData = json['data'];
    return AppNotification(
      id: '${json['id'] ?? ''}',
      title: json['title']?.toString() ?? 'Notifikasi',
      message: json['message']?.toString() ?? '',
      type: json['type']?.toString() ?? 'system',
      data: rawData is Map<String, dynamic>
          ? rawData
          : (rawData is Map ? Map<String, dynamic>.from(rawData) : const {}),
      createdAt: DateTime.tryParse('${json['created_at'] ?? ''}'),
      readAt: DateTime.tryParse('${json['read_at'] ?? ''}'),
    );
  }

  AppNotification copyWith({DateTime? readAt}) {
    return AppNotification(
      id: id,
      title: title,
      message: message,
      type: type,
      data: data,
      createdAt: createdAt,
      readAt: readAt,
    );
  }
}

class NotificationPageResult {
  final List<AppNotification> items;
  final int currentPage;
  final int lastPage;
  final int total;

  const NotificationPageResult({
    required this.items,
    required this.currentPage,
    required this.lastPage,
    required this.total,
  });

  bool get hasMore => currentPage < lastPage;
}
