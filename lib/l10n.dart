import 'work_rules.dart';

String tr(String lang, String ar, String en) => lang == 'en' ? en : ar;
String groupName(String lang, int group) => group == 0
  ? tr(lang, 'مجموعة النهار', 'Day group')
  : tr(lang, 'المجموعة ${displayGroupNumber(group)}', 'Group ${displayGroupNumber(group)}');
String shiftName(String lang, ShiftType shift) => switch (shift) {
  ShiftType.day => tr(lang, 'نهارية', 'Day shift'),
  ShiftType.night => tr(lang, 'ليلية', 'Night shift'),
  ShiftType.rest => tr(lang, 'راحة', 'Rest'),
};
String leaveName(String lang, LeaveType leave) => switch (leave) {
  LeaveType.none => tr(lang, 'بدون إجازة', 'No leave'),
  LeaveType.annual => tr(lang, 'إجازة سنوية', 'Annual leave'),
  LeaveType.casual => tr(lang, 'إجازة عارضة', 'Casual leave'),
  LeaveType.holiday => tr(lang, 'إجازة عطلة', 'Holiday leave'),
  LeaveType.normal => tr(lang, 'إجازة مسجلة', 'Recorded leave'),
  LeaveType.missedPunch => tr(lang, 'نسيان بصمة', 'Missed punch'),
};
const hijriEnglish = ['Muharram','Safar','Rabi I','Rabi II','Jumada I','Jumada II','Rajab','Sha’ban','Ramadan','Shawwal','Dhu al-Qi’dah','Dhu al-Hijjah'];
String hijriLabel(String lang, DateTime date, int format) {
  final h = gregorianToHijri(date);
  final month = (h['month']! - 1).clamp(0,11).toInt();
  final names = lang == 'en' ? hijriEnglish : hijriMonthNames;
  return format == 0 ? "${h['day']} ${names[month]} ${h['year']}" : tr(lang, "${h['day']} ${names[month]}، سنة ${h['year']} هـ", "${h['day']} ${names[month]} ${h['year']} AH");
}
const holidayEnglish = {
 'عيد الميلاد المجيد': 'Coptic Christmas', 'عيد الشرطة / ثورة 25 يناير': 'Police Day / January 25',
 'عيد تحرير سيناء': 'Sinai Liberation Day', 'عيد العمال': 'Labour Day',
 'ثورة 30 يونيو': 'June 30 Revolution', 'ثورة 23 يوليو': 'July 23 Revolution',
 'عيد القوات المسلحة': 'Armed Forces Day', 'رأس السنة الهجرية': 'Islamic New Year',
 'المولد النبوي الشريف': 'Prophet’s Birthday', 'عيد الفطر المبارك': 'Eid al-Fitr',
 'وقفة عرفات': 'Arafat Day', 'عيد الأضحى المبارك': 'Eid al-Adha', 'شم النسيم': 'Sham El-Nessim'
};
String holidayName(String lang, String name) => lang == 'en' ? holidayEnglish[name] ?? name : name;
String ruleMessage(String lang, String code) => switch (code) {
 'rest' => tr(lang,'لا تسجل إجازة في يوم الراحة','Leave cannot be recorded on a rest day.'),
 'balance' => tr(lang,'الرصيد غير كافٍ. لم يُخصم أي شيء.','Insufficient balance. Nothing was deducted.'),
 'punch' => tr(lang,'الحد الأقصى نسيان بصمتين كل شهر.','Only two missed punches per month are allowed.'),
 'legacy' => tr(lang,'السجل قديم ولا يحتوي على قيمة الخصم الأصلية.','This legacy record has no exact debit history.'),
 'groupMismatch' => tr(lang,'هذا السجل يخص مجموعة أخرى.','This record belongs to a different group.'),
 _ => tr(lang,'تعذر حفظ البيانات.','Unable to save this change.'),
};
