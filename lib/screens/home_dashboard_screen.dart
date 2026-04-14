import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../utils/app_colors.dart';
import '../utils/app_routes.dart';
import '../utils/app_theme.dart';
import '../widgets/section_header.dart';
import '../services/gamification_service.dart';

class HomeDashboardScreen extends StatelessWidget {
  const HomeDashboardScreen({super.key});

  @override
  Widget build(BuildContext context) => const _HomeDashboardView();
}

class _HomeDashboardView extends StatefulWidget {
  const _HomeDashboardView();

  @override
  State<_HomeDashboardView> createState() => _HomeDashboardViewState();
}

class _HomeDashboardViewState extends State<_HomeDashboardView> {
  bool _popupShown = false; // show overspend popup once per session

  Stream<DocumentSnapshot> _userStream() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return const Stream.empty();
    return FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .snapshots();
  }

  Stream<QuerySnapshot> _txStream() {
    final user = FirebaseAuth.instance.currentUser;
    return FirebaseFirestore.instance
        .collection('users')
        .doc(user!.uid)
        .collection('transactions')
        .orderBy('date', descending: true)
        .snapshots();
  }

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 12) return 'Morning';
    if (h < 17) return 'Afternoon';
    return 'Evening';
  }

  void _maybeShowOverspendPopup(BuildContext context, double income, double expense) {
    if (_popupShown) return;
    if (income <= 0 || expense <= income) return;
    _popupShown = true;

    // Delay slightly so screen finishes building
    Future.delayed(const Duration(milliseconds: 600), () {
      if (!mounted) return;
      showDialog(
        context: context,
        builder: (_) => Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 70, height: 70,
                  decoration: BoxDecoration(
                    color: AppColors.error.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: const Center(
                    child: Text('⚠️', style: TextStyle(fontSize: 32)),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Overspending Alert!',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary),
                ),
                const SizedBox(height: 10),
                Text(
                  'Your expenses this month (${NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0).format(expense)}) '
                  'have exceeded your income (${NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0).format(income)}).',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 14, color: AppColors.textSecondary, height: 1.5),
                ),
                const SizedBox(height: 8),
                Text(
                  'You are over by ${NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0).format(expense - income)}',
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.error),
                ),
                const SizedBox(height: 20),
                // Tip
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.inputFill,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Text(
                    '💡 Tip: Review your Budget screen to see which categories are over limit.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: AnimatedTap(
                        onTap: () => Navigator.pop(context),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          decoration: BoxDecoration(
                            color: AppColors.inputFill,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Center(
                            child: Text('Dismiss',
                                style: TextStyle(fontWeight: FontWeight.w600,
                                    color: AppColors.textSecondary)),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: AnimatedTap(
                        onTap: () {
                          Navigator.pop(context);
                          Navigator.pushNamed(context, AppRoutes.budget);
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          decoration: BoxDecoration(
                            gradient: AppColors.navyGradient,
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: AppColors.navyShadow,
                          ),
                          child: const Center(
                            child: Text('View Budget',
                                style: TextStyle(fontWeight: FontWeight.w700,
                                    color: Colors.white)),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final fmt        = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);
    final now        = DateTime.now();
    final monthStart = DateTime(now.year, now.month, 1);

    return StreamBuilder<DocumentSnapshot>(
      stream: _userStream(),
      builder: (context, userSnap) {
        final userData   = userSnap.data?.data() as Map<String, dynamic>? ?? {};
        final storedName = (userData['name'] as String?)?.trim() ?? '';
        final email      = FirebaseAuth.instance.currentUser?.email ?? '';
        final userName   = storedName.isNotEmpty ? storedName : email.split('@').first;

        return Scaffold(
          backgroundColor: AppColors.background,
          body: StreamBuilder<QuerySnapshot>(
            stream: _txStream(),
            builder: (context, snap) {
              double income  = 0;
              double expense = 0;
              List   allDocs = [];

              if (snap.hasData) {
                allDocs = snap.data!.docs;
                for (final doc in allDocs) {
                  final data = doc.data() as Map<String, dynamic>;
                  final amt  = (data['amount'] as num?)?.toDouble() ?? 0;
                  final type = (data['type'] ?? 'expense').toString();
                  final date = data['date'] is Timestamp
                      ? (data['date'] as Timestamp).toDate()
                      : DateTime.now();
                  if (date.isBefore(monthStart)) continue;
                  if (type == 'income') income  += amt;
                  if (type == 'expense') expense += amt;
                }

                // Check overspend popup once data is loaded
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  _maybeShowOverspendPopup(context, income, expense);
                });
              }

              final balance = income - expense;

              return CustomScrollView(
                physics: const BouncingScrollPhysics(),
                slivers: [

                  // ── Gradient Header ──
                  SliverToBoxAdapter(
                    child: Container(
                      decoration: const BoxDecoration(
                        gradient: AppColors.navyGradient,
                        borderRadius: BorderRadius.vertical(bottom: Radius.circular(36)),
                      ),
                      child: SafeArea(
                        bottom: false,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(22, 16, 22, 32),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [

                              // ── Greeting row with FinCoins ──
                              FadeSlideIn(
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text('Good ${_greeting()} 👋',
                                            style: const TextStyle(fontSize: 13, color: Colors.white60)),
                                        const SizedBox(height: 3),
                                        Text(
                                          userName.isEmpty ? 'FinMate' : userName,
                                          style: const TextStyle(fontSize: 24,
                                              fontWeight: FontWeight.w700, color: Colors.white,
                                              letterSpacing: -0.3),
                                        ),
                                      ],
                                    ),

                                    // Right side: FinCoins + Bell
                                    Row(
                                      children: [
                                        // FinCoins badge (live from Firestore)
                                        StreamBuilder<int>(
                                          stream: GamificationService.coinsStream(),
                                          builder: (context, coinSnap) {
                                            final coins = coinSnap.data ?? 0;
                                            return AnimatedTap(
                                              onTap: () => Navigator.pushNamed(
                                                  context, AppRoutes.profileRewards),
                                              child: Container(
                                                padding: const EdgeInsets.symmetric(
                                                    horizontal: 10, vertical: 8),
                                                decoration: BoxDecoration(
                                                  color: Colors.white.withValues(alpha: 0.12),
                                                  borderRadius: BorderRadius.circular(12),
                                                  border: Border.all(
                                                      color: Colors.white.withValues(alpha: 0.2)),
                                                ),
                                                child: Row(
                                                  mainAxisSize: MainAxisSize.min,
                                                  children: [
                                                    const Text('🏆', style: TextStyle(fontSize: 14)),
                                                    const SizedBox(width: 4),
                                                    Text(
                                                      '$coins',
                                                      style: const TextStyle(
                                                          color: Colors.white,
                                                          fontWeight: FontWeight.w700,
                                                          fontSize: 13),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            );
                                          },
                                        ),
                                        const SizedBox(width: 8),
                                        // Bell
                                        AnimatedTap(
                                          onTap: () => Navigator.pushNamed(
                                              context, AppRoutes.reminders),
                                          child: Container(
                                            width: 44, height: 44,
                                            decoration: BoxDecoration(
                                              color: Colors.white.withValues(alpha: 0.12),
                                              borderRadius: BorderRadius.circular(14),
                                              border: Border.all(
                                                  color: Colors.white.withValues(alpha: 0.15)),
                                            ),
                                            child: const Icon(Icons.notifications_outlined,
                                                color: Colors.white, size: 22),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),

                              const SizedBox(height: 28),

                              // Balance card
                              FadeSlideIn(
                                delay: const Duration(milliseconds: 100),
                                child: Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(20),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.08),
                                    borderRadius: BorderRadius.circular(24),
                                    border: Border.all(
                                        color: Colors.white.withValues(alpha: 0.12)),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Text(DateFormat('MMMM yyyy').format(now),
                                              style: const TextStyle(color: Colors.white38,
                                                  fontSize: 12, letterSpacing: 0.5)),
                                          const Spacer(),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 10, vertical: 4),
                                            decoration: BoxDecoration(
                                              color: AppColors.accent.withValues(alpha: 0.2),
                                              borderRadius: BorderRadius.circular(8),
                                            ),
                                            child: const Text('This Month',
                                                style: TextStyle(color: AppColors.accentLight,
                                                    fontSize: 11, fontWeight: FontWeight.w500)),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      const Text('Balance',
                                          style: TextStyle(color: Colors.white60, fontSize: 13)),
                                      const SizedBox(height: 4),
                                      AnimatedCounter(
                                        value: balance,
                                        style: TextStyle(
                                          fontSize: 36,
                                          fontWeight: FontWeight.w800,
                                          color: balance >= 0 ? Colors.white : AppColors.expense,
                                          letterSpacing: -1,
                                        ),
                                      ),
                                      const SizedBox(height: 18),
                                      Row(
                                        children: [
                                          Expanded(child: _StatChip(
                                            label: 'Income', amount: fmt.format(income),
                                            color: AppColors.income, icon: Icons.arrow_downward_rounded,
                                          )),
                                          const SizedBox(width: 10),
                                          Expanded(child: _StatChip(
                                            label: 'Expense', amount: fmt.format(expense),
                                            color: AppColors.expense, icon: Icons.arrow_upward_rounded,
                                          )),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),

                  // ── Body ──
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 24, 16, 100),
                    sliver: SliverList(
                      delegate: SliverChildListDelegate([

                        FadeSlideIn(
                          delay: const Duration(milliseconds: 180),
                          child: const SectionHeader(title: 'Quick Actions'),
                        ),
                        const SizedBox(height: 14),

                        FadeSlideIn(
                          delay: const Duration(milliseconds: 220),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              _QuickAction(icon: Icons.analytics_outlined, label: 'Analytics',
                                  color: const Color(0xFF5BC0BE),
                                  onTap: () => Navigator.pushNamed(context, AppRoutes.analytics)),
                              _QuickAction(icon: Icons.smart_toy_outlined, label: 'AI Assist',
                                  color: const Color(0xFF9C27B0),
                                  onTap: () => Navigator.pushNamed(context, AppRoutes.aiAssistant)),
                              _QuickAction(icon: Icons.account_balance_wallet_outlined, label: 'Accounts',
                                  color: const Color(0xFFFF7043),
                                  onTap: () => Navigator.pushNamed(context, AppRoutes.accounts)),
                              _QuickAction(icon: Icons.groups_outlined, label: 'Groups',
                                  color: const Color(0xFF42A5F5),
                                  onTap: () => Navigator.pushNamed(context, AppRoutes.groups)),
                            ],
                          ),
                        ),

                        const SizedBox(height: 30),

                        FadeSlideIn(
                          delay: const Duration(milliseconds: 280),
                          child: const SectionHeader(title: 'Recent Transactions'),
                        ),
                        const SizedBox(height: 12),

                        if (allDocs.isEmpty)
                          FadeSlideIn(
                            delay: const Duration(milliseconds: 320),
                            child: _EmptyTransactions(),
                          )
                        else
                          ...allDocs.take(5).toList().asMap().entries.map((entry) {
                            final i    = entry.key;
                            final doc  = entry.value;
                            final data = doc.data() as Map<String, dynamic>;
                            final title    = (data['title'] ?? 'Transaction').toString();
                            final category = (data['category'] ?? 'General').toString();
                            final amount   = (data['amount'] as num?)?.toDouble() ?? 0;
                            final isIncome = (data['type'] ?? 'expense') == 'income';
                            final ts       = data['date'] is Timestamp
                                ? (data['date'] as Timestamp).toDate()
                                : DateTime.now();
                            return FadeSlideIn(
                              delay: Duration(milliseconds: 320 + i * 60),
                              child: _TransactionTile(
                                title: title, category: category,
                                amount: amount, isIncome: isIncome, date: ts,
                              ),
                            );
                          }),
                      ]),
                    ),
                  ),
                ],
              );
            },
          ),
        );
      },
    );
  }
}

// ── Widgets ───────────────────────────────────────────────────────────────────

class _StatChip extends StatelessWidget {
  final String label, amount;
  final Color color;
  final IconData icon;
  const _StatChip({required this.label, required this.amount, required this.color, required this.icon});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withValues(alpha: 0.25)),
        ),
        child: Row(
          children: [
            Container(
              width: 26, height: 26,
              decoration: BoxDecoration(color: color.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(8)),
              child: Icon(icon, color: color, size: 14),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.w500)),
                  Text(amount, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13)),
                ],
              ),
            ),
          ],
        ),
      );
}

class _QuickAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  const _QuickAction({required this.icon, required this.label, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) => AnimatedTap(
        onTap: onTap,
        child: Column(
          children: [
            Container(
              width: 60, height: 60,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: color.withValues(alpha: 0.2)),
                boxShadow: [BoxShadow(color: color.withValues(alpha: 0.12), blurRadius: 12, offset: const Offset(0, 4))],
              ),
              child: Icon(icon, color: color, size: 26),
            ),
            const SizedBox(height: 7),
            Text(label, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary, fontWeight: FontWeight.w500)),
          ],
        ),
      );
}

