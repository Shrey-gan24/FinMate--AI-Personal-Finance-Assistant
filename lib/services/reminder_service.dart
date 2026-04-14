import '../models/reminder.dart';

/// Mock reminder data service.
class ReminderService {
  static List<Reminder> getReminders() {
    final now = DateTime.now();
    return [
      Reminder(id: 'r1', title: 'Rent Payment', description: 'Monthly rent due', dueDate: now.add(const Duration(days: 3)), type: 'upcoming', amount: 15000),
      Reminder(id: 'r2', title: 'Credit Card Bill', description: 'HDFC credit card payment', dueDate: now.add(const Duration(days: 7)), type: 'upcoming', amount: 8500),
      Reminder(id: 'r3', title: 'Insurance Premium', description: 'Health insurance renewal', dueDate: now.add(const Duration(days: 14)), type: 'upcoming', amount: 12000),
      Reminder(id: 'r4', title: 'SIP Investment', description: 'Monthly SIP deduction', dueDate: now.add(const Duration(days: 5)), type: 'upcoming', amount: 5000),
      Reminder(id: 'r5', title: 'Budget Exceeded', description: 'Shopping budget is 96% used', dueDate: now, type: 'alert'),
      Reminder(id: 'r6', title: 'Unusual Spending', description: 'Transport spending up 40% this week', dueDate: now, type: 'alert'),
      Reminder(id: 'r7', title: 'Low Balance', description: 'Credit card balance below ₹15,000', dueDate: now, type: 'alert'),
    ];
  }

  static List<Reminder> getUpcoming() =>
      getReminders().where((r) => r.isUpcoming).toList();

  static List<Reminder> getAlerts() =>
      getReminders().where((r) => r.isAlert).toList();
}
