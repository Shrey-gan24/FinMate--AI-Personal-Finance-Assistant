import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../utils/app_colors.dart';
import '../utils/app_theme.dart';

class TransactionsScreen extends StatefulWidget {
  const TransactionsScreen({super.key});

  @override
  State<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends State<TransactionsScreen>
    with SingleTickerProviderStateMixin {
  String _filter = 'All';
  late final AnimationController _headerCtrl;

  final _fmt =
      NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);

  final List<String> _filters = ['All', 'Income', 'Expense', 'Transfer'];

  @override
  void initState() {
    super.initState();
    _headerCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    )..forward();
  }

  @override
  void dispose() {
    _headerCtrl.dispose();
    super.dispose();
  }

  Stream<QuerySnapshot> _getTransactions() {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    return FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('transactions')
        .orderBy('date', descending: true)
        .snapshots();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          // ── Gradient Header ──
          FadeTransition(
            opacity: _headerCtrl,
            child: Container(
              decoration: const BoxDecoration(
                gradient: AppColors.navyGradient,
                borderRadius:
                    BorderRadius.vertical(bottom: Radius.circular(28)),
              ),
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Title row
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Transactions',
                            style: TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                              letterSpacing: -0.5,
                            ),
                          ),
                          // Filter dropdown
                          PopupMenuButton<String>(
                            onSelected: (v) => setState(() => _filter = v),
                            color: Colors.white,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14)),
                            icon: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(
                                Icons.tune_rounded,
                                color: Colors.white,
                                size: 18,
                              ),
                            ),
                            itemBuilder: (_) => _filters
                                .map((f) => PopupMenuItem(
                                      value: f,
                                      child: Row(
                                        children: [
                                          Icon(
                                            _filterIcon(f),
                                            size: 16,
                                            color: _filterColor(f),
                                          ),
                                          const SizedBox(width: 8),
                                          Text(f,
                                              style: const TextStyle(
                                                  color:
                                                      AppColors.textPrimary)),
                                        ],
                                      ),
                                    ))
                                .toList(),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),

                      // Filter chips row
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: _filters.map((f) {
                            final selected = _filter == f;
                            return GestureDetector(
                              onTap: () => setState(() => _filter = f),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                margin: const EdgeInsets.only(right: 8),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 7),
                                decoration: BoxDecoration(
                                  color: selected
                                      ? AppColors.accent
                                      : Colors.white.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: selected
                                        ? AppColors.accent
                                        : Colors.white.withValues(alpha: 0.2),
                                  ),
                                ),
                                child: Text(
                                  f,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: selected
                                        ? Colors.white
                                        : Colors.white
                                            .withValues(alpha: 0.8),
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // ── Transaction List ──
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: _getTransactions(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(
                    child: CircularProgressIndicator(
                        color: AppColors.accent),
                  );
                }

                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return _EmptyState();
                }

                final docs = snapshot.data!.docs;
                final transactions = docs.map((doc) {
                  final d = doc.data() as Map<String, dynamic>;
                  return _Tx(
                    title: d['title']?.toString() ?? 'Transaction',
                    category: d['category']?.toString() ?? 'Other',
                    amount: (d['amount'] as num?)?.toDouble() ?? 0,
                    type: d['type']?.toString() ?? 'expense',
                    fromAccount: d['fromAccount']?.toString(),
                    toAccount: d['toAccount']?.toString(),
                    date: ((d['date'] as Timestamp?) ?? Timestamp.now())
                        .toDate(),
                  );
                }).toList();

                // Apply filter
                final filtered = _filter == 'All'
                    ? transactions
                    : transactions.where((t) {
                        switch (_filter) {
                          case 'Income':
                            return t.type == 'income' ||
                                t.type == 'transfer_in';
                          case 'Expense':
                            return t.type == 'expense' ||
                                t.type == 'transfer_out';
                          case 'Transfer':
                            return t.type == 'transfer_in' ||
                                t.type == 'transfer_out';
                          default:
                            return true;
                        }
                      }).toList();

                if (filtered.isEmpty) {
                  return _EmptyState(filter: _filter);
                }

                // Group by date
                final grouped = <String, List<_Tx>>{};
                for (final t in filtered) {
                  final key = _dateLabel(t.date);
                  grouped.putIfAbsent(key, () => []).add(t);
                }

                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 80),
                  physics: const BouncingScrollPhysics(),
                  itemCount: grouped.length,
                  itemBuilder: (context, index) {
                    final dateKey = grouped.keys.elementAt(index);
                    final items = grouped[dateKey]!;

                    return FadeSlideIn(
                      delay: Duration(milliseconds: index * 50),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
                            child: Row(
                              children: [
                                Text(
                                  dateKey,
                                  style: const TextStyle(
                                    color: AppColors.textHint,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: 0.3,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Container(
                                    height: 1,
                                    color: AppColors.divider,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          ...items.asMap().entries.map((entry) =>
                              _TxTile(
                                tx: entry.value,
                                fmt: _fmt,
                                delay: Duration(
                                    milliseconds: entry.key * 40),
                              )),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  String _dateLabel(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final d = DateTime(date.year, date.month, date.day);
    if (d == today) return 'TODAY';
    if (d == yesterday) return 'YESTERDAY';
    return DateFormat('dd MMM yyyy').format(date).toUpperCase();
  }

  IconData _filterIcon(String f) {
    switch (f) {
      case 'Income':   return Icons.arrow_downward_rounded;
      case 'Expense':  return Icons.arrow_upward_rounded;
      case 'Transfer': return Icons.swap_horiz_rounded;
      default:         return Icons.list_rounded;
    }
  }

  Color _filterColor(String f) {
    switch (f) {
      case 'Income':   return AppColors.income;
      case 'Expense':  return AppColors.expense;
      case 'Transfer': return AppColors.accent;
      default:         return AppColors.navy;
    }
  }
}

// ── Transaction tile ──────────────────────────────────────────────────────
class _TxTile extends StatelessWidget {
  final _Tx tx;
  final NumberFormat fmt;
  final Duration delay;

  const _TxTile({required this.tx, required this.fmt, required this.delay});

  @override
  Widget build(BuildContext context) {
    final isIncome   = tx.type == 'income' || tx.type == 'transfer_in';
    final isTransfer = tx.type == 'transfer_in' || tx.type == 'transfer_out';

    final Color color;
    final IconData icon;
    final String subtitle;
    final String sign;

    if (isTransfer) {
      color    = tx.type == 'transfer_in' ? AppColors.income : AppColors.expense;
      icon     = Icons.swap_horiz_rounded;
      sign     = tx.type == 'transfer_in' ? '+' : '-';
      subtitle = tx.type == 'transfer_in'
          ? '↙ From ${tx.fromAccount ?? ''}'
          : '↗ To ${tx.toAccount ?? ''}';
    } else if (isIncome) {
      color    = AppColors.income;
      icon     = Icons.arrow_downward_rounded;
      sign     = '+';
      subtitle = tx.category;
    } else {
      color    = AppColors.expense;
      icon     = Icons.arrow_upward_rounded;
      sign     = '-';
      subtitle = tx.category;
    }

    final emoji = _categoryEmoji(tx.category);

    return FadeSlideIn(
      delay: delay,
      child: AnimatedTap(
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: AppColors.cardShadow,
          ),
          child: Row(
            children: [
              // Category bubble
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                alignment: Alignment.center,
                child: isTransfer
                    ? Icon(icon, color: color, size: 22)
                    : Text(emoji, style: const TextStyle(fontSize: 20)),
              ),

              const SizedBox(width: 12),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tx.title,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textHint,
                      ),
                    ),
                  ],
                ),
              ),

              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '$sign${fmt.format(tx.amount)}',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: color,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    DateFormat('hh:mm a').format(tx.date),
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textHint,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _categoryEmoji(String cat) {
    const map = {
      'Food':            '🍔',
      'Food & Dining':   '🍔',
      'Transport':       '🚗',
      'Shopping':        '🛍️',
      'Entertainment':   '🎬',
      'Bills':           '💡',
      'Bills & Utilities':'💡',
      'Health':          '🏥',
      'Education':       '📚',
      'Travel':          '✈️',
      'Salary':          '💼',
      'Freelance':       '💻',
      'Business':        '🏢',
      'Investment':      '📈',
      'Other':           '💰',
    };
    return map[cat] ?? '💰';
  }
}

// ── Empty state ───────────────────────────────────────────────────────────
class _EmptyState extends StatelessWidget {
  final String? filter;
  const _EmptyState({this.filter});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: FadeSlideIn(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: AppColors.inputFill,
                borderRadius: BorderRadius.circular(24),
              ),
              alignment: Alignment.center,
              child: const Text('📭', style: TextStyle(fontSize: 36)),
            ),
            const SizedBox(height: 16),
            Text(
              filter != null && filter != 'All'
                  ? 'No $filter transactions yet'
                  : 'No transactions yet',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Tap + to add your first transaction',
              style: TextStyle(
                fontSize: 13,
                color: AppColors.textHint,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Data model ────────────────────────────────────────────────────────────
class _Tx {
  final String title, category, type;
  final double amount;
  final String? fromAccount, toAccount;
  final DateTime date;

  _Tx({
    required this.title,
    required this.category,
    required this.amount,
    required this.type,
    required this.fromAccount,
    required this.toAccount,
    required this.date,
  });
}
