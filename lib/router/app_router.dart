import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../screens/welcome/welcome_screen.dart';
import '../screens/scanner/scanner_screen.dart';
import '../screens/business_list/business_list_screen.dart';
import '../screens/dashboard/business_detail_screen.dart';
import '../screens/remote_control/remote_control_screen.dart';
import '../screens/settings/owner_settings_screen.dart';
import '../screens/pointage/pointage_history_screen.dart';

class AppRouter {
  static final router = GoRouter(
    initialLocation: '/',
    routes: [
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
