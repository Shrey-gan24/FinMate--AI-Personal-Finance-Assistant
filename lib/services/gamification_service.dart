import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class GamificationService {
  static const int coinsPerTransaction = 5;

  static Future<int> _getCurrentCoins(String uid) async {
    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .get();
      return (doc.data()?['fincoins'] as num?)?.toInt() ?? 0;
    } catch (_) {
      return 0;
    }
  }

  /// Call this every time a transaction is saved.
  /// Returns the NEW total coins after award.
  static Future<int> awardTransactionCoins() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return 0;
    try {
      final current = await _getCurrentCoins(user.uid);
      final newTotal = current + coinsPerTransaction;
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .set({'fincoins': newTotal}, SetOptions(merge: true));
      return newTotal;
    } catch (_) {
      return 0;
    }
  }

  /// Get current coin balance (for display)
  static Future<int> getCoins() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return 0;
    return _getCurrentCoins(user.uid);
  }

  /// Stream of coins (for real-time display on home/profile)
  static Stream<int> coinsStream() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return const Stream.empty();
    return FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .snapshots()
        .map((snap) => (snap.data()?['fincoins'] as num?)?.toInt() ?? 0);
  }

  /// Returns the member level based on coins
  static String getMemberLevel(int coins) {
    if (coins >= 5000) return 'Diamond';
    if (coins >= 2000) return 'Gold';
    if (coins >= 500)  return 'Silver';
    return 'Bronze';
  }

  static String getMemberEmoji(int coins) {
    if (coins >= 5000) return '💎';
    if (coins >= 2000) return '🏆';
    if (coins >= 500)  return '🥈';
    return '🥉';
  }
}
