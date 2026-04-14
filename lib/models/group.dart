/// Group (split expense group) model.
class Group {
  final String id;
  final String name;
  final List<String> members;
  final double totalExpense;
  final double yourShare;
  final String icon;

  const Group({
    required this.id,
    required this.name,
    required this.members,
    required this.totalExpense,
    required this.yourShare,
    required this.icon,
  });

  int get memberCount => members.length;
}
