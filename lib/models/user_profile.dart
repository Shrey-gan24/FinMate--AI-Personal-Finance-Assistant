/// User profile model.
class UserProfile {
  final String id;
  final String name;
  final String email;
  final String avatarUrl;
  final int rewardPoints;
  final String level;
  final DateTime joinedAt;

  const UserProfile({
    required this.id,
    required this.name,
    required this.email,
    required this.avatarUrl,
    required this.rewardPoints,
    required this.level,
    required this.joinedAt,
  });
}
