import 'dart:convert';

class _ParseResult {
  final double amount;
  final double confidence;
  const _ParseResult(this.amount, this.confidence);
}

class _Candidate {
  final double amount;
  final double score;
  final int lineIndex;
  const _Candidate({required this.amount, required this.score, required this.lineIndex});
}

class ReceiptParserTest {
  static String _contextAround(List<String> lines, int lineIndex, {int radius = 1}) {
    final from = (lineIndex - radius).clamp(0, lines.length - 1);
    final to = (lineIndex + radius).clamp(0, lines.length - 1);
    return lines.sublist(from, to + 1).join(' ').toLowerCase();
  }

  static _ParseResult _extractAmountWithConfidence(String ocrText) {
    final lines = ocrText
        .split('\n')
        .map((l) => l.trim().replaceAll(',', ''))
        .where((l) => l.isNotEmpty)
        .toList();

    if (lines.isEmpty) return const _ParseResult(0, 0);

    final int totalLines = lines.length;
    
    final List<String> totalKeywords = ["grand total", "net amount", "amount payable", "total"];
    final List<String> poisonWords = ["invoice", "bill no", "order"];
    final List<String> taxWords = ["gst", "cgst", "sgst", "vat", "cess", "service tax"];

    final List<_Candidate> candidates = [];

    final List<int> keywordLineIndices = [];
    for (int i = 0; i < lines.length; i++) {
      final lower = lines[i].toLowerCase();
      if (totalKeywords.any((kw) => lower.contains(kw))) {
        keywordLineIndices.add(i);
      }
    }

    for (int i = 0; i < lines.length; i++) {
      final line = lines[i];
      final lower = line.toLowerCase();
      final bool inBottom40 = i >= totalLines * 0.60;

      final numberMatches = RegExp(r'\d+(?:\.\d{1,2})?').allMatches(line);

      for (final m in numberMatches) {
        final raw = m.group(0)!;
        final numValue = double.tryParse(raw);
        if (numValue == null) continue;

        final hasDecimal = raw.contains('.');

        if (numValue < 10 || numValue > 50000) continue;
        if (!hasDecimal) continue; 
        if (taxWords.any((tw) => lower.contains(tw))) continue;

        double score = 0.0;
        final contextWindow = _contextAround(lines, i, radius: 1);

        bool isNearKeyword = false;
        for (final kwIndex in keywordLineIndices) {
          if (i >= kwIndex && i <= kwIndex + 5) {
            isNearKeyword = true;
            break;
          }
        }
        if (isNearKeyword) score += 0.4;
        if (inBottom40) score += 0.3;
        if (hasDecimal) score += 0.2;

        if (poisonWords.any((pw) => contextWindow.contains(pw))) score -= 0.5;
        if (taxWords.any((tw) => contextWindow.contains(tw))) score -= 0.3;

        candidates.add(_Candidate(amount: numValue, score: score, lineIndex: i));
      }
    }

    if (candidates.isEmpty) {
      return _bottomFallback(lines);
    }

    candidates.sort((a, b) {
      final cmp = b.score.compareTo(a.score);
      return cmp != 0 ? cmp : b.amount.compareTo(a.amount);
    });

    final best = candidates.first;
    if (best.score < 0.2) return _bottomFallback(lines);

    return _ParseResult(best.amount, best.score.clamp(0.0, 1.0));
  }

  static _ParseResult _bottomFallback(List<String> lines) {
    final startIndex = (lines.length * 0.60).floor();
    final bottomLines = lines.sublist(startIndex);
    double best = 0;

    for (final line in bottomLines) {
      final numberMatches = RegExp(r'\d+(?:\.\d{1,2})?').allMatches(line);
      for (final m in numberMatches) {
        final raw = m.group(0)!;
        final n = double.tryParse(raw);
        if (n == null) continue;

        if (n >= 10 && n <= 50000 && raw.contains('.')) {
          if (n > best) best = n;
        }
      }
    }

    if (best > 0) return _ParseResult(best, 0.3);
    return const _ParseResult(0, 0);
  }
}

void main() {
  final testCases = [
    {
      "name": "Case 1: Picks invoice instead of total",
      "text": "Invoice 1304\nTotal amount\n514.50",
      "expected": 514.50
    },
    {
      "name": "Case 2: Net amount",
      "text": "NET AMOUNT\n268.00",
      "expected": 268.00
    },
    {
      "name": "Case 3: Messy OCR",
      "text": "ABC Store\nBill no 123456\nItems:\nChips 40.00\nCookies 60.00\nTotal\n100.00\nThank you",
      "expected": 100.00
    },
    {
      "name": "Case 4: Tax section ignored",
      "text": "Food 200.00\nCGST 10.00\nSGST 10.00\nTotal 220.00",
      "expected": 220.00
    }
  ];

  for (var tc in testCases) {
    print("--- \${tc['name']} ---");
    final text = tc['text'] as String;
    // print("OCR TEXT:\\n\$text");
    
    final result = ReceiptParserTest._extractAmountWithConfidence(text);
    print("RULE AMOUNT: \${result.amount}");
    print("CONFIDENCE: \${result.confidence}");
    print("EXPECTED: \${tc['expected']}");
    if (result.amount == tc['expected']) {
      print("✅ PASS");
    } else {
      print("❌ FAIL");
    }
  }
}
