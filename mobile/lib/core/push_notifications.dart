import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:go_router/go_router.dart';

import 'design_tokens.dart';
import 'navigator_key.dart';

/// Handles the device side of push notifications: local display for foreground
/// messages, requesting permission, and routing when notifications are tapped.
class PushNotifications {
  PushNotifications._();

  static final PushNotifications instance = PushNotifications._();

  static void Function(RemoteMessage message)? onMessageReceived;

  static String? pendingRoute;

  static void navigateForMessage(RemoteMessage? message) {
    _navigateToRoute(_routeForMessage(message));
  }

  static void _navigateToRoute(String target) {
    final context = rootNavigatorKey.currentContext;
    if (context != null) {
      try {
        final loc = GoRouter.of(context).routeInformationProvider.value.uri.path;
        if (loc != '/splash' && loc != '/login') {
          GoRouter.of(context).push(target);
          pendingRoute = null;
          return;
        }
      } catch (_) {}
    }
    pendingRoute = target;
  }

  static String _routeForMessage(RemoteMessage? message) {
    if (message == null) return '/notifications';
    final data = message.data;
    final threadId = int.tryParse((data['threadId'] ?? data['thread_id'] ?? '').toString());
    if (threadId != null) return '/chat/$threadId';
    return '/notifications';
  }

  static void navigateToNotifications() {
    navigateForMessage(null);
  }

  static void checkPendingNavigation() {
    if (pendingRoute != null) {
      final route = pendingRoute!;
      final context = rootNavigatorKey.currentContext;
      if (context != null) {
        try {
          GoRouter.of(context).push(route);
          pendingRoute = null;
        } catch (_) {}
      }
    }
  }

  static const _channel = AndroidNotificationChannel(
    'ishchi_default',
    'Bildirishnomalar',
    description: "Yangi buyurtmalar va boshqa muhim xabarlar",
    importance: Importance.high,
  );

  final _localNotifications = FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;

    await _localNotifications.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings('@drawable/ic_stat_notification'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (response) {
        final payload = response.payload;
        if (payload != null && payload.isNotEmpty) {
          _navigateToRoute(payload);
        } else {
          _handleTap(null);
        }
      },
    );
    await _localNotifications
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(_channel);
    await FirebaseMessaging.instance.setForegroundNotificationPresentationOptions(
      alert: false,
      badge: true,
      sound: false,
    );

    FirebaseMessaging.onMessage.listen(_showForegroundNotification);

    FirebaseMessaging.onMessageOpenedApp.listen((message) {
      _handleTap(message);
    });

    final initial = await FirebaseMessaging.instance.getInitialMessage();
    if (initial != null) {
      if (onMessageReceived != null) {
        onMessageReceived!(initial);
      }
      pendingRoute = _routeForMessage(initial);
    }
  }

  void _handleTap(RemoteMessage? message) {
    if (message != null && onMessageReceived != null) {
      onMessageReceived!(message);
    }
    navigateForMessage(message);
  }

  Future<bool> requestPermission() async {
    final settings = await FirebaseMessaging.instance.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
    return settings.authorizationStatus == AuthorizationStatus.authorized ||
        settings.authorizationStatus == AuthorizationStatus.provisional;
  }

  Future<void> cancelThreadNotification(int threadId) async {
    try {
      await _localNotifications.cancel(200000 + threadId);
    } catch (_) {}
  }

  Future<void> cancelAllNotifications() async {
    try {
      await _localNotifications.cancelAll();
    } catch (_) {}
  }

  void _showForegroundNotification(RemoteMessage message) {
    onMessageReceived?.call(message);
    final notification = message.notification;
    if (notification == null) return;
    final threadId = int.tryParse((message.data['threadId'] ?? message.data['thread_id'] ?? '').toString());
    final notifId = threadId != null ? (200000 + threadId) : notification.hashCode;
    final payload = threadId != null ? '/chat/$threadId' : '/notifications';
    _localNotifications.show(
      notifId,
      notification.title,
      notification.body,
      NotificationDetails(
        android: AndroidNotificationDetails(
          _channel.id,
          _channel.name,
          channelDescription: _channel.description,
          importance: Importance.high,
          priority: Priority.high,
          icon: '@drawable/ic_stat_notification',
          color: DesignTokens.primary,
          tag: threadId != null ? 'chat_$threadId' : null,
        ),
        iOS: const DarwinNotificationDetails(),
      ),
      payload: payload,
    );
  }
}

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  // System tray already shows the notification for background/terminated state —
  // nothing else to do here. Required by firebase_messaging as a top-level function.
}
