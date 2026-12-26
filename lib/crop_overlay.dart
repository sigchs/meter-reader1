import 'dart:io';
import 'package:flutter/material.dart';

class CropScreen extends StatefulWidget {
  final String imagePath;
  final List<double>? initial;
  const CropScreen({super.key, required this.imagePath, this.initial});

  @override
  State<CropScreen> createState() => _CropScreenState();
}

class _CropScreenState extends State<CropScreen> {
  Rect _rect = const Rect.fromLTRB(0.1, 0.25, 0.9, 0.7);
  static const _handle = 36.0;

  @override
  void initState() {
    super.initState();
    final z = widget.initial;
    if (z != null && z.length == 4) {
      _rect = Rect.fromLTRB(z[0], z[1], z[0] + z[2], z[1] + z[3]);
    }
  }

  void _clamp() {
    _rect = Rect.fromLTRB(
      _rect.left.clamp(0.0, 1.0),
      _rect.top.clamp(0.0, 1.0),
      _rect.right.clamp(0.0, 1.0),
      _rect.bottom.clamp(0.0, 1.0),
    );
    if (_rect.width < 0.05 || _rect.height < 0.05) {
      _rect = const Rect.fromLTRB(0.1, 0.25, 0.9, 0.7);
    }
  }

  @override
  Widget build(BuildContext context) {
    final z = [_rect.left, _rect.top, _rect.width, _rect.height];
    return Scaffold(
      appBar: AppBar(
        title: const Text('Зона цифр'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, z),
            child: const Text('Сохранить зону',
                style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
      body: LayoutBuilder(builder: (context, cons) {
        return GestureDetector(
          onPanUpdate: (d) {
            setState(() {
              final dx = d.delta.dx / cons.maxWidth;
            final dy = d.delta.dy / cons.maxHeight;
            _rect = _rect.shift(Offset(dx, dy));
              _clamp();
            });
          },
          child: Stack(children: [
            Positioned.fill(
                child: Image.file(File(widget.imagePath), fit: BoxFit.contain)),
            Positioned(
              left: _rect.left * cons.maxWidth,
              top: _rect.top * cons.maxHeight,
              width: _rect.width * cons.maxWidth,
              height: _rect.height * cons.maxHeight,
              child: Container(
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.amber, width: 3),
                  color: Colors.white.withValues(alpha: 0.08),
                ),
                child: Stack(children: _handles(cons)),
              ),
            ),
          ]),
        );
      }),
    );
  }

  List<Widget> _handles(BoxConstraints cons) {
    Widget handle(Alignment a, void Function(Offset d) move) {
      return Align(
        alignment: a,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onPanUpdate: (d) => setState(() {
            move(Offset(d.delta.dx / cons.maxWidth, d.delta.dy / cons.maxHeight));
            _clamp();
          }),
          child: Container(
            width: _handle,
            height: _handle,
            decoration: BoxDecoration(
              color: Colors.amber.withValues(alpha: 0.4),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.amber, width: 2),
            ),
          ),
        ),
      );
    }

    return [
      handle(Alignment.topLeft,
          (d) => _rect = Rect.fromLTRB(_rect.left + d.dx, _rect.top + d.dy, _rect.right, _rect.bottom)),
      handle(Alignment.topRight,
          (d) => _rect = Rect.fromLTRB(_rect.left, _rect.top + d.dy, _rect.right + d.dx, _rect.bottom)),
      handle(Alignment.bottomLeft,
          (d) => _rect = Rect.fromLTRB(_rect.left + d.dx, _rect.top, _rect.right, _rect.bottom + d.dy)),
      handle(Alignment.bottomRight,
          (d) => _rect = Rect.fromLTRB(_rect.left, _rect.top, _rect.right + d.dx, _rect.bottom + d.dy)),
    ];
  }
}
