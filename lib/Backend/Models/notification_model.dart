class AppNotification {
  final String id;
  final String fromAdmin;
  final String toUsername;
  final String title;
  final String message;
  final DateTime createdAt;
  bool isRead;

  AppNotification({
    required this.id,
    required this.fromAdmin,
    required this.toUsername,
    required this.title,
    required this.message,
    required this.createdAt,
    this.isRead = false,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'fromAdmin': fromAdmin,
        'toUsername': toUsername,
        'title': title,
        'message': message,
        'createdAt': createdAt.toIso8601String(),
        'isRead': isRead ? 1 : 0,
      };

  factory AppNotification.fromJson(Map<String, dynamic> json) =>
      AppNotification(
        id: json['id'],
        fromAdmin: json['fromAdmin'],
        toUsername: json['toUsername'],
        title: json['title'],
        message: json['message'],
        createdAt: DateTime.parse(json['createdAt']),
        isRead: (json['isRead'] == 1 || json['isRead'] == true),
      );
}
