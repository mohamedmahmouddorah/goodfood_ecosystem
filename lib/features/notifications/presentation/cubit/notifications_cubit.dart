import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:goodfood_ecosystem/features/notifications/data/models/app_notification.dart';
import 'package:goodfood_ecosystem/features/notifications/data/services/notifications_service.dart';

class NotificationsState {
  final List<AppNotification> items;
  final int unreadCount;
  final bool loading;
  final String? error;

  const NotificationsState({
    this.items = const [],
    this.unreadCount = 0,
    this.loading = true,
    this.error,
  });

  NotificationsState copyWith({
    List<AppNotification>? items,
    int? unreadCount,
    bool? loading,
    String? error,
  }) {
    return NotificationsState(
      items: items ?? this.items,
      unreadCount: unreadCount ?? this.unreadCount,
      loading: loading ?? this.loading,
      error: error,
    );
  }
}

class NotificationsCubit extends Cubit<NotificationsState> {
  NotificationsCubit({
    required this.service,
    required this.role,
    this.userId,
  }) : super(const NotificationsState()) {
    _subscribe();
  }

  final NotificationsService service;
  final NotificationRole role;
  final String? userId;

  StreamSubscription<List<AppNotification>>? _sub;

  void _subscribe() {
    _sub?.cancel();
    _sub = service.watch(role: role, userId: userId).listen(
      (list) {
        if (isClosed) return;

        emit(NotificationsState(
          items: list,
          unreadCount: list.where((n) => !n.read).length,
          loading: false,
        ));
      },
      onError: (e) {
        if (isClosed) return;
        emit(state.copyWith(loading: false, error: e.toString()));
      },
    );
  }


  Future<void> markAsRead(String id) => service.markAsRead(id);

  Future<void> markAllAsRead() =>
      service.markAllAsRead(role: role, userId: userId);

  @override
  Future<void> close() {
    _sub?.cancel();
    return super.close();
  }
}
