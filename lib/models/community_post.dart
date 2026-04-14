/// Community price-finder post model.
class CommunityPost {
  final String id;
  final String userName;
  final String itemName;
  final double price;
  final String store;
  final String location;
  final DateTime postedAt;
  final int upvotes;

  const CommunityPost({
    required this.id,
    required this.userName,
    required this.itemName,
    required this.price,
    required this.store,
    required this.location,
    required this.postedAt,
    required this.upvotes,
  });
}
