import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/services.dart';
import 'app_store.dart';
import 'work_rules.dart';
import 'l10n.dart';

class NativeBridge {
  static const _channel = MethodChannel('ourteam/native');
  static Future<bool> requestNotificationPermission() async =>
    await _channel.invokeMethod<bool>('requestNotificationPermission') ?? false;
  static Future<void> sync(WorkState state) async {
    final now = DateTime.now();
    final today = dateOnly(now);
    final rows = workRange(today, plusDays(today, 89), state.group, state.edits);
    final plan = <Map<String, dynamic>>[];
    final widgets = <Map<String,dynamic>>[];
    for (final row in rows) {
      final label = shiftName(state.language,row.shift);
      widgets.add({'date': dateKey(row.date), 'shift': label, 'kind': row.shift.name,
        'leave': row.leave, 'group': groupName(state.language,state.group)});
      if (!state.alerts || row.shift == ShiftType.rest || row.leave ||
          row.date.isAfter(plusDays(today, 55))) continue;
      final minute = row.shift == ShiftType.day ? state.dayStart : state.nightStart;
      final start = DateTime(row.date.year,row.date.month,row.date.day,minute ~/ 60,minute % 60);
      final alarm = start.subtract(Duration(minutes:state.lead));
      if (!alarm.isAfter(now)) continue;
      final time = '${(minute ~/ 60).toString().padLeft(2,"0")}:${(minute % 60).toString().padLeft(2,"0")}';
      plan.add({'id': dateKey(row.date).replaceAll('-',''), 'timeMs': alarm.millisecondsSinceEpoch,
        'title': tr(state.language,'تذكير الوردية','Shift reminder'),
        'body':'$label • ${dateKey(row.date)} • $time'});
    }
    // 56 days may contain 56 day-group reminders; below iOS's pending limit.
    await _channel.invokeMethod('sync', {'reminders':jsonEncode(plan),
      'widget':jsonEncode(widgets), 'enabled':state.alerts});
  }
  static Future<void> share(String filename, Uint8List data, String mime) async {
    final base = await _channel.invokeMethod<String>('exportDirectory');
    if (base == null) throw StateError('Export directory unavailable');
    final root = await Directory(base).create(recursive:true);
    final dir = await root.createTemp('share_');
    final f = File('${dir.path}/$filename');
    await f.writeAsBytes(data,flush:true);
    await _channel.invokeMethod('shareFile',{'path':f.path,'mime':mime});
    // Native share targets may read asynchronously; leave temp files to OS cache cleanup.
  }
  static Future<String?> pickBackup() async => _channel.invokeMethod<String>('pickBackup');
}
