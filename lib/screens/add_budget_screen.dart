import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../utils/app_colors.dart';
import '../widgets/custom_app_bar.dart';
import '../widgets/fin_button.dart';

class AddBudgetScreen extends StatefulWidget {
  const AddBudgetScreen({super.key});

  @override
  State<AddBudgetScreen> createState() => _AddBudgetScreenState();
}

class _AddBudgetScreenState extends State<AddBudgetScreen> {
  final _limitController = TextEditingController();
  String _selectedCategory = 'Food';

  static const _categories = [
    {'label': 'Food',          'icon': Icons.restaurant_rounded,    'color': 0xFFFF7043},
    {'label': 'Transport',     'icon': Icons.directions_car_rounded, 'color': 0xFF5BC0BE},
    {'label': 'Shopping',      'icon': Icons.shopping_bag_rounded,   'color': 0xFFFFB74D},
    {'label': 'Entertainment', 'icon': Icons.movie_rounded,          'color': 0xFF9C27B0},
    {'label': 'Bills',         'icon': Icons.receipt_rounded,        'color': 0xFF42A5F5},
    {'label': 'Health',        'icon': Icons.favorite_rounded,       'color': 0xFF4CAF50},
    {'label': 'Other',         'icon': Icons.category_rounded,       'color': 0xFF78909C},
  ];

  @override
  void dispose() {
    _limitController.dispose();
    super.dispose();
  }

  Future<void> _saveBudget() async {
    final limit = double.tryParse(_limitController.text);

    if (limit == null || limit <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter a valid budget amount'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    try {
      final user = FirebaseAuth.instance.currentUser;
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user!.uid)
          .collection('budgets')
          .doc(_selectedCategory)
          .set({
        'category' : _selectedCategory,
        'limit'    : limit,
        'updatedAt': Timestamp.now(),
      });

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content         : Text('Budget saved ✓'),
          backgroundColor : Colors.green,
        ),
      );
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: const CustomAppBar(
        title   : 'Set Budget',
        showBack: true,
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Category selection ──────────────────────────────────────
            const Text(
              'Choose Category',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize  : 15,
                color     : AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 14),

            Wrap(
              spacing   : 10,
              runSpacing: 10,
              children  : _categories.map((c) {
                final label    = c['label'] as String;
                final icon     = c['icon'] as IconData;
                final color    = Color(c['color'] as int);
                final selected = _selectedCategory == label;

                return GestureDetector(
                  onTap: () => setState(() => _selectedCategory = label),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: selected
                          ? color.withValues(alpha: 0.15)
                          : AppColors.cardBackground,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: selected ? color : AppColors.divider,
                        width: selected ? 1.5 : 1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(icon,
                            color: selected
                                ? color
                                : AppColors.textHint,
                            size: 18),
                        const SizedBox(width: 6),
                        Text(
                          label,
                          style: TextStyle(
                            color: selected
                                ? color
                                : AppColors.textSecondary,
                            fontWeight: selected
                                ? FontWeight.w700
                                : FontWeight.normal,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),

            const SizedBox(height: 32),

            // ── Amount input ────────────────────────────────────────────
            const Text(
              'Monthly Budget Amount',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize  : 15,
                color     : AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 12),

            TextField(
              controller   : _limitController,
              keyboardType : const TextInputType.numberWithOptions(
                  decimal: true),
              decoration: InputDecoration(
                hintText   : '0',
                prefixText : '₹ ',
                filled     : true,
                fillColor  : AppColors.inputFill,
                border     : OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide  : BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16, vertical: 16),
              ),
              style: const TextStyle(
                fontSize  : 20,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 12),

            const Text(
              '💡 Tip: Set realistic limits so alerts become useful signals, not noise.',
              style: TextStyle(
                fontSize: 12,
                color   : AppColors.textHint,
              ),
            ),

            const Spacer(),

            SizedBox(
              width: double.infinity,
              child: FinButton(
                label    : 'Save Budget',
                onPressed: _saveBudget,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
