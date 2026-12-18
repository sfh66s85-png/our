enum ShiftType { day, night, rest }
enum LeaveType { none, annual, casual, holiday, normal, missedPunch }

class Balances {
  double annual;
  double currentHours;
  double previousHours;
  double holiday;
  double casual;

  Balances({
    required this.annual,
    required this.currentHours,
    required this.previousHours,
    required this.holiday,
    required this.casual,
  });

  Map<String, dynamic> toJson() => {
    'annual': annual,
    'currentHours': currentHours,
    'previousHours': previousHours,
    'holiday': holiday,
    'casual': casual,
  };

  factory Balances.fromJson(Map<String, dynamic> j) => Balances(
    annual: (j['annual'] as num).toDouble(),
    currentHours: (j['currentHours'] as num).toDouble(),
    previousHours: (j['previousHours'] as num).toDouble(),
    holiday: (j['holiday'] as num).toDouble(),
    casual: (j['casual'] as num).toDouble(),
  );
}

class DayEdit {
  LeaveType leaveType;
  int currentHours;
  int previousHours;
  double annual;
  double holiday;
  double casual;
  int group;
  /// Null indicates a legacy record; do not infer historical deductions.
  Map<String, double>? debits;
  DayEdit({
    this.leaveType = LeaveType.none,
    this.currentHours = 0,
    this.previousHours = 0,
    this.annual = 0,
    this.holiday = 0,
    this.casual = 0,
    this.group = 3,
    this.debits,
  });
  Map<String, dynamic> toJson() => {
    'leaveType': leaveType.index,
    'currentHours': currentHours,
    'previousHours': previousHours,
    'annual': annual,
    'holiday': holiday,
    'casual': casual,
    'group': group,
    if (debits != null) 'debits': debits,
  };
  factory DayEdit.fromJson(Map<String, dynamic> j) => DayEdit(
    leaveType: LeaveType.values[j['leaveType'] ?? 0],
    currentHours: j['currentHours'] ?? 0,
    previousHours: j['previousHours'] ?? 0,
    annual: (j['annual'] ?? 0).toDouble(),
    holiday: (j['holiday'] ?? 0).toDouble(),
    casual: (j['casual'] ?? 0).toDouble(),
    debits: j['debits'] is Map ? (j['debits'] as Map).map((k, v) => MapEntry(k.toString(), (v as num).toDouble())) : null,
    group: j['group'] is int ? j['group'] as int : int.tryParse('${j['group'] ?? ''}') ?? 3,
  );
}

// --- العطلات الميلادية الثابتة ---
const Map<String, String> egyptFixedHolidays = {
  '01-07': 'عيد الميلاد المجيد',
  '01-25': 'عيد الشرطة / ثورة 25 يناير',
  '04-25': 'عيد تحرير سيناء',
  '05-01': 'عيد العمال',
  '06-30': 'ثورة 30 يونيو',
  '07-23': 'ثورة 23 يوليو',
  '10-06': 'عيد القوات المسلحة',
};

// --- العطلات الإسلامية ---
const Map<String, String> islamicHolidaysByHijri = {
  '1-1': 'رأس السنة الهجرية',
  '3-12': 'المولد النبوي الشريف',
  '10-1': 'عيد الفطر المبارك',
  '10-2': 'عيد الفطر المبارك',
  '10-3': 'عيد الفطر المبارك',
  '12-9': 'وقفة عرفات',
  '12-10': 'عيد الأضحى المبارك',
  '12-11': 'عيد الأضحى المبارك',
  '12-12': 'عيد الأضحى المبارك',
  '12-13': 'عيد الأضحى المبارك',
};

// --- العطلات المتغيرة ---
const Map<String, String> otherVariableHolidays = {
  '2025-04-21': 'شم النسيم',
  '2026-04-13': 'شم النسيم',
  '2027-05-03': 'شم النسيم',
};

final DateTime referenceNoon = DateTime.utc(2025, 12, 29, 12, 0, 0);

const List<ShiftType> cycle = [
  ShiftType.day,
  ShiftType.day,
  ShiftType.night,
  ShiftType.night,
  ShiftType.rest,
  ShiftType.rest,
  ShiftType.rest,
  ShiftType.rest,
];

const Map<int, int> groupOffsets = {
  1: 4,
  2: 6,
  3: 0,
  4: 2,
};

ShiftType shiftForDateAndGroup(DateTime date, int group) {
  if (group == 0) return ShiftType.day;
  DateTime targetNoon = DateTime.utc(date.year, date.month, date.day, 12, 0, 0);
  final int daysSinceRef = targetNoon.difference(referenceNoon).inDays;
  final int offset = groupOffsets[group] ?? 0;
  final int idx = ((daysSinceRef + offset) % 8 + 8) % 8;
  return cycle[idx];
}

Map<String, int> gregorianToHijri(DateTime date) {
    int y = date.year;
    int m = date.month;
    int d = date.day;

    int a = ((14 - m) / 12).floor();
    int y2 = y + 4800 - a;
    int m2 = m + 12 * a - 3;
    int jd = (d + ((153 * m2 + 2) / 5).floor() + 365 * y2 + (y2 / 4).floor() - (y2 / 100).floor() + (y2 / 400).floor() - 32045).toInt();

    int l = jd - 1948440 + 10632;
    int n = ((l - 1) / 10631).floor();
    l = l - 10631 * n + 354;
    int j = (((10985 - l) / 5316).floor()) * (((50 * l) / 17719).floor()) + ((l / 5670).floor()) * (((43 * l) / 15238).floor());
    l = l - (((30 - j) / 15).floor()) * (((17719 * j) / 50).floor()) - ((j / 16).floor()) * (((15238 * j) / 43).floor()) + 29;
    int mm = ((24 * l) / 709).floor();
    int day = l - ((709 * mm) / 24).floor();
    int year = 30 * n + j - 30;
    int month = mm;

    return {'year': year, 'month': month, 'day': day};
  }

