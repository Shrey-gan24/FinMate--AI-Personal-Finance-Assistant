import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:percent_indicator/percent_indicator.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../utils/app_colors.dart';
import '../utils/app_routes.dart';
import '../utils/app_theme.dart';
import '../utils/income_helper.dart';
import '../widgets/fin_card.dart';
import 'add_budget_screen.dart';
import 'budget_details_screen.dart';

class BudgetScreen extends StatefulWidget {
  const BudgetScreen({super.key});

  @override
  State<BudgetScreen> createState() => _BudgetScreenState();
}

class _BudgetScreenState extends State<BudgetScreen> {
  double _monthlyIncome      = 0;
  double _totalGoalMonthly   = 0;
  double _upcomingBillsTotal = 0;
  bool   _dataLoaded         = false;
  bool   _usingActualIncome  = false;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_dataLoaded) _loadData();
  }

  Future<void> _loadData() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    try {
      final now        = DateTime.now();
      final monthStart = DateTime(now.year, now.month, 1);
      final monthEnd   = DateTime(now.year, now.month + 1, 1);
      final userRef    = FirebaseFirestore.instance.collection('users').doc(user.uid);

      final txSnap = await userRef.collection('transactions').get();
      double actualIncome = 0;
      for (final doc in txSnap.docs) {
        final data = doc.data();
        if ((data['type'] ?? '') != 'income') continue;
        final date = data['date'] is Timestamp
            ? (data['date'] as Timestamp).toDate()
            : DateTime.now();
        if (date.isBefore(monthStart)) continue;
        actualIncome += (data['amount'] as num?)?.toDouble() ?? 0;
      }

      double income    = actualIncome;
      bool usingActual = actualIncome > 0;

      if (!usingActual) {
        final userDoc = await userRef.get();
        final data    = userDoc.data() ?? {};
        income = (data['monthlyIncome'] as num?)?.toDouble() ?? 0;
        if (income == 0) {
          final sources = data['incomeSources'];
          if (sources is Map) {
            for (final v in sources.values) {
              income += (v as num?)?.toDouble() ?? 0;
            }
          }
        }
      }

      final goalTotal = await IncomeHelper.getTotalGoalContributions();

      double upcomingBills = 0;
      try {
        final remSnap = await userRef.collection('reminders').get();
        for (final doc in remSnap.docs) {
          final data    = doc.data();
          final dueDate = (data['dueDate'] as Timestamp?)?.toDate();
          if (dueDate == null) continue;
          final isPaid = data['paid'] == true;
          if (!isPaid && !dueDate.isBefore(now) && dueDate.isBefore(monthEnd)) {
            upcomingBills += (data['amount'] as num?)?.toDouble() ?? 0;
          }
        }
      } catch (_) {}

      if (mounted) {
        setState(() {
          _monthlyIncome      = income;
          _totalGoalMonthly   = goalTotal;
          _upcomingBillsTotal = upcomingBills;
          _usingActualIncome  = usingActual;
          _dataLoaded         = true;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _dataLoaded = true);
    }
  }

  Stream<QuerySnapshot> _budgetsStream() {
    final user = FirebaseAuth.instance.currentUser;
    return FirebaseFirestore.instance
        .collection('users').doc(user!.uid).collection('budgets').snapshots();
  }

  Stream<QuerySnapshot> _transactionsStream() {
    final user = FirebaseAuth.instance.currentUser;
    return FirebaseFirestore.instance
        .collection('users').doc(user!.uid).collection('transactions').snapshots();
  }

  static const Map<String, double> _recommendedPct = {
    'Food': 0.15, 'Transport': 0.10, 'Shopping': 0.10,
    'Bills': 0.20, 'Health': 0.05, 'Entertainment': 0.05, 'Other': 0.10,
  };

  bool   get _hasIncome     => _monthlyIncome > 0;
  double get _savingsTarget => _monthlyIncome * 0.20;
  double get _spendable     =>
      (_monthlyIncome - _savingsTarget - _totalGoalMonthly - _upcomingBillsTotal)
          .clamp(0, double.infinity);

  double _recommendedBudget(String cat) {
    if (!_hasIncome) return 0;
    return _spendable * (_recommendedPct[cat] ?? 0.10);
  }

  static IconData _icon(String cat) {
    switch (cat.toLowerCase()) {
      case 'food':          return Icons.restaurant_rounded;
      case 'transport':     return Icons.directions_car_rounded;
      case 'shopping':      return Icons.shopping_bag_rounded;
      case 'entertainment': return Icons.movie_rounded;
      case 'bills':         return Icons.receipt_rounded;
      case 'health':        return Icons.favorite_rounded;
      default:              return Icons.category_rounded;
    }
  }

  static Color _color(String cat) {
    switch (cat.toLowerCase()) {
      case 'food':          return const Color(0xFFFF7043);
      case 'transport':     return const Color(0xFF5BC0BE);
      case 'shopping':      return const Color(0xFFFFB74D);
      case 'entertainment': return const Color(0xFF9C27B0);
      case 'bills':         return const Color(0xFF42A5F5);
      case 'health':        return const Color(0xFF4CAF50);
      default:              return AppColors.accent;
    }
  }

  @override
  Widget build(BuildContext context) {
    final fmt        = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);
    final now        = DateTime.now();
    final monthStart = DateTime(now.year, now.month, 1);
    final prevStart  = DateTime(now.year, now.month - 1, 1);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: StreamBuilder<QuerySnapshot>(
        stream: _budgetsStream(),
        builder: (context, budgetSnap) {
          return StreamBuilder<QuerySnapshot>(
            stream: _transactionsStream(),
            builder: (context, txSnap) {
              final Map<String, double> spentThis = {};
              final Map<String, double> spentLast = {};

              if (txSnap.hasData) {
                for (final doc in txSnap.data!.docs) {
                  final data = doc.data() as Map<String, dynamic>;
                  if ((data['type'] ?? '') != 'expense') continue;
                  final cat  = (data['category'] ?? 'Other').toString();
                  final amt  = (data['amount'] as num?)?.toDouble() ?? 0;
                  final date = data['date'] is Timestamp
                      ? (data['date'] as Timestamp).toDate()
                      : DateTime.now();
                  if (!date.isBefore(monthStart)) {
                    spentThis[cat] = (spentThis[cat] ?? 0) + amt;
                  } else if (!date.isBefore(prevStart)) {
                    spentLast[cat] = (spentLast[cat] ?? 0) + amt;
                  }
                }
              }

              final budgets = budgetSnap.data?.docs ?? [];
              double totalBudget = 0;
              double totalSpent  = 0;
              final List<String> exceededCats = [];

              for (final doc in budgets) {
                final data  = doc.data() as Map<String, dynamic>;
                final cat   = (data['category'] ?? 'Other').toString();
                final lim   = (data['limit'] as num?)?.toDouble() ?? 0;
                final spent = spentThis[cat] ?? 0;
                totalBudget += lim;
                totalSpent  += spent;
                if (spent > lim) exceededCats.add(cat);
              }

              final overallProg = totalBudget > 0 ? (totalSpent / totalBudget) : 0.0;

              final allCats = <String>{...spentThis.keys, ...spentLast.keys};
              final Map<String, double> forecast = {};
              for (final cat in allCats) {
                final t = spentThis[cat] ?? 0;
                final l = spentLast[cat] ?? 0;
                forecast[cat] = (t > 0 && l > 0) ? (t + l) / 2 : (t > 0 ? t : l);
              }
              final forecastTotal    = forecast.values.fold(0.0, (s, v) => s + v);
              final sortedForecast   = forecast.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
              final predictedSavings = _hasIncome ? _monthlyIncome - forecastTotal - _totalGoalMonthly : 0.0;
              final savingsRate      = _hasIncome && predictedSavings > 0
                  ? (predictedSavings / _monthlyIncome).clamp(0.0, 1.0) : 0.0;
              final willExceedIncome = _hasIncome && forecastTotal > _spendable;
              final isHealthy        = _hasIncome && forecastTotal < _spendable * 0.85;

              return Stack(
                children: [
                  CustomScrollView(
                    physics: const BouncingScrollPhysics(),
                    slivers: [
                      // ── Gradient header ──
                      SliverToBoxAdapter(
                        child: Container(
                          decoration: const BoxDecoration(
                            gradient: AppColors.navyGradient,
                            borderRadius: BorderRadius.vertical(
                                bottom: Radius.circular(28)),
                          ),
                          padding: const EdgeInsets.fromLTRB(20, 56, 20, 24),
                          child: FadeSlideIn(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // ── Back button ──
                                GestureDetector(
                                  onTap: () {
                                    if (Navigator.canPop(context)) {
                                      Navigator.pop(context);
                                    } else {
                                      Navigator.pushNamedAndRemoveUntil(
                                          context, AppRoutes.main, (route) => false);
                                    }
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.all(8),
                                    margin: const EdgeInsets.only(bottom: 12),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(alpha: 0.15),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: const Icon(Icons.arrow_back_ios_new_rounded,
                                        color: Colors.white, size: 18),
                                  ),
                                ),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        const Text('Budget',
                                            style: TextStyle(
                                              fontSize: 28, fontWeight: FontWeight.w800,
                                              color: Colors.white,
                                            )),
                                        Text(
                                          DateFormat('MMMM yyyy').format(now),
                                          style: const TextStyle(
                                              fontSize: 14, color: Colors.white60),
                                        ),
                                      ],
                                    ),
                                    AnimatedTap(
                                      onTap: () => Navigator.push(context,
                                          MaterialPageRoute(builder: (_) => const AddBudgetScreen())),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 16, vertical: 10),
                                        decoration: BoxDecoration(
                                          color: Colors.white.withValues(alpha: 0.15),
                                          borderRadius: BorderRadius.circular(20),
                                          border: Border.all(
                                              color: Colors.white.withValues(alpha: 0.3)),
                                        ),
                                        child: const Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(Icons.add, color: Colors.white, size: 16),
                                            SizedBox(width: 4),
                                            Text('Add',
                                                style: TextStyle(
                                                    color: Colors.white,
                                                    fontWeight: FontWeight.w600,
                                                    fontSize: 13)),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),

                                if (_hasIncome) ...[
                                  const SizedBox(height: 20),
                                  Container(
                                    padding: const EdgeInsets.all(16),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(alpha: 0.1),
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                          color: Colors.white.withValues(alpha: 0.2)),
                                    ),
                                    child: Column(
                                      children: [
                                        _HeaderBannerRow(
                                          label: _usingActualIncome
                                              ? 'Income This Month'
                                              : 'Monthly Income',
                                          value: fmt.format(_monthlyIncome),
                                          color: Colors.white,
                                          bold: true,
                                        ),
                                        const SizedBox(height: 6),
                                        _HeaderBannerRow(
                                          label: '− Savings (20%)',
                                          value: fmt.format(_savingsTarget),
                                          color: AppColors.accentLight,
                                        ),
                                        if (_totalGoalMonthly > 0) ...[
                                          const SizedBox(height: 4),
                                          _HeaderBannerRow(
                                            label: '− Goals',
                                            value: fmt.format(_totalGoalMonthly),
                                            color: AppColors.accent,
                                          ),
                                        ],
                                        if (_upcomingBillsTotal > 0) ...[
                                          const SizedBox(height: 4),
                                          _HeaderBannerRow(
                                            label: '− Upcoming Bills',
                                            value: fmt.format(_upcomingBillsTotal),
                                            color: AppColors.warning,
                                          ),
                                        ],
                                        const Padding(
                                          padding: EdgeInsets.symmetric(vertical: 8),
                                          child: Divider(color: Colors.white24, height: 1),
                                        ),
                                        _HeaderBannerRow(
                                          label: '= Real Spendable',
                                          value: fmt.format(_spendable),
                                          color: AppColors.income,
                                          bold: true,
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),

                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 20, 16, 100),
                        sliver: SliverList(
                          delegate: SliverChildListDelegate([

                            FadeSlideIn(
                              delay: const Duration(milliseconds: 100),
                              child: Container(
                                padding: const EdgeInsets.all(22),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(24),
                                  boxShadow: AppColors.cardShadow,
                                ),
                                child: Column(
                                  children: [
                                    CircularPercentIndicator(
                                      radius   : 72,
                                      lineWidth: 12,
                                      percent  : overallProg.clamp(0.0, 1.0),
                                      center: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            '${((overallProg * 100).clamp(0, 100)).toStringAsFixed(0)}%',
                                            style: const TextStyle(
                                              fontSize: 26, fontWeight: FontWeight.w800,
                                              color: AppColors.textPrimary,
                                            ),
                                          ),
                                          const Text('used',
                                              style: TextStyle(
                                                  color: AppColors.textHint, fontSize: 12)),
                                        ],
                                      ),
                                      progressColor: overallProg > 0.9
                                          ? AppColors.error
                                          : overallProg > 0.75
                                              ? AppColors.warning
                                              : AppColors.accent,
                                      backgroundColor : AppColors.inputFill,
                                      circularStrokeCap: CircularStrokeCap.round,
                                      animation        : true,
                                      animationDuration: 1000,
                                    ),
                                    const SizedBox(height: 20),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                                      children: [
                                        _StatTile(label: 'Budget',    value: fmt.format(totalBudget), color: AppColors.navy),
                                        Container(width: 1, height: 32, color: AppColors.divider),
                                        _StatTile(label: 'Spent',     value: fmt.format(totalSpent),  color: AppColors.expense),
                                        Container(width: 1, height: 32, color: AppColors.divider),
                                        _StatTile(
                                          label: 'Left',
                                          value: fmt.format((totalBudget - totalSpent).clamp(0, double.infinity)),
                                          color: AppColors.income,
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),

                            const SizedBox(height: 16),

                            if (exceededCats.isNotEmpty)
                              FadeSlideIn(
                                delay: const Duration(milliseconds: 150),
                                child: _AlertBanner(
                                  icon: Icons.warning_amber_rounded,
                                  color: AppColors.error,
                                  title: 'Budget Exceeded',
                                  message: exceededCats.join(', '),
                                ),
                              ),
                            if (willExceedIncome)
                              FadeSlideIn(
                                delay: const Duration(milliseconds: 150),
                                child: _AlertBanner(
                                  icon: Icons.trending_up_rounded,
                                  color: AppColors.warning,
                                  title: 'Predicted Overspend',
                                  message:
                                      'Forecast (${fmt.format(forecastTotal)}) exceeds spendable (${fmt.format(_spendable)})',
                                ),
                              ),
                            if (isHealthy && forecastTotal > 0)
                              FadeSlideIn(
                                delay: const Duration(milliseconds: 150),
                                child: _AlertBanner(
                                  icon: Icons.check_circle_outline,
                                  color: AppColors.income,
                                  title: 'On Track 🎉',
                                  message: 'Your spending is within a healthy range.',
                                ),
                              ),

                            const SizedBox(height: 8),

                            FadeSlideIn(
                              delay: const Duration(milliseconds: 200),
                              child: const Text('Category Budgets',
                                  style: TextStyle(
                                    fontSize: 18, fontWeight: FontWeight.w700,
                                    color: AppColors.textPrimary,
                                  )),
                            ),
                            const SizedBox(height: 12),

                            if (budgets.isEmpty)
                              FadeSlideIn(
                                delay: const Duration(milliseconds: 250),
                                child: _EmptyBudgets(
                                  onAdd: () => Navigator.push(context,
                                      MaterialPageRoute(builder: (_) => const AddBudgetScreen())),
                                ),
                              )
                            else
                              ...budgets.asMap().entries.map((entry) {
                                final idx  = entry.key;
                                final doc  = entry.value;
                                final data = doc.data() as Map<String, dynamic>;
                                final cat   = (data['category'] ?? 'Other').toString();
                                final lim   = (data['limit'] as num?)?.toDouble() ?? 0;
                                final spent = spentThis[cat] ?? 0;
                                final prog  = lim > 0 ? (spent / lim).clamp(0.0, 1.0) : 0.0;
                                final isOver = spent > lim;
                                final isWarn = !isOver && prog > 0.75;
                                final barColor = isOver
                                    ? AppColors.error
                                    : isWarn ? AppColors.warning : _color(cat);
                                final rec = _recommendedBudget(cat);

                                return FadeSlideIn(
                                  delay: Duration(milliseconds: 250 + idx * 60),
                                  child: AnimatedTap(
                                    onTap: () => Navigator.push(
                                      context,
                                      MaterialPageRoute(builder: (_) => BudgetDetailsScreen(
                                        category: cat, limit: lim, spent: spent,
                                      )),
                                    ),
                                    child: Container(
                                      margin: const EdgeInsets.only(bottom: 12),
                                      padding: const EdgeInsets.all(16),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(18),
                                        border: isOver
                                            ? Border.all(color: AppColors.error.withValues(alpha: 0.4))
                                            : null,
                                        boxShadow: AppColors.cardShadow,
                                      ),
                                      child: Column(
                                        children: [
                                          Row(
                                            children: [
                                              Container(
                                                width: 44, height: 44,
                                                decoration: BoxDecoration(
                                                  color: _color(cat).withValues(alpha: 0.12),
                                                  borderRadius: BorderRadius.circular(14),
                                                ),
                                                child: Icon(_icon(cat), color: _color(cat), size: 22),
                                              ),
                                              const SizedBox(width: 12),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                    Text(cat,
                                                        style: const TextStyle(
                                                            color: AppColors.textPrimary,
                                                            fontWeight: FontWeight.w600,
                                                            fontSize: 15)),
                                                    Text('${fmt.format(spent)} of ${fmt.format(lim)}',
                                                        style: const TextStyle(
                                                            color: AppColors.textHint, fontSize: 12)),
                                                    if (rec > 0 && rec != lim)
                                                      Text(
                                                        'Recommended: ${fmt.format(rec)}',
                                                        style: TextStyle(
                                                          color: rec > lim ? AppColors.income : AppColors.warning,
                                                          fontSize: 11,
                                                        ),
                                                      ),
                                                  ],
                                                ),
                                              ),
                                              Column(
                                                crossAxisAlignment: CrossAxisAlignment.end,
                                                children: [
                                                  if (isOver)
                                                    const Icon(Icons.warning_amber_rounded,
                                                        color: AppColors.error, size: 16),
                                                  Text(
                                                    '${(prog * 100).toStringAsFixed(0)}%',
                                                    style: TextStyle(
                                                      color: barColor,
                                                      fontWeight: FontWeight.w800,
                                                      fontSize: 16,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 14),
                                          AnimatedProgressBar(
                                            percent: prog,
                                            color: barColor,
                                            backgroundColor: AppColors.inputFill,
                                            height: 8,
                                          ),
                                          if (isOver) ...[
                                            const SizedBox(height: 8),
                                            Row(
                                              children: [
                                                const Icon(Icons.info_outline,
                                                    size: 12, color: AppColors.error),
                                                const SizedBox(width: 4),
                                                Text(
                                                  'Over by ${fmt.format(spent - lim)}',
                                                  style: const TextStyle(
                                                      color: AppColors.error, fontSize: 11),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              }),

                            const SizedBox(height: 24),

                            if (sortedForecast.isNotEmpty) ...[
                              FadeSlideIn(
                                delay: const Duration(milliseconds: 400),
                                child: Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        gradient: AppColors.accentGradient,
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: const Icon(Icons.auto_awesome,
                                          color: Colors.white, size: 16),
                                    ),
                                    const SizedBox(width: 10),
                                    const Text('Smart Forecast',
                                        style: TextStyle(
                                          fontSize: 18, fontWeight: FontWeight.w700,
                                          color: AppColors.textPrimary,
                                        )),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 4),
                              const Text(
                                'Next month prediction based on income, goals & spending',
                                style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                              ),
                              const SizedBox(height: 14),

                              FadeSlideIn(
                                delay: const Duration(milliseconds: 450),
                                child: Container(
                                  padding: const EdgeInsets.all(20),
                                  decoration: BoxDecoration(
                                    gradient: AppColors.navyGradient,
                                    borderRadius: BorderRadius.circular(24),
                                    boxShadow: AppColors.navyShadow,
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      if (_hasIncome) ...[
                                        _ForecastRow(label: _usingActualIncome ? 'Income This Month' : 'Monthly Income', value: fmt.format(_monthlyIncome), valueColor: Colors.white),
                                        _ForecastRow(label: 'Savings Target (20%)', value: fmt.format(_savingsTarget), valueColor: AppColors.accentLight),
                                        if (_totalGoalMonthly > 0) _ForecastRow(label: 'Goal Contributions', value: fmt.format(_totalGoalMonthly), valueColor: AppColors.accent),
                                        if (_upcomingBillsTotal > 0) _ForecastRow(label: 'Upcoming Bills', value: fmt.format(_upcomingBillsTotal), valueColor: AppColors.warning),
                                        _ForecastRow(label: 'Real Spendable', value: fmt.format(_spendable), valueColor: AppColors.income, isBold: true),
                                        const SizedBox(height: 4),
                                        const Divider(color: Colors.white24, height: 1),
                                        const SizedBox(height: 12),
                                      ],
                                      _ForecastRow(label: 'Predicted Expenses', value: fmt.format(forecastTotal), valueColor: willExceedIncome ? AppColors.error : Colors.white, isBold: true),
                                      if (_hasIncome)
                                        _ForecastRow(
                                          label: 'Predicted Savings',
                                          value: predictedSavings >= 0
                                              ? fmt.format(predictedSavings)
                                              : '-${fmt.format(predictedSavings.abs())}',
                                          valueColor: predictedSavings >= 0 ? AppColors.income : AppColors.error,
                                          isBold: true,
                                        ),
                                      if (_hasIncome && savingsRate > 0) ...[
                                        const SizedBox(height: 12),
                                        Row(children: [
                                          const Text('Savings Rate  ',
                                              style: TextStyle(color: Colors.white38, fontSize: 11)),
                                          Expanded(
                                            child: AnimatedProgressBar(
                                              percent: savingsRate,
                                              color: savingsRate > 0.2 ? AppColors.income : AppColors.warning,
                                              backgroundColor: Colors.white12,
                                              height: 6,
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Text('${(savingsRate * 100).toStringAsFixed(0)}%',
                                              style: const TextStyle(color: Colors.white70, fontSize: 11)),
                                        ]),
                                      ],
                                      const SizedBox(height: 16),
                                      const Divider(color: Colors.white24, height: 1),
                                      const SizedBox(height: 14),
                                      const Text('BY CATEGORY',
                                          style: TextStyle(color: Colors.white38, fontSize: 10, letterSpacing: 1.2)),
                                      const SizedBox(height: 10),
                                      ...sortedForecast.take(6).map((e) {
                                        final catColor = _color(e.key);
                                        final rec      = _recommendedBudget(e.key);
                                        final overRec  = rec > 0 && e.value > rec;
                                        final pctStr   = _hasIncome
                                            ? '${(e.value / _monthlyIncome * 100).toStringAsFixed(0)}% of income'
                                            : '';
                                        return Padding(
                                          padding: const EdgeInsets.only(bottom: 10),
                                          child: Row(children: [
                                            Container(
                                              width: 32, height: 32,
                                              decoration: BoxDecoration(
                                                color: catColor.withValues(alpha: 0.2),
                                                borderRadius: BorderRadius.circular(10),
                                              ),
                                              child: Icon(_icon(e.key), color: catColor, size: 15),
                                            ),
                                            const SizedBox(width: 10),
                                            Expanded(child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(e.key, style: const TextStyle(color: Colors.white70, fontSize: 13)),
                                                if (pctStr.isNotEmpty)
                                                  Text(pctStr, style: const TextStyle(color: Colors.white38, fontSize: 10)),
                                              ],
                                            )),
                                            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                                              Text(fmt.format(e.value),
                                                  style: TextStyle(
                                                    color: overRec ? AppColors.warning : Colors.white,
                                                    fontWeight: FontWeight.w600, fontSize: 13,
                                                  )),
                                              if (rec > 0)
                                                Text('rec: ${fmt.format(rec)}',
                                                    style: const TextStyle(color: Colors.white30, fontSize: 10)),
                                            ]),
                                          ]),
                                        );
                                      }),
                                      const SizedBox(height: 8),
                                      Container(
                                        padding: const EdgeInsets.all(10),
                                        decoration: BoxDecoration(
                                          color: Colors.white.withValues(alpha: 0.08),
                                          borderRadius: BorderRadius.circular(10),
                                        ),
                                        child: Text(
                                          willExceedIncome
                                              ? '⚠️ Predicted expenses exceed spendable budget.'
                                              : isHealthy
                                                  ? '✅ Great! Spending within healthy range.'
                                                  : '💡 Aim to keep expenses under ${fmt.format(_spendable)}.',
                                          style: const TextStyle(color: Colors.white70, fontSize: 12),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(height: 24),
                            ],
                          ]),
                        ),
                      ),
                    ],
                  ),

                  // FAB
                  Positioned(
                    bottom: 20, right: 20,
                    child: AnimatedTap(
                      onTap: () => Navigator.push(context,
                          MaterialPageRoute(builder: (_) => const AddBudgetScreen())),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                        decoration: BoxDecoration(
                          gradient: AppColors.navyGradient,
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: AppColors.navyShadow,
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.add, color: Colors.white, size: 20),
                            SizedBox(width: 8),
                            Text('Set Budget',
                                style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

// ── Shared widgets ─────────────────────────────────────────────────────────────

class _HeaderBannerRow extends StatelessWidget {
  final String label;
  final String value;
  final Color  color;
  final bool   bold;
  const _HeaderBannerRow({required this.label, required this.value, required this.color, this.bold = false});

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      Text(label, style: TextStyle(fontSize: 12, color: Colors.white60,
          fontWeight: bold ? FontWeight.w600 : FontWeight.normal)),
      Text(value, style: TextStyle(fontSize: bold ? 15 : 12,
          fontWeight: bold ? FontWeight.bold : FontWeight.w600, color: color)),
    ],
  );
}

class _ForecastRow extends StatelessWidget {
  final String label;
  final String value;
  final Color  valueColor;
  final bool   isBold;
  const _ForecastRow({required this.label, required this.value, required this.valueColor, this.isBold = false});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(color: Colors.white60, fontSize: 13)),
        Text(value, style: TextStyle(color: valueColor,
            fontWeight: isBold ? FontWeight.bold : FontWeight.w600,
            fontSize: isBold ? 15 : 13)),
      ],
    ),
  );
}

class _AlertBanner extends StatelessWidget {
  final IconData icon;
  final Color    color;
  final String   title;
  final String   message;
  const _AlertBanner({required this.icon, required this.color, required this.title, required this.message});

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: color.withValues(alpha: 0.3)),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, color: color, size: 18),
        ),
        const SizedBox(width: 10),
        Expanded(child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: TextStyle(fontWeight: FontWeight.bold, color: color, fontSize: 13)),
            const SizedBox(height: 3),
            Text(message, style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
          ],
        )),
      ],
    ),
  );
}

class _StatTile extends StatelessWidget {
  final String label;
  final String value;
  final Color  color;
  const _StatTile({required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) => Column(children: [
    Text(value, style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 16)),
    const SizedBox(height: 4),
    Text(label, style: const TextStyle(color: AppColors.textHint, fontSize: 11)),
  ]);
}

class _EmptyBudgets extends StatelessWidget {
  final VoidCallback onAdd;
  const _EmptyBudgets({required this.onAdd});

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: Column(children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppColors.inputFill,
            borderRadius: BorderRadius.circular(20),
          ),
          child: const Icon(Icons.pie_chart_outline, size: 48, color: AppColors.textHint),
        ),
        const SizedBox(height: 16),
        const Text('No budgets set yet',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
        const SizedBox(height: 8),
        const Text('Set a monthly budget per category\nto track and control your spending.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textHint, fontSize: 13)),
        const SizedBox(height: 22),
        AnimatedTap(
          onTap: onAdd,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
            decoration: BoxDecoration(
              gradient: AppColors.navyGradient,
              borderRadius: BorderRadius.circular(16),
              boxShadow: AppColors.navyShadow,
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.add, color: Colors.white, size: 18),
                SizedBox(width: 8),
                Text('Set First Budget',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
              ],
            ),
          ),
        ),
      ]),
    ),
  );
}
