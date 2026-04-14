import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;

class _Candidate {
  final double value;
  final bool   isAlone;
  final int    lineIndex;
  _Candidate(this.value, this.isAlone, this.lineIndex);
}

class _AmountResult {
  final double amount;
  final double confidence;
  final String method;
  const _AmountResult(this.amount, this.confidence, {this.method = '?'});
}

class ReceiptParser {
  // ── Read key from .env ────────────────────────────────────────────────────
  static String get _apiKey => dotenv.env['GEMINI_API_KEY'] ?? '';

  // ── ORIGINAL model (working before any changes) ───────────────────────────
  static String get _endpoint =>
      "https://generativelanguage.googleapis.com/v1beta/models/gemini-2.0-flash-lite:generateContent?key=$_apiKey";

  static const double _aiThreshold = 0.6;

  // ── ENTRY POINT ───────────────────────────────────────────────────────────

  static Future<Map<String, dynamic>> parseReceipt(String ocrText) async {
    ocrText = _normaliseOCR(ocrText);
    print("OCR TEXT (normalised):\n$ocrText");

    final ruleStore = _extractStoreName(ocrText);
    final result    = _extractTotalAmount(ocrText);

    print("STORE: $ruleStore");
    print("FINAL AMOUNT: ${result.amount}");

    double finalAmount = result.amount;
    Map<String, dynamic>? aiResult;

    if (result.amount == 0 || result.confidence < _aiThreshold) {
      debugPrint("Triggering AI fallback (conf=${result.confidence})");
      final ai = await _parseWithAI(ocrText);
      if (ai != null) {
        final aiAmount = _toDouble(ai["amount"]);
        if (aiAmount >= 10.0 && aiAmount <= 50000.0) {
          finalAmount = aiAmount;
          aiResult    = ai;
        }
      }
    }

    if (aiResult != null) return _normalise(aiResult, ocrText);
    return _normalise({
      "store"   : ruleStore,
      "amount"  : finalAmount,
      "category": "Other",
    }, ocrText);
  }

  // ── OCR NORMALISATION ─────────────────────────────────────────────────────

  static String _normaliseOCR(String raw) {
    String text = raw;
    text = text
        .replaceAll('TotaI', 'Total')
        .replaceAll('totaI', 'total')
        .replaceAll('Tota1', 'Total')
        .replaceAll('TOTA1', 'TOTAL')
        .replaceAll('T0tal', 'Total')
        .replaceAll('t0tal', 'total')
        .replaceAll('GrandTotal', 'Grand Total')
        .replaceAll('Net Amt', 'Net Amount')
        .replaceAll('Amt Payable', 'Amount Payable');

    text = text.replaceAllMapped(
        RegExp(r'\bnvoice\b', caseSensitive: false), (_) => 'invoice');
    text = text.replaceAllMapped(
        RegExp(r'(\d+)\s*\.\s*(\d{1,2})(?=\s|$)'),
        (m) => '${m.group(1)}.${m.group(2)}');
    text = text.replaceAllMapped(
        RegExp(r'(?<=\d),(\d{2})(?=\s|$)'), (m) => '.${m.group(1)}');
    text = text.replaceAllMapped(
        RegExp(r'(\d),(\d)'), (m) => '${m.group(1)}${m.group(2)}');
    text = text.replaceAll(RegExp(r'[ \t]+'), ' ');
    return text.trim();
  }

  // ── AMOUNT EXTRACTION ─────────────────────────────────────────────────────

