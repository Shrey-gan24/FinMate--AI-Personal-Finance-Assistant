import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../utils/app_colors.dart';
import '../utils/app_theme.dart';
import '../widgets/fin_card.dart';

class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  int _selectedPeriod = 0;

  final _format = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);

  final List<Color> _categoryColors = [
    const Color(0xFFFF7043), const Color(0xFF5BC0BE), const Color(0xFFFFB74D),
    const Color(0xFF42A5F5), const Color(0xFFAB47BC), const Color(0xFF66BB6A),
    const Color(0xFFEF5350),
  ];

  Stream<QuerySnapshot>? _getStream() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return null;
    return FirebaseFirestore.instance
        .collection("users").doc(user.uid).collection("transactions")
        .orderBy("date", descending: false).snapshots();
  }

  DateTime _periodStart() {
    final now = DateTime.now();
    if (_selectedPeriod == 0) return DateTime(now.year, now.month, 1);
    if (_selectedPeriod == 1) return DateTime(now.year, now.month - 2, 1);
    return DateTime(2000);
  }

  @override
  Widget build(BuildContext context) {
    final stream = _getStream();

    return Scaffold(
      backgroundColor: AppColors.background,
      body: stream == null
          ? const Center(child: Text("User not logged in"))
          : StreamBuilder<QuerySnapshot>(
              stream: stream,
              builder: (context, snapshot) {
                if (!snapshot.hasData) {
                  return const Center(
                      child: CircularProgressIndicator(color: AppColors.accent));
                }

                final allDocs     = snapshot.data!.docs;
                final periodStart = _periodStart();

                final docs = allDocs.where((doc) {
                  final data = doc.data() as Map<String, dynamic>;
                  final ts   = data["date"] as Timestamp?;
                  if (ts == null) return false;
                  return ts.toDate().isAfter(periodStart);
                }).toList();

                double income  = 0;
                double expense = 0;
                Map<String, double> categoryTotals = {};
                Map<String, Map<String, double>> monthlyData = {};

                for (var doc in docs) {
                  final data     = doc.data() as Map<String, dynamic>;
                  final amount   = (data["amount"] as num?)?.toDouble() ?? 0;
                  final category = (data["category"] ?? "Other").toString();
                  final type     = (data["type"] ?? "expense").toString();
                  final ts       = data["date"] as Timestamp?;
                  final date     = ts?.toDate() ?? DateTime.now();
                  final monthKey = DateFormat('MMM yy').format(date);

                  monthlyData.putIfAbsent(monthKey, () => {"income": 0, "expense": 0});

                  if (type == "income") {
                    income += amount;
                    monthlyData[monthKey]!["income"] =
                        (monthlyData[monthKey]!["income"] ?? 0) + amount;
                  } else if (type == "expense") {
                    expense += amount;
                    categoryTotals[category] = (categoryTotals[category] ?? 0) + amount;
                    monthlyData[monthKey]!["expense"] =
                        (monthlyData[monthKey]!["expense"] ?? 0) + amount;
                  }
                }

                final savings    = income - expense;
                final savingsRate = income > 0 ? (savings / income * 100).clamp(0, 100) : 0.0;

                final sortedCategories = categoryTotals.entries.toList()
                  ..sort((a, b) => b.value.compareTo(a.value));

                final monthKeys = monthlyData.keys.toList();
                final barMonths = monthKeys.length > 6
                    ? monthKeys.sublist(monthKeys.length - 6)
                    : monthKeys;

                return CustomScrollView(
                  physics: const BouncingScrollPhysics(),
                  slivers: [
                    // ── Gradient header ──
                    SliverToBoxAdapter(
                      child: Container(
                        decoration: const BoxDecoration(
                          gradient: AppColors.navyGradient,
                          borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
                        ),
                        padding: const EdgeInsets.fromLTRB(20, 56, 20, 24),
                        child: FadeSlideIn(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // ── ADDED: Back button row ──
                              Row(
                                children: [
                                  GestureDetector(
                                    onTap: () => Navigator.pop(context),
                                    child: Container(
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        color: Colors.white.withValues(alpha: 0.15),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: const Icon(Icons.arrow_back_ios_new_rounded,
                                          color: Colors.white, size: 18),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              const Text('Analytics',
                                  style: TextStyle(
                                    fontSize: 28, fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                  )),
                              const SizedBox(height: 4),
                              const Text('Your financial insights',
                                  style: TextStyle(fontSize: 14, color: Colors.white60)),
                              const SizedBox(height: 20),

                              // Period filter
                              SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: Row(
                                  children: ['This Month', 'Last 3 Months', 'All Time']
                                      .asMap()
                                      .entries
                                      .map((entry) {
                                    final i        = entry.key;
                                    final label    = entry.value;
                                    final selected = _selectedPeriod == i;
                                    return Padding(
                                      padding: const EdgeInsets.only(right: 8),
                                      child: AnimatedTap(
                                        onTap: () => setState(() => _selectedPeriod = i),
                                        child: AnimatedContainer(
                                          duration: const Duration(milliseconds: 200),
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 18, vertical: 10),
                                          decoration: BoxDecoration(
                                            color: selected
                                                ? Colors.white
                                                : Colors.white.withValues(alpha: 0.1),
                                            borderRadius: BorderRadius.circular(20),
                                            border: Border.all(
                                              color: selected
                                                  ? Colors.white
                                                  : Colors.white.withValues(alpha: 0.3),
                                            ),
                                          ),
                                          child: Text(label,
                                              style: TextStyle(
                                                color: selected ? AppColors.navy : Colors.white,
                                                fontWeight: FontWeight.w600,
                                                fontSize: 13,
                                              )),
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

                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 20, 16, 100),
                      sliver: SliverList(
                        delegate: SliverChildListDelegate([
                          // ── Summary cards ──
                          FadeSlideIn(
                            delay: const Duration(milliseconds: 100),
                            child: _buildSummaryRow(income, expense, savings),
                          ),
                          const SizedBox(height: 16),

                          // ── Savings rate ──
                          FadeSlideIn(
                            delay: const Duration(milliseconds: 150),
                            child: _buildSavingsRate(savingsRate.toDouble()),
                          ),
                          const SizedBox(height: 16),

                          // ── Bar chart ──
                          if (barMonths.isNotEmpty)
                            FadeSlideIn(
                              delay: const Duration(milliseconds: 200),
                              child: _buildMonthlyBarChart(barMonths, monthlyData),
                            ),
                          if (barMonths.isNotEmpty) const SizedBox(height: 16),

                          // ── Pie chart ──
                          if (sortedCategories.isNotEmpty)
                            FadeSlideIn(
                              delay: const Duration(milliseconds: 250),
                              child: _buildPieChart(sortedCategories),
                            ),
                          if (sortedCategories.isNotEmpty) const SizedBox(height: 16),

                          // ── Category breakdown ──
                          if (sortedCategories.isNotEmpty)
                            FadeSlideIn(
                              delay: const Duration(milliseconds: 300),
                              child: _buildCategoryBreakdown(sortedCategories, expense),
                            ),

                          if (docs.isEmpty)
                            Center(
                              child: Padding(
                                padding: const EdgeInsets.all(40),
                                child: Column(children: [
                                  Container(
                                    padding: const EdgeInsets.all(20),
                                    decoration: BoxDecoration(
                                      color: AppColors.inputFill,
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Icon(Icons.bar_chart_rounded,
                                        size: 48,
                                        color: AppColors.textHint.withValues(alpha: 0.5)),
                                  ),
                                  const SizedBox(height: 16),
                                  const Text("No transactions in this period",
                                      style: TextStyle(
                                          color: AppColors.textSecondary,
                                          fontWeight: FontWeight.w600)),
                                ]),
                              ),
                            ),
                        ]),
                      ),
                    ),
                  ],
                );
              },
            ),
    );
  }

  Widget _buildSummaryRow(double income, double expense, double savings) {
    return Row(
      children: [
        _summaryCard("Income",  income,  AppColors.income,  Icons.arrow_downward_rounded, AppColors.incomeGradient),
        const SizedBox(width: 10),
        _summaryCard("Expense", expense, AppColors.expense, Icons.arrow_upward_rounded,   AppColors.expenseGradient),
        const SizedBox(width: 10),
        _summaryCard(
          "Savings", savings,
          savings >= 0 ? AppColors.income : AppColors.expense,
          savings >= 0 ? Icons.savings_rounded : Icons.warning_rounded,
          savings >= 0 ? AppColors.incomeGradient : AppColors.expenseGradient,
        ),
      ],
    );
  }

  Widget _summaryCard(String label, double amount, Color color, IconData icon, LinearGradient gradient) {
    final compact = _compactAmount(amount);
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          boxShadow: AppColors.cardShadow,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                gradient: gradient,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: Colors.white, size: 16),
            ),
            const SizedBox(height: 10),
            Text(label, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(compact,
                  style: TextStyle(
                    fontSize: 16, fontWeight: FontWeight.w800, color: color)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSavingsRate(double rate) {
    final color = rate >= 20 ? AppColors.income : rate >= 10 ? AppColors.warning : AppColors.expense;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: AppColors.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text("Savings Rate",
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text("${rate.toStringAsFixed(1)}%",
                    style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 14)),
              ),
            ],
          ),
          const SizedBox(height: 14),
          AnimatedProgressBar(
            percent: rate / 100,
            color: color,
            backgroundColor: AppColors.inputFill,
            height: 10,
          ),
          const SizedBox(height: 10),
          Text(
            rate >= 20
                ? "🎉 Great! You're saving ${rate.toStringAsFixed(0)}% of your income."
                : rate >= 10
                    ? "⚠️ Try to save at least 20% of your income."
                    : "🔴 Your savings are low. Review your spending.",
            style: TextStyle(fontSize: 12, color: color, fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }

  Widget _buildMonthlyBarChart(List<String> months, Map<String, Map<String, double>> monthlyData) {
    final maxVal = months.fold<double>(0, (prev, m) {
      final inc = monthlyData[m]?["income"] ?? 0;
      final exp = monthlyData[m]?["expense"] ?? 0;
      return [prev, inc, exp].reduce((a, b) => a > b ? a : b);
    });

    final barGroups = <BarChartGroupData>[];
    for (int i = 0; i < months.length; i++) {
      final m   = months[i];
      final inc = monthlyData[m]?["income"] ?? 0;
      final exp = monthlyData[m]?["expense"] ?? 0;
      barGroups.add(BarChartGroupData(
        x: i,
        barRods: [
          BarChartRodData(toY: inc, color: AppColors.income, width: 10, borderRadius: BorderRadius.circular(4)),
          BarChartRodData(toY: exp, color: AppColors.expense, width: 10, borderRadius: BorderRadius.circular(4)),
        ],
        barsSpace: 4,
      ));
    }

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: AppColors.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text("Monthly Overview",
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
          const SizedBox(height: 8),
          Row(children: [
            _legendDot(AppColors.income, "Income"),
            const SizedBox(width: 16),
            _legendDot(AppColors.expense, "Expense"),
          ]),
          const SizedBox(height: 16),
          SizedBox(
            height: 200,
            child: BarChart(BarChartData(
              maxY: maxVal * 1.2,
              barGroups: barGroups,
              gridData: FlGridData(
                show: true,
                drawVerticalLine: false,
                horizontalInterval: maxVal > 0 ? maxVal / 4 : 1,
                getDrawingHorizontalLine: (v) =>
                    FlLine(color: AppColors.divider, strokeWidth: 1),
              ),
              borderData: FlBorderData(show: false),
              titlesData: FlTitlesData(
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 46,
                    getTitlesWidget: (value, meta) {
                      if (value == 0) return const SizedBox();
                      return Text(_shortAmount(value),
                          style: const TextStyle(fontSize: 10, color: AppColors.textSecondary));
                    },
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    getTitlesWidget: (value, meta) {
                      final idx = value.toInt();
                      if (idx < 0 || idx >= months.length) return const SizedBox();
                      return Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(months[idx],
                            style: const TextStyle(fontSize: 10, color: AppColors.textSecondary)),
                      );
                    },
                  ),
                ),
                topTitles:   const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              ),
              barTouchData: BarTouchData(
                touchTooltipData: BarTouchTooltipData(
                  getTooltipItem: (group, groupIndex, rod, rodIndex) {
                    final label = rodIndex == 0 ? "Income" : "Expense";
                    return BarTooltipItem(
                      "$label\n${_format.format(rod.toY)}",
                      TextStyle(color: rod.color, fontWeight: FontWeight.w600, fontSize: 12),
                    );
                  },
                ),
              ),
            )),
          ),
        ],
      ),
    );
  }

  Widget _buildPieChart(List<MapEntry<String, double>> sortedCategories) {
    final pieSections = <PieChartSectionData>[];
    for (int i = 0; i < sortedCategories.length; i++) {
      pieSections.add(PieChartSectionData(
        value: sortedCategories[i].value,
        color: _categoryColors[i % _categoryColors.length],
        title: '', radius: 55,
      ));
    }

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: AppColors.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text("Spending by Category",
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
          const SizedBox(height: 16),
          Row(
            children: [
              SizedBox(
                height: 180, width: 180,
                child: PieChart(PieChartData(
                  sectionsSpace: 3,
                  centerSpaceRadius: 45,
                  sections: pieSections,
                )),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: List.generate(
                    sortedCategories.take(5).length,
                    (i) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(children: [
                        Container(
                          width: 12, height: 12,
                          decoration: BoxDecoration(
                            color: _categoryColors[i % _categoryColors.length],
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(sortedCategories[i].key,
                              style: const TextStyle(fontSize: 12, color: AppColors.textPrimary),
                              overflow: TextOverflow.ellipsis),
                        ),
                      ]),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryBreakdown(
      List<MapEntry<String, double>> sortedCategories, double totalExpense) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: AppColors.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text("Category Breakdown",
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
          const SizedBox(height: 16),
          ...sortedCategories.take(6).toList().asMap().entries.map((entry) {
            final i     = entry.key;
            final cat   = entry.value;
            final pct   = totalExpense > 0 ? cat.value / totalExpense : 0.0;
            final color = _categoryColors[i % _categoryColors.length];

            return Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Column(children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(children: [
                      Container(
                        width: 12, height: 12,
                        decoration: BoxDecoration(
                            color: color, borderRadius: BorderRadius.circular(3)),
                      ),
                      const SizedBox(width: 8),
                      Text(cat.key,
                          style: const TextStyle(
                              fontSize: 13, color: AppColors.textPrimary,
                              fontWeight: FontWeight.w600)),
                    ]),
                    Row(children: [
                      Text(_format.format(cat.value),
                          style: const TextStyle(
                              fontSize: 13, color: AppColors.textPrimary,
                              fontWeight: FontWeight.w700)),
                      const SizedBox(width: 6),
                      Text("(${(pct * 100).toStringAsFixed(0)}%)",
                          style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                    ]),
                  ],
                ),
                const SizedBox(height: 8),
                AnimatedProgressBar(
                  percent: pct, color: color,
                  backgroundColor: AppColors.inputFill, height: 7,
                ),
              ]),
            );
          }),
        ],
      ),
    );
  }

  Widget _legendDot(Color color, String label) => Row(children: [
    Container(width: 10, height: 10,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
    const SizedBox(width: 4),
    Text(label, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
  ]);

  String _compactAmount(double v) {
    final abs  = v.abs();
    final sign = v < 0 ? '-' : '';
    if (abs >= 100000) return '$sign₹${(abs / 100000).toStringAsFixed(1)}L';
    if (abs >= 1000)   return '$sign₹${(abs / 1000).toStringAsFixed(0)}K';
    return '$sign₹${abs.toStringAsFixed(0)}';
  }

  String _shortAmount(double v) {
    if (v >= 100000) return "₹${(v / 100000).toStringAsFixed(1)}L";
    if (v >= 1000)   return "₹${(v / 1000).toStringAsFixed(0)}K";
    return "₹${v.toStringAsFixed(0)}";
  }
}
