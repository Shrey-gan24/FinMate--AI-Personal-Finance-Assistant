import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../utils/app_colors.dart';
import '../utils/app_routes.dart';
import '../utils/app_theme.dart';

class SmartOnboardingScreen extends StatefulWidget {
  const SmartOnboardingScreen({super.key});

  @override
  State<SmartOnboardingScreen> createState() => _SmartOnboardingScreenState();
}

class _SmartOnboardingScreenState extends State<SmartOnboardingScreen> {
  final _pageCtrl   = PageController();
  int _currentStep  = 0;
  final int _total  = 5;

  String _selectedCurrency = 'INR (₹)';
  String _userType  = 'Student';
  String _ageRange  = '18-25';

  final List<String> _selectedCategories = ['Food', 'Transport', 'Shopping'];

  final Map<String, TextEditingController> _incomeControllers = {
    'Salary':    TextEditingController(),
    'Freelance': TextEditingController(),
    'Business':  TextEditingController(),
  };
  final TextEditingController _customIncomeName = TextEditingController();

  @override
  void dispose() {
    _pageCtrl.dispose();
    for (final c in _incomeControllers.values) c.dispose();
    _customIncomeName.dispose();
    super.dispose();
  }

  Future<void> _saveAndContinue() async {
    try {
      final uid = FirebaseAuth.instance.currentUser!.uid;
      final sources = <String, double>{};
      _incomeControllers.forEach((k, c) {
        final v = double.tryParse(c.text);
        if (v != null && v > 0) sources[k] = v;
      });
      final totalIncome =
          sources.values.fold(0.0, (a, b) => a + b);

      await FirebaseFirestore.instance.collection('users').doc(uid).set({
        'currency'        : _selectedCurrency,
        'incomeSources'   : sources,
        'monthlyIncome'   : totalIncome,
        'categories'      : _selectedCategories,
        'userType'        : _userType,
        'ageRange'        : _ageRange,
        'createdAt'       : Timestamp.now(),
        'isSetupComplete' : true,          // ← prevents re-showing onboarding
      }, SetOptions(merge: true));

      if (!mounted) return;
      Navigator.pushReplacementNamed(context, AppRoutes.main);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error: $e'),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _next() {
    if (_currentStep < _total - 1) {
      _pageCtrl.nextPage(
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeInOut,
      );
    } else {
      _saveAndContinue();
    }
  }

  void _prev() {
    if (_currentStep > 0) {
      _pageCtrl.previousPage(
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeInOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            // ── Progress header ──
            Container(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
              decoration: const BoxDecoration(
                gradient: AppColors.navyGradient,
                borderRadius:
                    BorderRadius.vertical(bottom: Radius.circular(24)),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      AnimatedTap(
                        onTap: _currentStep > 0 ? _prev : null,
                        child: Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: _currentStep > 0
                                ? Colors.white.withValues(alpha: 0.15)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: _currentStep > 0
                              ? const Icon(
                                  Icons.arrow_back_ios_new_rounded,
                                  color: Colors.white,
                                  size: 15,
                                )
                              : const SizedBox(),
                        ),
                      ),
                      Text(
                        'Step ${_currentStep + 1} of $_total',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.85),
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      TextButton(
                        onPressed: _saveAndContinue,
                        child: Text(
                          'Skip',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.6),
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // Animated progress bar
                  AnimatedProgressBar(
                    percent: (_currentStep + 1) / _total,
                    color: AppColors.accent,
                    backgroundColor: Colors.white.withValues(alpha: 0.2),
                    height: 5,
                  ),
                ],
              ),
            ),

            // ── Pages ──
            Expanded(
              child: PageView(
                controller: _pageCtrl,
                physics: const NeverScrollableScrollPhysics(),
                onPageChanged: (i) => setState(() => _currentStep = i),
                children: [
                  _buildWelcomeStep(),
                  _buildUserTypeStep(),
                  _buildCurrencyStep(),
                  _buildIncomeStep(),
                  _buildCategoriesStep(),
                ],
              ),
            ),

            // ── Continue button ──
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
              child: AnimatedTap(
                onTap: _next,
                child: Container(
                  width: double.infinity,
                  height: 56,
                  decoration: BoxDecoration(
                    gradient: _currentStep == _total - 1
                        ? AppColors.accentGradient
                        : AppColors.navyGradient,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: _currentStep == _total - 1
                        ? AppColors.accentShadow
                        : AppColors.navyShadow,
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    _currentStep < _total - 1 ? 'Continue' : "Let's Go! 🚀",
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Step 1: Welcome ──────────────────────────────────────────────────────
  Widget _buildWelcomeStep() {
    return FadeSlideIn(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 100,
              height: 100,
              decoration: BoxDecoration(
                gradient: AppColors.accentGradient,
                borderRadius: BorderRadius.circular(28),
                boxShadow: AppColors.accentShadow,
              ),
              alignment: Alignment.center,
              child: const Text('👋', style: TextStyle(fontSize: 46)),
            ),
            const SizedBox(height: 28),
            const Text(
              "Let's set up\nyour profile",
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 30,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
                height: 1.2,
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'Takes less than 2 minutes to personalise\nFinMate to your financial life.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 15,
                color: AppColors.textSecondary,
                height: 1.6,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Step 2: User type ────────────────────────────────────────────────────
  Widget _buildUserTypeStep() {
    final types = ['Student', 'Working Professional', 'Freelancer', 'Other'];
    final ages  = ['Under 18', '18-25', '26-50', '50+'];

    return FadeSlideIn(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'About You',
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Help us personalise your experience',
              style: TextStyle(color: AppColors.textHint, fontSize: 14),
            ),
            const SizedBox(height: 28),

            const Text(
              'I am a...',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: types.map((t) => _SelectChip(
                label: t,
                selected: _userType == t,
                onTap: () => setState(() => _userType = t),
              )).toList(),
            ),

            const SizedBox(height: 28),

            const Text(
              'My age range',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: ages.map((a) => _SelectChip(
                label: a,
                selected: _ageRange == a,
                onTap: () => setState(() => _ageRange = a),
              )).toList(),
            ),
          ],
        ),
      ),
    );
  }

  // ── Step 3: Currency ─────────────────────────────────────────────────────
  Widget _buildCurrencyStep() {
    final currencies = [
      {'symbol': '₹', 'code': 'INR (₹)', 'name': 'Indian Rupee'},
      {'symbol': '\$', 'code': 'USD (\$)', 'name': 'US Dollar'},
      {'symbol': '€', 'code': 'EUR (€)', 'name': 'Euro'},
      {'symbol': '£', 'code': 'GBP (£)', 'name': 'British Pound'},
    ];

    return FadeSlideIn(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Your Currency',
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Choose your primary currency',
              style: TextStyle(color: AppColors.textHint, fontSize: 14),
            ),
            const SizedBox(height: 24),
            ...currencies.map((c) {
              final selected = _selectedCurrency == c['code'];
              return AnimatedTap(
                onTap: () => setState(() => _selectedCurrency = c['code']!),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: selected ? AppColors.navy : Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: selected ? AppColors.navy : AppColors.divider,
                      width: 1.5,
                    ),
                    boxShadow: selected ? AppColors.navyShadow : AppColors.cardShadow,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: selected
                              ? Colors.white.withValues(alpha: 0.15)
                              : AppColors.inputFill,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          c['symbol']!,
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: selected ? Colors.white : AppColors.navy,
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              c['name']!,
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: selected
                                    ? Colors.white
                                    : AppColors.textPrimary,
                              ),
                            ),
                            Text(
                              c['code']!,
                              style: TextStyle(
                                fontSize: 12,
                                color: selected
                                    ? Colors.white.withValues(alpha: 0.7)
                                    : AppColors.textHint,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (selected)
                        const Icon(Icons.check_circle_rounded,
                            color: AppColors.accent, size: 22),
                    ],
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  // ── Step 4: Income ───────────────────────────────────────────────────────
  Widget _buildIncomeStep() {
    return FadeSlideIn(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Income Sources',
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Add your monthly income (optional)',
              style: TextStyle(color: AppColors.textHint, fontSize: 14),
            ),
            const SizedBox(height: 24),
            ..._incomeControllers.entries.map((entry) => Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: AppColors.cardShadow,
                    ),
                    child: TextField(
                      controller: entry.value,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        hintText: entry.key,
                        prefixIcon: Container(
                          margin: const EdgeInsets.all(10),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: AppColors.navy,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Text(
                            '₹',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(
                              color: AppColors.accent, width: 1.5),
                        ),
                        filled: true,
                        fillColor: Colors.white,
                      ),
                    ),
                  ),
                )),
            const SizedBox(height: 8),
            // Add custom source
            Row(
              children: [
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: AppColors.cardShadow,
                    ),
                    child: TextField(
                      controller: _customIncomeName,
                      decoration: const InputDecoration(
                        hintText: 'Add custom source...',
                        prefixIcon: Icon(Icons.add_circle_outline_rounded,
                            color: AppColors.accent),
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        filled: true,
                        fillColor: Colors.white,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                AnimatedTap(
                  onTap: () {
                    final name = _customIncomeName.text.trim();
                    if (name.isEmpty) return;
                    setState(() {
                      _incomeControllers[name] = TextEditingController();
                      _customIncomeName.clear();
                    });
                  },
                  child: Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      gradient: AppColors.accentGradient,
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: AppColors.accentShadow,
                    ),
                    child: const Icon(Icons.add_rounded,
                        color: Colors.white, size: 22),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ── Step 5: Categories ───────────────────────────────────────────────────
  Widget _buildCategoriesStep() {
    final categories = [
      {'emoji': '🍔', 'name': 'Food'},
      {'emoji': '🚗', 'name': 'Transport'},
      {'emoji': '🛍️', 'name': 'Shopping'},
      {'emoji': '🎬', 'name': 'Entertainment'},
      {'emoji': '💡', 'name': 'Bills'},
      {'emoji': '🏥', 'name': 'Health'},
      {'emoji': '📚', 'name': 'Education'},
      {'emoji': '✈️', 'name': 'Travel'},
    ];

    return FadeSlideIn(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Spending Categories',
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Select categories you spend on',
              style: TextStyle(color: AppColors.textHint, fontSize: 14),
            ),
            const SizedBox(height: 24),
            Expanded(
              child: GridView.count(
                crossAxisCount: 2,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                // FIX: increased from 2.2 to 2.6 so text like "Entertainment" fits without overflow
                childAspectRatio: 2.6,
                children: categories.map((cat) {
                  final selected =
                      _selectedCategories.contains(cat['name']);
                  return AnimatedTap(
                    onTap: () => setState(() {
                      if (selected) {
                        _selectedCategories.remove(cat['name']);
                      } else {
                        _selectedCategories.add(cat['name']!);
                      }
                    }),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      decoration: BoxDecoration(
                        color: selected ? AppColors.navy : Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: selected
                              ? AppColors.navy
                              : AppColors.divider,
                        ),
                        boxShadow: selected
                            ? AppColors.navyShadow
                            : AppColors.cardShadow,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(cat['emoji']!,
                              style: const TextStyle(fontSize: 18)),
                          const SizedBox(width: 8),
                          // FIX: wrapped in Flexible so long names like "Entertainment" don't overflow
                          Flexible(
                            child: Text(
                              cat['name']!,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: selected
                                    ? Colors.white
                                    : AppColors.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Reusable select chip ──────────────────────────────────────────────────
class _SelectChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _SelectChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedTap(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? AppColors.navy : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? AppColors.navy : AppColors.divider,
            width: 1.5,
          ),
          boxShadow:
              selected ? AppColors.navyShadow : AppColors.cardShadow,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (selected)
              const Padding(
                padding: EdgeInsets.only(right: 6),
                child: Icon(Icons.check_rounded,
                    size: 14, color: AppColors.accent),
              ),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color:
                    selected ? Colors.white : AppColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
