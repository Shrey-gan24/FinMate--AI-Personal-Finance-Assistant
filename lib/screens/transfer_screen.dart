import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../utils/app_colors.dart';
import '../utils/app_theme.dart';
import '../widgets/fin_button.dart';

class TransferScreen extends StatefulWidget {
  const TransferScreen({super.key});

  @override
  State<TransferScreen> createState() => _TransferScreenState();
}

class _TransferScreenState extends State<TransferScreen> {

  String? _fromAccount;
  String? _toAccount;

  final _amountController = TextEditingController();
  final _noteController   = TextEditingController();

  Stream<QuerySnapshot>? getAccounts() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return null;
    return FirebaseFirestore.instance
        .collection("users")
        .doc(user.uid)
        .collection("accounts")
        .snapshots();
  }

  Future<void> _transferMoney() async {
    final amount = double.tryParse(_amountController.text);

    if (amount == null || amount <= 0) {
      _showError("Enter valid amount");
      return;
    }
    if (_fromAccount == null || _toAccount == null) {
      _showError("Please select both accounts");
      return;
    }
    if (_fromAccount == _toAccount) {
      _showError("Accounts must be different");
      return;
    }

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) throw Exception("User not logged in");

      final userRef         = FirebaseFirestore.instance.collection("users").doc(user.uid);
      final accountsRef     = userRef.collection("accounts");
      final transactionsRef = userRef.collection("transactions");

      final fromQuery = await accountsRef.where("name", isEqualTo: _fromAccount).limit(1).get();
      final toQuery   = await accountsRef.where("name", isEqualTo: _toAccount).limit(1).get();

      if (fromQuery.docs.isEmpty || toQuery.docs.isEmpty) {
        throw Exception("Account not found");
      }

      final fromDoc = fromQuery.docs.first;
      final toDoc   = toQuery.docs.first;

      await FirebaseFirestore.instance.runTransaction((transaction) async {
        final fromSnap = await transaction.get(fromDoc.reference);
        final toSnap   = await transaction.get(toDoc.reference);

        double fromBalance = (fromSnap.data()!["balance"] as num?)?.toDouble() ?? 0;
        double toBalance   = (toSnap.data()!["balance"]   as num?)?.toDouble() ?? 0;

        if (fromBalance < amount) throw Exception("Insufficient balance");

        transaction.update(fromDoc.reference, {"balance": fromBalance - amount});
        transaction.update(toDoc.reference,   {"balance": toBalance   + amount});

        transaction.set(transactionsRef.doc(), {
          "title": "Transfer to $_toAccount",
          "amount": amount, "type": "transfer_out", "category": "Transfer",
          "account": _fromAccount, "fromAccount": _fromAccount, "toAccount": _toAccount,
          "note": _noteController.text.trim(), "date": Timestamp.now(),
        });

        transaction.set(transactionsRef.doc(), {
          "title": "Transfer from $_fromAccount",
          "amount": amount, "type": "transfer_in", "category": "Transfer",
          "account": _toAccount, "fromAccount": _fromAccount, "toAccount": _toAccount,
          "note": _noteController.text.trim(), "date": Timestamp.now(),
        });
      });

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: const Text("Transfer completed"),
        backgroundColor: AppColors.income,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ));
      Navigator.pop(context);

    } catch (e) {
      String message = e.toString();
      if (message.contains("Insufficient")) message = "Insufficient balance";
      _showError(message);
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(message),
      backgroundColor: AppColors.error,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final stream = getAccounts();

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          // ── Gradient header with back button ──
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
                  // ── Back button ──
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      margin: const EdgeInsets.only(right: 14),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.arrow_back_ios_new_rounded,
                          color: Colors.white, size: 18),
                    ),
                  ),
                  // FIX: wrapped Column in Expanded to prevent right overflow
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: const [
                        Text(
                          'Transfer Money',
                          style: TextStyle(
                            fontSize: 22, fontWeight: FontWeight.w800,
                            color: Colors.white, letterSpacing: -0.5,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Move funds between your accounts',
                          style: TextStyle(fontSize: 13, color: Colors.white60),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          // ── Body ──
          Expanded(
            child: stream == null
                ? const Center(child: Text("User not logged in"))
                : StreamBuilder<QuerySnapshot>(
                    stream: stream,
                    builder: (context, snapshot) {
                      if (!snapshot.hasData) {
                        return const Center(
                            child: CircularProgressIndicator(color: AppColors.accent));
                      }

                      final accounts = snapshot.data!.docs;

                      return SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(20, 24, 20, 40),
                        physics: const BouncingScrollPhysics(),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [

                            // Amount field
                            FadeSlideIn(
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
                                    const Text('Amount',
                                        style: TextStyle(
                                          fontSize: 12, fontWeight: FontWeight.w600,
                                          color: AppColors.textHint, letterSpacing: 0.5,
                                        )),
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
                                              gradient: AppColors.navyGradient,
                                              borderRadius: BorderRadius.circular(10),
                                            ),
                                            child: const Center(
                                              child: Text('₹',
                                                  style: TextStyle(
                                                      color: Colors.white,
                                                      fontWeight: FontWeight.w800,
                                                      fontSize: 18)),
                                            ),
                                          ),
                                          Expanded(
                                            child: TextField(
                                              controller: _amountController,
                                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                              style: const TextStyle(
                                                fontSize: 28, fontWeight: FontWeight.w800,
                                                color: AppColors.textPrimary, letterSpacing: -0.5,
                                              ),
                                              decoration: const InputDecoration(
                                                hintText: '0.00',
                                                hintStyle: TextStyle(
                                                  fontSize: 28, fontWeight: FontWeight.w300,
                                                  color: AppColors.divider,
                                                ),
                                                border: InputBorder.none,
                                                enabledBorder: InputBorder.none,
                                                focusedBorder: InputBorder.none,
                                                filled: false,
                                                contentPadding: EdgeInsets.symmetric(vertical: 14),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),

                            const SizedBox(height: 16),

                            // From account
                            FadeSlideIn(
                              delay: const Duration(milliseconds: 80),
                              child: Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(20),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(20),
                                  boxShadow: AppColors.cardShadow,
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text('From Account',
                                        style: TextStyle(
                                          fontSize: 12, fontWeight: FontWeight.w600,
                                          color: AppColors.textHint, letterSpacing: 0.5,
                                        )),
                                    const SizedBox(height: 12),
                                    Wrap(
                                      spacing: 8, runSpacing: 8,
                                      children: accounts.map((doc) {
                                        final data = doc.data() as Map<String, dynamic>;
                                        final name = data["name"]?.toString() ?? '';
                                        final selected = _fromAccount == name;
                                        return GestureDetector(
                                          onTap: () => setState(() => _fromAccount = name),
                                          child: AnimatedContainer(
                                            duration: const Duration(milliseconds: 180),
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 16, vertical: 10),
                                            decoration: BoxDecoration(
                                              gradient: selected ? AppColors.navyGradient : null,
                                              color: selected ? null : AppColors.inputFill,
                                              borderRadius: BorderRadius.circular(12),
                                              border: Border.all(
                                                color: selected
                                                    ? AppColors.navy
                                                    : AppColors.divider,
                                              ),
                                            ),
                                            child: Text(name,
                                                style: TextStyle(
                                                  color: selected
                                                      ? Colors.white
                                                      : AppColors.textPrimary,
                                                  fontWeight: FontWeight.w600,
                                                  fontSize: 13,
                                                )),
                                          ),
                                        );
                                      }).toList(),
                                    ),
                                  ],
                                ),
                              ),
                            ),

                            const SizedBox(height: 16),

                            // Arrow indicator
                            Center(
                              child: Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  gradient: AppColors.accentGradient,
                                  shape: BoxShape.circle,
                                  boxShadow: AppColors.accentShadow,
                                ),
                                child: const Icon(Icons.arrow_downward_rounded,
                                    color: Colors.white, size: 20),
                              ),
                            ),

                            const SizedBox(height: 16),

                            // To account
                            FadeSlideIn(
                              delay: const Duration(milliseconds: 160),
                              child: Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(20),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(20),
                                  boxShadow: AppColors.cardShadow,
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text('To Account',
                                        style: TextStyle(
                                          fontSize: 12, fontWeight: FontWeight.w600,
                                          color: AppColors.textHint, letterSpacing: 0.5,
                                        )),
                                    const SizedBox(height: 12),
                                    Wrap(
                                      spacing: 8, runSpacing: 8,
                                      children: accounts.map((doc) {
                                        final data = doc.data() as Map<String, dynamic>;
                                        final name = data["name"]?.toString() ?? '';
                                        final selected = _toAccount == name;
                                        return GestureDetector(
                                          onTap: () => setState(() => _toAccount = name),
                                          child: AnimatedContainer(
                                            duration: const Duration(milliseconds: 180),
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 16, vertical: 10),
                                            decoration: BoxDecoration(
                                              gradient: selected ? AppColors.accentGradient : null,
                                              color: selected ? null : AppColors.inputFill,
                                              borderRadius: BorderRadius.circular(12),
                                              border: Border.all(
                                                color: selected
                                                    ? AppColors.accent
                                                    : AppColors.divider,
                                              ),
                                            ),
                                            child: Text(name,
                                                style: TextStyle(
                                                  color: selected
                                                      ? Colors.white
                                                      : AppColors.textPrimary,
                                                  fontWeight: FontWeight.w600,
                                                  fontSize: 13,
                                                )),
                                          ),
                                        );
                                      }).toList(),
                                    ),
                                  ],
                                ),
                              ),
                            ),

                            const SizedBox(height: 16),

                            // Note field
                            FadeSlideIn(
                              delay: const Duration(milliseconds: 240),
                              child: Container(
                                padding: const EdgeInsets.all(20),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(20),
                                  boxShadow: AppColors.cardShadow,
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text('Note (optional)',
                                        style: TextStyle(
                                          fontSize: 12, fontWeight: FontWeight.w600,
                                          color: AppColors.textHint, letterSpacing: 0.5,
                                        )),
                                    const SizedBox(height: 8),
                                    TextField(
                                      controller: _noteController,
                                      decoration: InputDecoration(
                                        hintText: 'Add a note...',
                                        prefixIcon: const Icon(Icons.notes_rounded,
                                            color: AppColors.accent, size: 18),
                                        filled: true,
                                        fillColor: AppColors.inputFill,
                                        border: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(12),
                                          borderSide: BorderSide.none,
                                        ),
                                        enabledBorder: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(12),
                                          borderSide: const BorderSide(color: AppColors.divider),
                                        ),
                                        focusedBorder: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(12),
                                          borderSide: const BorderSide(
                                              color: AppColors.accent, width: 1.5),
                                        ),
                                        contentPadding: const EdgeInsets.symmetric(
                                            horizontal: 14, vertical: 13),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),

                            const SizedBox(height: 28),

                            // Transfer button
                            FadeSlideIn(
                              delay: const Duration(milliseconds: 300),
                              child: AnimatedTap(
                                onTap: _transferMoney,
                                child: Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.symmetric(vertical: 17),
                                  decoration: BoxDecoration(
                                    gradient: AppColors.navyGradient,
                                    borderRadius: BorderRadius.circular(18),
                                    boxShadow: AppColors.navyShadow,
                                  ),
                                  child: const Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(Icons.swap_horiz_rounded,
                                          color: Colors.white, size: 20),
                                      SizedBox(width: 8),
                                      Text('Transfer',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w700,
                                            fontSize: 16,
                                          )),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
