import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../utils/app_colors.dart';
import '../utils/app_theme.dart';
import '../widgets/fin_button.dart';
import 'account_details_screen.dart';

class AccountsScreen extends StatefulWidget {
  const AccountsScreen({super.key});

  @override
  State<AccountsScreen> createState() => _AccountsScreenState();
}

class _AccountsScreenState extends State<AccountsScreen> {
  final _fmt = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);

  static const _accountTypes = [
    {'label': 'Cash',         'icon': '💵', 'color': '4CAF50'},
    {'label': 'Bank Account', 'icon': '🏦', 'color': '1976D2'},
    {'label': 'Credit Card',  'icon': '💳', 'color': 'E53935'},
    {'label': 'UPI Wallet',   'icon': '📱', 'color': '8E24AA'},
    {'label': 'Savings',      'icon': '🐷', 'color': 'F57C00'},
    {'label': 'Custom',       'icon': '💰', 'color': '00897B'},
  ];

  Stream<QuerySnapshot>? _accountsStream() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return null;
    return FirebaseFirestore.instance
        .collection('users').doc(user.uid).collection('accounts')
        .orderBy('createdAt', descending: false).snapshots();
  }

  void _showAddAccount() {
    String selectedType  = _accountTypes[0]['label']!;
    String selectedIcon  = _accountTypes[0]['icon']!;
    String selectedColor = _accountTypes[0]['color']!;
    final nameCtrl    = TextEditingController();
    final balanceCtrl = TextEditingController(text: '0');

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
          child: Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            ),
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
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
                  const Text('Add Account',
                      style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800,
                          color: AppColors.navy)),
                  const SizedBox(height: 20),
                  const Text('Account Type',
                      style: TextStyle(fontWeight: FontWeight.w600,
                          color: AppColors.textSecondary, fontSize: 13)),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8, runSpacing: 8,
                    children: _accountTypes.map((t) {
                      final active = selectedType == t['label'];
                      Color chipColor;
                      try { chipColor = Color(int.parse('0xFF${t['color']}')); }
                      catch (_) { chipColor = AppColors.accent; }
                      return GestureDetector(
                        onTap: () => setSheet(() {
                          selectedType  = t['label']!;
                          selectedIcon  = t['icon']!;
                          selectedColor = t['color']!;
                          if (nameCtrl.text.isEmpty ||
                              _accountTypes.any((x) => x['label'] == nameCtrl.text)) {
                            nameCtrl.text = t['label']!;
                          }
                        }),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(
                            color: active ? chipColor : AppColors.inputFill,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: active ? chipColor : AppColors.divider),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(t['icon']!, style: const TextStyle(fontSize: 16)),
                              const SizedBox(width: 6),
                              Text(t['label']!,
                                  style: TextStyle(
                                    color: active ? Colors.white : AppColors.textPrimary,
                                    fontWeight: FontWeight.w600, fontSize: 13,
                                  )),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 20),
                  TextField(
                    controller: nameCtrl,
                    decoration: InputDecoration(
                      labelText: 'Account Name',
                      hintText: 'e.g. HDFC Savings',
                      filled: true, fillColor: AppColors.inputFill,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: balanceCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      labelText: 'Starting Balance (₹)',
                      prefixText: '₹ ',
                      filled: true, fillColor: AppColors.inputFill,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  AnimatedTap(
                    onTap: () async {
                      final name    = nameCtrl.text.trim();
                      final balance = double.tryParse(balanceCtrl.text) ?? 0;
                      if (name.isEmpty) return;
                      final user = FirebaseAuth.instance.currentUser;
                      if (user == null) return;
                      await FirebaseFirestore.instance
                          .collection('users').doc(user.uid).collection('accounts')
                          .add({
                        'name': name, 'balance': balance, 'icon': selectedIcon,
                        'color': selectedColor, 'type': selectedType,
                        'createdAt': Timestamp.now(),
                      });
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      decoration: BoxDecoration(
                        gradient: AppColors.navyGradient,
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: AppColors.navyShadow,
                      ),
                      alignment: Alignment.center,
                      child: const Text('Add Account',
                          style: TextStyle(color: Colors.white,
                              fontWeight: FontWeight.w700, fontSize: 15)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _deleteAccount(String docId, String name) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete Account'),
        content: Text('Delete "$name"? This cannot be undone.'),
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
    if (user == null) return;
    await FirebaseFirestore.instance
        .collection('users').doc(user.uid).collection('accounts').doc(docId).delete();
  }

  @override
  Widget build(BuildContext context) {
    final stream = _accountsStream();
    return Scaffold(
      backgroundColor: AppColors.background,
      body: stream == null
          ? const Center(child: Text('Not logged in'))
          : StreamBuilder<QuerySnapshot>(
              stream: stream,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator(color: AppColors.accent));
                }
                final docs = snapshot.data?.docs ?? [];
                double netWorth = 0;
                for (final d in docs) {
                  netWorth += ((d.data() as Map)['balance'] as num?)?.toDouble() ?? 0;
                }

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
                              borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
                            ),
                            child: SafeArea(
                              bottom: false,
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
                                child: FadeSlideIn(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                       // ── ADDED: Back button row ──
                                      GestureDetector(
                                        onTap: () {
                                          if (Navigator.canPop(context)) {
                                            Navigator.pop(context);
                                          } else {
                                            Navigator.pushNamedAndRemoveUntil(
                                                context, '/main', (route) => false);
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
                                          const Text('Accounts',
                                              style: TextStyle(fontSize: 26,
                                                  fontWeight: FontWeight.w800, color: Colors.white)),
                                          AnimatedTap(
                                            onTap: _showAddAccount,
                                            child: Container(
                                              padding: const EdgeInsets.symmetric(
                                                  horizontal: 14, vertical: 9),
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
                                                      style: TextStyle(color: Colors.white,
                                                          fontWeight: FontWeight.w600, fontSize: 13)),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 20),
                                      // Net worth card
                                      Container(
                                        width: double.infinity,
                                        padding: const EdgeInsets.all(18),
                                        decoration: BoxDecoration(
                                          color: Colors.white.withValues(alpha: 0.1),
                                          borderRadius: BorderRadius.circular(18),
                                          border: Border.all(
                                              color: Colors.white.withValues(alpha: 0.15)),
                                        ),
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            const Text('Total Net Worth',
                                                style: TextStyle(color: Colors.white60, fontSize: 12)),
                                            const SizedBox(height: 6),
                                            AnimatedCounter(
                                              value: netWorth,
                                              style: const TextStyle(
                                                fontSize: 32, fontWeight: FontWeight.w800,
                                                color: Colors.white, letterSpacing: -0.5,
                                              ),
                                            ),
                                            const SizedBox(height: 6),
                                            Row(
                                              children: [
                                                const Icon(Icons.account_balance_wallet_outlined,
                                                    color: AppColors.accentLight, size: 14),
                                                const SizedBox(width: 4),
                                                Text(
                                                  '${docs.length} account${docs.length == 1 ? '' : 's'}',
                                                  style: const TextStyle(
                                                      color: AppColors.accentLight, fontSize: 12),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),

                        // ── Account list ──
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(16, 20, 16, 100),
                          sliver: docs.isEmpty
                              ? SliverToBoxAdapter(
                                  child: FadeSlideIn(
                                    child: _EmptyState(onAdd: _showAddAccount),
                                  ),
                                )
                              : SliverList(
                                  delegate: SliverChildBuilderDelegate(
                                    (context, index) {
                                      final doc  = docs[index];
                                      final data = doc.data() as Map<String, dynamic>;
                                      final storedName = (data['name'] ?? 'Account').toString();
                                      return FadeSlideIn(
                                        delay: Duration(milliseconds: index * 60),
                                        child: _AccountCard(
                                          docId: doc.id, data: data, format: _fmt,
                                          onTap: () => Navigator.push(context,
                                              MaterialPageRoute(builder: (_) =>
                                                  AccountDetailsScreen(accountName: storedName))),
                                          onDelete: () => _deleteAccount(doc.id, storedName),
                                        ),
                                      );
                                    },
                                    childCount: docs.length,
                                  ),
                                ),
                        ),
                      ],
                    ),

                    // FAB
                    Positioned(
                      bottom: 20, right: 20,
                      child: AnimatedTap(
                        onTap: _showAddAccount,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                          decoration: BoxDecoration(
                            gradient: AppColors.accentGradient,
                            borderRadius: BorderRadius.circular(20),
                            boxShadow: AppColors.accentShadow,
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.add, color: Colors.white, size: 20),
                              SizedBox(width: 8),
                              Text('Add Account',
                                  style: TextStyle(color: Colors.white,
                                      fontWeight: FontWeight.w700)),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
    );
  }
}

class _AccountCard extends StatelessWidget {
  final String docId;
  final Map<String, dynamic> data;
  final NumberFormat format;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  const _AccountCard({
    required this.docId, required this.data, required this.format,
    required this.onTap, required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final name    = (data['name']    ?? 'Account').toString();
    final balance = (data['balance'] as num?)?.toDouble() ?? 0;
    final icon    = (data['icon']    ?? '💰').toString();
    final type    = (data['type']    ?? '').toString();

    Color accentColor;
    try { accentColor = Color(int.parse('0xFF${data['color'] ?? '4CAF50'}')); }
    catch (_) { accentColor = AppColors.accent; }

    return AnimatedTap(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          boxShadow: AppColors.cardShadow,
        ),
        child: Row(
          children: [
            Container(
              width: 50, height: 50,
              decoration: BoxDecoration(
                color: accentColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Center(child: Text(icon, style: const TextStyle(fontSize: 24))),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name, style: const TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                  if (type.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(type, style: const TextStyle(fontSize: 12, color: AppColors.textHint)),
                  ],
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  format.format(balance),
                  style: TextStyle(
                    fontSize: 17, fontWeight: FontWeight.w800,
                    color: balance < 0 ? AppColors.error : accentColor,
                  ),
                ),
                const SizedBox(height: 2),
                const Icon(Icons.chevron_right, color: AppColors.textHint, size: 18),
              ],
            ),
            const SizedBox(width: 4),
            GestureDetector(
              onTap: onDelete,
              child: const Icon(Icons.delete_outline, color: AppColors.textHint, size: 20),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final VoidCallback onAdd;
  const _EmptyState({required this.onAdd});

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 60),
          child: Column(
            children: [
              const Text('💰', style: TextStyle(fontSize: 56)),
              const SizedBox(height: 16),
              const Text('No accounts yet',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary)),
              const SizedBox(height: 8),
              const Text('Add your cash, bank or wallet accounts\nto start tracking balances.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.textHint, fontSize: 14)),
              const SizedBox(height: 28),
              FinButton(label: 'Add First Account', onPressed: onAdd, width: 200),
            ],
          ),
        ),
      );
}
