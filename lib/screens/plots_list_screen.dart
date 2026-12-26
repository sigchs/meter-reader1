import 'package:flutter/material.dart';
import '../database.dart';
import '../models.dart';
import 'meter_setup_screen.dart';
import 'capture_screen.dart';
import 'report_screen.dart';

class PlotsListScreen extends StatefulWidget {
  const PlotsListScreen({super.key});

  @override
  State<PlotsListScreen> createState() => _PlotsListScreenState();
}

class _PlotsListScreenState extends State<PlotsListScreen> {
  List<MeterPlot> _meters = [];
  String _query = '';

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    _meters = await DB.meters();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final items = _meters
        .where((m) =>
            m.label.contains(_query) ||
            m.meterModel.toLowerCase().contains(_query.toLowerCase()))
        .toList();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Показания счётчиков'),
        actions: [
          IconButton(
            icon: const Icon(Icons.table_chart),
            tooltip: 'Отчёт',
            onPressed: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const ReportScreen())),
          ),
        ],
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: TextField(
            decoration: const InputDecoration(
              hintText: 'Поиск по номеру или модели',
              prefixIcon: Icon(Icons.search),
              border: OutlineInputBorder(),
            ),
            onChanged: (v) => setState(() => _query = v),
          ),
        ),
        Expanded(
          child: items.isEmpty
              ? const Center(child: Text('Нет участков. Добавьте первый.'))
              : ListView.builder(
                  itemCount: items.length,
                  itemBuilder: (_, i) => _tile(items[i]),
                ),
        ),
      ]),
      floatingActionButton: FloatingActionButton(
        onPressed: _addMeter,
        child: const Icon(Icons.add),
      ),
    );
  }

  Widget _tile(MeterPlot m) {
    return FutureBuilder<Reading?>(
      future: DB.lastReading(m.id!),
      builder: (context, snap) {
        final last = snap.data;
        final lastText = last == null
            ? 'Показаний ещё нет'
            : 'Последнее: Т1 ' + _fmt(last.t1) +
                (m.tariffCount > 1 ? ', Т2 ' + _fmt(last.t2) : '');
        return ListTile(
          title: Text('Участок ' + m.label,
              style: const TextStyle(fontWeight: FontWeight.bold)),
          subtitle: Text(
              (m.meterModel.isEmpty ? 'модель не указана' : m.meterModel) +
                  ' · ' + (m.isLcd ? 'ЖК' : 'барабан') +
                  ' · ' + m.tariffCount.toString() + ' тариф(а)\n' + lastText),
          isThreeLine: true,
          onTap: () => _chooseTariff(m),
          onLongPress: () => _editMeter(m),
        );
      },
    );
  }

  String _fmt(double? v) => v == null ? '—' : v.toStringAsFixed(0);

  Future<void> _addMeter() async {
    await Navigator.push(context,
        MaterialPageRoute(builder: (_) => const MeterSetupScreen()));
    _reload();
  }

  Future<void> _editMeter(MeterPlot m) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (_) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
              leading: const Icon(Icons.edit),
              title: const Text('Редактировать'),
              onTap: () => Navigator.pop(context, 'edit')),
          ListTile(
              leading: const Icon(Icons.delete),
              title: const Text('Удалить'),
              onTap: () => Navigator.pop(context, 'delete')),
        ]),
      ),
    );
    if (action == 'edit') {
      await Navigator.push(context,
          MaterialPageRoute(builder: (_) => MeterSetupScreen(existing: m)));
      _reload();
    } else if (action == 'delete') {
      await DB.deleteMeter(m.id!);
      _reload();
    }
  }

  Future<void> _chooseTariff(MeterPlot m) async {
    final tariffs = await showModalBottomSheet<int>(
      context: context,
      builder: (_) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text('Участок ' + m.label + '. Сколько тарифов снимать?',
                style: const TextStyle(fontWeight: FontWeight.bold)),
          ),
          ListTile(
              leading: const Icon(Icons.looks_one),
              title: const Text('1 тариф'),
              onTap: () => Navigator.pop(context, 1)),
          ListTile(
              leading: const Icon(Icons.looks_two),
              title: const Text('2 тарифа'),
              onTap: () => Navigator.pop(context, 2)),
        ]),
      ),
    );
    if (tariffs == null) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CaptureScreen(
          meter: m,
          stages: tariffs == 1 ? ['Т1'] : ['Т1', 'Т2', 'Сумма'],
        ),
      ),
    );
    _reload();
  }
}
