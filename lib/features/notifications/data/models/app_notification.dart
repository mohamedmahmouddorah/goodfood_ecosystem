import 'package:cloud_firestore/cloud_firestore.dart';

enum NotificationRole { admin, chef, customer }

enum NotificationType {
  newOrder,
  orderAccepted,
  orderPreparing,
  orderReady,
  orderDelivered,
  orderCanceled,
  newReview,
  paymentUpdated,
  paymentReminder,
  general,
}

class AppNotification {
  final String id;
  final NotificationRole targetRole;
  final String? targetUserId;
  final NotificationType type;
  final String title;
  final String body;
  final String? orderId;
  final String? orderDispId;
  final Map<String, dynamic>? data;
  final DateTime createdAt;
  final bool read;

  const AppNotification({
    required this.id,
    required this.targetRole,
    this.targetUserId,
    required this.type,
    required this.title,
    required this.body,
    this.orderId,
    this.orderDispId,
    this.data,
    required this.createdAt,
    this.read = false,
  });

  factory AppNotification.fromDocument(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final map = doc.data() ?? {};
    return AppNotification(
      id: doc.id,
      targetRole: _parseRole(map['targetRole']?.toString()),
      targetUserId: map['targetUserId'] as String?,
      type: _parseType(map['type']?.toString()),
      title: (map['title'] as String?)?.trim() ?? '',
      body: (map['body'] as String?)?.trim() ?? '',
      orderId: map['orderId'] as String?,
      orderDispId: map['orderDispId'] as String?,
      data: map['data'] is Map
          ? Map<String, dynamic>.from(map['data'] as Map)
          : null,
      createdAt: _parseDate(map['createdAt']) ?? DateTime.now(),
      read: map['read'] == true,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'targetRole': targetRole.name,
      if (targetUserId != null) 'targetUserId': targetUserId,
      'type': type.name,
      'title': title,
      'body': body,
      if (orderId != null) 'orderId': orderId,
      if (orderDispId != null) 'orderDispId': orderDispId,
      if (data != null) 'data': data,
      'createdAt': Timestamp.fromDate(createdAt),
      'read': read,
    };
  }

  AppNotification copyWith({bool? read}) {
    return AppNotification(
      id: id,
      targetRole: targetRole,
      targetUserId: targetUserId,
      type: type,
      title: title,
      body: body,
      orderId: orderId,
      orderDispId: orderDispId,
      data: data,
      createdAt: createdAt,
      read: read ?? this.read,
    );
  }

  static NotificationRole _parseRole(String? value) {
    return NotificationRole.values.firstWhere(
      (e) => e.name == value,
      orElse: () => NotificationRole.admin,
    );
  }

  static NotificationType _parseType(String? value) {
    return NotificationType.values.firstWhere(
      (e) => e.name == value,
      orElse: () => NotificationType.general,
    );
  }

  static DateTime? _parseDate(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return null;
  }
}
