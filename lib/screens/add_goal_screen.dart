import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';

import '../utils/app_colors.dart';
import '../utils/app_theme.dart';

class AddGoalScreen extends StatefulWidget {
  const AddGoalScreen({super.key});

  @override
  State<AddGoalScreen> createState() => _AddGoalScreenState();
}

class _AddGoalScreenState extends State<AddGoalScreen> {
  final _nameCtrl    = TextEditingController();
  final _targetCtrl  = TextEditingController();
  final _savedCtrl   = TextEditingController(text: '0');
  final _monthlyCtrl = TextEditingController();

  DateTime? _deadline;
  bool _saving = false;

  // Quick goal templates
  static const List<Map<String, dynamic>> _templates = [
    {'emoji': '📱', 'name': 'New Phone'},
    {'emoji': '💻', 'name': 'Laptop'},
    {'emoji': '✈️', 'name': 'Travel'},
    {'emoji': '🏠', 'name': 'House'},
    {'emoji': '🚗', 'name': 'Vehicle'},
    {'emoji': '🎓', 'name': 'Education'},
    {'emoji': '💍', 'name': 'Wedding'},
    {'emoji': '🏥', 'name': 'Emergency Fund'},
  ];

  @override
  void dispose() {
    _nameCtrl.dispose();
    _targetCtrl.dispose();
    _savedCtrl.dispose();
    _monthlyCtrl.dispose();
    super.dispose();
  }

  void _autoCalcMonthly() {
    if (_deadline == null) return;
    final target    = double.tryParse(_targetCtrl.text) ?? 0;
    final saved     = double.tryParse(_savedCtrl.text)  ?? 0;
    final remaining = target - saved;
    if (remaining <= 0) return;
    final months = _deadline!.difference(DateTime.now()).inDays / 30;
    if (months <= 0) return;
    _monthlyCtrl.text = (remaining / months).ceil().toStringAsFixed(0);
    setState(() {});
  }

