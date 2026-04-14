import '../models/group.dart';

/// Mock group data service.
class GroupService {
  static List<Group> getGroups() {
    return const [
      Group(id: 'g1', name: 'Flat Mates', members: ['You', 'Rahul', 'Priya', 'Amit'], totalExpense: 24000, yourShare: 6000, icon: '🏠'),
      Group(id: 'g2', name: 'Weekend Trip', members: ['You', 'Sneha', 'Karan'], totalExpense: 15000, yourShare: 5000, icon: '✈️'),
      Group(id: 'g3', name: 'Office Lunch', members: ['You', 'Ankit', 'Meera', 'Raj', 'Nisha'], totalExpense: 8500, yourShare: 1700, icon: '🍱'),
    ];
  }

  static Group getGroupById(String id) {
    return getGroups().firstWhere((g) => g.id == id, orElse: () => getGroups().first);
  }
}
