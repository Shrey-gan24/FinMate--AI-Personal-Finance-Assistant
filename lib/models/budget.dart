/// Budget model.
class Budget {
  final String id;
  final String category;
  final String icon;
  final double limit;
  final double spent;
  final String color; // hex string

  const Budget({
    required this.id,
    required this.category,
    required this.icon,
    required this.limit,
    required this.spent,
    required this.color,
  });

  double get remaining => limit - spent;
  double get progress => limit > 0 ? (spent / limit).clamp(0.0, 1.0) : 0;
  bool get isOverBudget => spent > limit;
}
