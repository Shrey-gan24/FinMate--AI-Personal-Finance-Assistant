import 'dart:io';

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image_picker/image_picker.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

import '../utils/app_colors.dart';
import '../utils/app_theme.dart';
import '../services/ai_transaction_parser.dart';
import '../services/receipt_ocr_service.dart';
import '../services/receipt_parser.dart';
import '../services/gamification_service.dart';

class AddTransactionScreen extends StatefulWidget {
  const AddTransactionScreen({super.key});

  @override
  State<AddTransactionScreen> createState() => _AddTransactionScreenState();
}

class _AddTransactionScreenState extends State<AddTransactionScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  String  _type             = 'expense';
  String  _selectedCategory = 'Other';
  String? _selectedAccountName;

  // Accounts loaded from Firestore
  List<Map<String, dynamic>> _accounts = [];
  bool _accountsLoading = true;

  final _amountController = TextEditingController();
  final _titleController  = TextEditingController();
  final _noteController   = TextEditingController();

  // Receipt fields
  final _receiptStoreCtrl  = TextEditingController();
  final _receiptAmountCtrl = TextEditingController();
  String  _receiptCategory = 'Other';
  String? _receiptAccountName;

  final stt.SpeechToText _speech = stt.SpeechToText();
  bool   _isListening            = false;
  bool   _waitingForConfirmation = false;
  bool   _speechInitialised      = false;
  String _voiceText              = '';
  Map<String, dynamic>? _voiceSummary;

  final ImagePicker _imagePicker = ImagePicker();
  File?   _receiptImage;
  bool    _isProcessingReceipt = false;
  bool    _receiptSummaryReady = false;
  String? _receiptError;

  static const List<String> _categories = [
    'Food', 'Transport', 'Shopping', 'Bills',
    'Health', 'Entertainment', 'Other',
  ];

  static const Map<String, String> _categoryEmojis = {
    'Food': '🍕', 'Transport': '🚗', 'Shopping': '🛍️',
    'Bills': '💡', 'Health': '🏥', 'Entertainment': '🎬', 'Other': '📦',
  };

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadAccounts();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _amountController.dispose();
    _titleController.dispose();
    _noteController.dispose();
    _receiptStoreCtrl.dispose();
    _receiptAmountCtrl.dispose();
    _speech.stop();
    super.dispose();
  }

  // ── Load accounts from Firestore ──────────────────────────────────────────
  Future<void> _loadAccounts() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) { setState(() => _accountsLoading = false); return; }
    try {
      final snap = await FirebaseFirestore.instance
          .collection('users').doc(user.uid).collection('accounts')
          .orderBy('createdAt').get();

      final accounts = snap.docs.map((d) {
        final data = d.data();
        return {
          'id'   : d.id,
          'name' : (data['name'] ?? 'Account').toString(),
          'icon' : (data['icon'] ?? '💰').toString(),
          'color': (data['color'] ?? '4CAF50').toString(),
        };
      }).toList();

      if (mounted) {
        setState(() {
          _accounts        = accounts;
          _accountsLoading = false;
          if (accounts.isNotEmpty) {
            _selectedAccountName ??= accounts.first['name'];
            _receiptAccountName  ??= accounts.first['name'];
          }
        });
      }
    } catch (_) {
      if (mounted) setState(() => _accountsLoading = false);
    }
  }

  // ── Voice ──────────────────────────────────────────────────────────────────
  Future<void> _startListening() async {
    if (!_speechInitialised) {
      _speechInitialised = await _speech.initialize(
        onStatus: _onSpeechStatus,
        onError:  (e) => debugPrint('SPEECH ERROR: $e'),
      );
    }
    if (!_speechInitialised) return;
    setState(() {
      _isListening = true; _voiceText = '';
      _voiceSummary = null; _waitingForConfirmation = false;
    });
    _speech.listen(onResult: _handleVoiceResult, pauseFor: const Duration(seconds: 5));
  }

  void _onSpeechStatus(String status) {
    if (_waitingForConfirmation && (status == 'done' || status == 'notListening')) {
      Future.delayed(const Duration(milliseconds: 300), () {
        if (_waitingForConfirmation && mounted) _listenForConfirmation();
      });
    }
  }

  void _listenForConfirmation() {
    if (!_speechInitialised) return;
    _speech.listen(onResult: _handleVoiceResult, pauseFor: const Duration(seconds: 5));
  }

  void _stopListening() {
    _speech.stop();
    setState(() { _isListening = false; _waitingForConfirmation = false; });
  }

  void _handleVoiceResult(result) async {
    final recognised = result.recognizedWords as String;
    setState(() => _voiceText = recognised);
    final lower = recognised.toLowerCase().trim();
    if (_waitingForConfirmation) {
      if (lower.contains('save')) {
        _speech.stop();
        setState(() { _isListening = false; _waitingForConfirmation = false; });
        _saveTransaction(); return;
      }
      if (lower.contains('cancel') || lower.contains('discard')) {
        _speech.stop();
        setState(() { _voiceSummary = null; _voiceText = ''; _isListening = false; _waitingForConfirmation = false; });
        return;
      }
      return;
    }
    if (lower.contains('save') || lower.contains('cancel')) return;
    if (result.finalResult) {
      if (recognised.trim().length < 3) return;
      final data = await AITransactionParser.parseTransaction(recognised);
      // Match voice account to real account
      final voiceAcc = data['account']?.toString() ?? '';
      String? matched;
      for (final acc in _accounts) {
        if ((acc['name'] as String).toLowerCase() == voiceAcc.toLowerCase()) {
          matched = acc['name']; break;
        }
      }
      matched ??= _accounts.isNotEmpty ? _accounts.first['name'] : 'Cash';
      setState(() {
        _titleController.text  = data['item']?.toString()   ?? '';
        _amountController.text = data['amount']?.toString() ?? '';
        _selectedCategory      = data['category']           ?? 'Other';
        _selectedAccountName   = matched;
        _type                  = data['type']               ?? 'expense';
        _voiceSummary = {
          'item': _titleController.text, 'amount': _amountController.text,
          'category': _selectedCategory, 'account': _selectedAccountName,
        };
        _waitingForConfirmation = true;
      });
      _listenForConfirmation();
    }
  }

  // ── Save ───────────────────────────────────────────────────────────────────
  Future<void> _saveTransaction() async {
    final amount = double.tryParse(_amountController.text);
    if (amount == null || _titleController.text.trim().isEmpty) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: const Text('Please fill in title and amount'),
        backgroundColor: AppColors.error, behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ));
      return;
    }
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    final userRef     = FirebaseFirestore.instance.collection('users').doc(user.uid);
    final accountName = _selectedAccountName ?? (_accounts.isNotEmpty ? _accounts.first['name'] : 'Cash');

    String? resolvedId;
    for (final acc in _accounts) {
      if ((acc['name'] as String).toLowerCase() == accountName.toLowerCase()) {
        resolvedId = acc['id']; break;
      }
    }

    final txRef = userRef.collection('transactions').doc();
    if (resolvedId != null) {
      final accRef = userRef.collection('accounts').doc(resolvedId);
      await FirebaseFirestore.instance.runTransaction((t) async {
        final snap    = await t.get(accRef);
        double balance = (snap.data()?['balance'] as num?)?.toDouble() ?? 0;
        // ✅ Income → adds to account balance, Expense → deducts
        balance += _type == 'expense' ? -amount : amount;
        t.update(accRef, {'balance': balance});
        t.set(txRef, _payload(amount, resolvedId, accountName));
      });
    } else {
      await txRef.set(_payload(amount, null, accountName));
    }

    await GamificationService.awardTransactionCoins();

    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(
        _type == 'income'
            ? '✓  ₹${amount.toStringAsFixed(0)} added to $accountName'
            : '✓  ₹${amount.toStringAsFixed(0)} deducted from $accountName',
      ),
      backgroundColor: _type == 'income' ? AppColors.income : AppColors.navy,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ));

    _amountController.clear(); _titleController.clear(); _noteController.clear();
    setState(() { _voiceSummary = null; _voiceText = ''; _waitingForConfirmation = false; });
  }

  Map<String, dynamic> _payload(double amount, String? accountId, String accountName) => {
    'title': _titleController.text.trim(), 'amount': amount,
    'category': _selectedCategory, 'account': accountName,
    'accountId': accountId, 'type': _type,
    'note': _noteController.text.trim(), 'date': Timestamp.now(),
  };

  Future<void> _saveReceiptTransaction() async {
    _titleController.text  = _receiptStoreCtrl.text.trim().isEmpty ? 'Receipt' : _receiptStoreCtrl.text.trim();
    _amountController.text = _receiptAmountCtrl.text.trim();
    _selectedCategory      = _receiptCategory;
    _selectedAccountName   = _receiptAccountName ?? (_accounts.isNotEmpty ? _accounts.first['name'] : 'Cash');
    _type                  = 'expense';
    _noteController.text   = 'Receipt Scan';
    await _saveTransaction();
    setState(() {
      _receiptImage = null; _receiptSummaryReady = false; _receiptError = null;
      _receiptStoreCtrl.clear(); _receiptAmountCtrl.clear();
      _receiptCategory    = 'Other';
      _receiptAccountName = _accounts.isNotEmpty ? _accounts.first['name'] : null;
    });
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final picked = await _imagePicker.pickImage(source: source, imageQuality: 85, maxWidth: 1920);
      if (picked == null) return;
      final file = File(picked.path);
      setState(() { _receiptImage = file; _receiptSummaryReady = false; _receiptError = null; });
      await _processReceipt(file);
    } catch (e) { setState(() => _receiptError = 'Could not open camera or gallery.'); }
  }

  Future<void> _processReceipt(File image) async {
    setState(() { _isProcessingReceipt = true; _receiptError = null; });
    try {
      final ocrText = await ReceiptOcrService.extractTextFromImage(image);
      if (ocrText.trim().isEmpty) {
        setState(() { _isProcessingReceipt = false; _receiptError = 'No text found. Try a clearer image.'; });
        return;
      }
      final parsed       = await ReceiptParser.parseReceipt(ocrText);
      final rawAmount    = parsed['amount'];
      final amountDouble = rawAmount is num ? rawAmount.toDouble() : double.tryParse(rawAmount?.toString() ?? '0') ?? 0.0;
      final storeName    = (parsed['store']?.toString() ?? '').trim();
      final displayStore = (storeName.isEmpty || storeName == 'Unknown Store') ? '' : storeName;
      final parsedCat    = parsed['category']?.toString() ?? 'Other';
      setState(() {
        _receiptStoreCtrl.text  = displayStore;
        _receiptAmountCtrl.text = amountDouble.toStringAsFixed(2);
        _receiptCategory        = _categories.contains(parsedCat) ? parsedCat : 'Other';
        _receiptAccountName     = _accounts.isNotEmpty ? _accounts.first['name'] : null;
        _receiptSummaryReady    = true;
        _isProcessingReceipt    = false;
      });
    } catch (e) { setState(() { _isProcessingReceipt = false; _receiptError = 'Failed to process receipt.'; }); }
  }

  // ── BUILD ──────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvoked: (didPop) {
        if (didPop) return;
        if (Navigator.canPop(context)) {
          Navigator.pop(context);
        } else {
          Navigator.pushReplacementNamed(context, '/home');
        }
      },
      child: Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(22, 56, 22, 24),
            decoration: const BoxDecoration(
              gradient: AppColors.navyGradient,
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
            ),
            child: FadeSlideIn(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  GestureDetector(
                    onTap: () {
                      if (Navigator.canPop(context)) {
                        Navigator.pop(context);
                      } else {
                        Navigator.pushReplacementNamed(context, '/home');
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.arrow_back_ios_new_rounded,
                        color: Colors.white,
                        size: 18,
                      ),
                    ),
                  ),
                  const Text('Add Transaction', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: Colors.white, letterSpacing: -0.5)),
                  const SizedBox(height: 4),
                  const Text('Track your income & expenses', style: TextStyle(fontSize: 13, color: Colors.white60)),
                ],
              ),
            ),
          ),
          Container(
            color: Colors.white,
            child: TabBar(
              controller: _tabController,
              indicatorColor: AppColors.accent, indicatorWeight: 3,
              labelColor: AppColors.navy, unselectedLabelColor: AppColors.textHint,
              labelStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
              tabs: const [Tab(text: 'Manual'), Tab(text: 'Voice'), Tab(text: 'Scan')],
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [_buildManualTab(), _buildVoiceTab(), _buildScanTab()],
            ),
          ),
        ],
      ),
      ),
    );
  }

  // ── Manual Tab ─────────────────────────────────────────────────────────────
  Widget _buildManualTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 40),
      physics: const BouncingScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FadeSlideIn(child: _typeToggle()),
          const SizedBox(height: 20),
          FadeSlideIn(
            delay: const Duration(milliseconds: 80),
            child: Container(
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), boxShadow: AppColors.cardShadow),
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Amount', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textHint, letterSpacing: 0.5)),
                  const SizedBox(height: 8),
                  Container(
                    decoration: BoxDecoration(color: AppColors.inputFill, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.divider)),
                    child: Row(
                      children: [
                        Container(
                          margin: const EdgeInsets.all(8), width: 40, height: 40,
                          decoration: BoxDecoration(
                            gradient: _type == 'expense' ? AppColors.expenseGradient : AppColors.incomeGradient,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Center(child: Text('₹', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 18))),
                        ),
                        Expanded(
                          child: TextField(
                            controller: _amountController,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: AppColors.textPrimary, letterSpacing: -0.5),
                            decoration: const InputDecoration(
                              hintText: '0.00',
                              hintStyle: TextStyle(fontSize: 28, fontWeight: FontWeight.w300, color: AppColors.divider),
                              border: InputBorder.none, enabledBorder: InputBorder.none, focusedBorder: InputBorder.none,
                              filled: false, contentPadding: EdgeInsets.symmetric(vertical: 14),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  const Divider(height: 1),
                  const SizedBox(height: 18),
                  _neatField(controller: _titleController, label: 'Title', hint: 'e.g. Groceries at BigBazaar', icon: Icons.edit_note_rounded),
                  const SizedBox(height: 14),
                  _neatCategoryDropdown(),
                  const SizedBox(height: 14),
                  _neatAccountDropdown(),
                  const SizedBox(height: 14),
                  _neatField(controller: _noteController, label: 'Note (optional)', hint: 'Add a note...', icon: Icons.notes_rounded, maxLines: 2),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          FadeSlideIn(
            delay: const Duration(milliseconds: 200),
            child: AnimatedTap(
              onTap: _saveTransaction,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 17),
                decoration: BoxDecoration(
                  gradient: _type == 'expense' ? AppColors.navyGradient : AppColors.incomeGradient,
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: _type == 'expense' ? AppColors.navyShadow : AppColors.accentShadow,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(_type == 'expense' ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded, color: Colors.white, size: 18),
                    const SizedBox(width: 8),
                    Text(_type == 'expense' ? 'Save Expense' : 'Save Income',
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16)),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Account dropdown (Firestore-powered) ──────────────────────────────────
  Widget _neatAccountDropdown() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Text('Account', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textHint, letterSpacing: 0.5)),
            const SizedBox(width: 6),
            Text(
              _type == 'income' ? '← money goes INTO' : '← deducted from',
              style: TextStyle(fontSize: 10, color: _type == 'income' ? AppColors.income : AppColors.expense, fontWeight: FontWeight.w500),
            ),
          ],
        ),
        const SizedBox(height: 6),
        if (_accountsLoading)
          Container(
            height: 50,
            decoration: BoxDecoration(color: AppColors.inputFill, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.divider)),
            child: const Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.accent))),
          )
        else if (_accounts.isEmpty)
          GestureDetector(
            onTap: () => Navigator.pushNamed(context, '/accounts'),
            child: Container(
              height: 50,
              decoration: BoxDecoration(
                color: AppColors.warning.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.warning.withValues(alpha: 0.4)),
              ),
              child: const Row(children: [
                SizedBox(width: 14),
                Icon(Icons.add_circle_outline, color: AppColors.warning, size: 18),
                SizedBox(width: 8),
                Text('No accounts — tap to add one', style: TextStyle(color: AppColors.warning, fontSize: 13, fontWeight: FontWeight.w500)),
              ]),
            ),
          )
        else
          DropdownButtonFormField<String>(
            value: _accounts.any((a) => a['name'] == _selectedAccountName) ? _selectedAccountName : _accounts.first['name'],
            items: _accounts.map((acc) {
              Color accColor;
              try { accColor = Color(int.parse('0xFF${acc['color']}')); } catch (_) { accColor = AppColors.accent; }
              return DropdownMenuItem<String>(
                value: acc['name'] as String,
                child: Row(children: [
                  Container(
                    width: 28, height: 28,
                    decoration: BoxDecoration(color: accColor.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(8)),
                    child: Center(child: Text(acc['icon'] as String, style: const TextStyle(fontSize: 14))),
                  ),
                  const SizedBox(width: 10),
                  Text(acc['name'] as String, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
                ]),
              );
            }).toList(),
            onChanged: (v) => setState(() => _selectedAccountName = v),
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.account_balance_wallet_outlined, color: AppColors.accent, size: 18),
              filled: true, fillColor: AppColors.inputFill,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.divider)),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.accent, width: 1.5)),
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            ),
          ),
      ],
    );
  }

  Widget _neatField({required TextEditingController controller, required String label, required String hint, required IconData icon, int maxLines = 1, TextInputType? keyboard, ValueChanged<String>? onChanged}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textHint, letterSpacing: 0.5)),
        const SizedBox(height: 6),
        TextField(
          controller: controller, maxLines: maxLines, keyboardType: keyboard, onChanged: onChanged,
          decoration: InputDecoration(
            hintText: hint, prefixIcon: Icon(icon, color: AppColors.accent, size: 18),
            filled: true, fillColor: AppColors.inputFill,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.divider)),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.accent, width: 1.5)),
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          ),
        ),
      ],
    );
  }

  Widget _neatCategoryDropdown() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Category', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textHint, letterSpacing: 0.5)),
        const SizedBox(height: 6),
        DropdownButtonFormField<String>(
          value: _categories.contains(_selectedCategory) ? _selectedCategory : 'Other',
          items: _categories.map((c) => DropdownMenuItem(value: c, child: Text('${_categoryEmojis[c] ?? '📦'}  $c', style: const TextStyle(fontSize: 14)))).toList(),
          onChanged: (v) => setState(() => _selectedCategory = v ?? 'Other'),
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.category_outlined, color: AppColors.accent, size: 18),
            filled: true, fillColor: AppColors.inputFill,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.divider)),
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          ),
        ),
      ],
    );
  }

  // ── Voice Tab ──────────────────────────────────────────────────────────────
  Widget _buildVoiceTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 30, 16, 40),
      child: Column(children: [
        FadeSlideIn(
          child: AnimatedTap(
            onTap: _isListening ? _stopListening : _startListening,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              width: 100, height: 100,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: _isListening ? AppColors.accentGradient : const LinearGradient(colors: [Color(0xFFEEEEEE), Color(0xFFE0E0E0)]),
                boxShadow: _isListening ? AppColors.accentShadow : [],
              ),
              child: Icon(_isListening ? Icons.mic : Icons.mic_none_rounded, size: 44, color: _isListening ? Colors.white : AppColors.textHint),
            ),
          ),
        ),
        const SizedBox(height: 20),
        FadeSlideIn(
          delay: const Duration(milliseconds: 100),
          child: Text(
            _isListening ? (_waitingForConfirmation ? "Say 'save' to confirm or 'cancel'" : 'Listening…') : 'Tap the mic and say\n"I bought chocolate for ₹20"',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 15, color: _isListening ? AppColors.accent : AppColors.textSecondary, fontWeight: FontWeight.w500),
          ),
        ),
        if (_voiceText.isNotEmpty) ...[
          const SizedBox(height: 16),
          Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: AppColors.inputFill, borderRadius: BorderRadius.circular(14)),
              child: Text('"$_voiceText"', textAlign: TextAlign.center, style: const TextStyle(fontSize: 15, fontStyle: FontStyle.italic))),
        ],
        if (_voiceSummary != null) ...[
          const SizedBox(height: 24),
          FadeSlideIn(
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), boxShadow: AppColors.cardShadow),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Row(children: [Text('🎤', style: TextStyle(fontSize: 18)), SizedBox(width: 8), Text('Voice Summary', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16))]),
                const SizedBox(height: 14), const Divider(), const SizedBox(height: 10),
                _summaryRow('Item', _voiceSummary!['item'].toString()),
                _summaryRow('Amount', '₹${_voiceSummary!['amount']}'),
                _summaryRow('Category', _voiceSummary!['category'].toString()),
                _summaryRow('Account', _voiceSummary!['account'].toString()),
                const SizedBox(height: 20),
                AnimatedTap(
                  onTap: _saveTransaction,
                  child: Container(
                    width: double.infinity, padding: const EdgeInsets.symmetric(vertical: 14),
                    decoration: BoxDecoration(gradient: AppColors.incomeGradient, borderRadius: BorderRadius.circular(14)),
                    child: const Center(child: Text('✓  Save Transaction', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700))),
                  ),
                ),
              ]),
            ),
          ),
        ],
      ]),
    );
  }

  Widget _summaryRow(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Text(label, style: const TextStyle(color: AppColors.textHint, fontSize: 13)),
      Text(value, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
    ]),
  );

  // ── Scan Tab ───────────────────────────────────────────────────────────────
  Widget _buildScanTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 40),
      physics: const BouncingScrollPhysics(),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        FadeSlideIn(
          child: Container(
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24), boxShadow: AppColors.cardShadow),
            child: Column(children: [
              Container(
                width: 72, height: 72,
                decoration: BoxDecoration(color: AppColors.accent.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(20)),
                child: const Icon(Icons.receipt_long_rounded, size: 36, color: AppColors.accent),
              ),
              const SizedBox(height: 14),
              const Text('Scan or upload a receipt', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
              const SizedBox(height: 4),
              const Text("We'll extract the details automatically", textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: AppColors.textHint)),
              const SizedBox(height: 24),
              // FIX: Use Expanded instead of fixed SizedBox(width: btnWidth) to prevent right overflow
              Row(
                children: [
                  Expanded(
                    child: AnimatedTap(
                      onTap: () => _pickImage(ImageSource.camera),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        decoration: BoxDecoration(
                          gradient: AppColors.navyGradient,
                          borderRadius: BorderRadius.circular(14),
                          boxShadow: AppColors.navyShadow,
                        ),
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.camera_alt_outlined, color: Colors.white, size: 18),
                            SizedBox(width: 6),
                            Text('Scan', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 14)),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: AnimatedTap(
                      onTap: () => _pickImage(ImageSource.gallery),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        decoration: BoxDecoration(
                          color: AppColors.accent.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.accent.withValues(alpha: 0.4)),
                        ),
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.photo_library_outlined, color: AppColors.accent, size: 18),
                            SizedBox(width: 6),
                            Text('Upload', style: TextStyle(color: AppColors.accent, fontWeight: FontWeight.w600, fontSize: 14)),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ]),
          ),
        ),
        if (_receiptImage != null) ...[
          const SizedBox(height: 16),
          ClipRRect(borderRadius: BorderRadius.circular(16), child: Image.file(_receiptImage!, height: 160, fit: BoxFit.cover)),
        ],
        if (_isProcessingReceipt) ...[
          const SizedBox(height: 24),
          const Center(child: CircularProgressIndicator(color: AppColors.accent)),
          const SizedBox(height: 12),
          const Text('Reading receipt…', textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
        ],
        if (_receiptError != null) ...[
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: AppColors.error.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)),
            child: Text(_receiptError!, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.error, fontSize: 14)),
          ),
        ],
        if (_receiptSummaryReady) ...[
          const SizedBox(height: 20),
          FadeSlideIn(
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), boxShadow: AppColors.cardShadow),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(color: AppColors.accent.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)),
                    child: const Icon(Icons.receipt_long, color: AppColors.accent, size: 18),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(child: Text('Receipt Details', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16))),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(color: AppColors.income.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(8)),
                    child: const Text('Edit if needed', style: TextStyle(fontSize: 11, color: AppColors.income, fontWeight: FontWeight.w500)),
                  ),
                ]),
                const SizedBox(height: 16),
                _summaryField(controller: _receiptStoreCtrl, label: 'Store / Title', hint: 'e.g. Restaurant', icon: Icons.store_outlined),
                const SizedBox(height: 12),
                _summaryField(controller: _receiptAmountCtrl, label: 'Amount (₹)', hint: '0.00', icon: Icons.currency_rupee, keyboard: const TextInputType.numberWithOptions(decimal: true)),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: _categories.contains(_receiptCategory) ? _receiptCategory : 'Other',
                  items: _categories.map((c) => DropdownMenuItem(value: c, child: Text('${_categoryEmojis[c] ?? '📦'} $c'))).toList(),
                  onChanged: (v) => setState(() => _receiptCategory = v ?? 'Other'),
                  decoration: InputDecoration(
                    labelText: 'Category',
                    prefixIcon: const Icon(Icons.category_outlined, color: AppColors.accent),
                    filled: true, fillColor: AppColors.inputFill,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                  ),
                ),
                const SizedBox(height: 12),
                if (_accounts.isNotEmpty)
                  DropdownButtonFormField<String>(
                    value: _accounts.any((a) => a['name'] == _receiptAccountName) ? _receiptAccountName : _accounts.first['name'],
                    items: _accounts.map((acc) => DropdownMenuItem<String>(
                      value: acc['name'] as String,
                      child: Row(children: [
                        Text(acc['icon'] as String, style: const TextStyle(fontSize: 16)),
                        const SizedBox(width: 8),
                        Text(acc['name'] as String),
                      ]),
                    )).toList(),
                    onChanged: (v) => setState(() => _receiptAccountName = v),
                    decoration: InputDecoration(
                      labelText: 'Account',
                      prefixIcon: const Icon(Icons.account_balance_wallet_outlined, color: AppColors.accent),
                      filled: true, fillColor: AppColors.inputFill,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                    ),
                  ),
                const SizedBox(height: 20),
                AnimatedTap(
                  onTap: _saveReceiptTransaction,
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    decoration: BoxDecoration(gradient: AppColors.navyGradient, borderRadius: BorderRadius.circular(14), boxShadow: AppColors.navyShadow),
                    child: const Center(child: Text('✓  Save Transaction', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15))),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: TextButton(
                    onPressed: () => setState(() {
                      _receiptImage = null; _receiptSummaryReady = false; _receiptError = null;
                      _receiptStoreCtrl.clear(); _receiptAmountCtrl.clear();
                      _receiptCategory = 'Other';
                      _receiptAccountName = _accounts.isNotEmpty ? _accounts.first['name'] : null;
                    }),
                    child: const Text('Discard & Rescan', style: TextStyle(color: AppColors.textSecondary)),
                  ),
                ),
              ]),
            ),
          ),
        ],
      ]),
    );
  }

  Widget _typeToggle() => Container(
    decoration: BoxDecoration(color: AppColors.inputFill, borderRadius: BorderRadius.circular(16)),
    padding: const EdgeInsets.all(4),
    child: Row(children: ['expense', 'income'].map((t) {
      final active = _type == t;
      final color  = t == 'expense' ? AppColors.expense : AppColors.income;
      final grad   = t == 'expense' ? AppColors.expenseGradient : AppColors.incomeGradient;
      return Expanded(child: AnimatedTap(onTap: () => setState(() => _type = t),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250), curve: Curves.easeInOut,
          padding: const EdgeInsets.symmetric(vertical: 13),
          decoration: BoxDecoration(gradient: active ? grad : null, color: active ? null : Colors.transparent, borderRadius: BorderRadius.circular(12),
              boxShadow: active ? [BoxShadow(color: color.withValues(alpha: 0.3), blurRadius: 8, offset: const Offset(0, 3))] : []),
          child: Center(child: Text(t == 'expense' ? '↑  Expense' : '↓  Income',
              style: TextStyle(color: active ? Colors.white : AppColors.textSecondary, fontWeight: FontWeight.w700, fontSize: 14))),
        )));
    }).toList()),
  );

  Widget _summaryField({required TextEditingController controller, required String label, required String hint, required IconData icon, TextInputType? keyboard}) =>
    TextField(controller: controller, keyboardType: keyboard,
      decoration: InputDecoration(labelText: label, hintText: hint, prefixIcon: Icon(icon, color: AppColors.accent, size: 20),
        filled: true, fillColor: AppColors.inputFill, border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none)));
}
