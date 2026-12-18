import 'package:flutter_test/flutter_test.dart';
import 'package:ourteam/work_rules.dart';
import 'package:ourteam/app_store.dart';

void main() {
  final ref = DateTime(2025, 12, 29);
  test('Exact original shift cycle and stored group codes', () {
    const expected = {
      0: 'dddddddd', 1: 'rrrrddnn', 2: 'rrddnnrr',
      3: 'ddnnrrrr', 4: 'nnrrrrdd',
    };
    for (final group in expected.keys) {
      for (var day = -400; day <= 400; day++) {
        final got = shiftForDateAndGroup(plusDays(ref, day), group);
        expect(got.name[0], expected[group]![(day % 8 + 8) % 8],
          reason: 'group $group offset $day');
      }
    }
    expect(groupDisplayOrder.map(displayGroupNumber).toList(), [0,1,2,3,4]);
  });
  test('Original starting balances', () {
    expect(initialBalances().toJson(), {
      'annual':21.0,'currentHours':120.0,'previousHours':40.0,'holiday':5.0,'casual':2.0,
    });
  });
  test('Repeated edits do not double deduct, and deletion refunds exact debits', () {
    final edits = <String, DayEdit>{};
    LedgerResult save(Balances balance, int hours, {bool remove = false}) {
      return updateLedger(balances:balance, edits:edits,date:ref,group:3,
        leave:LeaveType.annual,currentHours:hours,previousHours:2,remove:remove);
    }
    final first=save(initialBalances(),5);
    expect(first.balances.annual,20);
    expect(first.balances.currentHours,115);
    expect(first.balances.previousHours,38);
    edits[dateKey(ref)]=first.edit!;
    final repeated=save(first.balances,5);
    expect(repeated.balances.toJson(),first.balances.toJson());
    final changed=save(repeated.balances,3);
    expect(changed.balances.currentHours,117);
    edits[dateKey(ref)]=changed.edit!;
    expect(save(changed.balances,0,remove:true).balances.toJson(),initialBalances().toJson());
  });
  test('No edits on rest days, no insufficient or invalid deductions', () {
    final b=initialBalances()..casual=0;
    LedgerResult attempt(DateTime date, LeaveType type, int hours) =>
      updateLedger(balances:b,edits:{},date:date,group:3,leave:type,currentHours:hours,previousHours:0);
    expect(()=>attempt(plusDays(ref,4),LeaveType.annual,0),throwsA(isA<WorkRuleException>()));
    expect(()=>attempt(ref,LeaveType.casual,0),throwsA(isA<WorkRuleException>()));
    expect(()=>attempt(ref,LeaveType.none,13),throwsA(isA<WorkRuleException>()));
    expect(b.annual,21);
  });
  test('Missed punches limited to two per calendar month', () {
    final edits=<String,DayEdit>{};
    final b=initialBalances();
    for (var i=1; i<=2; i++) {
      final d=DateTime(2026,1,i);
      edits[dateKey(d)]=updateLedger(balances:b,edits:edits,date:d,group:0,
        leave:LeaveType.missedPunch,currentHours:0,previousHours:0).edit!;
    }
    expect(()=>updateLedger(balances:b,edits:edits,date:DateTime(2026,1,3),group:0,
      leave:LeaveType.missedPunch,currentHours:0,previousHours:0),throwsA(isA<WorkRuleException>()));
    expect(countMissedPunches(edits,DateTime(2026,2,1)),0);
  });
  test('Legacy records retain original fields and are never refunded automatically', () {
    final prior=DayEdit(leaveType:LeaveType.annual,group:3,currentHours:2);
    final b=initialBalances()..annual=20;
    final edits={dateKey(ref):prior};
    final removed=updateLedger(balances:b,edits:edits,date:ref,group:3,leave:LeaveType.none,
      currentHours:0,previousHours:0,remove:true);
    expect(removed.balances.annual,20);
    expect(removed.edit,isNull);
    expect(DayEdit.fromJson(prior.toJson()).debits,isNull);
  });
  test('Backup round trip and invalid data rejection', () {
    final s=WorkState.defaults();
    final r=updateLedger(balances:s.balances,edits:s.edits,date:ref,group:3,
      leave:LeaveType.annual,currentHours:2,previousHours:1);
    s.balances=r.balances; s.edits[dateKey(ref)]=r.edit!;
    expect(WorkStore.restore(WorkStore.backup(s)).toJson(),s.toJson());
    expect(()=>WorkStore.restore('{"wrong":true}'),throwsA(isA<FormatException>()));
  });
}
