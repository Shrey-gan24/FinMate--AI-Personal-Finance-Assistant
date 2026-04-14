import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../utils/app_colors.dart';
import '../widgets/custom_app_bar.dart';
import '../widgets/fin_card.dart';
import '../services/community_service.dart';

class CommunityPriceFinderScreen extends StatefulWidget {
  const CommunityPriceFinderScreen({super.key});

  @override
  State<CommunityPriceFinderScreen> createState() =>
      _CommunityPriceFinderScreenState();
}

class _CommunityPriceFinderScreenState
    extends State<CommunityPriceFinderScreen> {
  late List<dynamic> _allPosts;
  late List<dynamic> _filteredPosts;
  final TextEditingController _searchController =
      TextEditingController();

  @override
  void initState() {
    super.initState();
    _allPosts = CommunityService.getPosts();
    _filteredPosts = _allPosts;
  }

  void _filter(String query) {
    setState(() {
      if (query.isEmpty) {
        _filteredPosts = _allPosts;
      } else {
        _filteredPosts = _allPosts
            .where((p) =>
                p.itemName
                    .toLowerCase()
                    .contains(query.toLowerCase()) ||
                p.store
                    .toLowerCase()
                    .contains(query.toLowerCase()))
            .toList();
      }
    });
  }

  void _upvote(dynamic post) {
    setState(() {
      post.upvotes++;
    });
  }

  @override
  Widget build(BuildContext context) {
    final format = NumberFormat.currency(
        locale: 'en_IN',
        symbol: '₹',
        decimalDigits: 0);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: const CustomAppBar(
          title: 'Community Prices',
          showBack: true),
      body: Column(
        children: [
          Padding(
            padding:
                const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              controller: _searchController,
              onChanged: _filter,
              style: const TextStyle(
                  color: AppColors.textPrimary),
              decoration: InputDecoration(
                hintText:
                    'Search item prices...',
                prefixIcon: const Icon(
                    Icons.search_rounded,
                    color: AppColors.textHint),
                fillColor:
                    AppColors.cardBackground,
                filled: true,
                border: OutlineInputBorder(
                    borderRadius:
                        BorderRadius.circular(14),
                    borderSide:
                        BorderSide.none),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: ListView.builder(
              padding:
                  const EdgeInsets.symmetric(
                      horizontal: 16),
              itemCount:
                  _filteredPosts.length,
              itemBuilder:
                  (context, index) {
                final p =
                    _filteredPosts[index];

                final timeAgo =
                    DateTime.now()
                        .difference(
                            p.postedAt);

                final timeStr =
                    timeAgo.inHours <
                            24
                        ? '${timeAgo.inHours}h ago'
                        : '${timeAgo.inDays}d ago';

                return FinCard(
                  margin:
                      const EdgeInsets.only(
                          bottom: 12),
                  child: Column(
                    crossAxisAlignment:
                        CrossAxisAlignment
                            .start,
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 18,
                            backgroundColor:
                                AppColors
                                    .accent
                                    .withValues(
                                        alpha:
                                            0.2),
                            child: Text(
                              p.userName[0],
                              style: const TextStyle(
                                  color:
                                      AppColors
                                          .accent,
                                  fontWeight:
                                      FontWeight
                                          .w600),
                            ),
                          ),
                          const SizedBox(
                              width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment:
                                  CrossAxisAlignment
                                      .start,
                              children: [
                                Text(
                                  p.userName,
                                  style: const TextStyle(
                                      color: AppColors
                                          .textPrimary,
                                      fontWeight:
                                          FontWeight
                                              .w500,
                                      fontSize:
                                          13),
                                ),
                                Text(
                                  timeStr,
                                  style: const TextStyle(
                                      color: AppColors
                                          .textHint,
                                      fontSize:
                                          11),
                                ),
                              ],
                            ),
                          ),
                          GestureDetector(
                            onTap: () =>
                                _upvote(p),
                            child: Container(
                              padding: const EdgeInsets
                                  .symmetric(
                                      horizontal:
                                          10,
                                      vertical:
                                          4),
                              decoration:
                                  BoxDecoration(
                                color: AppColors
                                    .income
                                    .withValues(
                                        alpha:
                                            0.15),
                                borderRadius:
                                    BorderRadius
                                        .circular(
                                            8),
                              ),
                              child: Row(
                                mainAxisSize:
                                    MainAxisSize
                                        .min,
                                children: [
                                  const Icon(
                                      Icons
                                          .arrow_upward_rounded,
                                      color:
                                          AppColors
                                              .income,
                                      size:
                                          14),
                                  const SizedBox(
                                      width: 2),
                                  Text(
                                    '${p.upvotes}',
                                    style: const TextStyle(
                                        color:
                                            AppColors
                                                .income,
                                        fontSize:
                                            12,
                                        fontWeight:
                                            FontWeight
                                                .w600),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(
                          height: 12),
                      Row(
                        mainAxisAlignment:
                            MainAxisAlignment
                                .spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              p.itemName,
                              style: const TextStyle(
                                  color:
                                      AppColors
                                          .textPrimary,
                                  fontSize:
                                      16,
                                  fontWeight:
                                      FontWeight
                                          .w600),
                            ),
                          ),
                          Text(
                            format
                                .format(
                                    p.price),
                            style: const TextStyle(
                                color:
                                    AppColors
                                        .accent,
                                fontSize:
                                    18,
                                fontWeight:
                                    FontWeight
                                        .bold),
                          ),
                        ],
                      ),
                      const SizedBox(
                          height: 8),
                      Row(
                        children: [
                          const Icon(
                              Icons
                                  .store_outlined,
                              color:
                                  AppColors
                                      .textHint,
                              size:
                                  14),
                          const SizedBox(
                              width: 4),
                          Text(
                            p.store,
                            style: const TextStyle(
                                color: AppColors
                                    .textSecondary,
                                fontSize:
                                    12),
                          ),
                          const SizedBox(
                              width: 16),
                          const Icon(
                              Icons
                                  .location_on_outlined,
                              color:
                                  AppColors
                                      .textHint,
                              size:
                                  14),
                          const SizedBox(
                              width: 4),
                          Text(
                            p.location,
                            style: const TextStyle(
                                color: AppColors
                                    .textSecondary,
                                fontSize:
                                    12),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton:
          FloatingActionButton(
        backgroundColor:
            AppColors.accent,
        onPressed: () {
          ScaffoldMessenger.of(context)
              .showSnackBar(
            const SnackBar(
              content: Text(
                  'Post submission coming soon (Demo Mode)'),
            ),
          );
        },
        child: const Icon(
            Icons.add_rounded,
            color: AppColors.background),
      ),
    );
  }
}