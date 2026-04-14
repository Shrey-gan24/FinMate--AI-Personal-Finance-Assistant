import '../models/wallet.dart';

/// Mock wallet data service.
class WalletService {
  static List<Wallet> getWallets() {
    return const [
      Wallet(id: 'w1', name: 'Main Account', icon: '🏦', balance: 78500, allocated: 100000, spent: 21500, color: '5BC0BE'),
      Wallet(id: 'w2', name: 'Credit Card', icon: '💳', balance: 12400, allocated: 50000, spent: 37600, color: 'FF7043'),
      Wallet(id: 'w3', name: 'Savings', icon: '🐷', balance: 245000, allocated: 300000, spent: 55000, color: '4CAF50'),
      Wallet(id: 'w4', name: 'Investment', icon: '📈', balance: 150000, allocated: 200000, spent: 50000, color: 'FFB74D'),
    ];
  }

  static double getTotalBalance() {
    return getWallets().fold(0.0, (sum, w) => sum + w.balance);
  }
}
