import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest.dart' as tz_data;

import '../utils/app_colors.dart';
import '../utils/app_theme.dart';
import '../widgets/fin_button.dart';

// ── Notification service ──────────────────────────────────────────────────────

class _NotifService {
  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;

  static Future<void> init() async {
    if (_ready) return;
    tz_data.initializeTimeZones();

    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const ios     = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    await _plugin.initialize(const InitializationSettings(android: android, iOS: ios));

    if (Platform.isAndroid) {
      final androidImpl = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      await androidImpl?.requestNotificationsPermission();
    }
    _ready = true;
  }

  static Future<void> schedule({
    required int id, required String title,
    required String body, required DateTime dueDate,
  }) async {
    await init();

    final notifDate = DateTime(dueDate.year, dueDate.month, dueDate.day - 1, 9, 0);
    final scheduleTime = notifDate.isBefore(DateTime.now())
        ? DateTime.now().add(const Duration(hours: 1))
        : notifDate;

    final tzTime = tz.TZDateTime.from(scheduleTime, tz.local);

    const androidDetails = AndroidNotificationDetails(
      'finmate_reminders', 'FinMate Reminders',
      channelDescription: 'Due date reminders for bills and payments',
      importance: Importance.high, priority: Priority.high,
      icon: '@mipmap/ic_launcher',
    );

    await _plugin.zonedSchedule(
      id, title, body, tzTime,
      const NotificationDetails(android: androidDetails, iOS: DarwinNotificationDetails()),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
    );
  }

  static Future<void> cancel(int id) async {
    await init();
    await _plugin.cancel(id);
  }
}

// ── Main screen ───────────────────────────────────────────────────────────────

class RemindersScreen extends StatefulWidget {
  const RemindersScreen({super.key});

  @override
  State<RemindersScreen> createState() => _RemindersScreenState();
}

