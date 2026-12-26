import 'dart:io';
import 'package:gal/gal.dart';
import 'package:path_provider/path_provider.dart';

const albumName = 'Показания счетчиков';
const archiveDirName = 'meter_photos';

/// Копирует снимок во внутренний архив и в системный альбом галереи.
/// Возвращает путь файла в архиве. Если альбом недоступен, фото всё равно
/// остаётся в архиве приложения.
Future<String> saveReadingPhoto(String srcPath, String fileName) async {
  final docs = await getApplicationDocumentsDirectory();
  final dir = Directory(docs.path + '/' + archiveDirName);
  await dir.create(recursive: true);
  final dst = File(dir.path + '/' + fileName);
  await File(srcPath).copy(dst.path);
  try {
    await Gal.putImage(dst.path, album: albumName);
  } catch (_) {
    // фото сохранено только в архиве приложения
  }
  return dst.path;
}

Future<String?> archivePathByName(String fileName) async {
  final docs = await getApplicationDocumentsDirectory();
  final f = File(docs.path + '/' + archiveDirName + '/' + fileName);
  return f.existsSync() ? f.path : null;
}
