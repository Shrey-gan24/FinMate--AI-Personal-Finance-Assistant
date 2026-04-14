import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;

class AITransactionParser {
  // ── Read key from .env ────────────────────────────────────────────────────
  static String get _apiKey => dotenv.env['GEMINI_API_KEY'] ?? '';

  // ── ORIGINAL model (working before any changes) ───────────────────────────
  static String get _endpoint =>
      "https://generativelanguage.googleapis.com/v1beta/models/gemini-2.0-flash-lite:generateContent?key=$_apiKey";

  /// Main entry point: tries Gemini AI first, falls back to keyword parser.
  static Future<Map<String, dynamic>> parseTransaction(String text) async {
    final aiResult = await _parseWithAI(text);
    if (aiResult != null) return _normalise(aiResult);
    return _normalise(_fallbackParser(text));
  }

  // ── Normalise fields ──────────────────────────────────────────────────────

  static Map<String, dynamic> _normalise(Map<String, dynamic> data) {
    if (data["category"] is String) {
      final cat = (data["category"] as String).trim().toLowerCase();
      data["category"] =
          cat.isEmpty ? "Other" : cat[0].toUpperCase() + cat.substring(1);
    }
    if (data["account"] is String) {
      final acc = (data["account"] as String).trim().toLowerCase();
      data["account"] =
          acc.isEmpty ? "Cash" : acc[0].toUpperCase() + acc.substring(1);
    }
    if (data["amount"] is String) {
      data["amount"] = double.tryParse(data["amount"]) ?? 0;
    }
    if (data["item"] == null ||
        (data["item"] as String).trim().isEmpty) {
      data["item"] = "transaction";
    }
    return data;
  }

  // ── Gemini AI parser ──────────────────────────────────────────────────────

