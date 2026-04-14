import '../models/community_post.dart';

/// Mock community price-finder service.
class CommunityService {
  static List<CommunityPost> getPosts() {
    final now = DateTime.now();
    return [
      CommunityPost(id: 'c1', userName: 'Rahul M.', itemName: 'Basmati Rice 5kg', price: 425, store: 'D-Mart', location: 'Andheri West', postedAt: now.subtract(const Duration(hours: 2)), upvotes: 12),
      CommunityPost(id: 'c2', userName: 'Priya S.', itemName: 'Olive Oil 1L', price: 580, store: 'BigBasket', location: 'Online', postedAt: now.subtract(const Duration(hours: 5)), upvotes: 8),
      CommunityPost(id: 'c3', userName: 'Amit K.', itemName: 'Almonds 500g', price: 350, store: 'Reliance Fresh', location: 'Bandra', postedAt: now.subtract(const Duration(hours: 8)), upvotes: 15),
      CommunityPost(id: 'c4', userName: 'Sneha T.', itemName: 'Dish Soap 750ml', price: 99, store: 'Amazon', location: 'Online', postedAt: now.subtract(const Duration(days: 1)), upvotes: 6),
      CommunityPost(id: 'c5', userName: 'Karan D.', itemName: 'Eggs (12 pcs)', price: 78, store: 'Local Market', location: 'Powai', postedAt: now.subtract(const Duration(days: 1)), upvotes: 20),
    ];
  }
}
