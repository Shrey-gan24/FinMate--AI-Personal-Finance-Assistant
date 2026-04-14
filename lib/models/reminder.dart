/// Reminder / Alert model.
class Reminder {
  final String id;
  final String title;
  final String description;
  final DateTime dueDate;
  final bool isCompleted;
  final String type; // 'upcoming' or 'alert'
  final double? amount;

  const Reminder({
    required this.id,
    required this.title,
    required this.description,
    required this.dueDate,
    this.isCompleted = false,
    required this.type,
    this.amount,
  });

  bool get isUpcoming => type == 'upcoming';
  bool get isAlert => type == 'alert';
  bool get isOverdue => dueDate.isBefore(DateTime.now()) && !isCompleted;
}
