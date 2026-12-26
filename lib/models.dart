class MeterPlot {
  final int? id;
  final int number;
  final int? input;
  final String meterModel;
  final bool isLcd;
  final int digits;
  final int tariffCount;
  final List<double>? cropZone; // [l, t, w, h] в долях 0..1

  const MeterPlot({
    this.id,
    required this.number,
    this.input,
    this.meterModel = '',
    this.isLcd = true,
    this.digits = 6,
    this.tariffCount = 1,
    this.cropZone,
  });

  String get label => input == null ? '$number' : '$number-$input';

  MeterPlot copyWith({
    int? id,
    int? number,
    Object? input = _unset,
    String? meterModel,
    bool? isLcd,
    int? digits,
    int? tariffCount,
    List<double>? cropZone,
  }) {
    return MeterPlot(
      id: id ?? this.id,
      number: number ?? this.number,
      input: input == _unset ? this.input : input as int?,
      meterModel: meterModel ?? this.meterModel,
      isLcd: isLcd ?? this.isLcd,
      digits: digits ?? this.digits,
      tariffCount: tariffCount ?? this.tariffCount,
      cropZone: cropZone ?? this.cropZone,
    );
  }

  Map<String, Object?> toMap() => {
        'number': number,
        'input': input,
        'meter_model': meterModel,
        'is_lcd': isLcd ? 1 : 0,
        'digits': digits,
        'tariff_count': tariffCount,
        'crop_zone': cropZone?.join(','),
      };

  static MeterPlot fromMap(Map<String, Object?> m) => MeterPlot(
        id: m['id'] as int,
        number: m['number'] as int,
        input: m['input'] as int?,
        meterModel: (m['meter_model'] ?? '') as String,
        isLcd: (m['is_lcd'] ?? 1) == 1,
        digits: (m['digits'] ?? 6) as int,
        tariffCount: (m['tariff_count'] ?? 1) as int,
        cropZone: (m['crop_zone'] as String?)
            ?.split(',')
            .map(double.parse)
            .toList(),
      );
}

class Reading {
  final int? id;
  final int meterId;
  final DateTime date;
  final double? t1;
  final double? t2;
  final double? sum;
  final String? photo1;
  final String? photo2;
  final String? photo3;

  Reading({
    this.id,
    required this.meterId,
    required this.date,
    this.t1,
    this.t2,
    this.sum,
    this.photo1,
    this.photo2,
    this.photo3,
  });

  bool get isCompleteSum => t1 != null && t2 != null && sum != null;

  Reading copyWith({
    double? t1,
    double? t2,
    double? sum,
    Object? photo1 = _unset,
    Object? photo2 = _unset,
    Object? photo3 = _unset,
  }) {
    return Reading(
      id: id,
      meterId: meterId,
      date: date,
      t1: t1 ?? this.t1,
      t2: t2 ?? this.t2,
      sum: sum ?? this.sum,
      photo1: photo1 == _unset ? this.photo1 : photo1 as String?,
      photo2: photo2 == _unset ? this.photo2 : photo2 as String?,
      photo3: photo3 == _unset ? this.photo3 : photo3 as String?,
    );
  }

  Map<String, Object?> toMap() => {
        'id': id,
        'meter_id': meterId,
        'date': date.toIso8601String(),
        't1': t1,
        't2': t2,
        'sum': sum,
        'photo1': photo1,
        'photo2': photo2,
        'photo3': photo3,
      };

  static Reading fromMap(Map<String, Object?> m) => Reading(
        id: m['id'] as int?,
        meterId: m['meter_id'] as int,
        date: DateTime.parse(m['date'] as String),
        t1: m['t1'] as double?,
        t2: m['t2'] as double?,
        sum: m['sum'] as double?,
        photo1: m['photo1'] as String?,
        photo2: m['photo2'] as String?,
        photo3: m['photo3'] as String?,
      );
}

const Object _unset = Object();
