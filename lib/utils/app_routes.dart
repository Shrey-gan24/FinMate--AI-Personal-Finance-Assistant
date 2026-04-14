import 'package:flutter/material.dart';

import '../screens/splash_screen.dart';
import '../screens/welcome_screen.dart';
import '../screens/login_screen.dart';
import '../screens/signup_screen.dart';
import '../screens/smart_onboarding_screen.dart';
import '../screens/main_shell.dart';

import '../screens/home_dashboard_screen.dart';
import '../screens/transactions_screen.dart';
import '../screens/add_transaction_screen.dart';
import '../screens/budget_screen.dart';
import '../screens/analytics_screen.dart';
import '../screens/ai_assistant_screen.dart';
import '../screens/reminders_screen.dart';
import '../screens/profile_rewards_screen.dart';
import '../screens/accounts_screen.dart';
import '../screens/groups_screen.dart';
import '../screens/group_details_screen.dart';
import '../screens/settings_screen.dart';
import '../screens/goals_screen.dart';
import '../screens/placeholder_screen.dart';

class AppRoutes {
  AppRoutes._();

  static const String splash    = '/';
  static const String welcome   = '/welcome';
  static const String login     = '/login';
  static const String signup    = '/signup';

  static const String onboarding        = '/onboarding';
  static const String onboardingConfirm = '/onboarding-confirm';
  static const String permissions       = '/permissions';

  static const String main = '/main';

  static const String home           = '/home';
  static const String transactions   = '/transactions';
  static const String accounts       = '/accounts';
  static const String addTransaction = '/add-transaction';

  static const String budget      = '/budget';
  static const String analytics   = '/analytics';
  static const String aiAssistant = '/ai-assistant';

  static const String reminders    = '/reminders';
  static const String groups       = '/groups';
  static const String groupDetails = '/group-details';

  static const String communityPriceFinder = '/community-price-finder';
  static const String profileRewards       = '/profile-rewards';
  static const String taxEstimation        = '/tax-estimation';
  static const String settings             = '/settings';
  static const String helpSupport          = '/help-support';
  static const String goals                = '/goals';   // ✅ NEW

  static Route<dynamic> generateRoute(RouteSettings routeSettings) {
    switch (routeSettings.name) {

      case splash:
        return _fade(const SplashScreen());

      case welcome:
        return _fade(const WelcomeScreen());

      case login:
        return _slide(const LoginScreen());

      case signup:
        return _slide(const SignupScreen());

      case onboarding:
        return _slide(const SmartOnboardingScreen());

      case onboardingConfirm:
        return _slide(_placeholder('Confirm Profile'));

      case permissions:
        return _slide(_placeholder('Permissions'));

      case main:
        return _fade(const MainShell());

      case home:
        return _slide(const HomeDashboardScreen());

      case transactions:
        return _slide(const TransactionsScreen());

      case addTransaction:
        return _slide(const AddTransactionScreen());

      case budget:
        return _slide(const BudgetScreen());

      case analytics:
        return _slide(const AnalyticsScreen());

      case aiAssistant:
        return _slide(const AIAssistantScreen());

      case reminders:
        return _slide(const RemindersScreen());

      case profileRewards:
        return _slide(const ProfileRewardsScreen());

      case accounts:
        return _slide(const AccountsScreen());

      case groups:
        return _slide(const GroupsScreen());

      case groupDetails:
        final groupId = routeSettings.arguments as String;
        return _slide(GroupDetailsScreen(groupId: groupId));

      case communityPriceFinder:
        return _slide(_placeholder('Community Prices'));

      case taxEstimation:
        return _slide(_placeholder('Tax Estimation'));

      case settings:
        return _slide(const SettingsScreen());

      case helpSupport:
        return _slide(_placeholder('Help & Support'));

      case goals:                          // ✅ NEW
        return _slide(const GoalsScreen());

      default:
        return _fade(_placeholder('FinMate'));
    }
  }

  static PlaceholderScreen _placeholder(String title) =>
      PlaceholderScreen(title: title);

  static PageRouteBuilder<dynamic> _fade(Widget page) {
    return PageRouteBuilder(
      pageBuilder       : (_, __, ___) => page,
      transitionsBuilder: (_, animation, __, child) =>
          FadeTransition(opacity: animation, child: child),
      transitionDuration: const Duration(milliseconds: 300),
    );
  }

  static PageRouteBuilder<dynamic> _slide(Widget page) {
    return PageRouteBuilder(
      pageBuilder       : (_, __, ___) => page,
      transitionsBuilder: (_, animation, __, child) => SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(1.0, 0.0),
          end  : Offset.zero,
        ).animate(
          CurvedAnimation(
            parent: animation,
            curve : Curves.easeOut,
          ),
        ),
        child: child,
      ),
      transitionDuration: const Duration(milliseconds: 300),
    );
  }
}