  static _AmountResult _extractTotalAmount(String ocrText) {
    final lines = ocrText
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();

    if (lines.isEmpty) return const _AmountResult(0.0, 0.0, method: 'none');

    final poisonWords   = ["invoice", "gst", "cgst", "sgst", "tax", "qty", "hsn", "mrp", "rate", "amount"];
    final totalKeywords = ["grand total", "net amount", "amount payable", "total amount", "total"];

    int? totalKeywordLineIndex;
    for (int i = 0; i < lines.length; i++) {
      final ll = lines[i].toLowerCase();
      if (totalKeywords.any((kw) => ll.contains(kw)) &&
          !poisonWords.any((pw) => ll.contains(pw))) {
        totalKeywordLineIndex = i;
        debugPrint("Total keyword at line $i: '${lines[i]}'");
        break;
      }
    }

    if (totalKeywordLineIndex != null) {
      final candidates = _collectCandidates(
          lines, totalKeywordLineIndex, lines.length - 1, poisonWords);
      print("CANDIDATES (A): ${candidates.map((c) => '${c.value}(alone=${c.isAlone})').toList()}");
      final best = _pickBest(candidates);
      if (best != null) {
        print("METHOD USED: A  SELECTED: ${best.value}  CONFIDENCE: 0.95");
        return _AmountResult(best.value, 0.95, method: 'A');
      }
    }

    final startIdx   = (lines.length * 0.65).floor();
    final candidates =
        _collectCandidates(lines, startIdx, lines.length - 1, poisonWords);
    print("CANDIDATES (B): ${candidates.map((c) => c.value).toList()}");
    final best = _pickBest(candidates);
    if (best != null) {
      print("METHOD USED: B  SELECTED: ${best.value}  CONFIDENCE: 0.55");
      return _AmountResult(best.value, 0.55, method: 'B');
    }

    print("CANDIDATES: []  METHOD: none");
    return const _AmountResult(0.0, 0.0, method: 'none');
  }

  static List<_Candidate> _collectCandidates(
    List<String> lines,
    int startIdx,
    int endIdx,
    List<String> poisonWords,
  ) {
    final candidates = <_Candidate>[];
    for (int j = startIdx; j <= endIdx; j++) {
      final raw   = lines[j];
      final lower = raw.toLowerCase();
      if (poisonWords.any((pw) => lower.contains(pw))) {
        debugPrint("Skipping poison line: $raw");
        continue;
      }
      final sanitised = _sanitiseForDigitExtraction(raw);
      final matches   = RegExp(r'\d+\.\d{1,2}').allMatches(sanitised).toList();
      final validVals = <double>[];
      for (final m in matches) {
        final val = double.tryParse(m.group(0)!);
        if (val != null && val >= 10.0 && val <= 50000.0) validVals.add(val);
      }
      final isAlone = validVals.length == 1;
      for (final val in validVals) {
        candidates.add(_Candidate(val, isAlone, j));
        debugPrint("  Candidate: $val  alone=$isAlone  line=$j  '$raw'  (sanitised: '$sanitised')");
      }
    }
    return candidates;
  }

  static _Candidate? _pickBest(List<_Candidate> candidates) {
    if (candidates.isEmpty) return null;
    final alones = candidates.where((c) => c.isAlone).toList();
    if (alones.isNotEmpty) {
      final lastFew =
          alones.length > 3 ? alones.sublist(alones.length - 3) : alones;
      return lastFew.reduce((a, b) => a.value > b.value ? a : b);
    }
    return candidates.last;
  }

  static String _sanitiseForDigitExtraction(String line) {
    String result = line.replaceAll('₹', '');
    result = result.replaceAllMapped(
        RegExp(r'(?<![A-Za-z0-9])([A-Za-z])(?=\d{2,}\.\d{1,2})'), (_) => '');
    result = result.replaceAllMapped(
        RegExp(r'(?<![0-9])7(\d{2,}\.\d{1,2})(?![0-9])'), (m) => m.group(1)!);
    result = result.replaceAllMapped(
        RegExp(r'(?<=\d)[Oo](?=\d)'), (_) => '0');
    result = result.replaceAllMapped(
        RegExp(r'(?<=\d)[IilL](?=\d)'), (_) => '1');
    return result;
  }

  // ── STORE NAME EXTRACTION ─────────────────────────────────────────────────

  static String _extractStoreName(String text) {
    final lines = text.split('\n').map((l) => l.trim()).toList();
    for (final line in lines.take(8)) {
      if (_isStrongBusinessName(line)) return line;
    }
    for (final line in lines.take(6)) {
      if (_isGoodStoreLine(line)) return line;
    }
    for (final line in lines.skip(6).take(6)) {
      if (_isGoodStoreLine(line)) return line;
    }
    return "Unknown Store";
  }