class _RemindersScreenState extends State<RemindersScreen> {
  final _format     = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);
  final _dateFormat = DateFormat('d MMM yyyy');

  String? get _uid => FirebaseAuth.instance.currentUser?.uid;

  CollectionReference<Map<String, dynamic>>? get _remindersRef {
    final uid = _uid;
    if (uid == null) return null;
    return FirebaseFirestore.instance.collection('users').doc(uid).collection('reminders');
  }

  void _showAddSheet([Map<String, dynamic>? existing, String? docId]) {
    final titleCtrl  = TextEditingController(text: existing?['title'] ?? '');
    final amountCtrl = TextEditingController(text: existing?['amount']?.toString() ?? '');
    final noteCtrl   = TextEditingController(text: existing?['note'] ?? '');
    DateTime selectedDate = existing?['dueDate'] != null
        ? (existing!['dueDate'] as Timestamp).toDate()
        : DateTime.now().add(const Duration(days: 7));
    String repeat = existing?['repeat'] ?? 'None';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setSheet) {
        return Container(
          padding: EdgeInsets.only(
            left: 20, right: 20, top: 24,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40, height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.divider,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  docId == null ? 'Add Reminder' : 'Edit Reminder',
                  style: const TextStyle(
                      fontSize: 20, fontWeight: FontWeight.w700, color: AppColors.navy),
                ),
                const SizedBox(height: 20),
                _sheetField(titleCtrl, 'Title', 'e.g. Rent Payment', Icons.label_outline),
                const SizedBox(height: 12),
                _sheetField(amountCtrl, 'Amount (₹)', '0', Icons.currency_rupee,
                    keyboard: TextInputType.number),
                const SizedBox(height: 12),
                _sheetField(noteCtrl, 'Note (optional)', '', Icons.notes_outlined, maxLines: 2),
                const SizedBox(height: 12),

                // Date picker
                GestureDetector(
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: ctx,
                      initialDate: selectedDate,
                      firstDate: DateTime.now(),
                      lastDate : DateTime.now().add(const Duration(days: 365 * 3)),
                      builder  : (c, child) => Theme(
                        data: Theme.of(c).copyWith(
                            colorScheme: const ColorScheme.light(primary: AppColors.navy)),
                        child: child!,
                      ),
                    );
                    if (picked != null) setSheet(() => selectedDate = picked);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    decoration: BoxDecoration(
                      color: AppColors.inputFill,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(children: [
                      const Icon(Icons.calendar_today_outlined, color: AppColors.navy, size: 20),
                      const SizedBox(width: 12),
                      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Text('Due Date',
                            style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                        Text(_dateFormat.format(selectedDate),
                            style: const TextStyle(
                                fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.navy)),
                      ]),
                      const Spacer(),
                      const Icon(Icons.chevron_right, color: AppColors.textHint),
                    ]),
                  ),
                ),
                const SizedBox(height: 12),

                DropdownButtonFormField<String>(
                  value: repeat,
                  items: ['None', 'Weekly', 'Monthly', 'Yearly']
                      .map((r) => DropdownMenuItem(value: r, child: Text(r))).toList(),
                  onChanged: (v) => setSheet(() => repeat = v ?? 'None'),
                  decoration: InputDecoration(
                    labelText : 'Repeat',
                    prefixIcon: const Icon(Icons.repeat, color: AppColors.navy),
                    filled    : true, fillColor: AppColors.inputFill,
                    border    : OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                  ),
                ),
                const SizedBox(height: 24),

                AnimatedTap(
                  onTap: () async {
                    if (titleCtrl.text.trim().isEmpty) return;
                    final amount = double.tryParse(amountCtrl.text) ?? 0;
                    final data = {
                      'title': titleCtrl.text.trim(), 'amount': amount,
                      'note': noteCtrl.text.trim(), 'dueDate': Timestamp.fromDate(selectedDate),
                      'repeat': repeat, 'paid': false,
                      'createdAt': FieldValue.serverTimestamp(),
                    };

                    String savedDocId = docId ?? '';
                    if (docId == null) {
                      final ref = await _remindersRef!.add(data);
                      savedDocId = ref.id;
                    } else {
                      await _remindersRef!.doc(docId).update(data);
                    }

                    final notifId = savedDocId.hashCode.abs() % 100000;
                    await _NotifService.schedule(
                      id: notifId,
                      title: '⏰ ${titleCtrl.text.trim()}',
                      body: amount > 0
                          ? 'Due tomorrow — ${_format.format(amount)}'
                          : 'Due tomorrow! Don\'t forget.',
                      dueDate: selectedDate,
                    );

                    if (ctx.mounted) Navigator.pop(ctx);
                  },
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    decoration: BoxDecoration(
                      gradient     : AppColors.navyGradient,
                      borderRadius : BorderRadius.circular(16),
                      boxShadow    : AppColors.navyShadow,
                    ),
                    child: Center(
                      child: Text(
                        docId == null ? 'Save Reminder' : 'Update Reminder',
                        style: const TextStyle(
                            color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      }),
    );
  }

  Future<void> _markAsPaid(String docId, Map<String, dynamic> data) async {
    final uid = _uid;
    if (uid == null) return;

    final amount = (data['amount'] as num?)?.toDouble() ?? 0;
    final title  = data['title']?.toString() ?? 'Bill Payment';
    String selectedAccount = 'Cash';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setDialog) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text('Mark as Paid',
              style: TextStyle(color: AppColors.navy, fontWeight: FontWeight.w700)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'This will log an expense of ${_format.format(amount)} for "$title".',
                style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
              ),
              const SizedBox(height: 16),
              const Text('Pay from account:',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: ['Cash', 'Bank', 'UPI', 'Credit Card'].map((acc) {
                  final selected = selectedAccount == acc;
                  return GestureDetector(
                    onTap: () => setDialog(() => selectedAccount = acc),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: selected ? AppColors.navy : AppColors.inputFill,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(acc,
                          style: TextStyle(
                            color: selected ? Colors.white : AppColors.textSecondary,
                            fontSize: 13, fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
                          )),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel', style: TextStyle(color: AppColors.textSecondary)),
            ),
            AnimatedTap(
              onTap: () => Navigator.pop(ctx, true),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                decoration: BoxDecoration(
                  gradient: AppColors.navyGradient,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Text('Confirm & Log',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
              ),
            ),
          ],
        );
      }),
    );

    if (confirmed != true) return;

    final userRef = FirebaseFirestore.instance.collection('users').doc(_uid);
    await userRef.collection('transactions').add({
      'title': title, 'amount': amount, 'type': 'expense',
      'category': 'Bills', 'account': selectedAccount,
      'accountId': null, 'note': 'Paid from reminder', 'date': Timestamp.now(),
    });

    await _remindersRef!.doc(docId).update({'paid': true});
    final notifId = docId.hashCode.abs() % 100000;
    await _NotifService.cancel(notifId);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('✅ $title logged as expense'),
        backgroundColor: AppColors.income,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ));
    }
  }

  Future<void> _deleteReminder(String docId) async {
    final notifId = docId.hashCode.abs() % 100000;
    await _NotifService.cancel(notifId);
    await _remindersRef!.doc(docId).delete();
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: AppColors.background,
        floatingActionButton: FloatingActionButton(
          heroTag       : 'reminders_fab',
          backgroundColor: AppColors.accent,
          onPressed     : _showAddSheet,
          child         : const Icon(Icons.add, color: Colors.white),
        ),
        body: Column(
          children: [
            // ── Gradient header ──
            Container(
              decoration: const BoxDecoration(
                gradient: AppColors.navyGradient,
                borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
              ),
              padding: const EdgeInsets.fromLTRB(20, 56, 20, 0),
              child: FadeSlideIn(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Reminders',
                        style: TextStyle(
                            fontSize: 28, fontWeight: FontWeight.w800, color: Colors.white)),
                    const Text('Bills & alerts',
                        style: TextStyle(fontSize: 14, color: Colors.white60)),
                    const SizedBox(height: 16),
                    TabBar(
                      indicatorColor  : Colors.white,
                      labelColor      : Colors.white,
                      unselectedLabelColor: Colors.white54,
                      indicatorWeight : 3,
                      labelStyle      : const TextStyle(fontWeight: FontWeight.w700),
                      tabs: const [Tab(text: 'Upcoming'), Tab(text: 'Alerts')],
                    ),
                  ],
                ),
              ),
            ),

            Expanded(
              child: TabBarView(
                children: [
                  _buildUpcomingTab(),
                  _buildAlertsTab(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildUpcomingTab() {
    if (_remindersRef == null) return const Center(child: Text('Not logged in'));

    return StreamBuilder<QuerySnapshot>(
      stream: _remindersRef!.orderBy('dueDate', descending: false).snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator(color: AppColors.accent));
        }

        final docs = snapshot.data!.docs
            .where((d) => (d.data() as Map<String, dynamic>)['paid'] != true)
            .toList();

        if (docs.isEmpty) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: AppColors.inputFill,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Icon(Icons.notifications_none_rounded,
                      size: 48, color: AppColors.textHint.withValues(alpha: 0.5)),
                ),
                const SizedBox(height: 16),
                const Text('No reminders yet',
                    style: TextStyle(color: AppColors.textPrimary,
                        fontWeight: FontWeight.w700, fontSize: 16)),
                const SizedBox(height: 8),
                const Text('Tap + to add a reminder',
                    style: TextStyle(color: AppColors.textHint, fontSize: 13)),
              ],
            ),
          );
        }

        return ListView.builder(
          physics   : const BouncingScrollPhysics(),
          padding   : const EdgeInsets.fromLTRB(16, 16, 16, 100),
          itemCount : docs.length,
          itemBuilder: (context, i) {
            final doc     = docs[i];
            final data    = doc.data() as Map<String, dynamic>;
            final dueDate = (data['dueDate'] as Timestamp?)?.toDate() ?? DateTime.now();
            final now     = DateTime.now();
            final daysLeft = dueDate.difference(now).inDays;
            final isOverdue = dueDate.isBefore(DateTime(now.year, now.month, now.day));
            final isDueSoon = !isOverdue && daysLeft <= 3;

            Color statusColor = AppColors.accent;
            if (isOverdue) statusColor = AppColors.expense;
            if (isDueSoon) statusColor = AppColors.warning;

            return FadeSlideIn(
              delay: Duration(milliseconds: i * 60),
              child: Dismissible(
                key       : Key(doc.id),
                direction : DismissDirection.endToStart,
                background: Container(
                  alignment: Alignment.centerRight,
                  padding  : const EdgeInsets.only(right: 20),
                  margin   : const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: AppColors.expense.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Icon(Icons.delete_outline, color: AppColors.expense),
                ),
                onDismissed: (_) => _deleteReminder(doc.id),
                child: AnimatedTap(
                  onTap: () => _showAddSheet(data, doc.id),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color       : Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: isOverdue
                          ? Border.all(color: AppColors.expense.withValues(alpha: 0.4))
                          : isDueSoon
                              ? Border.all(color: AppColors.warning.withValues(alpha: 0.4))
                              : null,
                      boxShadow: AppColors.cardShadow,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          // Days bubble
                          Container(
                            width: 56, height: 56,
                            decoration: BoxDecoration(
                              color: statusColor.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                  color: statusColor.withValues(alpha: 0.3)),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                if (isOverdue)
                                  Icon(Icons.warning_rounded, color: statusColor, size: 24)
                                else ...[
                                  Text(
                                    daysLeft == 0 ? 'Today' : '$daysLeft',
                                    style: TextStyle(
                                      color: statusColor,
                                      fontSize: daysLeft == 0 ? 10 : 20,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  if (daysLeft != 0)
                                    Text('days', style: TextStyle(color: statusColor, fontSize: 9)),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),

                          // Content
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(data['title'] ?? '',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 15, color: AppColors.textPrimary)),
                                const SizedBox(height: 3),
                                if ((data['note'] ?? '').toString().isNotEmpty)
                                  Text(data['note'],
                                      style: const TextStyle(
                                          fontSize: 12, color: AppColors.textHint)),
                                Row(children: [
                                  Icon(Icons.calendar_today_outlined, size: 11, color: statusColor),
                                  const SizedBox(width: 4),
                                  Text(
                                    isOverdue
                                        ? 'Overdue — ${_dateFormat.format(dueDate)}'
                                        : _dateFormat.format(dueDate),
                                    style: TextStyle(fontSize: 11, color: statusColor),
                                  ),
                                  if ((data['repeat'] ?? 'None') != 'None') ...[
                                    const SizedBox(width: 8),
                                    Icon(Icons.repeat, size: 11, color: AppColors.textSecondary),
                                    const SizedBox(width: 2),
                                    Text(data['repeat'],
                                        style: const TextStyle(
                                            fontSize: 11, color: AppColors.textSecondary)),
                                  ],
                                ]),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),

                          // Amount + actions
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              if ((data['amount'] ?? 0) > 0)
                                Text(
                                  _format.format(data['amount']),
                                  style: TextStyle(
                                      color: statusColor, fontWeight: FontWeight.w800, fontSize: 15),
                                ),
                              const SizedBox(height: 8),
                              Row(children: [
                                GestureDetector(
                                  onTap: () => _showAddSheet(data, doc.id),
                                  child: Container(
                                    padding: const EdgeInsets.all(7),
                                    decoration: BoxDecoration(
                                      color: AppColors.inputFill,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: const Icon(Icons.edit_outlined,
                                        size: 14, color: AppColors.textHint),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                GestureDetector(
                                  onTap: () => _markAsPaid(doc.id, data),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 7),
                                    decoration: BoxDecoration(
                                      color: AppColors.income.withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: const Text('Paid ✓',
                                        style: TextStyle(
                                            color: AppColors.income,
                                            fontSize: 12, fontWeight: FontWeight.w700)),
                                  ),
                                ),
                              ]),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildAlertsTab() {
    final uid = _uid;
    if (uid == null) return const Center(child: Text('Not logged in'));

    final userRef = FirebaseFirestore.instance.collection('users').doc(uid);

    return FutureBuilder(
      future: Future.wait([
        userRef.collection('transactions').get(),
        userRef.collection('budgets').get(),
      ]),
      builder: (context, AsyncSnapshot<List<QuerySnapshot>> snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator(color: AppColors.accent));
        }

        final txDocs     = snapshot.data![0].docs;
        final budgetDocs = snapshot.data![1].docs;

        final now            = DateTime.now();
        final monthStart     = DateTime(now.year, now.month, 1);
        final lastMonthStart = DateTime(now.year, now.month - 1, 1);
        final lastMonthEnd   = DateTime(now.year, now.month, 1);

        Map<String, double> catSpend          = {};
        Map<String, double> catSpendLastMonth = {};

        for (var doc in txDocs) {
          final d    = doc.data() as Map<String, dynamic>;
          if (d['type'] != 'expense') continue;
          final amount = (d['amount'] as num?)?.toDouble() ?? 0;
          final cat    = d['category']?.toString() ?? 'Other';
          final ts     = d['date'] as Timestamp?;
          final date   = ts?.toDate();
          if (date == null) continue;

          if (date.isAfter(monthStart)) {
            catSpend[cat] = (catSpend[cat] ?? 0) + amount;
          } else if (date.isAfter(lastMonthStart) && date.isBefore(lastMonthEnd)) {
            catSpendLastMonth[cat] = (catSpendLastMonth[cat] ?? 0) + amount;
          }
        }

        final List<_Alert> alerts = [];

        for (var doc in budgetDocs) {
          final d     = doc.data() as Map<String, dynamic>;
          final cat   = d['category']?.toString() ?? '';
          final limit = (d['limit'] as num?)?.toDouble() ?? 0;
          final spent = catSpend[cat] ?? 0;
          if (limit <= 0) continue;
          final pct = spent / limit;

          if (pct >= 1.0) {
            alerts.add(_Alert(
              icon: Icons.error_outline_rounded, color: AppColors.expense,
              title: '$cat Budget Exceeded',
              body: 'You\'ve spent ${_format.format(spent)} of your ${_format.format(limit)} budget.',
            ));
          } else if (pct >= 0.75) {
            alerts.add(_Alert(
              icon: Icons.warning_amber_rounded, color: AppColors.warning,
              title: '$cat Budget Warning',
              body: '${(pct * 100).toStringAsFixed(0)}% used — ${_format.format(limit - spent)} remaining.',
            ));
          }
        }

        for (var entry in catSpend.entries) {
          final last = catSpendLastMonth[entry.key] ?? 0;
          if (last > 0 && entry.value > last * 1.3) {
            final pct = ((entry.value - last) / last * 100).toStringAsFixed(0);
            alerts.add(_Alert(
              icon: Icons.trending_up_rounded, color: AppColors.accent,
              title: '${entry.key} Spending Spike',
              body: 'Up $pct% vs last month (${_format.format(entry.value)} this month).',
            ));
          }
        }

        if (alerts.isEmpty) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: AppColors.income.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Icon(Icons.check_circle_outline_rounded,
                      size: 48, color: AppColors.income.withValues(alpha: 0.7)),
                ),
                const SizedBox(height: 16),
                const Text('All clear! 🎉',
                    style: TextStyle(color: AppColors.textPrimary,
                        fontWeight: FontWeight.w700, fontSize: 16)),
                const SizedBox(height: 8),
                const Text('No budget alerts or spending spikes.',
                    style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
              ],
            ),
          );
        }

        return ListView.builder(
          physics   : const BouncingScrollPhysics(),
          padding   : const EdgeInsets.fromLTRB(16, 16, 16, 100),
          itemCount : alerts.length,
          itemBuilder: (context, i) {
            final a = alerts[i];
            return FadeSlideIn(
              delay: Duration(milliseconds: i * 60),
              child: Container(
                margin   : const EdgeInsets.only(bottom: 12),
                padding  : const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color       : Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: a.color.withValues(alpha: 0.25)),
                  boxShadow: AppColors.cardShadow,
                ),
                child: Row(children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: a.color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(a.icon, color: a.color, size: 22),
                  ),
                  const SizedBox(width: 14),
                  Expanded(child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(a.title,
                          style: TextStyle(
                              color: a.color, fontWeight: FontWeight.w700, fontSize: 14)),
                      const SizedBox(height: 3),
                      Text(a.body,
                          style: const TextStyle(
                              color: AppColors.textSecondary, fontSize: 12)),
                    ],
                  )),
                ]),
              ),
            );
          },
        );
      },
    );
  }

  Widget _sheetField(
    TextEditingController ctrl, String label, String hint, IconData icon, {
    TextInputType? keyboard, int maxLines = 1,
  }) => TextField(
    controller: ctrl, keyboardType: keyboard, maxLines: maxLines,
    decoration: InputDecoration(
      labelText: label, hintText: hint,
      prefixIcon: Icon(icon, color: AppColors.navy),
      filled: true, fillColor: AppColors.inputFill,
      border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    ),
  );
}

class _Alert {
  final IconData icon;
  final Color    color;
  final String   title;
  final String   body;
  const _Alert({required this.icon, required this.color, required this.title, required this.body});
}
