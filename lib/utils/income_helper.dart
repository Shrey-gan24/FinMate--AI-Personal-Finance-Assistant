import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Calculates the user's income for the current month.
///
/// Priority:
/// 1. Sum of all income-type transactions this month (actual income)
/// 2. If no income transactions yet → fall back to onboarding monthlyIncome
/// 3. If neither → 0
class IncomeHelper {
  IncomeHelper._();

  static Future<double> getMonthlyIncome() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return 0;

    final now        = DateTime.now();
    final monthStart = DateTime(now.year, now.month, 1);

    try {
      // ── Step 1: Sum actual income transactions this month ─────────────────
      final txSnap = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('transactions')
          .get();

      double actualIncome = 0;
      for (final doc in txSnap.docs) {
        final data = doc.data();
        final type = (data['type'] ?? '').toString();
        if (type != 'income') continue;

        final date = data['date'] is Timestamp
            ? (data['date'] as Timestamp).toDate()
            : DateTime.now();
        if (date.isBefore(monthStart)) continue;

        actualIncome += (data['amount'] as num?)?.toDouble() ?? 0;
      }

      // If user has recorded income transactions this month, use that
      if (actualIncome > 0) return actualIncome;

      // ── Step 2: Fall back to onboarding monthlyIncome ─────────────────────
      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();
      final data = userDoc.data() ?? {};

      final monthly =
          (data['monthlyIncome'] as num?)?.toDouble();
      if (monthly != null && monthly > 0) return monthly;

      // Sum incomeSources as last resort
      final sources = data['incomeSources'];
      if (sources is Map) {
        double total = 0;
        for (final v in sources.values) {
          total += (v as num?)?.toDouble() ?? 0;
        }
        if (total > 0) return total;
      }

      return 0;
    } catch (_) {
      return 0;
    }
  }

  /// Also returns total monthly goal contributions (active goals only)
  static Future<double> getTotalGoalContributions() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return 0;

    try {
      final snap = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('goals')
          .get();

      double total = 0;
      for (final doc in snap.docs) {
        final data   = doc.data();
        final target = (data['targetAmount'] as num?)?.toDouble() ?? 0;
        final saved  = (data['savedAmount']  as num?)?.toDouble() ?? 0;
        if (saved >= target) continue; // completed goal
        total +=
            (data['monthlyContribution'] as num?)?.toDouble() ?? 0;
      }
      return total;
    } catch (_) {
      return 0;
    }
  }
}
