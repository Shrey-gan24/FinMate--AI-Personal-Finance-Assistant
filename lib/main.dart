import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:cloud_firestore/cloud_firestore.dart';

import 'utils/app_routes.dart';
import 'utils/app_providers.dart';
import 'utils/app_theme.dart';

import 'screens/welcome_screen.dart';
import 'screens/main_shell.dart';
import 'screens/smart_onboarding_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await dotenv.load(fileName: '.env');
  await Firebase.initializeApp();
  tz_data.initializeTimeZones();
  await _initNotifications();
  runApp(const FinMateApp());
}

Future<void> _initNotifications() async {
  final plugin = FlutterLocalNotificationsPlugin();
  const android = AndroidInitializationSettings('@mipmap/ic_launcher');
  const ios = DarwinInitializationSettings(
    requestAlertPermission: true,
    requestBadgePermission: true,
    requestSoundPermission: true,
  );
  await plugin.initialize(const InitializationSettings(android: android, iOS: ios));
  final androidImpl = plugin.resolvePlatformSpecificImplementation<
      AndroidFlutterLocalNotificationsPlugin>();
  await androidImpl?.requestNotificationsPermission();
}

class FinMateApp extends StatelessWidget {
  const FinMateApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: AppState.providers,
      child: MaterialApp(
        title: 'FinMate',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        home: const AuthGate(),
        onGenerateRoute: AppRoutes.generateRoute,
      ),
    );
  }
}

/// Decides where to send the user:
/// - Not logged in         → WelcomeScreen
/// - Logged in, no setup   → SmartOnboardingScreen
/// - Logged in, setup done → MainShell (dashboard)
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  /// Returns true if the user has already completed onboarding.
  /// Checks for ANY of: createdAt, currency, categories, monthlyIncome.
  Future<bool> _hasCompletedOnboarding(String uid) async {
    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .get();
      if (!doc.exists) return false;
      final data = doc.data() ?? {};
      // Check the explicit completion flag first, then fall back to legacy fields
      return data['isSetupComplete'] == true ||
          data.containsKey('createdAt') ||
          data.containsKey('currency') ||
          data.containsKey('categories') ||
          data.containsKey('monthlyIncome');
    } catch (_) {
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        // Still connecting
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        // Not logged in → Welcome
        if (!snapshot.hasData || snapshot.data == null) {
          return const WelcomeScreen();
        }

        // Logged in → check if onboarding is done
        final uid = snapshot.data!.uid;
        return FutureBuilder<bool>(
          future: _hasCompletedOnboarding(uid),
          builder: (context, onboardSnap) {
            // Still checking Firestore
            if (onboardSnap.connectionState == ConnectionState.waiting) {
              return const Scaffold(
                backgroundColor: Color(0xFF0B132B),
                body: Center(
                  child: CircularProgressIndicator(color: Color(0xFF5BC0BE)),
                ),
              );
            }
            final done = onboardSnap.data ?? false;
            // Already set up → go straight to dashboard, skip onboarding
            if (done) return const MainShell();
            // First time → show onboarding
            return const SmartOnboardingScreen();
          },
        );
      },
    );
  }
}
