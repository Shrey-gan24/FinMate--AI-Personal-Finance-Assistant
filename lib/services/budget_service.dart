import '../models/budget.dart';

/// Mock budget data service.
class BudgetService {
  static List<Budget> getBudgets() {
    return const [
      Budget(id: 'b1', category: 'Food & Dining', icon: '🍕', limit: 8000, spent: 5450, color: 'FF7043'),
      Budget(id: 'b2', category: 'Transport', icon: '🚗', limit: 3000, spent: 1800, color: '5BC0BE'),
      Budget(id: 'b3', category: 'Shopping', icon: '🛍️', limit: 5000, spent: 4800, color: 'FFB74D'),
      Budget(id: 'b4', category: 'Entertainment', icon: '🎬', limit: 2000, spent: 649, color: '9C27B0'),
      Budget(id: 'b5', category: 'Bills & Utilities', icon: '💡', limit: 6000, spent: 3999, color: '42A5F5'),
      Budget(id: 'b6', category: 'Health', icon: '🏥', limit: 3000, spent: 1500, color: '4CAF50'),
    ];
  }

  static double getTotalBudget() {
    return getBudgets().fold(0.0, (sum, b) => sum + b.limit);
  }

  static double getTotalSpent() {
    return getBudgets().fold(0.0, (sum, b) => sum + b.spent);
  }
}
