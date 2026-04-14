import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import '../utils/app_colors.dart';
import '../widgets/custom_app_bar.dart';
import '../widgets/fin_card.dart';

class TaxEstimationScreen extends StatefulWidget {
  const TaxEstimationScreen({super.key});

  @override
  State<TaxEstimationScreen> createState() =>
      _TaxEstimationScreenState();
}

class _TaxEstimationScreenState
    extends State<TaxEstimationScreen> {

  double _annualIncome = 1250000;

  double get _deductions => 320000;
  double get _taxableIncome =>
      (_annualIncome - _deductions).clamp(0, double.infinity);

  double get _taxPayable {
    // Simple demo slab logic
    if (_taxableIncome <= 500000) return 0;
    if (_taxableIncome <= 1000000) {
      return (_taxableIncome - 500000) * 0.2;
    }
    return 100000 +
        (_taxableIncome - 1000000) * 0.3;
  }

  @override
  Widget build(BuildContext context) {
    final format = NumberFormat.currency(
        locale: 'en_IN',
        symbol: '₹',
        decimalDigits: 0);

    final quarterlyTax = _taxPayable / 4;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: const CustomAppBar(
          title: 'Tax Estimation',
          showBack: true),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment:
              CrossAxisAlignment.start,
          children: [

            // Income Slider
            FinCard(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Annual Income',
                    style: TextStyle(
                        color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    format.format(_annualIncome),
                    style: const TextStyle(
                        fontSize: 28,
                        fontWeight:
                            FontWeight.bold,
                        color: AppColors.accent),
                  ),
                  Slider(
                    value: _annualIncome,
                    min: 300000,
                    max: 2500000,
                    divisions: 22,
                    activeColor:
                        AppColors.accent,
                    onChanged: (v) {
                      setState(() {
                        _annualIncome = v;
                      });
                    },
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Summary
            FinCard(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment.start,
                children: [
                  const Text(
                      'Estimated Tax This Year',
                      style: TextStyle(
                          color:
                              AppColors.textSecondary)),
                  const SizedBox(height: 8),
                  Text(
                    format.format(_taxPayable),
                    style: const TextStyle(
                        fontSize: 30,
                        fontWeight:
                            FontWeight.bold,
                        color:
                            AppColors.expense),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                      'Calculated using demo slab logic',
                      style: TextStyle(
                          color:
                              AppColors.textHint,
                          fontSize: 12)),
                ],
              ),
            ),

            const SizedBox(height: 16),

            const Text('Tax Breakdown',
                style: TextStyle(
                    fontSize: 16,
                    fontWeight:
                        FontWeight.w600,
                    color:
                        AppColors.textPrimary)),

            const SizedBox(height: 12),

            _BreakdownItem(
                label: 'Gross Income',
                value:
                    format.format(_annualIncome),
                color: AppColors.income),

            _BreakdownItem(
                label: 'Total Deductions',
                value:
                    '-${format.format(_deductions)}',
                color: AppColors.accent),

            _BreakdownItem(
                label: 'Taxable Income',
                value:
                    format.format(_taxableIncome),
                color: AppColors.warning),

            _BreakdownItem(
                label: 'Tax Payable',
                value:
                    format.format(_taxPayable),
                color: AppColors.expense),

            const SizedBox(height: 20),

            // Projection Chart
            FinCard(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment.start,
                children: [
                  const Text(
                      'Quarterly Projection',
                      style: TextStyle(
                          color:
                              AppColors.textPrimary,
                          fontWeight:
                              FontWeight.w600)),
                  const SizedBox(height: 20),
                  SizedBox(
                    height: 200,
                    child: LineChart(
                      LineChartData(
                        gridData:
                            const FlGridData(
                                show: false),
                        borderData:
                            FlBorderData(
                                show: false),
                        titlesData:
                            const FlTitlesData(
                                show: false),
                        minY: 0,
                        maxY:
                            _taxPayable * 1.2,
                        lineBarsData: [
                          LineChartBarData(
                            spots: [
                              FlSpot(0,
                                  quarterlyTax),
                              FlSpot(
                                  1,
                                  quarterlyTax *
                                      2),
                              FlSpot(
                                  2,
                                  quarterlyTax *
                                      3),
                              FlSpot(
                                  3,
                                  _taxPayable),
                            ],
                            isCurved: true,
                            color: AppColors
                                .accent,
                            barWidth: 3,
                            belowBarData:
                                BarAreaData(
                              show: true,
                              color: AppColors
                                  .accent
                                  .withValues(
                                      alpha:
                                          0.15),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            FinCard(
              color: AppColors.accent
                  .withValues(alpha: 0.1),
              child: const Row(
                children: [
                  Icon(Icons.lightbulb,
                      color:
                          AppColors.accent),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Tip: Increase ELSS or PPF investments to reduce taxable income.',
                      style: TextStyle(
                          color: AppColors
                              .textSecondary),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BreakdownItem extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _BreakdownItem({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin:
          const EdgeInsets.only(bottom: 8),
      padding:
          const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius:
            BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisAlignment:
            MainAxisAlignment
                .spaceBetween,
        children: [
          Text(label,
              style: const TextStyle(
                  color: AppColors
                      .textSecondary)),
          Text(value,
              style: TextStyle(
                  color: color,
                  fontWeight:
                      FontWeight.w600)),
        ],
      ),
    );
  }
}