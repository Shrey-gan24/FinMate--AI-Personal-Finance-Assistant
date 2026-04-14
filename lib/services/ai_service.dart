import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

class AIService {
  // ── Groq config ──────────────────────────────────────────────────────────
  static String get _apiKey => dotenv.env['GROQ_API_KEY'] ?? '';
  static const String _endpoint =
      'https://api.groq.com/openai/v1/chat/completions';
  static const String _model = 'llama-3.1-8b-instant'; // ✅ active model

  // ── Fetch all user data from Firestore (RAG) ─────────────────────────────
  static Future<Map<String, dynamic>> _getUserContext() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return {};

    final uid     = user.uid;
    final userRef = FirebaseFirestore.instance.collection('users').doc(uid);
    final now     = DateTime.now();
    final fmt     = NumberFormat.currency(
        locale: 'en_IN', symbol: '₹', decimalDigits: 0);

    try {
      final results = await Future.wait([
        userRef.get(),
        userRef.collection('transactions').get(),
        userRef.collection('budgets').get(),
        userRef.collection('goals').get(),
        userRef.collection('reminders').get(),
        userRef.collection('accounts').get(),
      ]);

      final userDoc      = results[0] as DocumentSnapshot;
      final txSnap       = results[1] as QuerySnapshot;
      final budgetSnap   = results[2] as QuerySnapshot;
      final goalSnap     = results[3] as QuerySnapshot;
      final reminderSnap = results[4] as QuerySnapshot;
      final accountSnap  = results[5] as QuerySnapshot;

      final userData = userDoc.data() as Map<String, dynamic>? ?? {};

      final monthStart     = DateTime(now.year, now.month, 1);
      final lastMonthStart = DateTime(now.year, now.month - 1, 1);

      double incomeThisMonth  = 0;
      double expenseThisMonth = 0;
      double incomeLastMonth  = 0;
      double expenseLastMonth = 0;
      Map<String, double> catThisMonth = {};
      Map<String, double> catLastMonth = {};
      final List<Map<String, dynamic>> recentTx = [];

      for (final doc in txSnap.docs) {
        final d      = doc.data() as Map<String, dynamic>;
        final amount = (d['amount'] as num?)?.toDouble() ?? 0;
        final type   = d['type']?.toString() ?? 'expense';
        final cat    = d['category']?.toString() ?? 'Other';
        final ts     = d['date'] as Timestamp?;
        final date   = ts?.toDate() ?? DateTime.now();

        if (!date.isBefore(monthStart)) {
          if (type == 'income') incomeThisMonth += amount;
          if (type == 'expense') {
            expenseThisMonth += amount;
            catThisMonth[cat] = (catThisMonth[cat] ?? 0) + amount;
          }
        } else if (!date.isBefore(lastMonthStart)) {
          if (type == 'income') incomeLastMonth += amount;
          if (type == 'expense') {
            expenseLastMonth += amount;
            catLastMonth[cat] = (catLastMonth[cat] ?? 0) + amount;
          }
        }

        if (recentTx.length < 10) {
          recentTx.add({
            'title'   : d['title'] ?? '',
            'amount'  : amount,
            'type'    : type,
            'category': cat,
            'date'    : date.toString().substring(0, 10),
          });
        }
      }

      final sortedCats = catThisMonth.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));

      final List<Map<String, dynamic>> budgets = [];
      for (final doc in budgetSnap.docs) {
        final d     = doc.data() as Map<String, dynamic>;
        final cat   = d['category']?.toString() ?? '';
        final limit = (d['limit'] as num?)?.toDouble() ?? 0;
        final spent = catThisMonth[cat] ?? 0;
        budgets.add({
          'category': cat,
          'limit'   : fmt.format(limit),
          'spent'   : fmt.format(spent),
          'pct'     : limit > 0
              ? '${(spent / limit * 100).toStringAsFixed(0)}%'
              : '0%',
          'exceeded': spent > limit,
        });
      }

      final List<Map<String, dynamic>> goals = [];
      for (final doc in goalSnap.docs) {
        final d       = doc.data() as Map<String, dynamic>;
        final target  = (d['targetAmount'] as num?)?.toDouble() ?? 0;
        final saved   = (d['savedAmount'] as num?)?.toDouble() ?? 0;
        final monthly = (d['monthlyContribution'] as num?)?.toDouble() ?? 0;
        goals.add({
          'name'    : d['name'] ?? '',
          'target'  : fmt.format(target),
          'saved'   : fmt.format(saved),
          'monthly' : fmt.format(monthly),
          'progress': target > 0
              ? '${(saved / target * 100).toStringAsFixed(0)}%'
              : '0%',
          'deadline': d['deadline'] != null
              ? (d['deadline'] as Timestamp)
                  .toDate()
                  .toString()
                  .substring(0, 10)
              : 'No deadline',
        });
      }

      final List<Map<String, dynamic>> reminders = [];
      for (final doc in reminderSnap.docs) {
        final d       = doc.data() as Map<String, dynamic>;
        if (d['paid'] == true) continue;
        final dueDate = (d['dueDate'] as Timestamp?)?.toDate();
        if (dueDate == null) continue;
        reminders.add({
          'title'  : d['title'] ?? '',
          'amount' : fmt.format((d['amount'] as num?)?.toDouble() ?? 0),
          'dueDate': dueDate.toString().substring(0, 10),
          'overdue': dueDate.isBefore(now),
        });
      }

      final List<Map<String, dynamic>> accounts = [];
      double totalNetWorth = 0;
      for (final doc in accountSnap.docs) {
        final d       = doc.data() as Map<String, dynamic>;
        final balance = (d['balance'] as num?)?.toDouble() ?? 0;
        totalNetWorth += balance;
        accounts.add({
          'name'   : d['name'] ?? '',
          'type'   : d['type'] ?? '',
          'balance': fmt.format(balance),
        });
      }

      final savingsThisMonth = incomeThisMonth - expenseThisMonth;
      final baseIncome =
          (userData['monthlyIncome'] as num?)?.toDouble() ?? 0;

      return {
        'userName'          : userData['name'] ?? 'User',
        'baseMonthlyIncome' : fmt.format(baseIncome),
        'currentMonth'      : DateTime(now.year, now.month)
            .toString()
            .substring(0, 7),
        'incomeThisMonth'   : fmt.format(incomeThisMonth),
        'expenseThisMonth'  : fmt.format(expenseThisMonth),
        'savingsThisMonth'  : fmt.format(savingsThisMonth),
        'savingsRate'       : incomeThisMonth > 0
            ? '${(savingsThisMonth / incomeThisMonth * 100).toStringAsFixed(1)}%'
            : '0%',
        'incomeLastMonth'   : fmt.format(incomeLastMonth),
        'expenseLastMonth'  : fmt.format(expenseLastMonth),
        'savingsLastMonth'  :
            fmt.format(incomeLastMonth - expenseLastMonth),
        'topCategories'     : sortedCats
            .take(5)
            .map((e) => '${e.key}: ${fmt.format(e.value)}')
            .toList(),
        'budgets'           : budgets,
        'goals'             : goals,
        'upcomingBills'     : reminders,
        'accounts'          : accounts,
        'totalNetWorth'     : fmt.format(totalNetWorth),
        'recentTransactions': recentTx,
      };
    } catch (e) {
      debugPrint('AIService context error: $e');
      return {};
    }
  }

  // ── Build system prompt with real user data ───────────────────────────────
  static String _buildSystemPrompt(Map<String, dynamic> ctx) {
    final buffer = StringBuffer();
    buffer.writeln('''
You are FinMate, a friendly and casual personal finance AI assistant.
Be casual and friendly like a smart friend who knows finance.
Use simple language, occasional emojis, keep responses concise (3-6 lines).
If user says hi/hey/bro respond casually and ask what they need.
ALWAYS base answers on the REAL USER DATA below — never make up numbers.

REAL USER FINANCIAL DATA:
''');

    if (ctx.isEmpty) {
      buffer.writeln(
          'No data available yet. Encourage user to add transactions.');
      return buffer.toString();
    }

    buffer.writeln('User: ${ctx['userName']}');
    buffer.writeln('Month: ${ctx['currentMonth']}');
    buffer.writeln('Base Monthly Income: ${ctx['baseMonthlyIncome']}');
    buffer.writeln('');
    buffer.writeln('THIS MONTH:');
    buffer.writeln('  Income: ${ctx['incomeThisMonth']}');
    buffer.writeln('  Expenses: ${ctx['expenseThisMonth']}');
    buffer.writeln(
        '  Savings: ${ctx['savingsThisMonth']} (${ctx['savingsRate']})');
    buffer.writeln('');
    buffer.writeln('LAST MONTH:');
    buffer.writeln('  Income: ${ctx['incomeLastMonth']}');
    buffer.writeln('  Expenses: ${ctx['expenseLastMonth']}');
    buffer.writeln('  Savings: ${ctx['savingsLastMonth']}');
    buffer.writeln('');

    final topCats = ctx['topCategories'] as List? ?? [];
    if (topCats.isNotEmpty) {
      buffer.writeln('TOP SPENDING CATEGORIES THIS MONTH:');
      for (final c in topCats) buffer.writeln('  - $c');
      buffer.writeln('');
    }

    final budgets = ctx['budgets'] as List? ?? [];
    if (budgets.isNotEmpty) {
      buffer.writeln('BUDGETS:');
      for (final b in budgets) {
        buffer.writeln(
            '  - ${b['category']}: spent ${b['spent']} of ${b['limit']} (${b['pct']})${b['exceeded'] == true ? ' EXCEEDED' : ''}');
      }
      buffer.writeln('');
    }

    final goals = ctx['goals'] as List? ?? [];
    if (goals.isNotEmpty) {
      buffer.writeln('SAVINGS GOALS:');
      for (final g in goals) {
        buffer.writeln(
            '  - ${g['name']}: saved ${g['saved']} of ${g['target']} (${g['progress']}) deadline ${g['deadline']}');
      }
      buffer.writeln('');
    }

    final bills = ctx['upcomingBills'] as List? ?? [];
    if (bills.isNotEmpty) {
      buffer.writeln('UPCOMING BILLS (unpaid):');
      for (final b in bills) {
        buffer.writeln(
            '  - ${b['title']}: ${b['amount']} due ${b['dueDate']}${b['overdue'] == true ? ' OVERDUE' : ''}');
      }
      buffer.writeln('');
    }

    final accounts = ctx['accounts'] as List? ?? [];
    if (accounts.isNotEmpty) {
      buffer.writeln('ACCOUNTS:');
      for (final a in accounts) {
        buffer.writeln('  - ${a['name']} (${a['type']}): ${a['balance']}');
      }
      buffer.writeln('Total Net Worth: ${ctx['totalNetWorth']}');
      buffer.writeln('');
    }

    final recent = ctx['recentTransactions'] as List? ?? [];
    if (recent.isNotEmpty) {
      buffer.writeln('RECENT TRANSACTIONS:');
      for (final t in recent) {
        buffer.writeln(
            '  - ${t['date']} | ${t['type']} | ${t['category']} | ${t['title']} | ₹${t['amount']}');
      }
    }

    buffer.writeln('''

RULES:
- Use real numbers above when answering
- For "can I afford X?" check savings, bills, goals then give YES/NO with reasoning
- For casual greetings respond warmly, don't dump all data
- Keep it short unless user asks for details
- Never say you don't have access to data
''');

    return buffer.toString();
  }

  // ── Main send message (Groq OpenAI-compatible API) ────────────────────────
  static Future<String> sendMessage(
    String userMessage,
    List<Map<String, String>> chatHistory,
  ) async {
    if (_apiKey.isEmpty) {
      return '⚠️ API key not found. Please add GROQ_API_KEY to your .env file.';
    }

    try {
      final ctx          = await _getUserContext();
      final systemPrompt = _buildSystemPrompt(ctx);

      final messages = <Map<String, dynamic>>[];

      messages.add({
        'role'   : 'system',
        'content': systemPrompt,
      });

      for (final msg in chatHistory) {
        messages.add({
          'role'   : msg['role'] == 'user' ? 'user' : 'assistant',
          'content': msg['content'],
        });
      }

      messages.add({
        'role'   : 'user',
        'content': userMessage,
      });

      debugPrint('AI_SERVICE: Sending to Groq...');

      final response = await http.post(
        Uri.parse(_endpoint),
        headers: {
          'Content-Type' : 'application/json',
          'Authorization': 'Bearer $_apiKey',
        },
        body: jsonEncode({
          'model'      : _model,
          'messages'   : messages,
          'temperature': 0.7,
          'max_tokens' : 500,
          'top_p'      : 0.9,
        }),
      );

      debugPrint('AI_SERVICE STATUS: ${response.statusCode}');

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final text = data['choices']?[0]?['message']?['content']
                as String? ??
            'Sorry, I could not generate a response.';
        return text.trim();
      } else {
        final error = jsonDecode(response.body);
        final msg   = error['error']?['message'] ?? 'Unknown error';
        debugPrint('AI_SERVICE ERROR: $msg');
        return '⚠️ AI error: $msg';
      }
    } catch (e) {
      debugPrint('AI_SERVICE EXCEPTION: $e');
      return '⚠️ Something went wrong: ${e.toString()}';
    }
  }

  // ── Suggested prompts ─────────────────────────────────────────────────────
  static List<String> getSuggestedPrompts() {
    return [
      'How much did I spend this month? 📊',
      'Can I afford a new phone? 📱',
      'How are my savings looking? 💰',
      'Which category am I overspending on?',
      'Compare this month vs last month',
      'Am I on track with my goals? 🎯',
    ];
  }
}