  static bool _isStrongBusinessName(String line) {
    if (!_isGoodStoreLine(line)) return false;
    final lower = line.toLowerCase();
    final businessIndicators = [
      "pvt", "ltd", "llp", "inc", "corp", "restaurant", "hotel",
      "sweets", "foods", "bakery", "cafe", "store", "shop", "mart",
      "enterprises", "traders", "agency", "services", "centre", "center",
      "kitchen", "dhaba", "canteen", "eatery", "bistro",
    ];
    if (businessIndicators.any((w) => lower.contains(w))) return true;
    final words     = line.trim().split(' ');
    final capsWords = words.where((w) =>
        w.length >= 5 &&
        w == w.toUpperCase() &&
        RegExp(r'^[A-Z]+$').hasMatch(w));
    if (capsWords.isNotEmpty) return true;
    return false;
  }

  static bool _isGoodStoreLine(String line) {
    if (line.length <= 3) return false;
    if (RegExp(r'\d{5,}').hasMatch(line)) return false;
    if (RegExp(r'\d+\.\d').hasMatch(line)) return false;
    final lower = line.toLowerCase();
    const skipWords = [
      "description", "escription", "oescription",
      "food bill", "bill no", "invoice", "receipt",
      "date", "time", "tel", "phone", "mobile", "address",
      "thank you", "visit", "www", "http",
      "tin", "pan", "cin", "kot", "table", "particulars",
      "qty", "rate", "amount", "gst", "tax",
      "surcharge", "cess", "vat", "round", "net",
      "total", "sub", "discount", "payable",
      "change", "cash", "card", "upi",
      "service", "sgst", "cgst",
      "paneer", "biryani", "roti", "dosa", "idli", "naan",
      "gulab", "jamun", "masala", "chicken", "mutton", "fish",
      "rice", "dal", "curry", "soup", "salad", "bread",
      "burger", "pizza", "sandwich", "wrap", "roll",
      "juice", "lassi", "chai", "coffee", "tea",
      "ice cream", "kulfi", "halwa", "kheer",
    ];
    if (skipWords.any((w) => lower.contains(w))) return false;
    if (RegExp(r'^[-=*_|.#~]{3,}$').hasMatch(line)) return false;
    if (!RegExp(r'[A-Za-z]').hasMatch(line)) return false;
    return true;
  }

  // ── AI FALLBACK ───────────────────────────────────────────────────────────

  static Future<Map<String, dynamic>?> _parseWithAI(String text) async {
    if (_apiKey.isEmpty) {
      debugPrint("GEMINI_API_KEY not set in .env");
      return null;
    }

    final prompt =
        "You are a smart receipt parser. Given OCR text from an Indian receipt:\n"
        "1. Find the FINAL total amount paid.\n"
        "   - Look for: Grand Total / Net Amount / Amount Payable / Total\n"
        "   - NOT CGST/SGST/tax lines, NOT invoice numbers\n"
        "   - The total is the LAST standalone number at the BOTTOM\n"
        "2. Extract store/vendor name (first 1-2 lines, usually all-caps business name)\n"
        "   - If no clear store name, use 'Unknown Store'\n"
        "3. Category: Food/Transport/Shopping/Health/Bills/Entertainment/Other\n\n"
        "Return ONLY valid JSON:\n"
        '{"store": "string", "amount": number, "category": "string"}\n\n'
        "OCR Text:\n$text";

    try {
      final res = await http.post(
        Uri.parse(_endpoint),
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({
          "contents"        : [{"parts": [{"text": prompt}]}],
          "generationConfig": {"temperature": 0.1, "maxOutputTokens": 256}
        }),
      );
      if (res.statusCode == 200) {
        final data    = jsonDecode(res.body);
        final textRes =
            data["candidates"][0]["content"]["parts"][0]["text"] as String;
        final parsed  = _extractJson(textRes);
        if (parsed != null) {
          final aiAmount = _toDouble(parsed["amount"]);
          if (aiAmount < 10.0 || aiAmount > 50000.0) parsed["amount"] = 0;
        }
        return parsed;
      } else {
        debugPrint("AI ERROR ${res.statusCode}: ${res.body}");
      }
    } catch (e) {
      debugPrint("AI EXCEPTION: $e");
    }
    return null;
  }

