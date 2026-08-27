import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../services/pin_service.dart';
import '../../services/proprio_subscription_service.dart';
import '../../screens/auth/pin_lock_screen.dart';
import '../../screens/welcome/welcome_screen.dart';
import '../../screens/scanner/scanner_screen.dart';
import '../../screens/business_list/business_list_screen.dart';
import '../../screens/dashboard/business_detail_screen.dart';
import '../../screens/remote_control/remote_control_screen.dart';
import '../../screens/settings/owner_settings_screen.dart';
import '../../screens/pointage/pointage_history_screen.dart';
import '../../screens/chat/chat_owner_screen.dart';
import '../../screens/subscription/proprio_subscription_screen.dart';

class AppRouter {
  static Future<bool> _checkAuth(String location) async {
    if (location == '/pin') return false;
    final pinEnabled = await PinService.isPinEnabled();
    if (!pinEnabled) return false;
    final pinSet = await PinService.isPinSet();
    return pinSet;
  }

  static Future<bool> _checkSubscription(String location) async {
    if (location == '/subscription') return false;
    final subService = ProprioSubscriptionService.instance;
    await subService.init();
    final isActive = await subService.isValid;
    if (!isActive) return true;
    return false;
  }

  static final router = GoRouter(
    initialLocation: '/',
    redirect: (context, state) async {
      final needsAuth = await _checkAuth(state.matchedLocation);
      if (needsAuth && state.matchedLocation != '/pin') {
        return '/pin';
      }
      final needsSubscription = await _checkSubscription(state.matchedLocation);
      if (needsSubscription) {
        final businessId = state.pathParameters['id'] ?? '';
        if (businessId.isEmpty) {
          return '/subscription';
        }
        return '/subscription/$businessId';
      }
      return null;
    },
    routes: [
      GoRoute(
        path: '/pin',
        builder: (context, state) => const PinLockScreen(),
      ),
      GoRoute(
        path: '/',
        builder: (context, state) => const WelcomeScreen(),
      ),
      GoRoute(
        path: '/scan',
        builder: (context, state) => const ScannerScreen(),
      ),
      GoRoute(
        path: '/businesses',
        builder: (context, state) => const BusinessListScreen(),
      ),
      GoRoute(
        path: '/business/:id',
        builder: (context, state) {
          final id = state.pathParameters['id']!;
          return BusinessDetailScreen(establishmentId: id);
        },
      ),
      GoRoute(
        path: '/business/:id/control',
        builder: (context, state) {
          final id = state.pathParameters['id']!;
          return RemoteControlScreen(establishmentId: id);
        },
      ),
      GoRoute(
        path: '/business/:id/chat',
        builder: (context, state) {
          final id = state.pathParameters['id']!;
          return FutureBuilder<String>(
            future: SharedPreferences.getInstance().then((p) => p.getString('owner_id') ?? id),
            builder: (context, snap) {
              final ownerId = snap.data ?? id;
              return ChatOwnerScreen(shopId: id, ownerId: ownerId);
            },
          );
        },
      ),
      GoRoute(
        path: '/business/:id/pointage',
        builder: (context, state) {
          final id = state.pathParameters['id']!;
          return PointageHistoryScreen(establishmentId: id);
        },
      ),
      GoRoute(
        path: '/settings',
        builder: (context, state) => const OwnerSettingsScreen(),
      ),
      GoRoute(
        path: '/subscription',
        builder: (context, state) => const ProprioSubscriptionScreen(establishmentId: ''),
      ),
      GoRoute(
        path: '/subscription/:businessId',
        builder: (context, state) {
          final businessId = state.pathParameters['businessId'] ?? '';
          return ProprioSubscriptionScreen(establishmentId: businessId);
        },
      ),
    ],
  );
}
