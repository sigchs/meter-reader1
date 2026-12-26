import 'dart:io';
import 'package:flutter/material.dart';
import 'package:excel/excel.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../database.dart';
import '../photo_saver.dart';
import 'photo_view_screen.dart';

class ReportScreen extends StatefulWidget {
  const ReportScreen({super.key});

  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  List<Map<String, Object?>> _rows = [];
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    _rows = await DB.journal();
    if (mounted) setState(() {});
  }

  String _fmt(double? v) => v == null ? '—' : v.toStringAsFixed(0);

  String _label(Map<String, Object?> r) {
    final n = r['number'] as int;
    final inp = r['input'] as int?;
    return inp == null ? n.toString() : n.toString() + '-' + inp.toString();
  }

  String _verify(Map<String, Object?> r) {
    final t1 = r['t1'] as double?;
    final t2 = r['t2'] as double?;
    final s = r['sum'] as double?;
    if (t1 == null || t2 == null) return '—';
    if (s == null) return 'ожидает суммы';
    final d = (s - t1 - t2).abs();
    return d <= 1 ? 'OK' : 'расхождение ' + d.toStringAsFixed(0);
  }

  Future<void> _export() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final excel = Excel.createExcel();
      final sheet = excel['Журнал'];
      sheet.appendRow([
        TextCellValue('Дата'),
        TextCellValue('Объект'),
        TextCellValue('Т1'),
        TextCellValue('Т2'),
        TextCellValue('Сумма'),
        TextCellValue('Поверка'),
        TextCellValue('Фото'),
      ]);
      final df = DateFormat('yyyy-MM-dd');
      for (final r in _rows) {
        final d = DateTime.parse(r['date'] as String);
        sheet.appendRow([
          TextCellValue(df.format(d)),
          TextCellValue('Участок ' + _label(r)),
          TextCellValue(_fmt(r['t1'] as double?)),
          TextCellValue(_fmt(r['t2'] as double?)),
          TextCellValue(_fmt(r['sum'] as double?)),
          TextCellValue(_verify(r)),
          TextCellValue((r['photo1'] as String?) ?? ''),
        ]);
      }
      excel.delete('Sheet1');
      final docs = await getApplicationDocumentsDirectory();
      final file = File(docs.path + '/показания_счетчиков.xlsx');
      await file.writeAsBytes(excel.encode()!);
      if (mounted) {
        await Share.shareXFiles([XFile(file.path)], text: 'Показания счётчиков');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Отчёт')),
      body: _rows.isEmpty
          ? const Center(child: Text('Записей пока нет'))
          : ListView.builder(
              itemCount: _rows.length,
              itemBuilder: (_, i) {
                final r = _rows[i];
                final d = DateTime.parse(r['date'] as String);
                final photoName = r['photo1'] as String?;
                final verify = _verify(r);
                final isErr = verify.contains('расхождение');
                return ListTile(
                  leading: photoName == null
                      ? const Icon(Icons.image_not_supported)
                      : FutureBuilder<String?>(
                          future: archivePathByName(photoName),
                          builder: (c, snap) {
                            final p = snap.data;
                            if (p == null) {
                              return const Icon(Icons.image_not_supported);
                            }
                            return ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: Image.file(File(p),
                                  width: 56, height: 56, fit: BoxFit.cover),
                            );
                          },
                        ),
                  title: Text('Участок ' + _label(r) + ' · ' +
                          DateFormat('dd.MM.yyyy').format(d),
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text(
                      'Т1 ' + _fmt(r['t1'] as double?) +
                          ' · Т2 ' + _fmt(r['t2'] as double?) +
                          ' · Сумма ' + _fmt(r['sum'] as double?)),
                  trailing: Text(verify,
                      style: TextStyle(
                          color: isErr
                              ? Colors.red
                              : (verify == 'OK' ? Colors.green : Colors.grey))),
                  onTap: photoName == null
                      ? null
                      : () async {
                          final p = await archivePathByName(photoName);
                          if (p == null) {
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text(
                                      'Файл не найден в архиве — откройте снимок в альбоме галереи')));
                            }
                            return;
                          }
                          Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) => PhotoViewScreen(
                                      path: p, title: photoName)));
                        },
                );
              },
            ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: FilledButton.icon(
            onPressed: _busy ? null : _export,
            icon: _busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.table_chart),
            label: const Text('Экспорт в показания_счетчиков.xlsx'),
          ),
        ),
      ),
    );
  }
}