  static Map<String, dynamic>? _extractJson(String text) {
    try {
      text = text
          .replaceAll(RegExp(r'```json', caseSensitive: false), '')
          .replaceAll('```', '')
          .trim();
      final start = text.indexOf('{');
      final end   = text.lastIndexOf('}');
      if (start == -1 || end == -1 || end < start) return null;
      return jsonDecode(text.substring(start, end + 1)) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  // ── CATEGORY DETECTION ────────────────────────────────────────────────────

  static String _detectCategory(String ocrText) {
    final t = ocrText.toLowerCase();
    if (_matchAny(t, [
      "restaurant", "cafe", "coffee", "pizza", "burger", "biryani",
      "roti", "naan", "thali", "sweets", "bakery", "dhaba", "food",
      "snack", "hotel", "dining", "kitchen", "canteen", "lunch",
      "dinner", "breakfast", "chai", "dosa", "idli", "samosa",
      "mcdonalds", "kfc", "dominos", "subway", "zomato", "swiggy",
      "haldiram", "amul", "saravana bhavan", "starbucks",
      "dal makhani", "paneer", "gulab jamun", "tandoori",
    ])) return "Food";
    if (_matchAny(t, [
      "uber", "ola", "rapido", "petrol", "diesel", "fuel", "cng",
      "bus", "metro", "railway", "flight", "airline", "cab",
      "parking", "toll", "auto", "rickshaw", "train", "irctc",
      "indigo", "spicejet", "redbus",
    ])) return "Transport";
    if (_matchAny(t, [
      "amazon", "flipkart", "myntra", "ajio", "mall", "dmart",
      "big bazaar", "mart", "cloth", "fashion", "garment", "shoe",
      "footwear", "electronic", "laptop", "appliance", "supermarket",
      "grocery", "wholesale", "lifestyle", "shoppers stop", "croma",
      "nykaa", "beauty", "cosmetic",
    ])) return "Shopping";
    if (_matchAny(t, [
      "pharmacy", "medical", "hospital", "clinic", "doctor",
      "diagnostic", "lab", "medicine", "health", "chemist", "drug",
      "apollo", "medplus", "pathology", "dental", "dentist",
    ])) return "Health";
    if (_matchAny(t, [
      "electricity", "water bill", "internet", "broadband", "recharge",
      "postpaid", "prepaid", "gas", "dth", "cable", "jio", "airtel",
      "bsnl", "vodafone", "rent", "emi", "maintenance",
    ])) return "Bills";
    if (_matchAny(t, [
      "cinema", "movie", "theatre", "netflix", "hotstar", "spotify",
      "game", "amusement", "concert", "ticket", "bookmyshow",
      "inox", "pvr", "cinepolis", "bowling", "museum", "zoo",
    ])) return "Entertainment";
    return "Other";
  }

  static bool _matchAny(String text, List<String> keywords) =>
      keywords.any((kw) => text.contains(kw));

  // ── OUTPUT NORMALISATION ──────────────────────────────────────────────────

  static Map<String, dynamic> _normalise(
      Map<String, dynamic> data, String ocrText) {
    final amount   = _toDouble(data["amount"]);
    final rawStore = (data["store"] as String? ?? "").trim();
    final store    = rawStore.isEmpty ? "Unknown Store" : rawStore;

    final ruleCategory = _detectCategory(ocrText);
    const validCategories = {
      "Food", "Transport", "Shopping", "Health",
      "Bills", "Entertainment", "Other"
    };
    final aiCategory = data["category"] as String?;

    String category;
    if (ruleCategory != "Other") {
      category = ruleCategory;
    } else if (aiCategory != null && validCategories.contains(aiCategory)) {
      category = aiCategory;
    } else {
      category = "Other";
    }

    return {"store": store, "amount": amount, "category": category};
  }

  static double _toDouble(dynamic v) {
    if (v is num)    return v.toDouble();
    if (v is String) return double.tryParse(v) ?? 0.0;
    return 0.0;
  }
}