  Future<void> _pickDeadline() async {
    final picked = await showDatePicker(
      context    : context,
      initialDate: DateTime.now().add(const Duration(days: 90)),
      firstDate  : DateTime.now().add(const Duration(days: 1)),
      lastDate   : DateTime.now().add(const Duration(days: 365 * 10)),
      builder    : (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.light(primary: AppColors.navy),
        ),
        child: child!,
      ),
    );
    if (picked == null) return;
    setState(() => _deadline = picked);
    _autoCalcMonthly();
  }

  Future<void> _save() async {
    final name    = _nameCtrl.text.trim();
    final target  = double.tryParse(_targetCtrl.text);
    final saved   = double.tryParse(_savedCtrl.text) ?? 0;
    final monthly = double.tryParse(_monthlyCtrl.text) ?? 0;

    if (name.isEmpty)            { _showError('Enter a goal name'); return; }
    if (target == null || target <= 0) { _showError('Enter a valid target amount'); return; }
    if (_deadline == null)       { _showError('Pick a target date'); return; }

    setState(() => _saving = true);
    try {
      final user = FirebaseAuth.instance.currentUser;
      await FirebaseFirestore.instance
          .collection('users').doc(user!.uid).collection('goals')
          .add({
        'name'               : name,
        'targetAmount'       : target,
        'savedAmount'        : saved,
        'monthlyContribution': monthly,
        'deadline'           : Timestamp.fromDate(_deadline!),
        'createdAt'          : Timestamp.now(),
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('🎯 Goal "$name" created!'),
        backgroundColor: AppColors.income,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ));
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      _showError('Error: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: AppColors.error,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final dateFmt = DateFormat('d MMM yyyy');

    // Compute months left for preview
    int? monthsLeft;
    String? monthlyPreview;
    if (_deadline != null && _targetCtrl.text.isNotEmpty) {
      final target  = double.tryParse(_targetCtrl.text) ?? 0;
      final saved   = double.tryParse(_savedCtrl.text)  ?? 0;
      final months  = _deadline!.difference(DateTime.now()).inDays / 30;
      if (months > 0 && target > saved) {
        monthsLeft     = months.ceil();
        final monthly  = double.tryParse(_monthlyCtrl.text);
        if (monthly != null && monthly > 0) {
          monthlyPreview = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0)
              .format(monthly);
        }
      }
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          // ── Gradient header ──────────────────────────────────────
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(20, 56, 20, 24),
            decoration: const BoxDecoration(
              gradient: AppColors.navyGradient,
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
            ),
            child: FadeSlideIn(
              child: Row(
                children: [
                  AnimatedTap(
                    onTap: () => Navigator.pop(context),
                    child: Container(
                      width: 38, height: 38,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.arrow_back_ios_new_rounded,
                          color: Colors.white, size: 16),
                    ),
                  ),
                  const SizedBox(width: 14),
                  const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('New Goal',
                          style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800,
                              color: Colors.white, letterSpacing: -0.5)),
                      Text('Set a savings target',
                          style: TextStyle(fontSize: 13, color: Colors.white60)),
                    ],
                  ),
                ],
              ),
            ),
          ),

          // ── Form ─────────────────────────────────────────────────
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 40),
              physics: const BouncingScrollPhysics(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [

                  // Quick templates
                  FadeSlideIn(
                    child: const Text('Quick Select',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600,
                            color: AppColors.textHint, letterSpacing: 0.5)),
                  ),
                  const SizedBox(height: 10),
                  FadeSlideIn(
                    delay: const Duration(milliseconds: 60),
                    child: SizedBox(
                      height: 52,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _templates.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 8),
                        itemBuilder: (_, i) {
                          final t       = _templates[i];
                          final isSelected = _nameCtrl.text == t['name'];
                          return AnimatedTap(
                            onTap: () {
                              setState(() => _nameCtrl.text = t['name'] as String);
                            },
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 10),
                              decoration: BoxDecoration(
                                gradient: isSelected ? AppColors.navyGradient : null,
                                color: isSelected ? null : Colors.white,
                                borderRadius: BorderRadius.circular(14),
                                boxShadow: isSelected
                                    ? AppColors.navyShadow : AppColors.cardShadow,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(t['emoji'] as String,
                                      style: const TextStyle(fontSize: 16)),
                                  const SizedBox(width: 6),
                                  Text(t['name'] as String,
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: isSelected ? Colors.white : AppColors.textPrimary,
                                      )),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),

                  const SizedBox(height: 20),

                  // Main form card
                  FadeSlideIn(
                    delay: const Duration(milliseconds: 100),
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: AppColors.cardShadow,
                      ),
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [

                          // Goal Name
                          _fieldLabel('Goal Name'),
                          const SizedBox(height: 8),
                          TextField(
                            controller: _nameCtrl,
                            textCapitalization: TextCapitalization.words,
                            onChanged: (_) => setState(() {}),
                            decoration: _deco(
                              'e.g. New Phone, Emergency Fund',
                              Icons.flag_rounded,
                            ),
                          ),

                          const SizedBox(height: 18),
                          const Divider(height: 1),
                          const SizedBox(height: 18),

                          // Target Amount
                          _fieldLabel('Target Amount'),
                          const SizedBox(height: 8),
                          Container(
                            decoration: BoxDecoration(
                              color: AppColors.inputFill,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: AppColors.divider),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  margin: const EdgeInsets.all(8),
                                  width: 40, height: 40,
                                  decoration: BoxDecoration(
                                    gradient: AppColors.accentGradient,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: const Center(
                                    child: Text('₹',
                                        style: TextStyle(color: Colors.white,
                                            fontWeight: FontWeight.w800, fontSize: 18)),
                                  ),
                                ),
                                Expanded(
                                  child: TextField(
                                    controller: _targetCtrl,
                                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                    onChanged: (_) => _autoCalcMonthly(),
                                    style: const TextStyle(fontSize: 24,
                                        fontWeight: FontWeight.w800, color: AppColors.textPrimary),
                                    decoration: const InputDecoration(
                                      hintText: '0',
                                      hintStyle: TextStyle(fontSize: 24,
                                          fontWeight: FontWeight.w300, color: AppColors.divider),
                                      border: InputBorder.none,
                                      enabledBorder: InputBorder.none,
                                      focusedBorder: InputBorder.none,
                                      filled: false,
                                      contentPadding: EdgeInsets.symmetric(vertical: 12),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 16),

                          // Already Saved
                          _fieldLabel('Already Saved'),
                          const SizedBox(height: 8),
                          TextField(
                            controller: _savedCtrl,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            onChanged: (_) => _autoCalcMonthly(),
                            decoration: _deco('0', Icons.savings_rounded, prefix: '₹ '),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Date + Monthly card
                  FadeSlideIn(
                    delay: const Duration(milliseconds: 160),
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: AppColors.cardShadow,
                      ),
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [

                          // Target Date
                          _fieldLabel('Target Date'),
                          const SizedBox(height: 8),
                          AnimatedTap(
                            onTap: _pickDeadline,
                            child: Container(
                              width  : double.infinity,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 14),
                              decoration: BoxDecoration(
                                color: _deadline != null
                                    ? AppColors.accent.withValues(alpha: 0.08)
                                    : AppColors.inputFill,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: _deadline != null
                                      ? AppColors.accent.withValues(alpha: 0.4)
                                      : AppColors.divider,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(Icons.calendar_today_rounded,
                                      color: _deadline != null
                                          ? AppColors.accent : AppColors.navy,
                                      size: 20),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      _deadline != null
                                          ? dateFmt.format(_deadline!)
                                          : 'Pick a target date',
                                      style: TextStyle(
                                        color: _deadline != null
                                            ? AppColors.textPrimary : AppColors.textHint,
                                        fontSize: 15, fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                  if (monthsLeft != null)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: AppColors.accent.withValues(alpha: 0.12),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text('$monthsLeft months',
                                          style: const TextStyle(
                                              fontSize: 11, color: AppColors.accent,
                                              fontWeight: FontWeight.w600)),
                                    )
                                  else
                                    const Icon(Icons.chevron_right,
                                        color: AppColors.textHint),
                                ],
                              ),
                            ),
                          ),

                          const SizedBox(height: 18),

                          // Monthly contribution
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              _fieldLabel('Monthly Contribution'),
                              if (_deadline != null)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: AppColors.income.withValues(alpha: 0.1),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: const Text('Auto-calculated',
                                      style: TextStyle(fontSize: 10,
                                          color: AppColors.income,
                                          fontWeight: FontWeight.w600)),
                                ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            controller: _monthlyCtrl,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: _deco(
                              'How much to save per month',
                              Icons.calendar_month_rounded,
                              prefix: '₹ ',
                            ),
                          ),

                          // Preview chip
                          if (monthlyPreview != null) ...[
                            const SizedBox(height: 12),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 10),
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    AppColors.accent.withValues(alpha: 0.08),
                                    AppColors.accent.withValues(alpha: 0.04),
                                  ],
                                ),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                    color: AppColors.accent.withValues(alpha: 0.3)),
                              ),
                              child: Row(
                                children: [
                                  const Text('💡', style: TextStyle(fontSize: 14)),
                                  const SizedBox(width: 8),
                                  Flexible(
                                    child: Text(
                                      'Save $monthlyPreview/month for $monthsLeft months to reach your goal',
                                      style: const TextStyle(fontSize: 12,
                                          color: AppColors.accent,
                                          fontWeight: FontWeight.w500),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 28),

                  // Save button
                  FadeSlideIn(
                    delay: const Duration(milliseconds: 220),
                    child: AnimatedTap(
                      onTap: _saving ? null : _save,
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 17),
                        decoration: BoxDecoration(
                          gradient: AppColors.navyGradient,
                          borderRadius: BorderRadius.circular(18),
                          boxShadow: AppColors.navyShadow,
                        ),
                        child: Center(
                          child: _saving
                              ? const SizedBox(
                                  width: 22, height: 22,
                                  child: CircularProgressIndicator(
                                      color: Colors.white, strokeWidth: 2.5))
                              : const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.flag_rounded, color: Colors.white, size: 18),
                                    SizedBox(width: 8),
                                    Text('Create Goal',
                                        style: TextStyle(color: Colors.white,
                                            fontWeight: FontWeight.w700, fontSize: 16)),
                                  ],
                                ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _fieldLabel(String text) => Text(
        text,
        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600,
            color: AppColors.textHint, letterSpacing: 0.5),
      );

  InputDecoration _deco(String hint, IconData icon, {String? prefix}) =>
      InputDecoration(
        hintText    : hint,
        prefixText  : prefix,
        prefixIcon  : Icon(icon, color: AppColors.accent, size: 20),
        filled      : true,
        fillColor   : AppColors.inputFill,
        border      : OutlineInputBorder(
            borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: AppColors.divider)),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: AppColors.accent, width: 1.5)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      );
}
