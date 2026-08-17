import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'core/theme/app_theme.dart';
import 'router/app_router.dart';
import 'firebase_options.dart';
import 'services/google_drive_sync_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Firebase
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } catch (e) {
    // Firebase init failed — remote sync disabled
  }

  // Init Google Drive sync — restores session if user was connected
  try {
    await GoogleDriveSyncService.instance.init();
  } catch (e) {
    // Google Drive init failed — will need manual sign-in
  }

  runApp(const YabisoBusinessApp());
}

class YabisoBusinessApp extends StatelessWidget {
  const YabisoBusinessApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Yabiso Business',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      routerConfig: AppRouter.router,
    );
  }
}
