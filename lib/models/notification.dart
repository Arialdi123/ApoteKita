import 'package:cloud_firestore/cloud_firestore.dart';

/// Jenis-jenis notifikasi in-app di ApoteKita.
class NotificationTypes {
  NotificationTypes._();

  static const String order = 'order';
  static const String prescription = 'prescription';
  static const String chat = 'chat';
  static const String lowStock = 'low_stock';
  static const String reminder = 'reminder';
}

/// Model Notifikasi In-App pada koleksi Firestore `notifications`.
class AppNotification {
  final String id;
  final String userId;
  final String title;
  final String body;
  final String type;
  bool isRead;
  final DateTime createdAt;
  final String? referenceId;

  AppNotification({
    required this.id,
    required this.userId,
    required this.title,
    required this.body,
    required this.type,
    this.isRead = false,
    required this.createdAt,
    this.referenceId,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'userId': userId,
      'title': title,
      'body': body,
      'type': type,
      'isRead': isRead,
      'createdAt': createdAt.toIso8601String(),
      if (referenceId != null && referenceId!.isNotEmpty)
        'referenceId': referenceId,
    };
  }

  factory AppNotification.fromMap(
    Map<String, dynamic> map, {
    String? docId,
  }) {
    final rawCreatedAt = map['createdAt'];
    DateTime parsedDate;
    if (rawCreatedAt is Timestamp) {
      parsedDate = rawCreatedAt.toDate();
    } else if (rawCreatedAt is String) {
      parsedDate = DateTime.tryParse(rawCreatedAt) ?? DateTime.now();
    } else {
      parsedDate = DateTime.now();
    }

    return AppNotification(
      id: (docId != null && docId.isNotEmpty)
          ? docId
          : (map['id']?.toString() ?? ''),
      userId: map['userId']?.toString() ?? '',
      title: map['title']?.toString() ?? '',
      body: map['body']?.toString() ?? '',
      type: map['type']?.toString() ?? NotificationTypes.order,
      isRead: map['isRead'] == true,
      createdAt: parsedDate,
      referenceId: map['referenceId']?.toString(),
    );
  }

  AppNotification copyWith({
    String? id,
    String? userId,
    String? title,
    String? body,
    String? type,
    bool? isRead,
    DateTime? createdAt,
    String? referenceId,
  }) {
    return AppNotification(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      title: title ?? this.title,
      body: body ?? this.body,
      type: type ?? this.type,
      isRead: isRead ?? this.isRead,
      createdAt: createdAt ?? this.createdAt,
      referenceId: referenceId ?? this.referenceId,
    );
  }
}
