import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/core.dart';
import '../data/data.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import '../services/db_sync.dart';
import '../pages/shared/chat_page.dart';

/// Notifikasi belum dibaca dan riwayat menggunakan read_at milik akun di server.
/// Pengumuman tetap tersedia di menu Pengumuman & Peraturan.
class NotificationBell extends StatefulWidget {
  final bool isAdmin;
  final Future<void> Function(AdminNotificationData notification)?
  onAdminNotificationTap;

  const NotificationBell({
    super.key,
    this.isAdmin = false,
    this.onAdminNotificationTap,
  });

  @override
  State<NotificationBell> createState() => _NotificationBellState();
}

class _NotificationBellState extends State<NotificationBell> {
  Timer? _refreshTimer;
  bool _refreshing = false;

  @override
  void initState() {
    super.initState();
    _refreshNotifications();
    _refreshTimer = Timer.periodic(
      const Duration(seconds: 15),
      (_) => _refreshNotifications(),
    );
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  Future<void> _refreshNotifications() async {
    if (_refreshing) return;
    _refreshing = true;
    try {
      await DbSync.loadNotifications();
    } catch (_) {
      // Keep the existing notification cache when a temporary network error occurs.
    } finally {
      _refreshing = false;
    }
  }

  int get _unreadCount => widget.isAdmin
      ? adminNotifications.where((item) => !item.isRead).length
      : residentNotifications.where((item) => !item.isRead).length;

  List<_NotificationFeedItem> _items() {
    final items = <_NotificationFeedItem>[];

    if (widget.isAdmin) {
      items.addAll(
        adminNotifications.map(
          (notification) => _NotificationFeedItem(
            title: notification.title,
            message: notification.message,
            type: notification.type,
            createdAt: notification.createdAt,
            isRead: notification.isRead,
            adminNotification: notification,
          ),
        ),
      );
    } else {
      items.addAll(
        residentNotifications.map(
          (notification) => _NotificationFeedItem(
            title: notification.title,
            message: notification.message,
            type: notification.type,
            createdAt: notification.createdAt,
            isRead: notification.isRead,
            notificationId: notification.id,
          ),
        ),
      );
    }

    items.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return items;
  }

  IconData _iconFor(_NotificationFeedItem item) {
    switch (item.type) {
      case 'payment':
        return Icons.payments_outlined;
      case 'booking':
        return Icons.meeting_room_outlined;
      case 'complaint':
      case 'complaint_created':
        return Icons.build_outlined;
      case 'chat_message':
        return Icons.chat_bubble_outline;
      case 'account':
        return Icons.person_add_alt_outlined;
      default:
        return Icons.notifications_none;
    }
  }

  Future<void> _markOneRead(BuildContext context, int id) async {
    try {
      await ApiService.patch(
        'notifications/$id/read',
        const <String, dynamic>{},
      );
      await DbSync.loadNotifications();
    } on ApiException catch (error) {
      if (context.mounted) showMessage(context, error.message);
    }
  }

  Future<void> _openItem(
    BuildContext context,
    BuildContext dialogContext,
    _NotificationFeedItem item,
  ) async {
    Navigator.of(dialogContext).pop();

    if (item.notificationId != null && !item.isRead) {
      await _markOneRead(context, item.notificationId!);
    } else if (item.adminNotification != null && !item.isRead) {
      await _markOneRead(context, item.adminNotification!.id);
    }

    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (detailContext) => AlertDialog(
        title: Text(item.title),
        content: SingleChildScrollView(
          child: Text('${item.message}\n\n${formatDateTime(item.createdAt)}'),
        ),
        actions: [
          if (item.adminNotification != null && widget.onAdminNotificationTap != null)
            TextButton(
              onPressed: () {
                Navigator.of(detailContext).pop();
                widget.onAdminNotificationTap!(item.adminNotification!);
              },
              child: const Text('Lihat terkait'),
            ),
          if (item.type == 'chat_message' && item.adminNotification == null)
            TextButton(
              onPressed: () {
                Navigator.of(detailContext).pop();
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const ChatPage(),
                  ),
                );
              },
              child: const Text('Buka chat'),
            ),
          TextButton(
            onPressed: () => Navigator.of(detailContext).pop(),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
  }

  void _showFeed(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    var history = false;
    var busy = false;
    String? error;
    showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (stateContext, setDialogState) => ValueListenableBuilder<int>(
          valueListenable: appDataRevision,
          builder: (valueContext, revision, child) {
            final items = _items()
                .where((item) => item.isRead == history)
                .toList();
            return AlertDialog(
              title: const Text('Notifikasi'),
              content: SizedBox(
                width: math.min(460.0, screen.width - 32),
                height: math.min(540.0, screen.height * 0.65),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: TextButton(
                            onPressed: () =>
                                setDialogState(() => history = false),
                            style: TextButton.styleFrom(
                              backgroundColor: !history ? lightGreen : null,
                            ),
                            child: Text('Belum dibaca ($_unreadCount)'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextButton(
                            onPressed: () =>
                                setDialogState(() => history = true),
                            style: TextButton.styleFrom(
                              backgroundColor: history ? lightGreen : null,
                            ),
                            child: const Text('Riwayat'),
                          ),
                        ),
                      ],
                    ),
                    if (error != null)
                      Text(error!, style: const TextStyle(color: Colors.red)),
                    const Divider(),
                    Expanded(
                      child: items.isEmpty
                          ? Center(
                              child: Text(
                                history
                                    ? 'Belum ada riwayat notifikasi.'
                                    : 'Semua notifikasi sudah dibaca.',
                              ),
                            )
                          : ListView.separated(
                              itemCount: items.length,
                              separatorBuilder: (_, _) =>
                                  const Divider(height: 1),
                              itemBuilder: (itemContext, index) {
                                final item = items[index];
                                return ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  leading: Icon(
                                    _iconFor(item),
                                    color: item.isRead
                                        ? Colors.grey
                                        : primaryGreen,
                                  ),
                                  title: Text(
                                    item.title,
                                    style: TextStyle(
                                      fontWeight: item.isRead
                                          ? FontWeight.normal
                                          : FontWeight.bold,
                                    ),
                                  ),
                                  subtitle: Text(
                                    '${item.message}\n${formatDateTime(item.createdAt)}',
                                    maxLines: 3,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  trailing: const Icon(Icons.chevron_right),
                                  onTap: busy
                                      ? null
                                      : () => _openItem(
                                          context,
                                          dialogContext,
                                          item,
                                        ),
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
              actions: [
                if (!history && _unreadCount > 0)
                  TextButton(
                    onPressed: busy
                        ? null
                        : () async {
                            setDialogState(() {
                              busy = true;
                              error = null;
                            });
                            try {
                              await ApiService.post(
                                'notifications/read-all',
                                const <String, dynamic>{},
                              );
                              await DbSync.loadNotifications();
                            } catch (e) {
                              if (dialogContext.mounted) {
                                setDialogState(() => error = e.toString());
                              }
                            } finally {
                              if (dialogContext.mounted) {
                                setDialogState(() => busy = false);
                              }
                            }
                          },
                    child: Text(busy ? 'Menyimpan...' : 'Tandai semua dibaca'),
                  ),
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('Tutup'),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: appDataRevision,
      builder: (context, revision, child) {
        final unread = _unreadCount;
        return IconButton(
          tooltip: 'Notifikasi',
          onPressed: () async {
            await _refreshNotifications();
            if (!context.mounted) return;
            _showFeed(context);
          },
          icon: Stack(
            clipBehavior: Clip.none,
            children: [
              const Icon(Icons.notifications_outlined, size: 27),
              if (unread > 0)
                Positioned(
                  right: -7,
                  top: -5,
                  child: Container(
                    constraints: const BoxConstraints(
                      minWidth: 17,
                      minHeight: 17,
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.red.shade600,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: primaryGreen, width: 1.2),
                    ),
                    child: Text(
                      unread > 99 ? '99+' : '$unread',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _NotificationFeedItem {
  final String title;
  final String message;
  final String type;
  final DateTime createdAt;
  final bool isRead;
  final int? notificationId;
  final AdminNotificationData? adminNotification;

  const _NotificationFeedItem({
    required this.title,
    required this.message,
    required this.type,
    required this.createdAt,
    required this.isRead,
    this.notificationId,
    this.adminNotification,
  });
}
