import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../utils/app_colors.dart';
import '../widgets/custom_app_bar.dart';
import '../widgets/fin_card.dart';
import '../services/group_service.dart';

/// Group details screen showing members, expenses, and settlement.
class GroupDetailsScreen extends StatelessWidget {
  final String groupId;
  const GroupDetailsScreen({super.key, required this.groupId});

  @override
  Widget build(BuildContext context) {
    final group = GroupService.getGroupById(groupId);
    final format = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);
    final perPerson = group.totalExpense / group.memberCount;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: CustomAppBar(title: group.name, showBack: true),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Group summary card
            FinCard(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  Text(group.icon, style: const TextStyle(fontSize: 48)),
                  const SizedBox(height: 12),
                  Text(group.name, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _StatColumn(label: 'Total', value: format.format(group.totalExpense)),
                      Container(width: 1, height: 36, color: AppColors.divider),
                      _StatColumn(label: 'Per Person', value: format.format(perPerson)),
                      Container(width: 1, height: 36, color: AppColors.divider),
                      _StatColumn(label: 'Your Share', value: format.format(group.yourShare)),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Members
            const Text('Members', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
            const SizedBox(height: 12),
            ...group.members.map((name) {
              final isYou = name == 'You';
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.cardBackground,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 20,
                      backgroundColor: AppColors.accent.withValues(alpha: 0.2),
                      child: Text(name[0], style: const TextStyle(color: AppColors.accent, fontWeight: FontWeight.w600)),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        isYou ? '$name (You)' : name,
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontWeight: isYou ? FontWeight.w600 : FontWeight.normal,
                        ),
                      ),
                    ),
                    Text(format.format(perPerson), style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
                  ],
                ),
              );
            }),
            const SizedBox(height: 16),

            // Recent group expenses
            const Text('Expenses', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
            const SizedBox(height: 12),
            _ExpenseItem(title: 'Groceries', paidBy: 'Rahul', amount: 3200, format: format),
            _ExpenseItem(title: 'Electricity Bill', paidBy: 'You', amount: 1800, format: format),
            _ExpenseItem(title: 'Internet', paidBy: 'Priya', amount: 999, format: format),
          ],
        ),
      ),
    );
  }
}

class _StatColumn extends StatelessWidget {
  final String label;
  final String value;
  const _StatColumn({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(value, style: const TextStyle(color: AppColors.accent, fontWeight: FontWeight.w600, fontSize: 15)),
        const SizedBox(height: 4),
        Text(label, style: const TextStyle(color: AppColors.textHint, fontSize: 11)),
      ],
    );
  }
}

class _ExpenseItem extends StatelessWidget {
  final String title;
  final String paidBy;
  final double amount;
  final NumberFormat format;

  const _ExpenseItem({required this.title, required this.paidBy, required this.amount, required this.format});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.expense.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.receipt_outlined, color: AppColors.expense, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w500)),
                Text('Paid by $paidBy', style: const TextStyle(color: AppColors.textHint, fontSize: 12)),
              ],
            ),
          ),
          Text(format.format(amount), style: const TextStyle(color: AppColors.expense, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}
