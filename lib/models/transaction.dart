/// Transaction model for FinMate.
class Transaction {
  final String id;
  final String title;
  final double amount;
  final DateTime date;
  final String category;
  final String type; // 'income' or 'expense'
  final String? note;
  final String walletId;

  const Transaction({
    required this.id,
    required this.title,
    required this.amount,
    required this.date,
    required this.category,
    required this.type,
    this.note,
    required this.walletId,
  });

  bool get isIncome => type == 'income';
  bool get isExpense => type == 'expense';
}
