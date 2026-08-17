import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/pin_service.dart';
import '../screens/auth/pin_lock_screen.dart';
import '../screens/welcome/welcome_screen.dart';
import '../screens/scanner/scanner_screen.dart';
import '../screens/business_list/business_list_screen.dart';
import '../screens/dashboard/business_detail_screen.dart';
import '../screens/remote_control/remote_control_screen.dart';
import '../screens/settings/owner_settings_screen.dart';
import '../screens/pointage/pointage_history_screen.dart';
import '../screens/chat/chat_owner_screen.dart';
import '../screens/subscription/subscription_required_screen.dart';
import '../screens/settings/upgrade_required_screen.dart';
import '../services/version_guard_service.dart';

class AppRouter {
  static Future<bool> _checkAuth(String location) async {
    if (location == '/pin') return false;
    final pinEnabled = await PinService.isPinEnabled();
    if (!pinEnabled) return false;
    final pinSet = await PinService.isPinSet();
    return pinSet;
  }

  static Future<bool> _checkSubscription(String location) async {
    if (!location.startsWith('/business/')) return false;
    final prefs = await SharedPreferences.getInstance();

    // Ne pas bloquer si aucune boutique Drive n'est encore configuree
    final storeId = prefs.getString('gdrive_store_id') ?? '';
    if (storeId.isEmpty) return false;

    // Ne pas bloquer si la sync n'a jamais eu lieu (premier lancement)
    final lastSync = prefs.getString('gdrive_last_sync') ?? '';
    if (lastSync.isEmpty) return false;

    final hasSub = prefs.getBool('gdrive_has_subscription') ?? false;
    final isValid = prefs.getBool('gdrive_subscription_is_valid') ?? false;
    final isUnlimited = prefs.getBool('gdrive_subscription_is_unlimited') ?? false;
    return !(hasSub && isValid && isUnlimited);
  }

  static final router = GoRouter(
    initialLocation: '/',
    redirect: (context, state) async {
      final needsAuth = await _checkAuth(state.matchedLocation);
      if (needsAuth && state.matchedLocation != '/pin') {
        return '/pin';
      }

      await VersionGuardService.instance.init();
      if (VersionGuardService.instance.isBlocked) {
        return '/upgrade-required';
      }

      final needsSubscription = await _checkSubscription(state.matchedLocation);
      if (needsSubscription) {
        return '/subscription-required';
      }
      return null;
    },
    routes: [
      GoRoute(
        path: '/pin',
        builder: (context, state) => const PinLockScreen(),
      ),
      GoRoute(
        path: '/subscription-required',
        builder: (context, state) => const SubscriptionRequiredScreen(),
      ),
      GoRoute(
        path: '/upgrade-required',
        builder: (context, state) => const UpgradeRequiredScreen(),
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
    ],
  );
}
