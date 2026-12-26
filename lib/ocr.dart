import 'dart:io';
import 'dart:typed_data';
import 'package:path_provider/path_provider.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image/image.dart' as img;

class OcrResult {
  final String? digits;
  final double confidence;
  const OcrResult(this.digits, this.confidence);
}

/// Подготовка кадра: обрезка по зоне, контраст для барабана (красные цифры
/// отделяем вычитанием зелёного канала), усиление контраста для ЖК.
Future<String> preprocess(String path,
    {List<double>? zone, required bool lcd}) async {
  Uint8List bytes = await File(path).readAsBytes();
  img.Image? im = img.decodeImage(bytes);
  if (im == null) throw Exception('Не удалось прочитать изображение');
  if (zone != null && zone.length == 4) {
    final l = (zone[0] * im.width).round().clamp(0, im.width - 1);
    final t = (zone[1] * im.height).round().clamp(0, im.height - 1);
    final r = ((zone[0] + zone[2]) * im.width).round().clamp(l + 1, im.width);
    final b = ((zone[1] + zone[3]) * im.height).round().clamp(t + 1, im.height);
    im = img.copyCrop(im, x: l, y: t, width: r - l, height: b - t);
  }
  for (var y = 0; y < im.height; y++) {
    for (var x = 0; x < im.width; x++) {
      final p = im.getPixel(x, y);
      int v;
      if (lcd) {
        v = ((p.r as int) * 0.3 + (p.g as int) * 0.59 + (p.b as int) * 0.11)
            .round();
      } else {
        // Барабан: красные цифры ярче в R, чем в G — выделяем разницу.
        v = ((p.r as int) - (p.g as int)).clamp(0, 255).toInt();
      }
      im.setPixelRgba(x, y, v, v, v, 255);
    }
  }
  im = img.adjustColor(im, contrast: 0.4);
  im = img.copyResize(im, width: im.width * 3);
  final dir = await getTemporaryDirectory();
  final out = File(
      dir.path + '/ocr_' + DateTime.now().microsecondsSinceEpoch.toString() + '.png');
  await out.writeAsBytes(img.encodePng(im));
  return out.path;
}

/// Распознавание с устойчивостью к сбоям ML Kit: до 3 попыток.
/// Каждый раз создаётся новый распознаватель и гарантированно закрывается.
Future<OcrResult> recognize(String path,
    {List<double>? zone, required bool lcd, required int digits}) async {
  final processed = await preprocess(path, zone: zone, lcd: lcd);
  final inputImage = InputImage.fromFilePath(processed);

  Object? lastError;
  StackTrace? lastTrace;
  for (var attempt = 1; attempt <= 3; attempt++) {
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final result = await recognizer.processImage(inputImage);
      double conf = 0;
      int n = 0;
      final buf = StringBuffer();
      for (final block in result.blocks) {
        for (final line in block.lines) {
          for (final e in line.elements) {
            final clean = e.text.replaceAll(RegExp(r'[^0-9]'), '');
            if (clean.isNotEmpty) {
              buf.write(clean);
              conf += e.confidence ?? 1.0;
              n++;
            }
          }
        }
      }
      var s = buf.toString();
      if (s.length > digits) s = s.substring(s.length - digits);
      if (s.isNotEmpty) return OcrResult(s, n > 0 ? conf / n : 0);
      // Пусто — попробуем ещё раз: бывают «мимо»-кадры.
      lastError = Exception('Цифры не найдены');
    } catch (e, st) {
      lastError = e;
      lastTrace = st;
    } finally {
      await recognizer.close();
    }
    if (attempt < 3) {
      await Future.delayed(const Duration(milliseconds: 400));
    }
  }
  throw Exception(
      'Не удалось распознать цифры. Снимите ещё раз, плотнее и без бликов.\n'
      'Детали: ' + lastError.toString());
}
