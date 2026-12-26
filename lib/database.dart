import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import 'models.dart';

class DB {
  static Database? _db;
  static const int maxPlotNumber = 220;

  static Future<Database> get instance async {
    if (_db != null) return _db!;
    final dir = await getDatabasesPath();
    _db = await openDatabase(
      join(dir, 'meters.db'),
      version: 2,
      onUpgrade: (db, o, n) async {},
      onCreate: (db, v) async {
        await db.execute(
            'CREATE TABLE meters(id INTEGER PRIMARY KEY AUTOINCREMENT, '
            'number INTEGER NOT NULL, input INTEGER, '
            'meter_model TEXT NOT NULL DEFAULT "", '
            'is_lcd INTEGER NOT NULL DEFAULT 1, '
            'digits INTEGER NOT NULL DEFAULT 6, '
            'tariff_count INTEGER NOT NULL DEFAULT 1, crop_zone TEXT)');
        await db.execute(
            'CREATE TABLE readings(id INTEGER PRIMARY KEY AUTOINCREMENT, '
            'meter_id INTEGER NOT NULL, date TEXT NOT NULL, '
            't1 REAL, t2 REAL, sum REAL, '
            'photo1 TEXT, photo2 TEXT, photo3 TEXT)');
        await db.execute(
            'CREATE UNIQUE INDEX idx_rd ON readings(meter_id, date)');
      },
    );
    return _db!;
  }

  static String _dayKey(DateTime d) =>
      d.year.toString().padLeft(4, '0') +
      '-' +
      d.month.toString().padLeft(2, '0') +
      '-' +
      d.day.toString().padLeft(2, '0');

  static Future<List<MeterPlot>> meters() async {
    final db = await instance;
    final rows = await db.query('meters', orderBy: 'number, input');
    return rows.map(MeterPlot.fromMap).toList();
  }

  static Future<bool> exists(int number, int? input) async {
    final db = await instance;
    final rows = await db.query('meters',
        where: 'number = ? AND input IS ?', whereArgs: [number, input]);
    return rows.isNotEmpty;
  }

  static Future<int> insertMeter(MeterPlot m) async {
    final db = await instance;
    return db.insert('meters', m.toMap());
  }

  static Future<void> updateMeter(MeterPlot m) async {
    final db = await instance;
    await db.update('meters', m.toMap(), where: 'id = ?', whereArgs: [m.id]);
  }

  static Future<void> deleteMeter(int id) async {
    final db = await instance;
    await db.delete('readings', where: 'meter_id = ?', whereArgs: [id]);
    await db.delete('meters', where: 'id = ?', whereArgs: [id]);
  }

  static Future<Reading?> todayReading(int meterId) async {
    final db = await instance;
    final rows = await db.query('readings',
        where: 'meter_id = ? AND date LIKE ?',
        whereArgs: [meterId, _dayKey(DateTime.now()) + '%']);
    return rows.isEmpty ? null : Reading.fromMap(rows.first);
  }

  /// Последнее показание строго до сегодняшнего дня — для проверки монотонности.
  static Future<Reading?> lastReading(int meterId) async {
    final db = await instance;
    final rows = await db.query('readings',
        where: 'meter_id = ? AND date < ?',
        whereArgs: [meterId, _dayKey(DateTime.now())],
        orderBy: 'date DESC',
        limit: 1);
    return rows.isEmpty ? null : Reading.fromMap(rows.first);
  }

  static Future<void> upsertReading(Reading r) async {
    final db = await instance;
    final existing = await db.query('readings',
        where: 'meter_id = ? AND date LIKE ?',
        whereArgs: [r.meterId, _dayKey(r.date) + '%']);
    if (existing.isEmpty) {
      await db.insert('readings', r.toMap());
    } else {
      final m = r.toMap()..['id'] = existing.first['id'];
      await db.update('readings', m,
          where: 'id = ?', whereArgs: [existing.first['id']]);
    }
  }

  /// Все записи с данными счётчика, новейшие сверху.
  static Future<List<Map<String, Object?>>> journal() async {
    final db = await instance;
    final sql = 'SELECT r.*, m.number, m.input, m.meter_model '
        'FROM readings r JOIN meters m ON m.id = r.meter_id '
        'ORDER BY r.date DESC, r.id DESC';
    return db.rawQuery(sql);
  }
}
