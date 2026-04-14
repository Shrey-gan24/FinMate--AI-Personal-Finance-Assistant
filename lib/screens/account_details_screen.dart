import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';

import '../utils/app_colors.dart';
import '../widgets/fin_card.dart';
import '../widgets/custom_app_bar.dart';

class AccountDetailsScreen extends StatelessWidget {
  final String accountName;

  const AccountDetailsScreen({
    super.key,
    required this.accountName,
  });

  // ── Firestore helpers ─────────────────────────────────────────────────────

  Stream<DocumentSnapshot?> _accountStream() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return const Stream.empty();
    return FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .collection('accounts')
        .snapshots()
        .map((s) {
          // Case-insensitive match — handles "cash" vs "Cash" vs "CASH"
          final matching = s.docs.where((d) {
            final n = (d.data()['name'] ?? '').toString().toLowerCase().trim();
            return n == accountName.toLowerCase().trim();
          });
          return matching.isEmpty ? null : matching.first;
        });
  }

  Stream<QuerySnapshot> _txStream() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return const Stream.empty();
    return FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .collection('transactions')
        .orderBy('date', descending: true)
        .snapshots();
  }

  /// Case-insensitive account name comparison
  bool _matchesAccount(String? stored) {
    if (stored == null) return false;
    return stored.toLowerCase().trim() == accountName.toLowerCase().trim();
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final currFmt =
        NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);
    final dateFmt = DateFormat('d MMM · hh:mm a');

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          // ── Header with back button ───────────────────────────────────────
          StreamBuilder<DocumentSnapshot?>(
            stream: _accountStream(),
            builder: (context, snap) {
              final data =
                  snap.data?.data() as Map<String, dynamic>? ?? {};
              final balance =
                  (data['balance'] as num?)?.toDouble() ?? 0;
              final icon = (data['icon'] ?? '💰').toString();
              final type = (data['type'] ?? '').toString();

              Color accentColor;
              try {
                accentColor =
                    Color(int.parse('0xFF${data['color'] ?? '4CAF50'}'));
              } catch (_) {
                accentColor = AppColors.accent;
              }

              return Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(20, 56, 20, 28),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      AppColors.navy,
                      accentColor.withValues(alpha: 0.75),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ── Back row ────────────────────────────────────────
                    Row(
                      children: [
                        GestureDetector(
                          onTap: () => Navigator.pop(context),
                          child: const Icon(
                            Icons.arrow_back_ios_new_rounded,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          icon,
                          style: const TextStyle(fontSize: 26),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                accountName,
                                style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                              if (type.isNotEmpty)
                                Text(
                                  type,
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 12,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 22),

                    // ── Balance display ─────────────────────────────────
                    const Text(
                      'Current Balance',
                      style: TextStyle(
                        color: Colors.white60,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      currFmt.format(balance),
                      style: const TextStyle(
                        fontSize: 36,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                        letterSpacing: -0.5,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),

          // ── Transactions ──────────────────────────────────────────────────
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: _txStream(),
              builder: (context, snap) {
                if (!snap.hasData) {
                  return const Center(
                    child: CircularProgressIndicator(
                        color: AppColors.accent),
                  );
                }

                // Case-insensitive filter for this account
                final docs = snap.data!.docs.where((d) {
                  final tx = d.data() as Map<String, dynamic>;
                  return _matchesAccount(tx['account']?.toString()) ||
                      _matchesAccount(tx['fromAccount']?.toString()) ||
                      _matchesAccount(tx['toAccount']?.toString());
                }).toList();

                // Totals
                double income  = 0;
                double expense = 0;
                for (final d in docs) {
                  final tx  = d.data() as Map<String, dynamic>;
                  final amt =
                      (tx['amount'] as num?)?.toDouble() ?? 0;
                  final t = (tx['type'] ?? 'expense').toString();
                  if (t == 'income' || t == 'transfer_in') {
                    income += amt;
                  } else {
                    expense += amt;
                  }
                }

                return Column(
                  children: [
                    // ── Summary bar ───────────────────────────────────────
                    Container(
                      color: AppColors.cardBackground,
                      padding: const EdgeInsets.symmetric(
                          vertical: 14, horizontal: 24),
                      child: Row(
                        children: [
                          _SummaryTile(
                            label : 'Income',
                            value : currFmt.format(income),
                            color : AppColors.income,
                            icon  : Icons.arrow_downward_rounded,
                          ),
                          Container(
                              width: 1,
                              height: 36,
                              color: AppColors.divider),
                          _SummaryTile(
                            label : 'Expenses',
                            value : currFmt.format(expense),
                            color : AppColors.expense,
                            icon  : Icons.arrow_upward_rounded,
                          ),
                          Container(
                              width: 1,
                              height: 36,
                              color: AppColors.divider),
                          _SummaryTile(
                            label  : 'Total',
                            value  : docs.length.toString(),
                            color  : AppColors.navy,
                            icon   : Icons.receipt_long_outlined,
                            isMoney: false,
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 4),

                    // ── Transaction list ──────────────────────────────────
                    Expanded(
                      child: docs.isEmpty
                          ? const Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.receipt_long_outlined,
                                      size: 52,
                                      color: AppColors.textHint),
                                  SizedBox(height: 12),
                                  Text(
                                    'No transactions yet',
                                    style: TextStyle(
                                      color: AppColors.textHint,
                                      fontSize: 15,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          : ListView.separated(
                              padding: const EdgeInsets.fromLTRB(
                                  16, 8, 16, 24),
                              itemCount: docs.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 8),
                              itemBuilder: (context, i) {
                                final tx = docs[i].data()
                                    as Map<String, dynamic>;

                                final title =
                                    (tx['title'] ?? 'Transaction')
                                        .toString();
                                final category =
                                    (tx['category'] ?? '').toString();
                                final amount =
                                    (tx['amount'] as num?)
                                            ?.toDouble() ??
                                        0;
                                final type =
                                    (tx['type'] ?? 'expense')
                                        .toString();
                                final fromAcc =
                                    (tx['fromAccount'] ?? '')
                                        .toString();
                                final toAcc =
                                    (tx['toAccount'] ?? '').toString();
                                final note =
                                    (tx['note'] ?? '').toString();
                                final date = tx['date'] is Timestamp
                                    ? (tx['date'] as Timestamp).toDate()
                                    : DateTime.now();

                                final isIncome = type == 'income' ||
                                    type == 'transfer_in';
                                final isTransfer =
                                    type == 'transfer_in' ||
                                        type == 'transfer_out' ||
                                        type == 'transfer';

                                final color = isIncome
                                    ? AppColors.income
                                    : (isTransfer
                                        ? AppColors.accent
                                        : AppColors.expense);

                                final icon = isTransfer
                                    ? Icons.swap_horiz_rounded
                                    : (isIncome
                                        ? Icons.arrow_downward_rounded
                                        : Icons.arrow_upward_rounded);

                                // ── Subtitle logic ────────────────────
                                String subtitle;
                                if (isTransfer) {
                                  if (fromAcc.isNotEmpty &&
                                      toAcc.isNotEmpty) {
                                    subtitle =
                                        '$fromAcc → $toAcc';
                                  } else if (fromAcc.isNotEmpty) {
                                    subtitle = 'From $fromAcc';
                                  } else if (toAcc.isNotEmpty) {
                                    subtitle = 'To $toAcc';
                                  } else {
                                    subtitle = 'Transfer';
                                  }
                                } else if (note == 'Receipt Scan') {
                                  subtitle = '📷 Receipt · $category';
                                } else if (note.isNotEmpty) {
                                  subtitle = note;
                                } else {
                                  subtitle = category;
                                }

                                return FinCard(
                                  margin: EdgeInsets.zero,
                                  padding:
                                      const EdgeInsets.symmetric(
                                          horizontal: 16,
                                          vertical: 14),
                                  child: Row(
                                    children: [
                                      // Icon bubble
                                      Container(
                                        width: 44,
                                        height: 44,
                                        decoration: BoxDecoration(
                                          color: color.withValues(
                                              alpha: 0.12),
                                          borderRadius:
                                              BorderRadius.circular(
                                                  12),
                                        ),
                                        child: Icon(icon,
                                            color: color,
                                            size: 20),
                                      ),
                                      const SizedBox(width: 12),

                                      // Title + subtitle + date
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment
                                                  .start,
                                          children: [
                                            Text(
                                              title,
                                              style:
                                                  const TextStyle(
                                                fontWeight:
                                                    FontWeight.w600,
                                                fontSize: 14,
                                                color: AppColors
                                                    .textPrimary,
                                              ),
                                            ),
                                            const SizedBox(height: 3),
                                            Text(
                                              subtitle,
                                              style:
                                                  const TextStyle(
                                                fontSize: 12,
                                                color:
                                                    AppColors.textHint,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              dateFmt.format(date),
                                              style:
                                                  const TextStyle(
                                                fontSize: 11,
                                                color:
                                                    AppColors.textHint,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),

                                      // Amount
                                      Text(
                                        '${isIncome ? '+' : '-'}${currFmt.format(amount)}',
                                        style: TextStyle(
                                          color: color,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 15,
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Summary tile widget
// ─────────────────────────────────────────────────────────────────────────────

class _SummaryTile extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  final IconData icon;
  final bool isMoney;

  const _SummaryTile({
    required this.label,
    required this.value,
    required this.color,
    required this.icon,
    this.isMoney = true,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.bold,
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(
              color: AppColors.textHint,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}
