import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../utils/app_colors.dart';
import '../utils/app_routes.dart';
import '../utils/app_theme.dart';
import '../services/gamification_service.dart';

class ProfileRewardsScreen extends StatefulWidget {
  const ProfileRewardsScreen({super.key});

  @override
  State<ProfileRewardsScreen> createState() => _ProfileRewardsScreenState();
}

class _ProfileRewardsScreenState extends State<ProfileRewardsScreen>
    with SingleTickerProviderStateMixin {
  final user = FirebaseAuth.instance.currentUser;
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Stream<Map<String, dynamic>> _profileStream() {
    if (user == null) return const Stream.empty();
    return FirebaseFirestore.instance
        .collection('users').doc(user!.uid).snapshots()
        .map((snap) => snap.data() ?? {});
  }

  Future<void> _logout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Log Out'),
        content: const Text('Are you sure you want to log out?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(context, true),
              child: const Text('Log Out', style: TextStyle(color: AppColors.error))),
        ],
      ),
    );
    if (confirm != true) return;
    await FirebaseAuth.instance.signOut();
    if (!mounted) return;
    Navigator.pushNamedAndRemoveUntil(context, AppRoutes.welcome, (r) => false);
  }

  Future<void> _editName(String current) async {
    final ctrl = TextEditingController(text: current);
    final newName = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Edit Name'),
        content: TextField(controller: ctrl, autofocus: true,
            decoration: InputDecoration(labelText: 'Your Name', filled: true,
                fillColor: AppColors.inputFill,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.navy, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(context, ctrl.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (newName == null || newName.isEmpty || user == null) return;
    await FirebaseFirestore.instance.collection('users').doc(user!.uid)
        .set({'name': newName}, SetOptions(merge: true));
  }

  @override
  Widget build(BuildContext context) {
    final email = user?.email ?? '';
    return Scaffold(
      backgroundColor: AppColors.background,
      body: StreamBuilder<Map<String, dynamic>>(
        stream: _profileStream(),
        builder: (context, snap) {
          final data        = snap.data ?? {};
          final emailPrefix = email.split('@').first;
          final name        = (data['name'] as String?)?.trim().isNotEmpty == true
              ? data['name'] as String : emailPrefix;
          final avatarLetter = name.isNotEmpty ? name[0].toUpperCase() : 'U';
          final coins        = (data['fincoins'] as num?)?.toInt() ?? 0;
          final level        = GamificationService.getMemberLevel(coins);
          final levelEmoji   = GamificationService.getMemberEmoji(coins);
          final nextThreshold = coins < 500 ? 500 : coins < 2000 ? 2000 : coins < 5000 ? 5000 : 5000;
          final prevThreshold = coins < 500 ? 0 : coins < 2000 ? 500 : coins < 5000 ? 2000 : 5000;
          final progress      = coins >= 5000 ? 1.0 :
              ((coins - prevThreshold) / (nextThreshold - prevThreshold)).clamp(0.0, 1.0);

          return Column(
            children: [
              // Header
              Container(
                decoration: const BoxDecoration(
                  gradient: AppColors.navyGradient,
                  borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
                ),
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                    child: Column(
                      children: [
                        Container(width: 76, height: 76,
                          decoration: BoxDecoration(gradient: AppColors.accentGradient, shape: BoxShape.circle, boxShadow: AppColors.accentShadow),
                          child: Center(child: Text(avatarLetter, style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w800, color: Colors.white)))),
                        const SizedBox(height: 12),
                        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                          Flexible(child: Text(name,
                              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Colors.white),
                              overflow: TextOverflow.ellipsis)),
                          const SizedBox(width: 8),
                          AnimatedTap(onTap: () => _editName(name),
                            child: Container(padding: const EdgeInsets.all(5),
                              decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(8)),
                              child: const Icon(Icons.edit_outlined, color: Colors.white, size: 13))),
                        ]),
                        const SizedBox(height: 4),
                        Text(email, style: TextStyle(fontSize: 12, color: Colors.white.withValues(alpha: 0.6)), overflow: TextOverflow.ellipsis),
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                          decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20), border: Border.all(color: Colors.white.withValues(alpha: 0.2))),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            Text(levelEmoji, style: const TextStyle(fontSize: 16)),
                            const SizedBox(width: 8),
                            Text('$coins FinCoins  •  $level',
                                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13)),
                          ])),
                        const SizedBox(height: 12),
                        if (coins < 5000) Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          child: Column(children: [
                            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                              Text(level, style: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 11)),
                              Text('${nextThreshold - coins} to next level', style: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 11)),
                            ]),
                            const SizedBox(height: 6),
                            AnimatedProgressBar(percent: progress, color: AppColors.accent, backgroundColor: Colors.white.withValues(alpha: 0.2), height: 5),
                            const SizedBox(height: 12),
                          ]),
                        ),
                        TabBar(
                          controller: _tabController,
                          indicatorColor: AppColors.accent, indicatorWeight: 3,
                          labelColor: Colors.white, unselectedLabelColor: Colors.white54,
                          labelStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                          tabs: const [Tab(text: 'Profile'), Tab(text: '🏆 Rewards')],
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              Expanded(child: TabBarView(
                controller: _tabController,
                children: [_buildProfileTab(coins), _buildRewardsTab(coins, level, progress, nextThreshold)],
              )),
            ],
          );
        },
      ),
    );
  }

  Widget _buildProfileTab(int coins) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 40),
      physics: const BouncingScrollPhysics(),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        FadeSlideIn(
          child: Row(children: [
            Expanded(child: _StatCard(emoji: '🪙', label: 'FinCoins', value: '$coins')),
            const SizedBox(width: 12),
            Expanded(child: _StatCard(emoji: '🎖️', label: 'Level', value: GamificationService.getMemberLevel(coins))),
          ]),
        ),
        const SizedBox(height: 20),
        FadeSlideIn(delay: const Duration(milliseconds: 100),
            child: const Text('Menu', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.textPrimary))),
        const SizedBox(height: 12),
        ...[
          {'icon': Icons.savings_rounded,        'label': 'My Goals',         'route': AppRoutes.goals,                'color': '4CAF50'},
          {'icon': Icons.calculate_outlined,     'label': 'Tax Estimation',   'route': AppRoutes.taxEstimation,        'color': '42A5F5'},
          {'icon': Icons.people_outline_rounded, 'label': 'Community Prices', 'route': AppRoutes.communityPriceFinder, 'color': '9C27B0'},
          {'icon': Icons.notifications_outlined, 'label': 'Reminders',        'route': AppRoutes.reminders,            'color': 'FF7043'},
          {'icon': Icons.settings_outlined,      'label': 'Settings',         'route': AppRoutes.settings,             'color': '5BC0BE'},
          {'icon': Icons.help_outline_rounded,   'label': 'Help & Support',   'route': AppRoutes.helpSupport,          'color': 'FFB74D'},
        ].asMap().entries.map((entry) {
          final i = entry.key; final item = entry.value;
          Color c; try { c = Color(int.parse('0xFF${item['color']}')); } catch (_) { c = AppColors.accent; }
          return FadeSlideIn(delay: Duration(milliseconds: 150 + i * 50),
            child: _MenuItem(icon: item['icon'] as IconData, label: item['label'] as String, route: item['route'] as String, color: c));
        }),
        const SizedBox(height: 20),
        FadeSlideIn(delay: const Duration(milliseconds: 450),
          child: AnimatedTap(onTap: _logout,
            child: Container(width: double.infinity, padding: const EdgeInsets.symmetric(vertical: 16),
              decoration: BoxDecoration(color: AppColors.error.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(16), border: Border.all(color: AppColors.error.withValues(alpha: 0.3))),
              child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(Icons.logout_rounded, color: AppColors.error, size: 18), SizedBox(width: 8),
                Text('Log Out', style: TextStyle(color: AppColors.error, fontWeight: FontWeight.w700, fontSize: 15)),
              ])))),
        const SizedBox(height: 16),
        const Center(child: Text('FinMate v1.0.0', style: TextStyle(color: AppColors.textHint, fontSize: 12))),
      ]),
    );
  }

  Widget _buildRewardsTab(int coins, String level, double progress, int nextThreshold) {
    final badges = [
      {'emoji': '🥉', 'label': 'Bronze',  'desc': 'Welcome!',          'unlocked': true},
      {'emoji': '🥈', 'label': 'Silver',  'desc': '500 coins',         'unlocked': coins >= 500},
      {'emoji': '🏆', 'label': 'Gold',    'desc': '2,000 coins',       'unlocked': coins >= 2000},
      {'emoji': '💎', 'label': 'Diamond', 'desc': '5,000 coins',       'unlocked': coins >= 5000},
    ];
    final howToEarn = [
      {'emoji': '➕', 'action': 'Add any transaction',       'coins': '+5 coins'},
      {'emoji': '🎯', 'action': 'Reach a savings goal',     'coins': '+50 soon'},
      {'emoji': '📊', 'action': 'Stay under budget',        'coins': '+20 soon'},
      {'emoji': '🔔', 'action': 'Add a reminder',           'coins': '+5 soon'},
    ];

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 40),
      physics: const BouncingScrollPhysics(),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // Coins card
        FadeSlideIn(
          child: Container(
            width: double.infinity, padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(gradient: AppColors.navyGradient, borderRadius: BorderRadius.circular(20), boxShadow: AppColors.navyShadow),
            child: Column(children: [
              const Text('🏆', style: TextStyle(fontSize: 40)),
              const SizedBox(height: 8),
              Text('$coins', style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w800, color: Colors.white, letterSpacing: -1)),
              const Text('FinCoins', style: TextStyle(color: Colors.white60, fontSize: 14)),
              const SizedBox(height: 16),
              if (coins < 5000) ...[
                Text('$level  •  ${nextThreshold - coins} coins to next level',
                    style: const TextStyle(color: Colors.white70, fontSize: 12)),
                const SizedBox(height: 8),
                AnimatedProgressBar(percent: progress, color: AppColors.accent, backgroundColor: Colors.white.withValues(alpha: 0.2), height: 6),
              ] else
                const Text('💎 Max Level Achieved!', style: TextStyle(color: AppColors.accentLight, fontWeight: FontWeight.w700)),
            ]),
          ),
        ),
        const SizedBox(height: 24),

        // Badges
        FadeSlideIn(delay: const Duration(milliseconds: 100),
            child: const Text('Badges', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.textPrimary))),
        const SizedBox(height: 12),
        FadeSlideIn(
          delay: const Duration(milliseconds: 140),
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), boxShadow: AppColors.cardShadow),
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: badges.map((b) {
                final unlocked = b['unlocked'] as bool;
                return Column(children: [
                  AnimatedTap(child: Container(width: 58, height: 58,
                    decoration: BoxDecoration(
                      gradient: unlocked ? AppColors.accentGradient : null,
                      color: unlocked ? null : AppColors.inputFill,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: unlocked ? AppColors.accentShadow : [],
                    ),
                    child: Center(child: Text(unlocked ? b['emoji'] as String : '🔒', style: const TextStyle(fontSize: 24))))),
                  const SizedBox(height: 6),
                  Text(b['label'] as String,
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600,
                          color: unlocked ? AppColors.textPrimary : AppColors.textHint)),
                  Text(b['desc'] as String, style: const TextStyle(fontSize: 9, color: AppColors.textHint), textAlign: TextAlign.center),
                ]);
              }).toList()),
          ),
        ),
        const SizedBox(height: 24),

        // How to earn
        FadeSlideIn(delay: const Duration(milliseconds: 200),
            child: const Text('How to Earn', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.textPrimary))),
        const SizedBox(height: 12),
        ...howToEarn.asMap().entries.map((entry) {
          final i = entry.key; final item = entry.value;
          return FadeSlideIn(
            delay: Duration(milliseconds: 240 + i * 60),
            child: Container(
              margin: const EdgeInsets.only(bottom: 10), padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), boxShadow: AppColors.cardShadow),
              child: Row(children: [
                Container(width: 40, height: 40,
                  decoration: BoxDecoration(color: AppColors.accent.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)),
                  child: Center(child: Text(item['emoji'] as String, style: const TextStyle(fontSize: 20)))),
                const SizedBox(width: 14),
                Expanded(child: Text(item['action'] as String,
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: AppColors.textPrimary))),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(color: AppColors.income.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(20)),
                  child: Text(item['coins'] as String, style: const TextStyle(color: AppColors.income, fontWeight: FontWeight.w700, fontSize: 12))),
              ])),
          );
        }),
      ]),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String emoji, label, value;
  const _StatCard({required this.emoji, required this.label, required this.value});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), boxShadow: AppColors.cardShadow),
    child: Row(children: [
      Text(emoji, style: const TextStyle(fontSize: 24)),
      const SizedBox(width: 10),
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: const TextStyle(fontSize: 11, color: AppColors.textHint)),
        Text(value, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.navy)),
      ]),
    ]),
  );
}

class _MenuItem extends StatelessWidget {
  final IconData icon; final String label, route; final Color color;
  const _MenuItem({required this.icon, required this.label, required this.route, required this.color});
  @override
  Widget build(BuildContext context) => AnimatedTap(
    onTap: () => Navigator.pushNamed(context, route),
    child: Container(
      margin: const EdgeInsets.only(bottom: 10), padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), boxShadow: AppColors.cardShadow),
      child: Row(children: [
        Container(width: 40, height: 40,
          decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)),
          child: Icon(icon, color: color, size: 20)),
        const SizedBox(width: 14),
        Expanded(child: Text(label, style: const TextStyle(color: AppColors.textPrimary, fontSize: 14, fontWeight: FontWeight.w500))),
        const Icon(Icons.chevron_right_rounded, color: AppColors.textHint, size: 20),
      ])));
}
