import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../database.dart';
import '../models.dart';
import '../ocr.dart';
import '../photo_saver.dart';

class ConfirmScreen extends StatefulWidget {
  final String imagePath;
  final MeterPlot meter;
  final OcrResult ocr;
  final String tariff; // 'Т1' | 'Т2' | 'Сумма'
  final Reading draft;

  const ConfirmScreen({
    super.key,
    required this.imagePath,
    required this.meter,
    required this.ocr,
    required this.tariff,
    required this.draft,
  });

  @override
  State<ConfirmScreen> createState() => _ConfirmScreenState();
}

class _ConfirmScreenState extends State<ConfirmScreen> {
  late TextEditingController _ctrl;
  Reading? _prev;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.ocr.digits ?? '');
    _loadPrev();
  }

  Future<void> _loadPrev() async {
    final r = await DB.lastReading(widget.meter.id!);
    if (mounted) setState(() => _prev = r);
  }

  String? get _error {
    final t = _ctrl.text;
    if (t.isEmpty) return 'Введите показание';
    if (t.length > widget.meter.digits) {
      return 'Слишком длинное: на табло ' + widget.meter.digits.toString() + ' разрядов';
    }
    final v = double.tryParse(t);
    if (v == null) return 'Введите только цифры';
    final pv = _prevValue(widget.tariff);
    if (pv != null && v < pv) {
      return 'Меньше предыдущего (' + _fmt(pv) + ') — проверьте цифры';
    }
    return null;
  }

  double? _prevValue(String tariff) {
    if (_prev == null) return null;
    if (tariff == 'Т1') return _prev!.t1;
    if (tariff == 'Т2') return _prev!.t2;
    return _prev!.sum;
  }

  String? get _sumCheck {
    if (widget.tariff != 'Сумма') return null;
    final s = double.tryParse(_ctrl.text);
    if (s == null) return null;
    final t1 = widget.draft.t1;
    final t2 = widget.draft.t2;
    if (t1 == null || t2 == null) {
      return 'Пока записаны не все тарифы — поверка состоится позже';
    }
    final diff = (s - t1 - t2).abs();
    if (diff <= 1) {
      return 'Поверка: OK (расхождение ' + diff.toStringAsFixed(0) + ')';
    }
    return 'Поверка: РАСХОЖДЕНИЕ ' + diff.toStringAsFixed(0) + ' — проверьте значения';
  }

  bool get _isSumError {
    final c = _sumCheck;
    return c != null && c.contains('РАСХОЖДЕНИЕ');
  }

  String _fmt(double? v) => v == null ? '—' : v.toStringAsFixed(0);

  Future<void> _save() async {
    if (_error != null || _saving) return;
    setState(() => _saving = true);
    final value = double.parse(_ctrl.text);
    Reading r = widget.draft.copyWith(
      t1: widget.tariff == 'Т1' ? value : widget.draft.t1,
      t2: widget.tariff == 'Т2' ? value : widget.draft.t2,
      sum: widget.tariff == 'Сумма' ? value : widget.draft.sum,
    );
    final now = DateTime.now();
    final ds = now.year.toString().padLeft(4, '0') +
        '-' + now.month.toString().padLeft(2, '0') +
        '-' + now.day.toString().padLeft(2, '0');
    final suffix =
        widget.tariff == 'Т1' ? 't1' : (widget.tariff == 'Т2' ? 't2' : 'sum');
    final name = 'участок' + widget.meter.label + '_' + ds + '_' + suffix +
        '-' + _ctrl.text + '.jpg';
    final archived = await saveReadingPhoto(widget.imagePath, name);
    if (widget.tariff == 'Т1') {
      r = r.copyWith(photo1: archived);
    } else if (widget.tariff == 'Т2') {
      r = r.copyWith(photo2: archived);
    } else {
      r = r.copyWith(photo3: archived);
    }
    await DB.upsertReading(r);
    if (!mounted) return;
    final hadError = _isSumError;
    final messenger = ScaffoldMessenger.of(context);
    Navigator.pop(context, r);
    if (hadError) {
      messenger.showSnackBar(const SnackBar(
          content: Text('Внимание: расхождение суммы — проверьте значения')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final recognized = widget.ocr.digits;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.tariff + ' · участок ' + widget.meter.label),
      ),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Image.file(File(widget.imagePath),
              fit: BoxFit.contain, height: 280),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _ctrl,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          style: const TextStyle(
              fontSize: 32, letterSpacing: 6, fontWeight: FontWeight.bold),
          textAlign: TextAlign.center,
          decoration: InputDecoration(
            labelText: 'Показание ' + widget.tariff,
            border: const OutlineInputBorder(),
            errorText: _error,
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 8),
        if (recognized != null && recognized.isNotEmpty)
          Text('OCR распознал: ' + recognized +
              ' (уверенность ' +
              (widget.ocr.confidence * 100).toStringAsFixed(0) + '%)',
              style: TextStyle(color: Colors.grey.shade600)),
        if (_prev != null)
          Text('Предыдущее ' + widget.tariff + ': ' + _fmt(_prevValue(widget.tariff)),
              style: TextStyle(color: Colors.grey.shade600)),
        const SizedBox(height: 8),
        if (_sumCheck != null)
          Text(_sumCheck!,
              style: TextStyle(
                  color: _isSumError ? Colors.red : Colors.green,
                  fontWeight: FontWeight.bold)),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: (_error != null || _saving) ? null : _save,
          child: const Text('Подтвердить и записать'),
        ),
      ]),
    );
  }
}
