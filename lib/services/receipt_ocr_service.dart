import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image/image.dart' as img;

// ═══════════════════════════════════════════════════════════════════════════
//  ReceiptOcrService — wraps Google ML Kit Text Recognition
//
//  Pipeline:  Image → Preprocess → ML Kit OCR → Clean Text
//
//  Preprocessing: grayscale → contrast → sharpen → crop → blur check
// ═══════════════════════════════════════════════════════════════════════════

class ReceiptOcrService {
  static Future<String> extractTextFromImage(File imageFile) async {
    File fileToProcess = imageFile;

    try {
      // ── Section A: Image Input ────────────────────────────────────────────
      var bytes = await imageFile.readAsBytes();

      // Resize if > 2MB to avoid memory issues on low-end devices
      if (bytes.length > 2 * 1024 * 1024) {
        final decoded = img.decodeImage(bytes);
        if (decoded != null) {
          final resized = img.copyResize(decoded,
              width: (decoded.width * 0.7).toInt());
          bytes = img.encodeJpg(resized, quality: 85);
        }
      }

      // ── Section B: Image Preprocessing (in order) ─────────────────────────
      img.Image? decoded = img.decodeImage(bytes);

      if (decoded != null) {
        // 1. Convert to grayscale
        img.Image processed = img.grayscale(decoded);

        // 2. Increase contrast to 1.4 (not higher — over-contrast loses detail)
        processed = img.adjustColor(processed, contrast: 1.4);

        // 3. Apply sharpening convolution: [0,-1,0,-1,5,-1,0,-1,0]
        processed = img.convolution(processed, filter: [
          0, -1, 0,
          -1, 5, -1,
          0, -1, 0,
        ]);

        // 4. Crop: trim only 3% margins (receipt text goes to edge)
        int marginX = (processed.width * 0.03).toInt();
        int marginY = (processed.height * 0.03).toInt();
        processed = img.copyCrop(
          processed,
          x: marginX,
          y: marginY,
          width: processed.width - 2 * marginX,
          height: processed.height - 2 * marginY,
        );

        // 5. Blur detection: compute luminance variance.
        //    THRESHOLD = 80 (NOT 150 — receipts are naturally low-contrast)
        double sum = 0;
        int count = 0;
        for (int y = 0; y < processed.height; y += 2) {
          for (int x = 0; x < processed.width; x += 2) {
            sum += processed.getPixel(x, y).r;
            count++;
          }
        }
        if (count > 0) {
          double mean = sum / count;
          double variance = 0;
          for (int y = 0; y < processed.height; y += 2) {
            for (int x = 0; x < processed.width; x += 2) {
              double diff = processed.getPixel(x, y).r - mean;
              variance += diff * diff;
            }
          }
          variance /= count;
          debugPrint("Blur variance: $variance");

          if (variance < 80) {
            throw Exception("Image too blurry, please retake.");
          }
        }

        // Save processed image temporarily for ML Kit
        final tempDir = Directory.systemTemp;
        final tempPath =
            '${tempDir.path}/processed_receipt_${DateTime.now().millisecondsSinceEpoch}.jpg';
        fileToProcess = File(tempPath);
        await fileToProcess.writeAsBytes(img.encodeJpg(processed, quality: 90));
      }
    } catch (e) {
      if (e.toString().contains("blurry")) rethrow;
      debugPrint("Image preprocessing failed: $e. Using original image.");
    }

    // ── Section C: OCR Text Extraction ────────────────────────────────────────
    final inputImage = InputImage.fromFile(fileToProcess);
    final textRecognizer = TextRecognizer();

    try {
      final RecognizedText recognised =
          await textRecognizer.processImage(inputImage);

      final buffer = StringBuffer();

      for (final block in recognised.blocks) {
        for (final line in block.lines) {
          String text = line.text;

          // Strip ONLY unwanted characters.
          // Keep: word chars (\w), spaces (\s), periods, commas, ₹,
          //        colons, forward-slash, hyphens.
          // DO NOT strip ₹ here — the parser strips it only when
          // extracting digit values, so it is preserved for display.
          text = text.replaceAll(RegExp(r'[^\w\s\.\,₹:/\-]'), '');

          // Collapse multiple horizontal spaces/tabs to one; keep newlines
          text = text.replaceAll(RegExp(r'[ \t]+'), ' ').trim();

          // Drop lines shorter than 2 characters
          if (text.length < 2) continue;

          buffer.writeln(text);
        }
      }

      final finalText = buffer.toString().trim();

      debugPrint("═════════════ OCR OUTPUT ═════════════");
      debugPrint(finalText);
      debugPrint("══════════════════════════════════════");

      print("OCR TEXT:\n$finalText");

      return finalText;
    } finally {
      await textRecognizer.close();
      // Clean up temp file if we created one
      if (fileToProcess.path != imageFile.path) {
        try {
          await fileToProcess.delete();
        } catch (_) {}
      }
    }
  }
}
