import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../utils/app_colors.dart';
import '../utils/app_routes.dart';
import '../utils/app_theme.dart';
import '../widgets/custom_app_bar.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  // ── UI toggles ────────────────────────────────────────────────────────────
  bool _notifications = true;
  bool _biometric     = false;
  bool _budgetAlerts  = true;
  bool _weeklyReport  = true;

  // ── Profile state (from onboarding) ──────────────────────────────────────
  bool   _loading        = true;
  String _name           = '';
  double _monthlyIncome  = 0;
  Map<String, double> _incomeSources = {};
  String _currency       = 'INR (₹)';
  String _userType       = 'Student';
  String _ageRange       = '18-25';
  List<String> _categories = [];

  static const _currencies = ['INR (₹)', 'USD (\$)', 'EUR (€)', 'GBP (£)'];
  static const _userTypes  = ['Student', 'Working Professional', 'Freelancer', 'Other'];
  static const _ageRanges  = ['Under 18', '18-25', '26-50', '50+'];
  static const _allCategories = ['Food', 'Transport', 'Shopping', 'Bills', 'Health', 'Entertainment', 'Education', 'Travel'];

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    try {
      final doc  = await FirebaseFirestore.instance.collection('users').doc(user.uid).get();
      final data = doc.data() ?? {};

      final sources = data['incomeSources'];
      final Map<String, double> parsedSources = {};
      if (sources is Map) {
        sources.forEach((k, v) {
          parsedSources[k.toString()] = (v as num?)?.toDouble() ?? 0;
        });
      }

      final cats = data['categories'];
      final List<String> parsedCats = [];
      if (cats is List) parsedCats.addAll(cats.map((e) => e.toString()));

      if (mounted) setState(() {
        _name          = (data['name'] as String?)?.trim() ?? '';
        _monthlyIncome = (data['monthlyIncome'] as num?)?.toDouble() ?? 0;
        _incomeSources = parsedSources;
        _currency      = (data['currency'] as String?) ?? 'INR (₹)';
        _userType      = (data['userType'] as String?) ?? 'Student';
        _ageRange      = (data['ageRange'] as String?) ?? '18-25';
        _categories    = parsedCats.isNotEmpty ? parsedCats : ['Food', 'Transport'];
        _loading       = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _saveField(Map<String, dynamic> fields) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    await FirebaseFirestore.instance
        .collection('users').doc(user.uid)
        .set(fields, SetOptions(merge: true));
  }

  void _snack(String msg, {bool success = true}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: success ? AppColors.income : AppColors.error,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ));
  }

  // ── Edit name ─────────────────────────────────────────────────────────────
  Future<void> _editName() async {
    final ctrl = TextEditingController(text: _name);
    final result = await showDialog<String>(
      context: context,
      builder: (_) => _EditDialog(
        title: 'Your Name',
        child: TextField(controller: ctrl, autofocus: true, textCapitalization: TextCapitalization.words,
            decoration: _inputDec('Full Name', Icons.person_outline_rounded)),
        onSave: () => ctrl.text.trim(),
      ),
    );
    if (result == null || result.isEmpty) return;
    await _saveField({'name': result});
    setState(() => _name = result);
    _snack('Name updated ✓');
  }

  // ── Edit income ───────────────────────────────────────────────────────────
  Future<void> _editIncome() async {
    final ctrl = TextEditingController(text: _monthlyIncome > 0 ? _monthlyIncome.toStringAsFixed(0) : '');
    final result = await showDialog<double>(
      context: context,
      builder: (_) => _EditDialog(
        title: 'Monthly Income',
        child: TextField(controller: ctrl, autofocus: true, keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: _inputDec('Amount (₹)', Icons.currency_rupee)),
        onSave: () => double.tryParse(ctrl.text),
      ),
    );
    if (result == null || result <= 0) return;
    await _saveField({'monthlyIncome': result});
    setState(() => _monthlyIncome = result);
    _snack('Income updated ✓');
  }

  // ── Add income source ─────────────────────────────────────────────────────
  Future<void> _addIncomeSource() async {
    final nameCtrl   = TextEditingController();
    final amountCtrl = TextEditingController();
    final confirmed  = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Add Income Source'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: nameCtrl, autofocus: true, textCapitalization: TextCapitalization.words,
              decoration: _inputDec('Source (e.g. Freelance)', Icons.work_outline)),
          const SizedBox(height: 12),
          TextField(controller: amountCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: _inputDec('Monthly Amount (₹)', Icons.currency_rupee)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.navy, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(context, true), child: const Text('Add'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final name   = nameCtrl.text.trim();
    final amount = double.tryParse(amountCtrl.text);
    if (name.isEmpty || amount == null || amount <= 0) return;

    final updated   = Map<String, double>.from(_incomeSources)..[name] = amount;
    final newTotal  = updated.values.fold(0.0, (s, v) => s + v);
    await _saveField({'incomeSources': updated, 'monthlyIncome': newTotal});
    setState(() { _incomeSources = updated; _monthlyIncome = newTotal; });
    _snack('$name added ✓');
  }

  Future<void> _removeIncomeSource(String name) async {
    final updated  = Map<String, double>.from(_incomeSources)..remove(name);
    final newTotal = updated.values.fold(0.0, (s, v) => s + v);
    await _saveField({'incomeSources': updated, if (newTotal > 0) 'monthlyIncome': newTotal});
    setState(() { _incomeSources = updated; if (newTotal > 0) _monthlyIncome = newTotal; });
    _snack('$name removed');
  }

  // ── Edit currency ──────────────────────────────────────────────────────────
  Future<void> _editCurrency() async {
    String selected = _currency;
    final result = await showDialog<String>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text('Currency'),
          content: Column(mainAxisSize: MainAxisSize.min,
            children: _currencies.map((c) => RadioListTile<String>(
              value: c, groupValue: selected,
              onChanged: (v) => setD(() => selected = v!),
              title: Text(c),
              activeColor: AppColors.navy,
            )).toList()),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.navy, foregroundColor: Colors.white),
              onPressed: () => Navigator.pop(ctx, selected), child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    if (result == null) return;
    await _saveField({'currency': result});
    setState(() => _currency = result);
    _snack('Currency updated ✓');
  }

  // ── Edit user type ────────────────────────────────────────────────────────
  Future<void> _editUserType() async {
    String selected = _userType;
    final result = await showDialog<String>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text('User Type'),
          content: Column(mainAxisSize: MainAxisSize.min,
            children: _userTypes.map((t) => RadioListTile<String>(
              value: t, groupValue: selected,
              onChanged: (v) => setD(() => selected = v!),
              title: Text(t), activeColor: AppColors.navy,
            )).toList()),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: AppColors.navy, foregroundColor: Colors.white),
                onPressed: () => Navigator.pop(ctx, selected), child: const Text('Save')),
          ],
        ),
      ),
    );
    if (result == null) return;
    await _saveField({'userType': result});
    setState(() => _userType = result);
    _snack('User type updated ✓');
  }

  // ── Edit age range ────────────────────────────────────────────────────────
  Future<void> _editAgeRange() async {
    String selected = _ageRange;
    final result = await showDialog<String>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text('Age Range'),
          content: Column(mainAxisSize: MainAxisSize.min,
            children: _ageRanges.map((a) => RadioListTile<String>(
              value: a, groupValue: selected,
              onChanged: (v) => setD(() => selected = v!),
              title: Text(a), activeColor: AppColors.navy,
            )).toList()),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: AppColors.navy, foregroundColor: Colors.white),
                onPressed: () => Navigator.pop(ctx, selected), child: const Text('Save')),
          ],
        ),
      ),
    );
    if (result == null) return;
    await _saveField({'ageRange': result});
    setState(() => _ageRange = result);
    _snack('Age range updated ✓');
  }

  // ── Edit categories ───────────────────────────────────────────────────────
  Future<void> _editCategories() async {
    final selected = List<String>.from(_categories);
    final result   = await showDialog<List<String>>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text('Spending Categories'),
          content: SingleChildScrollView(
            child: Wrap(
              spacing: 8, runSpacing: 8,
              children: _allCategories.map((cat) {
                final isSelected = selected.contains(cat);
                return AnimatedTap(
                  onTap: () => setD(() {
                    if (isSelected) selected.remove(cat); else selected.add(cat);
                  }),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: isSelected ? AppColors.navy : AppColors.inputFill,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: isSelected ? AppColors.navy : AppColors.divider),
                    ),
                    child: Text(cat, style: TextStyle(
                      color: isSelected ? Colors.white : AppColors.textPrimary,
                      fontWeight: FontWeight.w600, fontSize: 13,
                    )),
                  ),
                );
              }).toList(),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: AppColors.navy, foregroundColor: Colors.white),
                onPressed: () => Navigator.pop(ctx, selected), child: const Text('Save')),
          ],
        ),
      ),
    );
    if (result == null) return;
    await _saveField({'categories': result});
    setState(() => _categories = result);
    _snack('Categories updated ✓');
  }

  Future<void> _logout() async {
    final confirmed = await showDialog<bool>(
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
    if (confirmed != true) return;
    await FirebaseAuth.instance.signOut();
    if (!mounted) return;
    Navigator.pushNamedAndRemoveUntil(context, AppRoutes.welcome, (_) => false);
  }

  InputDecoration _inputDec(String label, IconData icon) => InputDecoration(
    labelText: label,
    prefixIcon: Icon(icon, color: AppColors.accent, size: 20),
    filled: true, fillColor: AppColors.inputFill,
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.divider)),
    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.accent, width: 1.5)),
  );

  // ── BUILD ──────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final incFmt = _monthlyIncome >= 1000
        ? '₹${(_monthlyIncome / 1000).toStringAsFixed(0)}K'
        : '₹${_monthlyIncome.toStringAsFixed(0)}';

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: const CustomAppBar(title: 'Settings', showBack: true),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: AppColors.accent))
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [

                  // ── Profile Section ───────────────────────────────────
                  const _SectionTitle(title: 'Profile'),
                  _SettingsCard(children: [
                    _TapTile(icon: Icons.person_outline_rounded, label: 'Name',
                        value: _name.isEmpty ? 'Not set' : _name,
                        color: AppColors.navy, onTap: _editName),
                    const Divider(color: AppColors.divider, height: 1),
                    _TapTile(icon: Icons.people_outline_rounded, label: 'User Type',
                        value: _userType, color: AppColors.accent, onTap: _editUserType),
                    const Divider(color: AppColors.divider, height: 1),
                    _TapTile(icon: Icons.cake_outlined, label: 'Age Range',
                        value: _ageRange, color: AppColors.accent, onTap: _editAgeRange),
                  ]),

                  const SizedBox(height: 16),

                  // ── Financial Profile ─────────────────────────────────
                  const _SectionTitle(title: 'Financial Profile'),
                  _SettingsCard(children: [
                    _TapTile(icon: Icons.account_balance_wallet_outlined,
                        label: 'Monthly Income', value: incFmt,
                        color: AppColors.income, onTap: _editIncome),
                    const Divider(color: AppColors.divider, height: 1),

                    if (_incomeSources.isNotEmpty)
                      ..._incomeSources.entries.map((e) => Column(children: [
                        ListTile(
                          leading: Container(width: 36, height: 36,
                              decoration: BoxDecoration(color: AppColors.accent.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)),
                              child: const Icon(Icons.attach_money_rounded, color: AppColors.accent, size: 18)),
                          title: Text(e.key, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
                          subtitle: Text('₹${e.value.toStringAsFixed(0)}/month',
                              style: const TextStyle(color: AppColors.textHint, fontSize: 12)),
                          trailing: GestureDetector(
                            onTap: () => _removeIncomeSource(e.key),
                            child: const Icon(Icons.remove_circle_outline, color: AppColors.error, size: 20),
                          ),
                        ),
                        const Divider(color: AppColors.divider, height: 1),
                      ])),

                    ListTile(
                      leading: Container(width: 36, height: 36,
                          decoration: BoxDecoration(color: AppColors.income.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)),
                          child: const Icon(Icons.add_rounded, color: AppColors.income, size: 20)),
                      title: const Text('Add Income Source', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: AppColors.income)),
                      subtitle: const Text('Salary, Freelance, Rental, etc.', style: TextStyle(color: AppColors.textHint, fontSize: 12)),
                      onTap: _addIncomeSource,
                    ),
                    const Divider(color: AppColors.divider, height: 1),

                    // Categories
                    ListTile(
                      leading: Container(width: 36, height: 36,
                          decoration: BoxDecoration(color: AppColors.accent.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)),
                          child: const Icon(Icons.category_outlined, color: AppColors.accent, size: 18)),
                      title: const Text('Spending Categories', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
                      subtitle: Text(_categories.take(3).join(', ') + (_categories.length > 3 ? '...' : ''),
                          style: const TextStyle(color: AppColors.textHint, fontSize: 12)),
                      trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.textHint),
                      onTap: _editCategories,
                    ),
                  ]),

                  const SizedBox(height: 16),

                  // ── General ───────────────────────────────────────────
                  const _SectionTitle(title: 'General'),
                  _SettingsCard(children: [
                    _TapTile(icon: Icons.currency_exchange_rounded, label: 'Currency',
                        value: _currency, color: AppColors.navy, onTap: _editCurrency),
                  ]),

                  const SizedBox(height: 16),

                  // ── Notifications ─────────────────────────────────────
                  const _SectionTitle(title: 'Notifications'),
                  _SettingsCard(children: [
                    _ToggleTile(icon: Icons.notifications_outlined, label: 'Push Notifications', value: _notifications, onChanged: (v) => setState(() => _notifications = v)),
                    const Divider(color: AppColors.divider, height: 1),
                    _ToggleTile(icon: Icons.warning_amber_rounded, label: 'Budget Alerts', value: _budgetAlerts, onChanged: (v) => setState(() => _budgetAlerts = v)),
                    const Divider(color: AppColors.divider, height: 1),
                    _ToggleTile(icon: Icons.summarize_outlined, label: 'Weekly Report', value: _weeklyReport, onChanged: (v) => setState(() => _weeklyReport = v)),
                  ]),

                  const SizedBox(height: 16),

                  // ── Security ──────────────────────────────────────────
                  const _SectionTitle(title: 'Security'),
                  _SettingsCard(children: [
                    _ToggleTile(icon: Icons.fingerprint_rounded, label: 'Biometric Lock', value: _biometric, onChanged: (v) => setState(() => _biometric = v)),
                  ]),

                  const SizedBox(height: 16),

                  // ── Account ───────────────────────────────────────────
                  const _SectionTitle(title: 'Account'),
                  _SettingsCard(children: [
                    ListTile(
                      leading: Container(width: 36, height: 36,
                          decoration: BoxDecoration(color: AppColors.error.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)),
                          child: const Icon(Icons.logout_rounded, color: AppColors.error, size: 18)),
                      title: const Text('Log Out', style: TextStyle(color: AppColors.error, fontWeight: FontWeight.w600)),
                      onTap: _logout,
                    ),
                  ]),

                  const SizedBox(height: 24),
                  const Center(child: Text('FinMate v1.0.0', style: TextStyle(color: AppColors.textHint, fontSize: 12))),
                  const SizedBox(height: 16),
                ],
              ),
            ),
    );
  }
}

