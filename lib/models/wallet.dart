/// Wallet / Account model.
class Wallet {
  final String id;
  final String name;
  final String icon;
  final double balance;
  final double allocated;
  final double spent;
  final String color; // hex string

  const Wallet({
    required this.id,
    required this.name,
    required this.icon,
    required this.balance,
    required this.allocated,
    required this.spent,
    required this.color,
  });

  double get remaining => allocated - spent;
  double get progress => allocated > 0 ? (spent / allocated).clamp(0.0, 1.0) : 0;
}
