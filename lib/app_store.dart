import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'work_rules.dart';

class WorkState {
  int group;
  Balances balances;
  Map<String, DayEdit> edits;
  bool todayOnly;
  int hijriFormat;
  String language;
  String theme;
  bool alerts;
  int dayStart, nightStart, lead;
  WorkState({
    required this.balances, required this.edits, this.group = 3,
    this.todayOnly = false, this.hijriFormat = 1, this.language = 'ar',
    this.theme = 'system', this.alerts = false, this.dayStart = 420,
    this.nightStart = 1140, this.lead = 60,
  });
  factory WorkState.defaults() => WorkState(balances: initialBalances(), edits: {});
  Map<String, dynamic> toJson() => {
    'schema': 2, 'selectedGroup': group, 'balances': balances.toJson(),
    'dayEdits': edits.map((k, v) => MapEntry(k, v.toJson())),
    'openFilteredToToday': todayOnly, 'hijriFormat': hijriFormat,
    'language': language, 'theme': theme, 'alerts': alerts,
    'dayStart': dayStart, 'nightStart': nightStart, 'lead': lead,
  };
  factory WorkState.fromJson(Map<String, dynamic> j) {
    final rawBalances = Map<String, dynamic>.from(j['balances'] as Map);
    final balances = Balances.fromJson(rawBalances);
    // Legacy balances are retained, including historical negatives.
    for (final v in balances.toJson().values) {
      if (!(v as num).isFinite) throw const FormatException('Invalid balance');
    }
    final group = j['selectedGroup'] as int? ?? 3;
    if (!groupDisplayOrder.contains(group)) throw const FormatException('Invalid group');
    final rawEdits = Map<String, dynamic>.from(j['dayEdits'] as Map? ?? {});
    if (rawEdits.length > 30000) throw const FormatException('Too many records');
    final edits = <String, DayEdit>{};
    for (final entry in rawEdits.entries) {
      final date = DateTime.tryParse(entry.key);
      if (date == null || dateKey(date) != entry.key || date.year < 1900 || date.year > 2200) {
        throw const FormatException('Invalid record date');
      }
      final edit = DayEdit.fromJson(Map<String, dynamic>.from(entry.value as Map));
      if (!groupDisplayOrder.contains(edit.group) || edit.currentHours < 0 ||
          edit.currentHours > 12 || edit.previousHours < 0 || edit.previousHours > 12) {
        throw const FormatException('Invalid record');
      }
      if (edit.debits != null) {
        final expected = <String,double>{
          if (edit.leaveType == LeaveType.annual) 'annual': 1,
          if (edit.leaveType == LeaveType.holiday) 'holiday': 1,
          if (edit.leaveType == LeaveType.casual) 'casual': 1,
          if (edit.currentHours > 0) 'currentHours': edit.currentHours.toDouble(),
          if (edit.previousHours > 0) 'previousHours': edit.previousHours.toDouble(),
        };
        if (edit.debits!.length != expected.length ||
            expected.entries.any((e) => edit.debits![e.key] != e.value)) {
          throw const FormatException('Invalid debit history');
        }
      }
      edits[entry.key] = edit;
    }
    final dayStart = j['dayStart'] as int? ?? 420;
    final nightStart = j['nightStart'] as int? ?? 1140;
    final lead = j['lead'] as int? ?? 60;
    if (dayStart < 0 || dayStart >= 1440 || nightStart < 0 || nightStart >= 1440 ||
        lead < 0 || lead > 1440) throw const FormatException('Invalid reminder time');
    return WorkState(group: group, balances: balances, edits: edits,
      todayOnly: j['openFilteredToToday'] == true,
      hijriFormat: j['hijriFormat'] == 0 ? 0 : 1,
      language: j['language'] == 'en' ? 'en' : 'ar',
      theme: ['dark','light','system'].contains(j['theme']) ? j['theme'] as String : 'system',
      alerts: j['alerts'] == true, dayStart: dayStart, nightStart: nightStart, lead: lead);
  }
  WorkState copy() => WorkState.fromJson(toJson());
}

class WorkStore {
  static const key = 'ourteamStateV2';
  static Future<WorkState> load() async {
    final p = await SharedPreferences.getInstance();
    final current = p.getString(key);
    if (current != null) return WorkState.fromJson(Map<String,dynamic>.from(jsonDecode(current) as Map));
    final rawBalances = p.getString('balances');
    final rawEdits = p.getString('dayEdits');
    // Import original keys without rewriting them until the user changes something.
    return WorkState.fromJson({
      'selectedGroup': p.getInt('selectedGroup') ?? 3,
      'balances': rawBalances == null ? initialBalances().toJson() : jsonDecode(rawBalances),
      'dayEdits': rawEdits == null ? {} : jsonDecode(rawEdits),
      'openFilteredToToday': p.getBool('openFilteredToToday') ?? false,
      'hijriFormat': p.getInt('hijriFormat') ?? 1,
      'theme': p.containsKey('isDark') ? ((p.getBool('isDark') ?? false) ? 'dark' : 'light') : 'system',
    });
  }
  static Future<void> save(WorkState state) async {
    // One atomic logical snapshot; original keys remain available for rollback.
    final p = await SharedPreferences.getInstance();
    if (!await p.setString(key, jsonEncode(state.toJson()))) {
      throw StateError('Could not save data');
    }
  }
  static String backup(WorkState s) => const JsonEncoder.withIndent('  ').convert({
    'format': 'OurTeamBackup', 'schema': 2, 'createdAt': DateTime.now().toUtc().toIso8601String(),
    'data': s.toJson(),
  });
  static WorkState restore(String input) {
    if (input.length > 8 * 1024 * 1024) throw const FormatException('Backup too large');
    final decoded = jsonDecode(input);
    if (decoded is! Map || decoded['format'] != 'OurTeamBackup' || decoded['schema'] != 2) {
      throw const FormatException('Not an Our Team backup');
    }
    final data = Map<String,dynamic>.from(decoded['data'] as Map);
    if (data['schema'] != 2 || !data.containsKey('balances') || !data.containsKey('dayEdits')) {
      throw const FormatException('Incomplete backup');
    }
    return WorkState.fromJson(data);
  }
}
