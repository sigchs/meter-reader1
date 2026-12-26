import 'package:flutter/material.dart';
import '../database.dart';
import '../models.dart';

class MeterSetupScreen extends StatefulWidget {
  final MeterPlot? existing;
  const MeterSetupScreen({super.key, this.existing});

  @override
  State<MeterSetupScreen> createState() => _MeterSetupScreenState();
}

class _MeterSetupScreenState extends State<MeterSetupScreen> {
  late MeterPlot _m;

  @override
  void initState() {
    super.initState();
    _m = widget.existing ?? const MeterPlot(number: 1);
  }

  @override
  Widget build(BuildContext context) {
    final isNew = widget.existing == null;
    return Scaffold(
      appBar: AppBar(title: Text(isNew ? 'Новый счётчик' : 'Редактировать')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        ListTile(
          title: const Text('Номер участка'),
          subtitle: Text(_m.number.toString()),
          trailing: const Icon(Icons.grid_on),
          onTap: _pickNumber,
        ),
        ListTile(
          title: const Text('Ввод'),
          subtitle: Text(_m.input == null ? 'нет ввода' : _m.label),
          trailing: const Icon(Icons.call_split),
          onTap: _pickInput,
        ),
        DropdownButtonFormField<String>(
          value: _m.meterModel.isEmpty ? null : _m.meterModel,
          decoration: const InputDecoration(labelText: 'Модель счётчика'),
          items: const [
            DropdownMenuItem(value: 'Меркурий 201', child: Text('Меркурий 201 (барабан)')),
            DropdownMenuItem(value: 'Меркурий 231', child: Text('Меркурий 231 (ЖК)')),
            DropdownMenuItem(value: 'Нева 101', child: Text('Нева 101 (барабан)')),
            DropdownMenuItem(value: 'Энергомера CE101', child: Text('Энергомера CE101')),
            DropdownMenuItem(value: '', child: Text('Другая модель')),
          ],
          onChanged: (v) => setState(() => _m = _m.copyWith(meterModel: v ?? '')),
        ),
        SwitchListTile(
          title: const Text('Двухтарифный'),
          value: _m.tariffCount == 2,
          onChanged: (v) =>
              setState(() => _m = _m.copyWith(tariffCount: v ? 2 : 1)),
        ),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: _save,
          child: const Text('Сохранить'),
        ),
      ]),
    );
  }

  Future<void> _pickNumber() async {
    final n = await showDialog<int>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Номер участка'),
        content: SizedBox(
          width: 300,
          height: 360,
          child: GridView.builder(
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 5, childAspectRatio: 1.4),
            itemCount: DB.maxPlotNumber,
            itemBuilder: (_, i) => Center(
              child: InkWell(
                onTap: () => Navigator.pop(context, i + 1),
                child: Text((i + 1).toString()),
              ),
            ),
          ),
        ),
      ),
    );
    if (n != null) setState(() => _m = _m.copyWith(number: n));
  }

  Future<void> _pickInput() async {
    final v = await showDialog<int>(
      context: context,
      builder: (_) => SimpleDialog(
        title: const Text('Ввод'),
        children: [
          for (final i in [null, 1, 2, 3, 4])
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, i),
              child: Text(i == null ? 'нет ввода' : _m.number.toString() + '-' + i.toString()),
            ),
        ],
      ),
    );
    if (v != null) setState(() => _m = _m.copyWith(input: v));
  }

  Future<void> _save() async {
    if (widget.existing == null) {
      final dup = await DB.exists(_m.number, _m.input);
      if (dup) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text('Такой участок с этим вводом уже есть')));
        }
        return;
      }
      await DB.insertMeter(_m);
    } else {
      await DB.updateMeter(_m);
    }
    if (mounted) Navigator.pop(context);
  }
}
