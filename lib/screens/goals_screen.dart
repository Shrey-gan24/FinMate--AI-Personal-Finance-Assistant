import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';

import '../utils/app_colors.dart';
import '../utils/app_theme.dart';
import '../utils/income_helper.dart';
import '../widgets/fin_card.dart';
import '../widgets/fin_button.dart';
import '../widgets/custom_app_bar.dart';
import 'add_goal_screen.dart';

class GoalsScreen extends StatefulWidget {
  const GoalsScreen({super.key});

  @override
  State<GoalsScreen> createState() => _GoalsScreenState();
}

class _GoalsScreenState extends State<GoalsScreen> {

  Stream<QuerySnapshot> _goalsStream() {
    final user = FirebaseAuth.instance.currentUser;
    return FirebaseFirestore.instance
        .collection('users').doc(user!.uid).collection('goals')
        .orderBy('createdAt', descending: false).snapshots();
  }

  Future<double> _fetchMonthlySavings() async {
  final user = FirebaseAuth.instance.currentUser;
  if (user == null) return 0;
  try {
    final now        = DateTime.now();
    final monthStart = DateTime(now.year, now.month, 1);
    final monthEnd   = DateTime(now.year, now.month + 1, 1);
    final userRef    = FirebaseFirestore.instance.collection('users').doc(user.uid);

    // Step 1 — get actual income this month
    double income = 0;
    final txSnap = await userRef.collection('transactions').get();
    for (final doc in txSnap.docs) {
      final data = doc.data();
      if ((data['type'] ?? '') != 'income') continue;
      final date = data['date'] is Timestamp
          ? (data['date'] as Timestamp).toDate() : DateTime.now();
      if (date.isBefore(monthStart)) continue;
      income += (data['amount'] as num?)?.toDouble() ?? 0;
    }
    // Fallback to onboarding income if no transactions
    if (income == 0) income = await IncomeHelper.getMonthlyIncome();
    if (income == 0) return 0;

    // Step 2 — same deductions as budget screen
    final savingsTarget = income * 0.20;
    final goalContribs  = await IncomeHelper.getTotalGoalContributions();

    // Step 3 — upcoming bills this month
    double upcomingBills = 0;
    try {
      final remSnap = await userRef.collection('reminders').get();
      for (final doc in remSnap.docs) {
        final data    = doc.data();
        final dueDate = (data['dueDate'] as Timestamp?)?.toDate();
        if (dueDate == null) continue;
        if (data['paid'] == true) continue;
        if (!dueDate.isBefore(now) && dueDate.isBefore(monthEnd)) {
          upcomingBills += (data['amount'] as num?)?.toDouble() ?? 0;
        }
      }
    } catch (_) {}

    // Step 4 — Real Spendable (matches budget screen exactly)
    final spendable = (income - savingsTarget - goalContribs - upcomingBills)
        .clamp(0, double.infinity)
        .toDouble();
    return spendable;
  } catch (_) { return 0; }
  }

  Future<void> _deleteGoal(String docId, String name) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Delete Goal'),
        content: Text('Delete "$name"?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete', style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    final user = FirebaseAuth.instance.currentUser;
    await FirebaseFirestore.instance
        .collection('users').doc(user!.uid).collection('goals').doc(docId).delete();
  }

  static IconData _goalIcon(String name) {
    final n = name.toLowerCase();
    if (n.contains('phone') || n.contains('mobile') || n.contains('laptop') || n.contains('computer'))
      return Icons.phone_android_rounded;
    if (n.contains('car') || n.contains('bike') || n.contains('vehicle'))
      return Icons.directions_car_rounded;
    if (n.contains('house') || n.contains('home') || n.contains('flat'))
      return Icons.home_rounded;
    if (n.contains('travel') || n.contains('trip') || n.contains('vacation'))
      return Icons.flight_rounded;
    if (n.contains('education') || n.contains('course') || n.contains('college'))
      return Icons.school_rounded;
    if (n.contains('wedding') || n.contains('marriage'))
      return Icons.favorite_rounded;
    if (n.contains('emergency') || n.contains('medical'))
      return Icons.health_and_safety_rounded;
    return Icons.savings_rounded;
  }

  static const List<Color> _goalColors = [
    Color(0xFF5BC0BE), Color(0xFFFF7043), Color(0xFF9C27B0),
    Color(0xFF4CAF50), Color(0xFFFFB74D), Color(0xFF42A5F5),
  ];

