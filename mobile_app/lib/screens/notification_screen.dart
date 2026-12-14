import 'package:material_ui/material_ui.dart';

import '../services/notification_service.dart';

class NotificationScreen extends StatefulWidget {
  final VoidCallback? onOpenReports;

  const NotificationScreen({super.key, this.onOpenReports});

  @override
  State<NotificationScreen> createState() => _NotificationScreenState();
}

class _NotificationScreenState extends State<NotificationScreen> {
  List<dynamic> notifications = [];
  bool isLoading = true;
  String? errorMessage;
  int unreadCount = 0;

  @override
  void initState() {
    super.initState();
    loadNotifications();
  }

  Future<void> loadNotifications() async {
    setState(() {
      isLoading = true;
      errorMessage = null;
    });

    try {
      final results = await NotificationService.getNotifications();
      final count = await NotificationService.getUnreadCount();

      if (!mounted) return;

      setState(() {
        notifications = results;
        unreadCount = count;
        isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        errorMessage = e.toString();
        isLoading = false;
      });
    }
  }

  Future<void> markAsRead(int id) async {
    try {
      await NotificationService.markAsRead(id);
      await loadNotifications();
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  Future<void> openNotification(dynamic item) async {
    final int id = (item['id'] as num).toInt();

    final bool isRead = item['is_read'] == true || item['is_read'] == 1;

    if (!isRead) {
      try {
        await NotificationService.markAsRead(id);
      } catch (e) {
        if (!mounted) return;

        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
        return;
      }
    }

    if (!mounted) return;

    await loadNotifications();

    if (!mounted) return;

    widget.onOpenReports?.call();
  }

  Future<void> markAllAsRead() async {
    try {
      await NotificationService.markAllAsRead();
      await loadNotifications();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('All notifications marked as read.')),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  IconData getNotificationIcon(String type) {
    switch (type) {
      case 'status_update':
        return Icons.sync;
      case 'report_review':
        return Icons.fact_check;
      case 'high_risk':
        return Icons.warning_amber_rounded;
      default:
        return Icons.notifications;
    }
  }

  Color getNotificationColor(String type) {
    switch (type) {
      case 'status_update':
        return Colors.blue;
      case 'report_review':
        return Colors.green;
      case 'high_risk':
        return Colors.orange;
      default:
        return Colors.grey;
    }
  }

  String formatDate(dynamic value) {
    if (value == null) return 'Date unavailable';

    try {
      final date = DateTime.parse(value.toString()).toLocal();

      return '${date.day.toString().padLeft(2, '0')}/'
          '${date.month.toString().padLeft(2, '0')}/'
          '${date.year} '
          '${date.hour.toString().padLeft(2, '0')}:'
          '${date.minute.toString().padLeft(2, '0')}';
    } catch (_) {
      return 'Date unavailable';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          if (unreadCount > 0)
            TextButton(onPressed: markAllAsRead, child: const Text('Read all')),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: loadNotifications,
        child: isLoading
            ? const Center(child: CircularProgressIndicator())
            : errorMessage != null
            ? ListView(
                children: [
                  const SizedBox(height: 100),
                  Center(child: Text(errorMessage!)),
                  Center(
                    child: TextButton(
                      onPressed: loadNotifications,
                      child: const Text('Retry'),
                    ),
                  ),
                ],
              )
            : notifications.isEmpty
            ? ListView(
                children: const [
                  SizedBox(height: 130),
                  Icon(Icons.notifications_none, size: 75, color: Colors.grey),
                  SizedBox(height: 15),
                  Center(child: Text('No notifications yet.')),
                ],
              )
            : ListView(
                padding: const EdgeInsets.all(12),
                children: [
                  Card(
                    child: ListTile(
                      leading: const Icon(
                        Icons.notifications_active,
                        color: Colors.blue,
                        size: 32,
                      ),
                      title: const Text(
                        'Notification Summary',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Text(
                        '${notifications.length} total notifications',
                      ),
                      trailing: Chip(label: Text('$unreadCount unread')),
                    ),
                  ),
                  const SizedBox(height: 12),
                  ...notifications.map((item) {
                    final bool isRead =
                        item['is_read'] == true || item['is_read'] == 1;

                    final String type =
                        item['notification_type']?.toString() ?? '';

                    return Card(
                      color: isRead
                          ? null
                          : Colors.blue.withValues(alpha: 0.08),
                      child: ListTile(
                        onTap: () => openNotification(item),
                        leading: CircleAvatar(
                          backgroundColor: getNotificationColor(type)
                              .withValues(alpha: 0.15),
                          child: Icon(
                            getNotificationIcon(type),
                            color: getNotificationColor(type),
                          ),
                        ),
                        title: Text(
                          item['title']?.toString() ?? 'Notification',
                          style: TextStyle(
                            fontWeight: isRead
                                ? FontWeight.normal
                                : FontWeight.bold,
                          ),
                        ),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(item['message']?.toString() ?? ''),
                              const SizedBox(height: 7),
                              Text(
                                formatDate(item['created_at']),
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: Colors.grey,
                                ),
                              ),
                              const SizedBox(height: 4),
                              const Text(
                                'Tap to view your reports',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Colors.blue,
                                ),
                              ),
                            ],
                          ),
                        ),
                        trailing: isRead
                            ? const Icon(
                                Icons.check_circle_outline,
                                color: Colors.grey,
                              )
                            : IconButton(
                                tooltip: 'Mark as read',
                                icon: const Icon(
                                  Icons.mark_email_read,
                                  color: Colors.blue,
                                ),
                                onPressed: () =>
                                    markAsRead((item['id'] as num).toInt()),
                              ),
                      ),
                    );
                  }),
                ],
              ),
      ),
    );
  }
}