class _TransactionTile extends StatelessWidget {
  final String title, category;
  final double amount;
  final bool isIncome;
  final DateTime date;
  const _TransactionTile({required this.title, required this.category, required this.amount, required this.isIncome, required this.date});

  @override
  Widget build(BuildContext context) {
    final color    = isIncome ? AppColors.income : AppColors.expense;
    final sign     = isIncome ? '+' : '-';
    final catColor = AppColors.categoryColor(category);

    return AnimatedTap(
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), boxShadow: AppColors.cardShadow),
        child: Row(
          children: [
            Container(
              width: 46, height: 46,
              decoration: BoxDecoration(color: catColor.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(14)),
              child: Center(child: Text(_emoji(category), style: const TextStyle(fontSize: 20))),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: AppColors.textPrimary)),
                  const SizedBox(height: 2),
                  Text('$category · ${DateFormat('d MMM').format(date)}',
                      style: const TextStyle(fontSize: 12, color: AppColors.textHint)),
                ],
              ),
            ),
            Text('$sign₹${amount.toStringAsFixed(0)}',
                style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 15)),
          ],
        ),
      ),
    );
  }

  String _emoji(String cat) => const {
    'Food & Dining': '🍕', 'Transport': '🚗', 'Shopping': '🛍️',
    'Entertainment': '🎬', 'Bills': '💡', 'Health': '🏥',
    'Education': '📚', 'Travel': '✈️', 'Salary': '💼', 'Freelance': '💻', 'Other': '📦',
  }[cat] ?? '💰';
}

class _EmptyTransactions extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(32),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), boxShadow: AppColors.cardShadow),
        child: const Column(children: [
          Text('💸', style: TextStyle(fontSize: 40)),
          SizedBox(height: 12),
          Text('No transactions yet', style: TextStyle(fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
          SizedBox(height: 4),
          Text('Tap + to add your first one', style: TextStyle(fontSize: 13, color: AppColors.textHint)),
        ]),
      );
}
