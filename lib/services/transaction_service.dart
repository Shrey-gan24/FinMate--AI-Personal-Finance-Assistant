import '../models/transaction.dart';

/// Mock transaction data service.
class TransactionService {
  /// Returns dummy transactions.
  static List<Transaction> getTransactions() {
    final now = DateTime.now();
    return [
      Transaction(id: 't1', title: 'Salary', amount: 85000, date: now.subtract(const Duration(days: 1)), category: 'Income', type: 'income', walletId: 'w1'),
      Transaction(id: 't2', title: 'Grocery Shopping', amount: 2350, date: now.subtract(const Duration(days: 1)), category: 'Food', type: 'expense', walletId: 'w1'),
      Transaction(id: 't3', title: 'Netflix Subscription', amount: 649, date: now.subtract(const Duration(days: 2)), category: 'Entertainment', type: 'expense', walletId: 'w2'),
      Transaction(id: 't4', title: 'Freelance Payment', amount: 15000, date: now.subtract(const Duration(days: 3)), category: 'Income', type: 'income', walletId: 'w1'),
      Transaction(id: 't5', title: 'Electricity Bill', amount: 1800, date: now.subtract(const Duration(days: 3)), category: 'Bills', type: 'expense', walletId: 'w1'),
      Transaction(id: 't6', title: 'Uber Ride', amount: 450, date: now.subtract(const Duration(days: 4)), category: 'Transport', type: 'expense', walletId: 'w2'),
      Transaction(id: 't7', title: 'Restaurant Dinner', amount: 1200, date: now.subtract(const Duration(days: 4)), category: 'Food', type: 'expense', walletId: 'w1'),
      Transaction(id: 't8', title: 'Amazon Purchase', amount: 3499, date: now.subtract(const Duration(days: 5)), category: 'Shopping', type: 'expense', walletId: 'w2'),
      Transaction(id: 't9', title: 'Gym Membership', amount: 1500, date: now.subtract(const Duration(days: 6)), category: 'Health', type: 'expense', walletId: 'w1'),
      Transaction(id: 't10', title: 'Dividend Credit', amount: 4200, date: now.subtract(const Duration(days: 7)), category: 'Income', type: 'income', walletId: 'w3'),
      Transaction(id: 't11', title: 'Mobile Recharge', amount: 599, date: now.subtract(const Duration(days: 7)), category: 'Bills', type: 'expense', walletId: 'w1'),
      Transaction(id: 't12', title: 'Coffee Shop', amount: 350, date: now.subtract(const Duration(days: 8)), category: 'Food', type: 'expense', walletId: 'w2'),
    ];
  }

  /// Returns recent transactions (last 5).
  static List<Transaction> getRecentTransactions() {
    return getTransactions().take(5).toList();
  }

  /// Total income.
  static double getTotalIncome() {
    return getTransactions()
        .where((t) => t.isIncome)
        .fold(0.0, (sum, t) => sum + t.amount);
  }

  /// Total expenses.
  static double getTotalExpenses() {
    return getTransactions()
        .where((t) => t.isExpense)
        .fold(0.0, (sum, t) => sum + t.amount);
  }
}