  static Future<Map<String, dynamic>?> _parseWithAI(String text) async {
    if (_apiKey.isEmpty) {
      debugPrint("GEMINI_API_KEY not set in .env");
      return null;
    }

    final prompt = """
Extract financial transaction information from this sentence.

Sentence: "$text"

Return ONLY valid JSON in this format:

{
 "item": "string",
 "amount": number,
 "type": "expense or income",
 "category": "Food / Transport / Shopping / Bills / Health / Entertainment / Other",
 "account": "cash or bank"
}

Rules:
- "item" must be ONLY the object bought or received. Do NOT include payment method words like cash, bank, upi, card, online.
- If the user bought something → type = "expense".
- If the user received money / salary / got paid → type = "income".
- Infer the category intelligently based on the item. NEVER return "Other" if the item clearly belongs to a known category.
- Category examples:
  • Food: mango, apple, banana, chocolate, bread, snacks, tea, coffee, lunch, dinner, breakfast, pizza, burger, grocery, milk, fruit, vegetables, rice, egg, chicken, fish, cake, juice, ice cream, biscuit, chips, sweets
  • Transport: bus, cab, taxi, uber, ola, fuel, petrol, diesel, metro, train, auto, rickshaw, flight, parking
  • Shopping: clothes, shirt, shoes, dress, bag, watch, amazon, flipkart, mall
  • Bills: electricity, water, gas, internet, wifi, phone, recharge, rent, emi, loan, insurance
  • Health: medicine, doctor, hospital, pharmacy, gym, dental
  • Entertainment: movie, netflix, spotify, game, concert, party, trip, holiday
- If account is not mentioned assume "cash".
- Do not include any explanation — return ONLY the JSON object.
""";

    try {
      final response = await http.post(
        Uri.parse(_endpoint),
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({
          "contents": [
            {
              "parts": [
                {"text": prompt}
              ]
            }
          ]
        }),
      );

      debugPrint("AI STATUS: ${response.statusCode}");
      debugPrint("AI RESPONSE: ${response.body}");

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final textResponse =
            data["candidates"][0]["content"]["parts"][0]["text"] as String;
        return _extractJson(textResponse);
      }
    } catch (e) {
      debugPrint("AI PARSER ERROR: $e");
    }
    return null;
  }

  // ── JSON extraction ───────────────────────────────────────────────────────

  static Map<String, dynamic>? _extractJson(String text) {
    try {
      String cleaned =
          text.replaceAll(RegExp(r'```json\s*', caseSensitive: false), '');
      cleaned = cleaned.replaceAll(RegExp(r'```'), '');
      final jsonStart = cleaned.indexOf('{');
      final jsonEnd   = cleaned.lastIndexOf('}');
      if (jsonStart == -1 || jsonEnd == -1 || jsonEnd <= jsonStart) return null;
      final jsonString = cleaned.substring(jsonStart, jsonEnd + 1);
      return jsonDecode(jsonString) as Map<String, dynamic>;
    } catch (e) {
      debugPrint("JSON EXTRACTION ERROR: $e");
      return null;
    }
  }

  // ── Fallback keyword parser ───────────────────────────────────────────────

  static Map<String, dynamic> _fallbackParser(String text) {
    final lower = text.toLowerCase();

    final amountMatch = RegExp(r'(\d+(?:\.\d+)?)').firstMatch(lower);
    final amount =
        amountMatch != null ? double.tryParse(amountMatch.group(1)!) ?? 0 : 0;

    final isIncome = lower.contains('received') ||
        lower.contains('salary') ||
        lower.contains('earned') ||
        lower.contains('got paid') ||
        lower.contains('income');
    final type = isIncome ? 'income' : 'expense';

    final account = lower.contains('bank') ||
            lower.contains('upi') ||
            lower.contains('card') ||
            lower.contains('online')
        ? 'bank'
        : 'cash';

    final category = _guessCategory(lower);

    String item = lower
        .replaceAll(
            RegExp(
                r'\b(i|bought|spent|paid|for|using|with|on|received|earned|got|a|an|the|rs|rupees|dollars|inr|via|through|from|in|by|cash|bank|upi|card|online|money|amount)\b'),
            '')
        .replaceAll(RegExp(r'\d+(\.\d+)?'), '')
        .replaceAll(RegExp(r'\s{2,}'), ' ')
        .trim();
    if (item.isEmpty) item = 'transaction';

    return {
      "item"    : item,
      "amount"  : amount,
      "type"    : type,
      "category": category,
      "account" : account,
    };
  }

  static String _guessCategory(String text) {
    const Map<String, List<String>> categoryKeywords = {
      'food': [
        'food', 'chocolate', 'lunch', 'dinner', 'breakfast', 'snack', 'snacks',
        'coffee', 'tea', 'restaurant', 'pizza', 'burger', 'grocery', 'milk',
        'fruit', 'fruits', 'vegetable', 'vegetables', 'mango', 'apple',
        'banana', 'bread', 'cake', 'juice', 'rice', 'egg', 'chicken', 'fish',
        'ice cream', 'biscuit', 'chips', 'sweets', 'cookie', 'sandwich',
        'noodle', 'pasta', 'biryani', 'dal', 'roti', 'chapati', 'samosa',
        'dosa', 'idli', 'paneer',
      ],
      'transport': [
        'bus', 'cab', 'taxi', 'uber', 'ola', 'fuel', 'petrol', 'diesel',
        'metro', 'train', 'auto', 'rickshaw', 'flight', 'parking',
      ],
      'shopping': [
        'clothes', 'shirt', 'shoes', 'dress', 'bag', 'watch', 'amazon',
        'flipkart', 'mall', 'shopping',
      ],
      'bills': [
        'bill', 'electricity', 'water', 'gas', 'internet', 'wifi', 'phone',
        'recharge', 'rent', 'emi', 'loan', 'insurance',
      ],
      'health': [
        'medicine', 'doctor', 'hospital', 'pharmacy', 'medical', 'health',
        'gym', 'dental',
      ],
      'entertainment': [
        'movie', 'netflix', 'spotify', 'game', 'concert', 'party', 'outing',
        'trip', 'holiday',
      ],
    };

    for (final entry in categoryKeywords.entries) {
      for (final keyword in entry.value) {
        if (text.contains(keyword)) return entry.key;
      }
    }
    return 'other';
  }
}