  void _navigateToAdd() {
    Navigator.push(context, MaterialPageRoute(builder: (_) => const AddGoalScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final fmt = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: const CustomAppBar(title: 'My Goals', showBack: true),

      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'goals_fab',
        backgroundColor: AppColors.navy,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Add Goal'),
        onPressed: _navigateToAdd,
      ),

      body: StreamBuilder<QuerySnapshot>(
        stream: _goalsStream(),
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator(color: AppColors.accent));
          }

          final docs = snap.data?.docs ?? [];
          final double totalMonthlyContrib = docs.fold(0.0, (sum, doc) {
            final data   = doc.data() as Map<String, dynamic>;
            final target = (data['targetAmount'] as num?)?.toDouble() ?? 0;
            final saved  = (data['savedAmount']  as num?)?.toDouble() ?? 0;
            if (saved >= target) return sum;
            return sum + ((data['monthlyContribution'] as num?)?.toDouble() ?? 0);
          });

          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [

                // ── Summary banner ────────────────────────────────
                if (docs.isNotEmpty)
                  FutureBuilder<double>(
                    future: _fetchMonthlySavings(),
                    builder: (context, savSnap) {
                      final savings   = savSnap.data ?? 0;
                      final canAfford = savings >= totalMonthlyContrib;
                      return FadeSlideIn(
                        child: Container(
                          width  : double.infinity,
                          padding: const EdgeInsets.all(18),
                          margin : const EdgeInsets.only(bottom: 20),
                          decoration: BoxDecoration(
                            gradient: AppColors.navyGradient,
                            borderRadius: BorderRadius.circular(20),
                            boxShadow: AppColors.navyShadow,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Goals Overview',
                                  style: TextStyle(color: Colors.white60, fontSize: 12,
                                      fontWeight: FontWeight.w500)),
                              const SizedBox(height: 14),
                              Row(
                                children: [
                                  Expanded(child: _GoalStat(label: 'Active Goals',
                                      value: '${docs.length}', color: Colors.white)),
                                  Expanded(child: _GoalStat(label: 'Monthly Needed',
                                      value: fmt.format(totalMonthlyContrib), color: Colors.white)),
                                  Expanded(child: _GoalStat(label: 'Real Spendable',
                                      value: fmt.format(savings),
                                      color: canAfford ? AppColors.income : AppColors.error)),
                                ],
                              ),
                              if (!canAfford && totalMonthlyContrib > 0) ...[
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    const Icon(Icons.warning_amber_rounded,
                                        color: AppColors.warning, size: 14),
                                    const SizedBox(width: 6),
                                    Flexible(
                                      child: Text(
                                        'Need ${fmt.format(totalMonthlyContrib - savings)} more this month',
                                        style: const TextStyle(color: Colors.white60, fontSize: 11),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    },
                  ),

                // ── Goal cards ────────────────────────────────────
                if (docs.isEmpty)
                  _EmptyGoals(onAdd: _navigateToAdd)
                else
                  ...docs.asMap().entries.map((entry) {
                    final index = entry.key;
                    final doc   = entry.value;
                    final data  = doc.data() as Map<String, dynamic>;

                    final name     = (data['name'] ?? 'Goal').toString();
                    final target   = (data['targetAmount'] as num?)?.toDouble() ?? 0;
                    final saved    = (data['savedAmount']  as num?)?.toDouble() ?? 0;
                    final monthly  = (data['monthlyContribution'] as num?)?.toDouble() ?? 0;
                    final deadline = data['deadline'] is Timestamp
                        ? (data['deadline'] as Timestamp).toDate() : null;

                    final progress   = target > 0 ? (saved / target).clamp(0.0, 1.0) : 0.0;
                    final remaining  = (target - saved).clamp(0, double.infinity);
                    final isComplete = saved >= target;

                    int? monthsLeft;
                    if (deadline != null) {
                      final diff = deadline.difference(DateTime.now());
                      monthsLeft = (diff.inDays / 30).ceil();
                      if (monthsLeft < 0) monthsLeft = 0;
                    }

                    final color = _goalColors[index % _goalColors.length];

                    return FadeSlideIn(
                      delay: Duration(milliseconds: 60 * index),
                      child: AnimatedTap(
                        child: FinCard(
                          margin : const EdgeInsets.only(bottom: 14),
                          padding: const EdgeInsets.all(18),
                          child  : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 48, height: 48,
                                    decoration: BoxDecoration(
                                      color: color.withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    child: Icon(_goalIcon(name), color: color, size: 24),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(name,
                                            style: const TextStyle(fontSize: 16,
                                                fontWeight: FontWeight.w700,
                                                color: AppColors.textPrimary)),
                                        if (deadline != null)
                                          Text(
                                            'By ${DateFormat('MMM yyyy').format(deadline)}'
                                            '${monthsLeft != null && monthsLeft > 0 ? '  •  $monthsLeft mo left' : ''}',
                                            style: const TextStyle(fontSize: 12,
                                                color: AppColors.textHint),
                                          ),
                                      ],
                                    ),
                                  ),
                                  if (isComplete)
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: AppColors.income.withValues(alpha: 0.12),
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                      child: const Text('✅ Done',
                                          style: TextStyle(color: AppColors.income,
                                              fontSize: 11, fontWeight: FontWeight.w600)),
                                    )
                                  else
                                    GestureDetector(
                                      onTap: () => _deleteGoal(doc.id, name),
                                      child: const Icon(Icons.delete_outline,
                                          color: AppColors.textHint, size: 20),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text('Saved', style: TextStyle(fontSize: 11, color: AppColors.textHint)),
                                      Text(fmt.format(saved),
                                          style: TextStyle(fontSize: 18,
                                              fontWeight: FontWeight.bold, color: color)),
                                    ],
                                  ),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      const Text('Target', style: TextStyle(fontSize: 11, color: AppColors.textHint)),
                                      Text(fmt.format(target),
                                          style: const TextStyle(fontSize: 18,
                                              fontWeight: FontWeight.bold,
                                              color: AppColors.textPrimary)),
                                    ],
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              AnimatedProgressBar(
                                percent: progress,
                                color: isComplete ? AppColors.income : color,
                                height: 8,
                              ),
                              const SizedBox(height: 8),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text('${(progress * 100).toStringAsFixed(0)}% complete',
                                      style: TextStyle(fontSize: 12, color: color,
                                          fontWeight: FontWeight.w600)),
                                  if (!isComplete)
                                    Text('${fmt.format(remaining)} to go',
                                        style: const TextStyle(fontSize: 12, color: AppColors.textHint)),
                                ],
                              ),
                              if (monthly > 0 && !isComplete) ...[
                                const SizedBox(height: 10),
                                Container(
                                  width  : double.infinity,
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                  decoration: BoxDecoration(
                                    color: color.withValues(alpha: 0.07),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(Icons.calendar_month_rounded, color: color, size: 14),
                                      const SizedBox(width: 6),
                                      Flexible(
                                        child: Text('Save ${fmt.format(monthly)}/month',
                                            style: TextStyle(fontSize: 12, color: color,
                                                fontWeight: FontWeight.w600)),
                                      ),
                                      if (monthsLeft != null && monthsLeft > 0) ...[
                                        const SizedBox(width: 6),
                                        Flexible(
                                          child: Text('On track in $monthsLeft months',
                                              textAlign: TextAlign.end,
                                              style: const TextStyle(fontSize: 11,
                                                  color: AppColors.textHint)),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ],
                              if (!isComplete) ...[
                                const SizedBox(height: 12),
                                SizedBox(
                                  width: double.infinity,
                                  child: OutlinedButton.icon(
                                    onPressed: () => _showAddSavingsDialog(
                                        doc.id, name, saved, target),
                                    icon : Icon(Icons.add, size: 16, color: color),
                                    label: Text('Add to Savings', style: TextStyle(color: color)),
                                    style: OutlinedButton.styleFrom(
                                      side: BorderSide(color: color.withValues(alpha: 0.4)),
                                      padding: const EdgeInsets.symmetric(vertical: 10),
                                      shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(10)),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    );
                  }),
              ],
            ),
          );
        },
      ),
    );
  }

  void _showAddSavingsDialog(String docId, String name,
      double currentSaved, double target) {
    final ctrl = TextEditingController();
    final fmt  = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('Add to "$name"'),
        content: TextField(
          controller: ctrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          autofocus: true,
          decoration: InputDecoration(
            labelText: 'Amount to add (₹)', prefixText: '₹ ',
            filled: true, fillColor: AppColors.inputFill,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.navy, foregroundColor: Colors.white),
            onPressed: () async {
              final amount = double.tryParse(ctrl.text);
              if (amount == null || amount <= 0) return;
              final user = FirebaseAuth.instance.currentUser;
              await FirebaseFirestore.instance
                  .collection('users').doc(user!.uid).collection('goals').doc(docId)
                  .update({'savedAmount': currentSaved + amount});
              if (context.mounted) {
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                  content: Text('${fmt.format(amount)} added ✓'),
                  backgroundColor: AppColors.income,
                  behavior: SnackBarBehavior.floating,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ));
              }
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
  }
}

class _GoalStat extends StatelessWidget {
  final String label;
  final String value;
  final Color  color;
  const _GoalStat({required this.label, required this.value, required this.color});
  @override
  Widget build(BuildContext context) => Column(
        children: [
          Text(value, style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 15),
              textAlign: TextAlign.center),
          const SizedBox(height: 3),
          Text(label, style: const TextStyle(color: Colors.white38, fontSize: 10),
              textAlign: TextAlign.center),
        ],
      );
}

class _EmptyGoals extends StatelessWidget {
  final VoidCallback onAdd;
  const _EmptyGoals({required this.onAdd});
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 60),
          child: Column(
            children: [
              const Text('🎯', style: TextStyle(fontSize: 56)),
              const SizedBox(height: 16),
              const Text('No goals yet',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary)),
              const SizedBox(height: 8),
              const Text('Set a savings goal and track your\nprogress every month.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.textHint, fontSize: 14)),
              const SizedBox(height: 28),
              FinButton(label: 'Add First Goal', onPressed: onAdd, width: 200),
            ],
          ),
        ),
      );
}
