import 'dart:io';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../database.dart';
import '../models.dart';
import '../ocr.dart';
import '../crop_overlay.dart';
import 'confirm_screen.dart';

class CaptureScreen extends StatefulWidget {
  final MeterPlot meter;
  final List<String> stages; // 'Т1', 'Т2', 'Сумма'

  const CaptureScreen({super.key, required this.meter, required this.stages});

  @override
  State<CaptureScreen> createState() => _CaptureScreenState();
}

class _CaptureScreenState extends State<CaptureScreen> {
  CameraController? _controller;
  bool _torch = false;
  bool _busy = false;
  bool _starting = true;
  late MeterPlot _meter;
  late Reading _draft;
  int _stageIndex = 0;

  @override
  void initState() {
    super.initState();
    _meter = widget.meter;
    _draft = Reading(meterId: _meter.id!, date: DateTime.now());
    _initCamera();
  }

  Future<void> _initCamera() async {
    final cameras = await availableCameras();
    if (cameras.isEmpty) {
      if (mounted) setState(() => _starting = false);
      return;
    }
    final back = cameras.firstWhere(
      (c) => c.lensDirection == CameraLensDirection.back,
      orElse: () => cameras.first,
    );
    final c = CameraController(back, ResolutionPreset.high, enableAudio: false);
    try {
      await c.initialize();
      if (mounted) setState(() => _controller = c);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Камера недоступна: ' + e.toString())));
      }
    }
    if (mounted) setState(() => _starting = false);
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _toggleTorch() async {
    final c = _controller;
    if (c == null) return;
    _torch = !_torch;
    try {
      await c.setFlashMode(_torch ? FlashMode.torch : FlashMode.off);
    } catch (_) {}
    if (mounted) setState(() {});
  }

  /// Один и тот же конвейер для снимка камеры и фото из галереи:
  /// зона цифр -> распознавание -> подтверждение.
  Future<void> _processImage(String path) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      if (_meter.cropZone == null) {
        final zone = await Navigator.of(context).push<List<double>>(
          MaterialPageRoute(
            builder: (_) => CropScreen(imagePath: path, initial: _meter.cropZone),
          ),
        );
        if (zone == null) {
          if (mounted) setState(() => _busy = false);
          return;
        }
        _meter = _meter.copyWith(cropZone: zone);
        await DB.updateMeter(_meter);
      }
      final res = await recognize(path,
          zone: _meter.cropZone, lcd: _meter.isLcd, digits: _meter.digits);
      if (!mounted) return;
      final updated = await Navigator.of(context).push<Reading>(
        MaterialPageRoute(
          builder: (_) => ConfirmScreen(
            imagePath: path,
            meter: _meter,
            ocr: res,
            tariff: widget.stages[_stageIndex],
            draft: _draft,
          ),
        ),
      );
      if (updated != null) {
        _draft = updated;
        if (_stageIndex + 1 < widget.stages.length) {
          final next = widget.stages[_stageIndex + 1];
          if (mounted) {
            setState(() {
              _stageIndex++;
              _busy = false;
            });
            ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Записано. Теперь снимите ' + next)));
          }
        } else {
          if (mounted) Navigator.of(context).pop(_draft);
        }
      } else {
        if (mounted) setState(() => _busy = false);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Ошибка: ' + e.toString())));
      }
    }
  }

  Future<void> _takePhoto() async {
    final c = _controller;
    if (c == null || _busy) return;
    final x = await c.takePicture();
    await _processImage(x.path);
  }

  Future<void> _pickFromGallery() async {
    final picker = ImagePicker();
    final x = await picker.pickImage(source: ImageSource.gallery, imageQuality: 100);
    if (x != null) await _processImage(x.path);
  }

  @override
  Widget build(BuildContext context) {
    final stage = widget.stages[_stageIndex];
    final progress = 'кадр ' + (_stageIndex + 1).toString() + ' из ' + widget.stages.length.toString();
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(stage + ' · участок ' + _meter.label + ' · ' + progress),
      ),
      body: _starting
          ? const Center(child: CircularProgressIndicator(color: Colors.white))
          : (_controller == null
              ? const Center(
                  child: Text('Камера недоступна',
                      style: TextStyle(color: Colors.white)))
              : CameraPreview(_controller!)),
      bottomNavigationBar: SafeArea(
        child: Container(
          color: Colors.black,
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              IconButton(
                onPressed: _busy ? null : _pickFromGallery,
                icon: const Icon(Icons.photo_library,
                    color: Colors.white, size: 30),
                tooltip: 'Выбрать фото из галереи',
              ),
              GestureDetector(
                onTap: _busy ? null : _takePhoto,
                child: Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 4),
                  ),
                  child: _busy
                      ? const Padding(
                          padding: EdgeInsets.all(22),
                          child: CircularProgressIndicator(color: Colors.white))
                      : const Icon(Icons.camera_alt, color: Colors.white),
                ),
              ),
              IconButton(
                onPressed: _toggleTorch,
                icon: Icon(Icons.flash_on,
                    color: _torch ? Colors.amber : Colors.white, size: 30),
                tooltip: 'Вспышка-подсветка',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
