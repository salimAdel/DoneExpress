import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import '../../firebase_options.dart';
import '../network/api_client.dart';
import '../router/app_router.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } catch (_) {}
  debugPrint('Handling background message: ${message.messageId}');
}

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  static const AndroidNotificationChannel _channel = AndroidNotificationChannel(
    'high_importance_channel',
    'High Importance Notifications',
    description: 'This channel is used for important shipment and order updates.',
    importance: Importance.high,
  );

  void Function(String? payload)? onNotificationClick;
  String? _pendingPayload;

  String? get pendingPayload => _pendingPayload;
  bool get hasPendingPayload =>
      _pendingPayload != null && _pendingPayload!.trim().isNotEmpty;

  void queuePendingPayload(String? payload) {
    final trimmed = payload?.trim();
    if (trimmed != null && trimmed.isNotEmpty) {
      _pendingPayload = trimmed;
    }
  }

  void clearPendingPayload() {
    _pendingPayload = null;
  }

  /// Extracts a normalized route or shipment identifier from an FCM data map.
  static String? extractPayloadFromData(Map<String, dynamic> data) {
    final type = data['type']?.toString().trim().toLowerCase();
    if (type == 'bank_receipt_rejected') {
      final collectionId = data['collection_id']?.toString().trim() ?? '';
      final tracking = (data['tracking_number'] ?? data['shipment_name'] ?? '')
          .toString()
          .trim();
      final params = <String, String>{'action': 'resubmit'};
      if (collectionId.isNotEmpty) params['collection_id'] = collectionId;
      if (tracking.isNotEmpty) params['tracking'] = tracking;
      return Uri(path: '/ops/custody', queryParameters: params).toString();
    }

    final route = data['route']?.toString().trim();
    if (route != null && route.isNotEmpty) return route;

    final shipmentName = data['shipment_name']?.toString().trim();
    if (shipmentName != null && shipmentName.isNotEmpty) {
      return '/shipment-details/${Uri.encodeComponent(shipmentName)}';
    }

    final tracking = data['tracking_number']?.toString().trim();
    if (tracking != null && tracking.isNotEmpty) {
      return '/shipment-details/${Uri.encodeComponent(tracking)}';
    }

    final shipmentId = data['shipment_id']?.toString().trim();
    if (shipmentId != null && shipmentId.isNotEmpty) {
      return '/shipment-details/${Uri.encodeComponent(shipmentId)}';
    }

    final id = data['id']?.toString().trim();
    if (id != null && id.isNotEmpty) {
      return '/shipment-details/${Uri.encodeComponent(id)}';
    }
    return null;
  }

  /// Validates and resolves a notification payload into an allowed in-app route.
  /// Returns null if the payload is empty or disallowed.
  static String? resolveTargetRoute(String? payload) {
    if (payload == null) return null;
    final target = payload.trim();
    if (target.isEmpty) return null;

    if (target.startsWith('/')) {
      // Reject protocol-relative or path-traversal attempts
      if (target.startsWith('//') || target.contains('..')) return null;

      // Normalize /shipments/<ref> (non-static subroute) to /shipment-details/<ref>
      // so both customer and employee deep-links open ShipmentDetailsView cleanly.
      final uri = Uri.tryParse(target);
      final path = uri?.path ?? target;
      const allowedPrefixes = [
        '/dashboard',
        '/shipment-details',
        '/shipments',
        '/new-shipment',
        '/tracking',
        '/calculator',
        '/contract',
        '/addresses',
        '/notifications',
        '/profile',
        '/settings',
        '/ops',
        '/courier',
      ];
      final isAllowed = allowedPrefixes.any(
        (prefix) => path == prefix || path.startsWith('$prefix/'),
      );
      if (!isAllowed) return null;

      if (path.startsWith('/shipments/') &&
          path != '/shipments/import' &&
          path != '/shipments/consolidate') {
        final ref = path.substring('/shipments/'.length);
        if (ref.isNotEmpty && !ref.contains('/')) {
          final query = (uri != null && uri.hasQuery) ? '?${uri.query}' : '';
          return '/shipment-details/$ref$query';
        }
      }
      return target;
    }

    return '/shipment-details/${Uri.encodeComponent(target)}';
  }

  /// Returns true if the resolved route should be pushed on top of the current
  /// navigation stack (preserving the Back button) instead of replacing the shell.
  static bool isPushRoute(String resolvedRoute) {
    final path = Uri.tryParse(resolvedRoute)?.path ?? resolvedRoute;
    const shellRoots = {
      '/dashboard',
      '/shipments',
      '/new-shipment',
      '/tracking',
      '/settings',
      '/ops/hub',
      '/ops/receive',
      '/ops/trips',
      '/ops/deliver',
      '/ops/settings',
      '/courier/deliveries',
      '/courier/pickup',
      '/courier/finance',
    };
    return !shellRoots.contains(path);
  }

  Future<void> initialize({void Function(String? payload)? onNotificationClick}) async {
    this.onNotificationClick = onNotificationClick;

    try {
      // 1. Setup background messaging handler
      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

      // 2. Request user permissions
      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
        provisional: false,
      );

      // 3. Initialize Flutter Local Notifications
      const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
      const iosInit = DarwinInitializationSettings(
        requestAlertPermission: true,
        requestBadgePermission: true,
        requestSoundPermission: true,
      );
      const initSettings = InitializationSettings(android: androidInit, iOS: iosInit);

      await _localNotifications.initialize(
        initSettings,
        onDidReceiveNotificationResponse: (NotificationResponse response) {
          if (response.payload != null && response.payload!.isNotEmpty) {
            _dispatchNotificationClick(response.payload);
          }
        },
      );

      // 4. Create Android Notification Channel
      final androidPlugin = _localNotifications.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (androidPlugin != null) {
        await androidPlugin.createNotificationChannel(_channel);
      }

      // 5. Foreground presentation options on iOS
      await messaging.setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );

      // 6. Handle foreground push notifications
      FirebaseMessaging.onMessage.listen((RemoteMessage message) {
        final notification = message.notification;
        final android = message.notification?.android;

        if (notification != null) {
          final payload = _extractPayload(message);
          _localNotifications.show(
            notification.hashCode,
            notification.title,
            notification.body,
            NotificationDetails(
              android: AndroidNotificationDetails(
                _channel.id,
                _channel.name,
                channelDescription: _channel.description,
                icon: android?.smallIcon ?? '@mipmap/ic_launcher',
                importance: Importance.high,
                priority: Priority.high,
              ),
              iOS: const DarwinNotificationDetails(
                presentAlert: true,
                presentBadge: true,
                presentSound: true,
              ),
            ),
            payload: payload,
          );
        }
      });

      // 7. Handle notification click when app opened from background/terminated state
      FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
        final payload = _extractPayload(message);
        if (payload != null && payload.isNotEmpty) {
          _dispatchNotificationClick(payload);
        }
      });

      final initialMessage = await messaging.getInitialMessage();
      if (initialMessage != null) {
        final payload = _extractPayload(initialMessage);
        if (payload != null && payload.isNotEmpty) {
          // Cold start: queue until splash & auth finish routing to home shell
          queuePendingPayload(payload);
        }
      }

      // Also check if launched from a terminated state via a local notification
      try {
        final launchDetails =
            await _localNotifications.getNotificationAppLaunchDetails();
        if (launchDetails?.didNotificationLaunchApp == true) {
          final localPayload = launchDetails?.notificationResponse?.payload;
          if (localPayload != null && localPayload.trim().isNotEmpty) {
            queuePendingPayload(localPayload);
          }
        }
      } catch (e) {
        debugPrint('Local notification launch details check failed: $e');
      }

      // 8. Automatically subscribe all users to the global announcements topic
      await subscribeToTopic('all_users');
    } catch (e) {
      debugPrint('NotificationService initialization skipped/error: $e');
    }
  }

  String? _extractPayload(RemoteMessage message) {
    return extractPayloadFromData(message.data);
  }

  void _dispatchNotificationClick(String? payload) {
    if (payload == null || payload.trim().isEmpty) return;
    if (onNotificationClick != null) {
      onNotificationClick!(payload);
    } else {
      handleNotificationClick(payload);
    }
  }

  /// Consumes and navigates to any queued notification payload (e.g. after splash or login).
  bool consumePendingNotification([BuildContext? context]) {
    if (!hasPendingPayload) return false;
    final payload = _pendingPayload;
    _pendingPayload = null;
    handleNotificationClick(payload, context);
    return true;
  }

  void handleNotificationClick(String? payload, [BuildContext? context]) {
    if (payload == null || payload.trim().isEmpty) return;
    final resolved = resolveTargetRoute(payload);
    if (resolved == null) {
      debugPrint('Blocked disallowed notification deep-link route: $payload');
      return;
    }

    final ctx = context ?? rootNavigatorKey.currentContext;
    if (ctx == null) {
      queuePendingPayload(resolved);
      return;
    }

    try {
      final router = GoRouter.of(ctx);
      final currentLoc = router.routerDelegate.currentConfiguration.uri.path;

      // Wait until splash, auth, or force-update gates finish before navigating
      if (currentLoc == '/splash' ||
          currentLoc == '/login' ||
          currentLoc == '/signup' ||
          currentLoc == '/force-update') {
        queuePendingPayload(resolved);
        return;
      }

      final currentFullUri =
          router.routerDelegate.currentConfiguration.uri.toString();
      if (currentFullUri == resolved) {
        return;
      }

      if (isPushRoute(resolved)) {
        router.push(resolved);
      } else {
        router.go(resolved);
      }
    } catch (e) {
      debugPrint('Notification deep-link routing error: $e');
    }
  }

  Future<void> registerTokenWithBackend(ApiClient apiClient, {String? role}) async {
    try {
      final fcmToken = await getDeviceToken();
      if (fcmToken == null || fcmToken.isEmpty) {
        debugPrint('NotificationService: No FCM token available for backend registration.');
        return;
      }

      // 1. Role-based topic subscriptions
      await subscribeToTopic('all_users');
      final normalizedRole = role?.toLowerCase().trim();
      if (normalizedRole == 'courier') {
        await subscribeToTopic('couriers');
        await unsubscribeFromTopic('merchants');
      } else if (normalizedRole == 'customer' || normalizedRole == 'merchant') {
        await subscribeToTopic('merchants');
        await unsubscribeFromTopic('couriers');
      }

      // 2. Detect platform & device model
      final deviceType = kIsWeb
          ? 'web'
          : (Platform.isAndroid ? 'android' : (Platform.isIOS ? 'ios' : 'android'));

      final deviceModel = kIsWeb
          ? 'Web Browser'
          : (Platform.isAndroid
              ? 'Android'
              : (Platform.isIOS ? 'iOS' : Platform.operatingSystem));

      // 3. Register device token via backend endpoint
      await apiClient.post('/api/v1/devices/register', {
        'fcm_token': fcmToken,
        'device_type': deviceType,
        'device_model': deviceModel,
      });
      debugPrint('NotificationService: FCM token successfully registered with backend.');
    } catch (e) {
      debugPrint('NotificationService: Error registering device token with backend: $e');
    }
  }

  Future<void> unregisterToken(ApiClient apiClient) async {
    try {
      final fcmToken = await getDeviceToken();
      if (fcmToken != null && fcmToken.isNotEmpty) {
        await apiClient.post('/api/v1/devices/unregister', {
          'fcm_token': fcmToken,
        });
        debugPrint('NotificationService: FCM token successfully unregistered from backend.');
      }
    } catch (e) {
      debugPrint('NotificationService: Error unregistering device token: $e');
    }
  }

  Future<void> subscribeToTopic(String topic) async {
    try {
      await FirebaseMessaging.instance.subscribeToTopic(topic);
      debugPrint('Subscribed to FCM topic: $topic');
    } catch (e) {
      debugPrint('Error subscribing to topic $topic: $e');
    }
  }

  Future<void> unsubscribeFromTopic(String topic) async {
    try {
      await FirebaseMessaging.instance.unsubscribeFromTopic(topic);
      debugPrint('Unsubscribed from FCM topic: $topic');
    } catch (e) {
      debugPrint('Error unsubscribing from topic $topic: $e');
    }
  }

  Future<String?> getDeviceToken() async {
    try {
      return await FirebaseMessaging.instance.getToken();
    } catch (e) {
      debugPrint('Error fetching FCM token: $e');
      return null;
    }
  }
}