const List<String> hijriMonthNames = [
    'محرم',
    'صفر',
    'ربيع الأول',
    'ربيع الآخر',
    'جمادى الأولى',
    'جمادى الآخرة',
    'رجب',
    'شعبان',
    'رمضان',
    'شوال',
    'ذو القعدة',
    'ذو الحجة',
  ];


// Display mapping is identical to the original Home dropdown (stored codes unchanged).
const groupDisplayOrder = <int>[0, 4, 3, 2, 1];
int displayGroupNumber(int group) => group == 0 ? 0 : 5 - group;

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);
DateTime plusDays(DateTime d, int n) => DateTime(d.year, d.month, d.day + n);
String dateKey(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

String? holidayForDate(DateTime date) {
  final key = dateKey(date);
  final fixed = egyptFixedHolidays[key.substring(5)] ?? otherVariableHolidays[key];
  if (fixed != null) return fixed;
  final h = gregorianToHijri(date);
  return islamicHolidaysByHijri['${h['month']}-${h['day']}'];
}

bool isFullLeave(DayEdit? edit) => edit != null &&
    edit.leaveType != LeaveType.none && edit.leaveType != LeaveType.missedPunch;

int countMissedPunches(Map<String, DayEdit> edits, DateTime date, {String? excluding}) {
  return edits.entries.where((e) =>
      e.key != excluding && e.key.startsWith(dateKey(date).substring(0, 7)) &&
      e.value.leaveType == LeaveType.missedPunch).length;
}

Balances initialBalances() => Balances(annual: 21, currentHours: 120, previousHours: 40, holiday: 5, casual: 2);

/// Transactional replacement. Legacy data is retained as-is; it cannot be
/// refunded automatically since the original persisted no per-record debits.
class WorkRuleException implements Exception {
  final String code;
  const WorkRuleException(this.code);
  @override String toString() => code;
}

class LedgerResult {
  final Balances balances;
  final DayEdit? edit;
  const LedgerResult(this.balances, this.edit);
}

LedgerResult updateLedger({
  required Balances balances, required Map<String, DayEdit> edits,
  required DateTime date, required int group, required LeaveType leave,
  required int currentHours, required int previousHours,
  bool remove = false,
}) {
  final key = dateKey(date);
  final old = edits[key];
  if (!groupDisplayOrder.contains(group)) throw const WorkRuleException('group');
  if (!remove && shiftForDateAndGroup(date, group) == ShiftType.rest) {
    throw const WorkRuleException('rest');
  }
  if (currentHours < 0 || currentHours > 12 || previousHours < 0 || previousHours > 12) {
    throw const WorkRuleException('hours');
  }
  if (!remove && leave == LeaveType.missedPunch &&
      countMissedPunches(edits, date, excluding: key) >= 2) {
    throw const WorkRuleException('punch');
  }
  if (!remove && old != null && old.debits == null) {
    throw const WorkRuleException('legacy');
  }
  if (!remove && old != null && old.group != group) {
    throw const WorkRuleException('groupMismatch');
  }
  final values = balances.toJson().map((k, v) => MapEntry(k, (v as num).toDouble()));
  // Restore only known actual debits, never infer from legacy snapshots.
  for (final item in (old?.debits ?? const <String, double>{}).entries) {
    if (values.containsKey(item.key)) values[item.key] = values[item.key]! + item.value;
  }
  if (remove || (leave == LeaveType.none && currentHours == 0 && previousHours == 0)) {
    return LedgerResult(Balances.fromJson(values), null);
  }
  final debits = <String, double>{};
  if (leave == LeaveType.annual) debits['annual'] = 1;
  if (leave == LeaveType.casual) debits['casual'] = 1;
  if (leave == LeaveType.holiday) debits['holiday'] = 1;
  if (currentHours > 0) debits['currentHours'] = currentHours.toDouble();
  if (previousHours > 0) debits['previousHours'] = previousHours.toDouble();
  for (final debit in debits.entries) {
    if (values[debit.key]! < debit.value) throw const WorkRuleException('balance');
    values[debit.key] = values[debit.key]! - debit.value;
  }
  final b = Balances.fromJson(values);
  return LedgerResult(b, DayEdit(leaveType: leave, currentHours: currentHours,
    previousHours: previousHours, annual: b.annual, holiday: b.holiday,
    casual: b.casual, group: group, debits: debits));
}

class WorkDay {
  final DateTime date;
  final ShiftType shift;
  final DayEdit? edit;
  final String? holiday;
  const WorkDay(this.date, this.shift, this.edit, this.holiday);
  bool get leave => isFullLeave(edit);
}

List<WorkDay> workRange(DateTime start, DateTime end, int group, Map<String, DayEdit> edits) {
  if (end.isBefore(start)) return [];
  final rows = <WorkDay>[];
  for (var d = dateOnly(start); !d.isAfter(dateOnly(end)); d = plusDays(d, 1)) {
    final stored = edits[dateKey(d)];
    rows.add(WorkDay(d, shiftForDateAndGroup(d, group),
      stored?.group == group ? stored : null, holidayForDate(d)));
  }
  return rows;
}

WorkDay? nextWorkingDay(DateTime today, int group, Map<String, DayEdit> edits) {
  for (final row in workRange(today, plusDays(today, 90), group, edits)) {
    if (row.shift != ShiftType.rest && !row.leave) return row;
  }
  return null;
}