// ── Edit dialog helper ────────────────────────────────────────────────────────
class _EditDialog<T> extends StatelessWidget {
  final String title;
  final Widget child;
  final T Function() onSave;

  const _EditDialog({required this.title, required this.child, required this.onSave});

  @override
  Widget build(BuildContext context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(title),
        content: child,
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.navy, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(context, onSave()),
            child: const Text('Save'),
          ),
        ],
      );
}

// ── Reusable widgets ──────────────────────────────────────────────────────────
class _SectionTitle extends StatelessWidget {
  final String title;
  const _SectionTitle({required this.title});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8, left: 2),
        child: Text(title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textSecondary, letterSpacing: 0.3)),
      );
}

class _SettingsCard extends StatelessWidget {
  final List<Widget> children;
  const _SettingsCard({required this.children});

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), boxShadow: AppColors.cardShadow),
        child: Column(children: children),
      );
}

class _TapTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;
  final VoidCallback onTap;

  const _TapTile({required this.icon, required this.label, required this.value, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) => ListTile(
        leading: Container(width: 36, height: 36,
            decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, color: color, size: 18)),
        title: Text(label, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
        subtitle: Text(value, style: TextStyle(color: color, fontSize: 13, fontWeight: FontWeight.w600)),
        trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.textHint, size: 18),
        onTap: onTap,
      );
}

class _ToggleTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool value;
  final Function(bool) onChanged;

  const _ToggleTile({required this.icon, required this.label, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) => SwitchListTile(
        secondary: Container(width: 36, height: 36,
            decoration: BoxDecoration(color: AppColors.accent.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, color: AppColors.accent, size: 18)),
        title: Text(label, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
        value: value, onChanged: onChanged,
        activeColor: AppColors.accent,
      );
}
