import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';

import '../utils/app_colors.dart';
import '../widgets/custom_app_bar.dart';
import '../widgets/fin_button.dart';
import '../widgets/fin_card.dart';

class BudgetDetailsScreen extends StatefulWidget {
  final String category;
  final double limit;
  final double spent;

  const BudgetDetailsScreen({
    super.key,
    required this.category,
    required this.limit,
    required this.spent,
  });

  @override
  State<BudgetDetailsScreen> createState() =>
      _BudgetDetailsScreenState();
}

class _BudgetDetailsScreenState
    extends State<BudgetDetailsScreen> {
  late TextEditingController _limitController;

  @override
  void initState() {
    super.initState();
    _limitController = TextEditingController(
        text: widget.limit.toStringAsFixed(0));
  }

  @override
  void dispose() {
    _limitController.dispose();
    super.dispose();
  }

  Stream<QuerySnapshot> _txStream() {
    final user = FirebaseAuth.instance.currentUser;
    return FirebaseFirestore.instance
        .collection('users')
        .doc(user!.uid)
        .collection('transactions')
        .where('category', isEqualTo: widget.category)
        .snapshots();
  }

  Future<void> _updateBudget() async {
    final newLimit = double.tryParse(_limitController.text);
    if (newLimit == null || newLimit <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a valid amount')),
      );
      return;
    }
    try {
      final user = FirebaseAuth.instance.currentUser;
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user!.uid)
          .collection('budgets')
          .doc(widget.category)
          .update({
        'limit'    : newLimit,
        'updatedAt': Timestamp.now(),
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content         : Text('Budget updated ✓'),
          backgroundColor : Colors.green,
        ),
      );
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    }
  }

  Future<void> _deleteBudget() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title  : const Text('Delete Budget'),
        content: Text(
            'Remove budget for ${widget.category}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete',
                style:
                    TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    try {
      final user = FirebaseAuth.instance.currentUser;
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user!.uid)
          .collection('budgets')
          .doc(widget.category)
          .delete();
      if (!mounted) return;
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Error: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final fmt = NumberFormat.currency(
        locale: 'en_IN', symbol: '₹', decimalDigits: 0);
    final dateFmt = DateFormat('d MMM · hh:mm a');

    final remaining =
        (widget.limit - widget.spent).clamp(0.0, double.infinity);
    final progress = widget.limit > 0
        ? (widget.spent / widget.limit).clamp(0.0, 1.0)
        : 0.0;
    final isOver = widget.spent > widget.limit;

    final barColor = isOver
        ? AppColors.error
        : progress > 0.75
            ? AppColors.warning
            : AppColors.accent;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: CustomAppBar(
        title   : widget.category,
        showBack: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [

            // ── Summary card ──────────────────────────────────────────
            FinCard(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment:
                        MainAxisAlignment.spaceBetween,
                    children: [
                      _StatCol(
                        label: 'Spent',
                        value: fmt.format(widget.spent),
                        color: AppColors.expense,
                      ),
                      _StatCol(
                        label: 'Budget',
                        value: fmt.format(widget.limit),
                        color: AppColors.textPrimary,
                      ),
                      _StatCol(
                        label: 'Remaining',
                        value: fmt.format(remaining),
                        color: isOver
                            ? AppColors.error
                            : AppColors.income,
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 8,
                      backgroundColor: AppColors.divider,
                      valueColor:
                          AlwaysStoppedAnimation(barColor),
                    ),
                  ),
                  if (isOver) ...[
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment:
                          MainAxisAlignment.center,
                      children: [
                        const Icon(
                            Icons.warning_amber_rounded,
                            color: AppColors.error,
                            size: 14),
                        const SizedBox(width: 4),
                        Text(
                          'Over budget by ${fmt.format(widget.spent - widget.limit)}',
                          style: const TextStyle(
                            color    : AppColors.error,
                            fontSize : 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),

            const SizedBox(height: 24),

            // ── Transactions ──────────────────────────────────────────
            const Text(
              'Transactions',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize  : 16,
                color     : AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 12),

            StreamBuilder<QuerySnapshot>(
              stream: _txStream(),
              builder: (context, snap) {
                if (!snap.hasData) {
                  return const Center(
                    child: CircularProgressIndicator(
                        color: AppColors.accent),
                  );
                }

                final docs = snap.data!.docs.toList()
                  ..sort((a, b) {
                    final aD =
                        (a['date'] as Timestamp).toDate();
                    final bD =
                        (b['date'] as Timestamp).toDate();
                    return bD.compareTo(aD);
                  });

                if (docs.isEmpty) {
                  return const Text(
                    'No transactions in this category yet.',
                    style: TextStyle(color: AppColors.textHint),
                  );
                }

                return Column(
                  children: docs.map((doc) {
                    final data =
                        doc.data() as Map<String, dynamic>;
                    final amount =
                        (data['amount'] as num?)
                                ?.toDouble() ??
                            0;
                    final title =
                        (data['title'] ?? 'Transaction')
                            .toString();
                    final date =
                        data['date'] is Timestamp
                            ? (data['date'] as Timestamp)
                                .toDate()
                            : DateTime.now();

                    return FinCard(
                      margin : const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 12),
                      child: Row(
                        children: [
                          Container(
                            width : 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: AppColors.expense
                                  .withValues(alpha: 0.1),
                              borderRadius:
                                  BorderRadius.circular(10),
                            ),
                            child: const Icon(
                              Icons.arrow_upward_rounded,
                              color: AppColors.expense,
                              size: 18,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment:
                                  CrossAxisAlignment.start,
                              children: [
                                Text(
                                  title,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize  : 14,
                                    color     : AppColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  dateFmt.format(date),
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color   : AppColors.textHint,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            fmt.format(amount),
                            style: const TextStyle(
                              color     : AppColors.expense,
                              fontWeight: FontWeight.bold,
                              fontSize  : 14,
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                );
              },
            ),

            const SizedBox(height: 28),

            // ── Edit budget ───────────────────────────────────────────
            const Text(
              'Edit Budget',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize  : 16,
                color     : AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 12),

            TextField(
              controller  : _limitController,
              keyboardType: const TextInputType.numberWithOptions(
                  decimal: true),
              decoration: InputDecoration(
                hintText      : 'New budget amount',
                prefixText    : '₹ ',
                filled        : true,
                fillColor     : AppColors.inputFill,
                border        : OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide  : BorderSide.none,
                ),
              ),
              style: const TextStyle(
                fontSize  : 18,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 16),

            SizedBox(
              width: double.infinity,
              child: FinButton(
                label    : 'Update Budget',
                onPressed: _updateBudget,
              ),
            ),

            const SizedBox(height: 10),

            SizedBox(
              width: double.infinity,
              child: FinButton(
                label    : 'Delete Budget',
                outlined : true,
                onPressed: _deleteBudget,
              ),
            ),

            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}

class _StatCol extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _StatCol({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize  : 16,
            fontWeight: FontWeight.bold,
            color     : color,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            color   : AppColors.textHint,
          ),
        ),
      ],
    );
  }
}
