import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart';
import 'app_store.dart';
import 'work_rules.dart';
import 'l10n.dart';
import 'native_bridge.dart';
import 'pdf_report.dart';

export 'work_rules.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const OurTeamApp());
}

const navy = Color(0xff102d43);
const teal = Color(0xff087e80);
const gold = Color(0xffe99d42);
const night = Color(0xff595cba);
const restColor = Color(0xff27816c);
const leaveColor = Color(0xffb75360);

ThemeData makeTheme(Brightness brightness) {
  final dark=brightness==Brightness.dark;
  final scheme=ColorScheme.fromSeed(seedColor:teal,brightness:brightness);
  return ThemeData(
    colorScheme:scheme, useMaterial3:true,
    scaffoldBackgroundColor:dark?const Color(0xff101c29):const Color(0xfff3f6f8),
    appBarTheme:AppBarTheme(backgroundColor:dark?const Color(0xff101c29):const Color(0xfff3f6f8),
      foregroundColor:dark?Colors.white:navy,centerTitle:false,elevation:0),
    cardTheme:CardThemeData(color:dark?const Color(0xff182a39):Colors.white,
      elevation:0,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(20)),margin:EdgeInsets.zero),
    inputDecorationTheme:InputDecorationTheme(border:OutlineInputBorder(borderRadius:BorderRadius.circular(15))),
    navigationBarTheme:NavigationBarThemeData(backgroundColor:dark?const Color(0xff182a39):Colors.white),
    dividerTheme:DividerThemeData(color:scheme.outlineVariant),
    filledButtonTheme:FilledButtonThemeData(style:FilledButton.styleFrom(
      minimumSize:const Size(48,48),shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(13)))),
  );
}

class OurTeamApp extends StatefulWidget {
  const OurTeamApp({super.key});
  @override State<OurTeamApp> createState()=>_OurTeamAppState();
}

class _OurTeamAppState extends State<OurTeamApp> with WidgetsBindingObserver {
  WorkState? state;
  String? error;
  bool saving=false;
  @override void initState(){super.initState();WidgetsBinding.instance.addObserver(this);load();}
  @override void dispose(){WidgetsBinding.instance.removeObserver(this);super.dispose();}
  @override void didChangeAppLifecycleState(AppLifecycleState lifecycle){
    if(lifecycle==AppLifecycleState.resumed && state!=null) sync();
  }
  Future<void> load() async {
    try {
      final loaded=await WorkStore.load();
      if(!mounted)return;
      setState((){state=loaded;error=null;});
      await sync();
    } catch(e) {
      if(mounted)setState(()=>error='Unable to read the saved data. No data has been overwritten.');
    }
  }
  Future<void> sync() async {try {if(state!=null)await NativeBridge.sync(state!);}catch(e){debugPrint('Native sync: $e');}}
  Future<void> commit(WorkState next) async {
    if(saving)throw StateError('Another save is in progress');
    saving=true;
    try {
      await WorkStore.save(next);
      if(mounted)setState(()=>state=next);
      await sync();
    } finally {saving=false;}
  }
  @override Widget build(BuildContext context){
    final s=state;
    return MaterialApp(
      debugShowCheckedModeBanner:false,title:'Our Team',
      theme:makeTheme(Brightness.light),darkTheme:makeTheme(Brightness.dark),
      themeMode:s?.theme=='dark'?ThemeMode.dark:s?.theme=='light'?ThemeMode.light:ThemeMode.system,
      locale:Locale(s?.language??'ar'), supportedLocales:const [Locale('ar'),Locale('en')],
      localizationsDelegates:GlobalMaterialLocalizations.delegates,
      home:s==null?Scaffold(body:Center(child:Padding(padding:const EdgeInsets.all(24),
        child:Column(mainAxisSize:MainAxisSize.min,children:[
          Image.asset('assets/icon/app_icon.png',width:120,height:120),const SizedBox(height:20),
          const Text('Our Team',style:TextStyle(fontSize:28,fontWeight:FontWeight.w800)),
          if(error==null) const CircularProgressIndicator() else ...[
            Text(error!,textAlign:TextAlign.center),TextButton(onPressed:load,child:const Text('Retry / إعادة المحاولة'))]
        ])))):TeamHome(state:s,commit:commit),
    );
  }
}

class TeamHome extends StatefulWidget {
  final WorkState state;
  final Future<void> Function(WorkState) commit;
  const TeamHome({super.key,required this.state,required this.commit});
  @override State<TeamHome> createState()=>_TeamHomeState();
}

class _TeamHomeState extends State<TeamHome> {
  int tab=0;
  bool busy=false;
  late DateTime month;
  DateTime? focused;
  String search='';
  int? recordGroup;
  late TextEditingController searchController;
  WorkState get s=>widget.state;
  String get lang=>s.language;
  String t(String ar,String en)=>tr(lang,ar,en);
  DateTime get today=>dateOnly(DateTime.now());
  String fmt(DateTime d)=>DateFormat('EEE, d MMM yyyy',lang).format(d);
  String number(num n)=>n==n.roundToDouble()?n.toInt().toString():n.toStringAsFixed(1);
  @override void initState(){super.initState();month=DateTime(today.year,today.month);focused=s.todayOnly?today:null;tab=s.todayOnly?1:0;recordGroup=s.group;searchController=TextEditingController();}
  @override void dispose(){searchController.dispose();super.dispose();}
  void toast(String message){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(message)));}
  Future<bool> save(WorkState next,{bool message=false}) async {
    if(busy)return false;
    setState(()=>busy=true);
    try {await widget.commit(next);if(message)toast(t('تم الحفظ','Saved'));return true;}
    catch(e){toast(t('تعذر حفظ البيانات. حاول مرة أخرى.','Could not save. Please retry.'));return false;}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> groupChanged(int? value) async {
    if(value==null||value==s.group)return;
    final next=s.copy()..group=value;
    if(await save(next)&&mounted)setState(()=>recordGroup=value);
  }
  Color shiftColor(ShiftType shift)=>switch(shift){ShiftType.day=>gold,ShiftType.night=>night,ShiftType.rest=>restColor};
  IconData shiftIcon(ShiftType shift)=>switch(shift){ShiftType.day=>Icons.wb_sunny_rounded,ShiftType.night=>Icons.nights_stay_rounded,ShiftType.rest=>Icons.weekend_rounded};
  WorkDay row(DateTime date)=>workRange(date,date,s.group,s.edits).first;
  Widget groupPicker()=>DropdownButtonFormField<int>(
    value:s.group,isExpanded:true,
    decoration:InputDecoration(labelText:t('مجموعة العمل','Work group'),prefixIcon:const Icon(Icons.groups_2_outlined)),
    items:groupDisplayOrder.map((g)=>DropdownMenuItem(value:g,child:Text(groupName(lang,g)))).toList(),
    onChanged:busy?null:groupChanged,
  );
  Widget heading(String title, {Widget? action})=>Row(children:[Expanded(child:Text(title,
      style:Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight:FontWeight.w800))),if(action!=null)action]);
  Widget panel(Widget child,{EdgeInsets padding=const EdgeInsets.all(16)})=>Card(child:Padding(padding:padding,child:child));
  Widget listPage(List<Widget> children)=>ListView(padding:const EdgeInsets.fromLTRB(16,8,16,24),children:[
    for(var i=0;i<children.length;i++) ...[children[i],if(i<children.length-1)const SizedBox(height:14)]
  ]);
  Widget balanceTile(String label,String key,double val,IconData icon,Color color)=>InkWell(
    borderRadius:BorderRadius.circular(16),onTap:busy?null:()=>editBalance(key,label,val),
    child:panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Icon(icon,color:color,size:23),const SizedBox(height:6),
      Text(number(val),style:const TextStyle(fontWeight:FontWeight.w800,fontSize:25)),
      Text(label,style:Theme.of(context).textTheme.bodySmall,maxLines:2),
    ]),padding:const EdgeInsets.all(13)));
  Future<void> editBalance(String key,String label,double value) async {
    final c=TextEditingController(text:number(value));
    final result=await showDialog<double>(context:context,builder:(ctx)=>AlertDialog(
      title:Text(t('تعديل $label','Edit $label')),
      content:TextField(controller:c,autofocus:true,keyboardType:const TextInputType.numberWithOptions(decimal:true),
        decoration:InputDecoration(labelText:label)),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:Text(t('إلغاء','Cancel'))),
        FilledButton(onPressed:(){final v=double.tryParse(c.text.trim());if(v!=null&&v.isFinite&&v>=0)Navigator.pop(ctx,v);},child:Text(t('حفظ','Save')))]
    ));c.dispose();
    if(result==null||!mounted)return;
    final next=s.copy();final j=next.balances.toJson();j[key]=result;next.balances=Balances.fromJson(j);await save(next,message:true);
  }
  Widget dashboard(){
    final now=row(today);
    final upcoming=nextWorkingDay(today,s.group,s.edits);
    final entries=s.edits.values.where((e)=>e.group==s.group).length;
    final missed=countMissedPunches(s.edits,today);
    return listPage([
      Text(fmt(today),style:Theme.of(context).textTheme.titleMedium),
      groupPicker(),
      Container(padding:const EdgeInsets.all(20),decoration:BoxDecoration(
        gradient:const LinearGradient(colors:[navy,Color(0xff124c5d)]),borderRadius:BorderRadius.circular(23)),
        child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Row(children:[const Icon(Icons.calendar_today_outlined,color:Colors.white70,size:20),
            const SizedBox(width:8),Text(t('وردية اليوم','Today’s shift'),style:const TextStyle(color:Colors.white70)),
            const Spacer(),Icon(shiftIcon(now.shift),size:40,color:shiftColor(now.shift))]),
          Text(now.leave?leaveName(lang,now.edit!.leaveType):shiftName(lang,now.shift),
            style:const TextStyle(color:Colors.white,fontSize:32,fontWeight:FontWeight.w800)),
          Text(hijriLabel(lang,today,s.hijriFormat),style:const TextStyle(color:Colors.white70)),
          if(now.holiday!=null)Text(holidayName(lang,now.holiday!),style:const TextStyle(color:Color(0xffffd48a))),
          const Divider(color:Colors.white24,height:28),
          Text(t('الوردية القادمة','Next scheduled shift'),style:const TextStyle(color:Colors.white70)),
          Text(upcoming==null?t('لا توجد وردية قادمة في النطاق','No upcoming shift in range'):
              '${shiftName(lang,upcoming.shift)}  •  ${fmt(upcoming.date)}',
              style:const TextStyle(color:Colors.white,fontWeight:FontWeight.w700,fontSize:18)),
        ])),
      heading(t('الأرصدة','Balances'),action:Text(t('اضغط للتعديل','Tap to edit'),style:Theme.of(context).textTheme.bodySmall)),
      LayoutBuilder(builder:(context,c)=>GridView.count(shrinkWrap:true,physics:const NeverScrollableScrollPhysics(),
        crossAxisCount:c.maxWidth>680?5:3,
        mainAxisSpacing:9,
        crossAxisSpacing:9,
        childAspectRatio:(c.maxWidth>680
            ? (c.maxWidth-36)/5
            : (c.maxWidth-18)/3)/127,
        children:[
          balanceTile(t('سنوية','Annual'),'annual',s.balances.annual,Icons.beach_access,teal),
          balanceTile(t('ساعات حالية','Current hours'),'currentHours',s.balances.currentHours,Icons.timer_outlined,night),
          balanceTile(t('ساعات سابقة','Previous hours'),'previousHours',s.balances.previousHours,Icons.history,gold),
          balanceTile(t('عطلة','Holiday'),'holiday',s.balances.holiday,Icons.celebration_outlined,restColor),
          balanceTile(t('عارضة','Casual'),'casual',s.balances.casual,Icons.event_available,leaveColor),
        ])),
      panel(Row(children:[Icon(Icons.fingerprint,color:missed>=2?leaveColor:teal),const SizedBox(width:12),
        Expanded(child:Text(t('نسيان البصمة هذا الشهر','Missed punches this month'))),
        Text('$missed / 2',style:const TextStyle(fontWeight:FontWeight.w800,fontSize:20))])),
      heading(t('الأسبوع القادم','Next 7 days'),action:TextButton(onPressed:()=>setState((){tab=1;focused=null;month=DateTime(today.year,today.month);}),child:Text(t('الجدول','Calendar')))),
      panel(Column(children:workRange(today,plusDays(today,6),s.group,s.edits).map((r)=>shiftTile(r,compact:true)).toList())),
      FilledButton.tonalIcon(onPressed:()=>setState(()=>tab=2),icon:const Icon(Icons.receipt_long),label:Text(t('عرض سجلات الإجازات ($entries)','View leave records ($entries)'))),
    ]);
  }
  Widget shiftTile(WorkDay r,{bool compact=false}){
    final color=r.leave?leaveColor:shiftColor(r.shift);
    final isToday=dateKey(r.date)==dateKey(today);
    final edit=r.edit;
    return Padding(padding:EdgeInsets.symmetric(vertical:compact?4:6),child:Material(
      color:color.withAlpha(compact?14:24),borderRadius:BorderRadius.circular(15),
      child:InkWell(borderRadius:BorderRadius.circular(15),onTap:busy?null:()=>editDay(r.date),
        child:Padding(padding:EdgeInsets.all(compact?10:13),child:Row(children:[
          Container(width:compact?40:49,height:compact?40:49,decoration:BoxDecoration(color:color.withAlpha(36),borderRadius:BorderRadius.circular(13)),
            child:Icon(r.leave?Icons.beach_access:shiftIcon(r.shift),color:color)),
          const SizedBox(width:12),
          Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text(fmt(r.date),style:const TextStyle(fontWeight:FontWeight.w800)),
            Text(r.leave?leaveName(lang,edit!.leaveType):shiftName(lang,r.shift),style:TextStyle(color:color,fontWeight:FontWeight.w600)),
            if(!compact)Text(hijriLabel(lang,r.date,s.hijriFormat),style:Theme.of(context).textTheme.bodySmall),
            if(r.holiday!=null)Text(holidayName(lang,r.holiday!),style:Theme.of(context).textTheme.bodySmall),
            if(edit!=null&&!r.leave&&edit.leaveType==LeaveType.missedPunch)Text(leaveName(lang,edit.leaveType)),
            if(edit!=null&&(edit.currentHours+edit.previousHours)>0)Text(t('ساعات: ${edit.currentHours} حالية · ${edit.previousHours} سابقة','Hours: ${edit.currentHours} current · ${edit.previousHours} previous')),
          ])),
          if(isToday)Text(t('اليوم','Today'),style:const TextStyle(fontWeight:FontWeight.w700)),
          const Icon(Icons.chevron_right),
        ])))));
  }
  void changeMonth(int delta){final next=DateTime(month.year,month.month+delta);if(next.year>=2000&&next.year<=2100)setState((){month=next;focused=null;});}
  Future<void> pickDate() async {
    final d=await showDatePicker(context:context,initialDate:focused??DateTime(month.year,month.month),
      firstDate:DateTime(2000),lastDate:DateTime(2100,12,31));
    if(d!=null&&mounted)setState((){month=DateTime(d.year,d.month);focused=d;tab=1;});
  }
  Widget calendarPage(){
    final end=DateTime(month.year,month.month+1,0);
    final rows=focused!=null?workRange(focused!,focused!,s.group,s.edits):workRange(month,end,s.group,s.edits);
    return listPage([
      groupPicker(),
      panel(Column(children:[
        Row(children:[
          IconButton(onPressed:()=>changeMonth(-1),tooltip:t('الشهر السابق','Previous month'),icon:const Icon(Icons.chevron_left)),
          Expanded(child:Text(DateFormat.yMMMM(lang).format(month),textAlign:TextAlign.center,style:const TextStyle(fontSize:20,fontWeight:FontWeight.w800))),
          IconButton(onPressed:()=>changeMonth(1),tooltip:t('الشهر التالي','Next month'),icon:const Icon(Icons.chevron_right)),
        ]),
        Row(children:[
          Expanded(child:OutlinedButton.icon(onPressed:pickDate,icon:const Icon(Icons.search),label:Text(t('اختر التاريخ','Find date')))),
          const SizedBox(width:8),Expanded(child:TextButton.icon(onPressed:()=>setState((){month=DateTime(today.year,today.month);focused=today;}),icon:const Icon(Icons.today),label:Text(t('اليوم','Today')))),
        ]),
        if(focused!=null)TextButton(onPressed:()=>setState(()=>focused=null),child:Text(t('عرض الشهر بالكامل','Show entire month'))),
      ])),
      Row(children:[
        Expanded(child:FilledButton.tonalIcon(onPressed:busy?null:()=>reportRange(),icon:const Icon(Icons.picture_as_pdf),label:Text(t('تقرير PDF','PDF report')))),
        const SizedBox(width:8),
        Expanded(child:OutlinedButton.icon(onPressed:holidays,icon:const Icon(Icons.celebration),label:Text(t('الأعياد','Holidays')))),
      ]),
      ...rows.map((r)=>shiftTile(r)),
    ]);
  }
  Future<void> holidays() async {
    final rs=workRange(DateTime(month.year),DateTime(month.year,12,31),s.group,s.edits).where((x)=>x.holiday!=null).toList();
    await showModalBottomSheet<void>(context:context,isScrollControlled:true,builder:(ctx)=>DraggableScrollableSheet(expand:false,initialChildSize:.75,builder:(ctx,sc)=>ListView(controller:sc,padding:const EdgeInsets.all(16),children:[
      heading(t('الأعياد والمناسبات','Holidays and occasions')),
      Text(t('التواريخ الهجرية حسابية وقد تختلف عن الإعلان الرسمي.','Hijri dates are calculated and can differ from official announcements.')),
      ...rs.map((r)=>ListTile(leading:const Icon(Icons.celebration),title:Text(holidayName(lang,r.holiday!)),subtitle:Text(fmt(r.date)),onTap:(){Navigator.pop(ctx);setState((){focused=r.date;month=DateTime(r.date.year,r.date.month);tab=1;});}))
    ])));
  }
  Future<void> editDay(DateTime date) async {
    final key=dateKey(date),old=s.edits[key];
    if(old!=null&&old.debits==null){
      await showDialog<void>(context:context,builder:(ctx)=>AlertDialog(title:Text(t('سجل قديم','Legacy record')),
        content:Text(t('هذا السجل محفوظ من النسخة السابقة. لا يمكن تعديل الخصم بدقة؛ يمكنك حذفه من السجلات دون استرداد رصيد آلي.','This record was saved by the earlier version. Its exact debit is unknown; it can be removed from Records without an automatic refund.')),
        actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:Text(t('حسنًا','OK')))]));return;
    }
    if(old!=null&&old.group!=s.group){toast(t('هذا اليوم مسجل لمجموعة أخرى.','This day belongs to another group.'));return;}
    if(shiftForDateAndGroup(date,s.group)==ShiftType.rest){toast(ruleMessage(lang,'rest'));return;}
    var leave=old?.leaveType??LeaveType.none;
    var current=old?.currentHours??0,previous=old?.previousHours??0;
    final picked=await showModalBottomSheet<bool>(context:context,isScrollControlled:true,useSafeArea:true,
      builder:(ctx)=>StatefulBuilder(builder:(ctx,update)=>SingleChildScrollView(padding:EdgeInsets.fromLTRB(20,20,20,24+MediaQuery.of(ctx).viewInsets.bottom),child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        Text(fmt(date),style:Theme.of(ctx).textTheme.headlineSmall?.copyWith(fontWeight:FontWeight.w800)),
        Text('${groupName(lang,s.group)} • ${shiftName(lang,shiftForDateAndGroup(date,s.group))}'),const SizedBox(height:16),
        DropdownButtonFormField<LeaveType>(value:leave,isExpanded:true,decoration:InputDecoration(labelText:t('نوع الإجازة','Leave type')),
          items:LeaveType.values.where((v)=>v!=LeaveType.normal||v==leave).map((v)=>DropdownMenuItem(value:v,child:Text(leaveName(lang,v)))).toList(),
          onChanged:(v)=>update(()=>leave=v??LeaveType.none)),
        const SizedBox(height:12),
        DropdownButtonFormField<int>(value:current,decoration:InputDecoration(labelText:t('ساعات حالية','Current hours')),
          items:List.generate(13,(i)=>DropdownMenuItem(value:i,child:Text('$i'))),onChanged:(v)=>update(()=>current=v??0)),
        const SizedBox(height:12),
        DropdownButtonFormField<int>(value:previous,decoration:InputDecoration(labelText:t('ساعات سابقة','Previous hours')),
          items:List.generate(13,(i)=>DropdownMenuItem(value:i,child:Text('$i'))),onChanged:(v)=>update(()=>previous=v??0)),
        const SizedBox(height:18),
        FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:Text(t('حفظ السجل','Save record'))),
      ]))));
    if(picked!=true||!mounted)return;
    try{
      final result=updateLedger(balances:s.balances,edits:s.edits,date:date,group:s.group,leave:leave,currentHours:current,previousHours:previous);
      final next=s.copy()..balances=result.balances;
      if(result.edit==null){next.edits.remove(key);}else{next.edits[key]=result.edit!;}
      await save(next,message:true);
    }on WorkRuleException catch(e){toast(ruleMessage(lang,e.code));}
  }
  List<MapEntry<String,DayEdit>> get filteredRecords {
    final q=search.trim().toLowerCase();
    return s.edits.entries.where((e)=>(recordGroup==null||e.value.group==recordGroup)&&
      (q.isEmpty||e.key.contains(q)||leaveName(lang,e.value.leaveType).toLowerCase().contains(q)||
      (e.value.currentHours+e.value.previousHours>0&&t('ساعات','hours').contains(q)))).toList()..sort((a,b)=>b.key.compareTo(a.key));
  }
  Widget recordsPage(){
    final records=filteredRecords;
    return listPage([
      TextField(controller:searchController,onChanged:(v)=>setState(()=>search=v),decoration:InputDecoration(
        labelText:t('ابحث بالتاريخ أو النوع','Find by date or type'),prefixIcon:const Icon(Icons.search),
        suffixIcon:IconButton(onPressed:(){searchController.clear();setState(()=>search='');},icon:const Icon(Icons.clear)))),
      DropdownButtonFormField<int>(value:recordGroup??-1,isExpanded:true,
        decoration:InputDecoration(labelText:t('المجموعة','Group')),
        items:[DropdownMenuItem(value:-1,child:Text(t('كل المجموعات','All groups'))),...groupDisplayOrder.map((g)=>DropdownMenuItem(value:g,child:Text(groupName(lang,g))))],
        onChanged:(v)=>setState(()=>recordGroup=v==-1?null:v)),
      FilledButton.tonalIcon(onPressed:records.isEmpty||busy?null:exportRecords,icon:const Icon(Icons.picture_as_pdf),label:Text(t('تصدير السجلات PDF','Export records as PDF'))),
      if(records.isEmpty)panel(Column(children:[const Icon(Icons.inbox_outlined,size:45),const SizedBox(height:10),Text(t('لا توجد سجلات مطابقة','No matching records'))])),
      ...records.map((e){
        final d=DateTime.parse(e.key),v=e.value;
        return panel(Row(children:[
          const Icon(Icons.receipt_long,color:teal),const SizedBox(width:12),
          Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text(fmt(d),style:const TextStyle(fontWeight:FontWeight.w800)),
            Text('${leaveName(lang,v.leaveType)} • ${groupName(lang,v.group)}'),
            Text('${shiftName(lang,shiftForDateAndGroup(d,v.group))} • ${t("حالية","Current")} ${v.currentHours} • ${t("سابقة","Previous")} ${v.previousHours}'),
            if(v.debits==null)Text(t('سجل سابق','Legacy record'),style:Theme.of(context).textTheme.bodySmall),
          ])),
          IconButton(icon:const Icon(Icons.delete_outline),tooltip:t('حذف','Delete'),onPressed:busy?null:()=>removeRecord(e)),
        ]));
      }),
    ]);
  }
  Future<void> removeRecord(MapEntry<String,DayEdit> e) async {
    final legacy=e.value.debits==null;
    final confirm=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:Text(t('حذف السجل','Delete record')),
      content:Text(legacy?t('سجل قديم: سيُحذف دون استرداد تلقائي للرصيد لعدم توفر قيمة الخصم الأصلية.','Legacy record: no automatic balance refund because the original debit is unknown.'):
      t('سيتم حذف السجل واسترداد قيمة الخصم المسجلة له فقط.','Delete the record and refund only its recorded debits.')),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:Text(t('إلغاء','Cancel'))),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:Text(t('حذف','Delete')))]));
    if(confirm!=true||!mounted)return;
    final result=updateLedger(balances:s.balances,edits:s.edits,date:DateTime.parse(e.key),group:e.value.group,leave:LeaveType.none,currentHours:0,previousHours:0,remove:true);
    final next=s.copy()..balances=result.balances;next.edits.remove(e.key);await save(next,message:true);
  }
  Future<void> reportRange() async {
    final range=await showDateRangePicker(context:context,firstDate:DateTime(2000),lastDate:DateTime(2100,12,31),
      initialDateRange:DateTimeRange(start:month,end:DateTime(month.year,month.month+1,0)));
    if(range==null||!mounted)return;
    if(range.duration.inDays>366){toast(t('اختر فترة لا تزيد على سنة واحدة','Choose a range of at most one year'));return;}
    final list=workRange(range.start,range.end,s.group,s.edits);
    final day=list.where((r)=>r.shift==ShiftType.day&&!r.leave).length;
    final n=list.where((r)=>r.shift==ShiftType.night&&!r.leave).length;
    final rest=list.where((r)=>r.shift==ShiftType.rest&&!r.leave).length;
    final leaves=list.where((r)=>r.leave).length;
    final subtitle='${groupName(lang,s.group)} • ${dateKey(range.start)} — ${dateKey(range.end)}';
    final totals='${t("نهار","Day")} $day   ${t("ليل","Night")} $n   ${t("راحة","Rest")} $rest   ${t("إجازات","Leave")} $leaves';
    final export=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:Text(t('ملخص أيام العمل','Workday summary')),content:Column(mainAxisSize:MainAxisSize.min,children:[Text(subtitle),const SizedBox(height:12),Text(totals,style:const TextStyle(fontSize:18,fontWeight:FontWeight.w700))]),actions:[
      TextButton(onPressed:()=>Navigator.pop(ctx,false),child:Text(t('إغلاق','Close'))),
      FilledButton.icon(onPressed:()=>Navigator.pop(ctx,true),icon:const Icon(Icons.picture_as_pdf),label:Text(t('PDF','PDF')))]));
    if(export==true&&mounted)await exportPdf(t('جدول الورديات','Shift calendar'),'$subtitle\n$totals',
      [t('التاريخ','Date'),t('الوردية','Shift'),t('الإجازة','Leave'),t('الساعات','Hours')],
      list.map((r)=>[dateKey(r.date),shiftName(lang,r.shift),r.edit!=null?leaveName(lang,r.edit!.leaveType):'—',
      '${r.edit?.currentHours??0} / ${r.edit?.previousHours??0}']).toList(),'ourteam_schedule.pdf');
  }
  Future<void> exportRecords() async {
    final current=filteredRecords;
    if(current.length>730){toast(t("حدد مجموعة أو تاريخًا لتصدير 730 سجلًا كحد أقصى","Filter your records to export at most 730 entries"));return;}
    await exportPdf(t('سجلات الإجازات والساعات','Leave and hour records'),
      '${t("عدد السجلات","Records")}: ${current.length}',
      [t('التاريخ','Date'),t('المجموعة','Group'),t('النوع','Type'),t('حالية/سابقة','Current/prior')],
      current.map((e)=>[e.key,groupName(lang,e.value.group),leaveName(lang,e.value.leaveType),'${e.value.currentHours} / ${e.value.previousHours}']).toList(),'ourteam_records.pdf');
  }
  Future<void> exportPdf(String title,String subtitle,List<String> headers,List<List<String>> rows,String filename) async {
    if(busy)return;
    setState(()=>busy=true);
    try{final bytes=await PdfReport.build(title:title,subtitle:subtitle,headers:headers,rows:rows,rtl:lang=='ar');await NativeBridge.share(filename,bytes,'application/pdf');}
    catch(e){toast(t('تعذر تصدير PDF','PDF export failed'));}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> exportBackup() async {
    try{await NativeBridge.share('ourteam_backup_${dateKey(today)}.json',Uint8List.fromList(utf8.encode(WorkStore.backup(s))),'application/json');}
    catch(e){toast(t('تعذر تصدير النسخة','Backup export failed'));}
  }
  Future<void> importBackup({bool clipboard=false}) async {
    try {
      final input=clipboard?(await Clipboard.getData(Clipboard.kTextPlain))?.text:await NativeBridge.pickBackup();
      if(input==null||!mounted)return;
      final restored=WorkStore.restore(input);
      final confirm=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:Text(t('استعادة البيانات؟','Restore backup?')),
        content:Text(t('سيتم استبدال بياناتك الحالية بـ ${restored.edits.length} سجلًّا وأرصدة النسخة الاحتياطية.','Current data will be replaced with ${restored.edits.length} records and the backup balances.')),
        actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:Text(t('إلغاء','Cancel'))),
          FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:Text(t('استعادة','Restore')))]));
      if(confirm==true&&mounted){
        // Keep reminders opt-in again on the restored device.
        restored.alerts=false;
        if(await save(restored,message:true)&&mounted)setState(()=>recordGroup=restored.group);
      }
    }catch(e){toast(t('ملف النسخة غير صالح؛ لم تُغيّر البيانات.','Invalid backup; your data was not changed.'));}
  }
  Future<void> notificationSettings() async {
    var enabled=s.alerts, day=s.dayStart, night=s.nightStart, lead=s.lead;
    String time(int v)=>'${(v~/60).toString().padLeft(2,'0')}:${(v%60).toString().padLeft(2,'0')}';
    final result=await showModalBottomSheet<bool>(context:context,useSafeArea:true,isScrollControlled:true,builder:(ctx)=>StatefulBuilder(builder:(ctx,update)=>SingleChildScrollView(padding:const EdgeInsets.all(20),child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      Text(t('تنبيهات الورديات','Shift reminders'),style:Theme.of(ctx).textTheme.headlineSmall),
      SwitchListTile(title:Text(t('تفعيل التنبيهات','Enable reminders')),value:enabled,onChanged:(v)=>update(()=>enabled=v)),
      Text(t('حدد بداية كل وردية حسب ساعات شركتك.','Set both start times to your actual workplace hours.')),
      ListTile(title:Text(t('بداية النهار','Day shift starts')),trailing:Text(time(day)),onTap:()async{final v=await showTimePicker(context:ctx,initialTime:TimeOfDay(hour:day~/60,minute:day%60));if(v!=null)update(()=>day=v.hour*60+v.minute);}),
      ListTile(title:Text(t('بداية الليل','Night shift starts')),trailing:Text(time(night)),onTap:()async{final v=await showTimePicker(context:ctx,initialTime:TimeOfDay(hour:night~/60,minute:night%60));if(v!=null)update(()=>night=v.hour*60+v.minute);}),
      DropdownButtonFormField<int>(value:lead,decoration:InputDecoration(labelText:t('قبل الوردية بالدقائق','Minutes before shift')),
        items:{15,30,60,90,120,180,lead}.map((i)=>DropdownMenuItem(value:i,child:Text('$i'))).toList(),
        onChanged:(v)=>update(()=>lead=v??60)),
      const SizedBox(height:10),
      Text(t('تُجدّد التنبيهات عند فتح التطبيق؛ تمتد 56 يومًا. قد يؤخر النظام الإشعار.','Reminders refresh when the app opens and cover 56 days. The OS may delay delivery.'),style:Theme.of(ctx).textTheme.bodySmall),
      const SizedBox(height:16),
      FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:Text(t('حفظ','Save'))),
    ]))));
    if(result!=true||!mounted)return;
    if(enabled){
      try{if(!await NativeBridge.requestNotificationPermission()){toast(t('اسمح بالإشعارات من إعدادات الهاتف','Allow notifications in device settings'));return;}}
      catch(e){toast(t('تعذر طلب إذن الإشعارات','Notification permission unavailable'));return;}
    }
    final next=s.copy()..alerts=enabled..dayStart=day..nightStart=night..lead=lead;
    await save(next,message:true);
  }
  Widget settingsPage()=>listPage([
    heading(t('التفضيلات','Preferences')),
    panel(Column(children:[
      ListTile(leading:const Icon(Icons.language),title:Text(t('اللغة','Language')),trailing:DropdownButton<String>(value:s.language,items:const [
        DropdownMenuItem(value:'ar',child:Text('العربية')),DropdownMenuItem(value:'en',child:Text('English'))],
        onChanged:busy?null:(v){if(v!=null)save(s.copy()..language=v);}),),
      const Divider(),
      ListTile(leading:const Icon(Icons.dark_mode_outlined),title:Text(t('المظهر','Appearance')),trailing:DropdownButton<String>(value:s.theme,items:[
        DropdownMenuItem(value:'system',child:Text(t('النظام','System'))),DropdownMenuItem(value:'light',child:Text(t('فاتح','Light'))),DropdownMenuItem(value:'dark',child:Text(t('داكن','Dark')))],
        onChanged:busy?null:(v){if(v!=null)save(s.copy()..theme=v);}),),
      const Divider(),
      SwitchListTile(title:Text(t('عرض اليوم فقط عند البدء','Open calendar on today')),value:s.todayOnly,onChanged:busy?null:(v)=>save(s.copy()..todayOnly=v),),
      ListTile(title:Text(t('نسق التاريخ الهجري','Hijri date format')),trailing:DropdownButton<int>(value:s.hijriFormat,items:[
        DropdownMenuItem(value:0,child:Text(t('قصير','Short'))),DropdownMenuItem(value:1,child:Text(t('طويل','Long')))],
        onChanged:busy?null:(v){if(v!=null)save(s.copy()..hijriFormat=v);}),),
    ])),
    heading(t('التنبيهات والشاشة الرئيسية','Reminders & home screen')),
    panel(Column(children:[
      ListTile(leading:const Icon(Icons.notifications_active_outlined),title:Text(t('تنبيهات الورديات','Shift reminders')),subtitle:Text(s.alerts?t('مفعّلة','Enabled'):t('غير مفعّلة','Disabled')),trailing:const Icon(Icons.chevron_right),onTap:busy?null:notificationSettings),
      const Divider(),
      ListTile(leading:const Icon(Icons.widgets_outlined),title:Text(t('عنصر الشاشة الرئيسية','Home screen widget')),subtitle:Text(t('أضف Our Team من قائمة عناصر هاتفك. افتح التطبيق لتجديد جدول العنصر.','Add Our Team from your phone’s widget gallery. Open the app to refresh its schedule.'))),
    ])),
    heading(t('النسخ الاحتياطي','Backup & restore')),
    panel(Column(children:[
      ListTile(leading:const Icon(Icons.file_upload_outlined),title:Text(t('تصدير نسخة JSON','Export JSON backup')),subtitle:Text(t('ملف بياناتك الشخصي؛ احفظه بمكان آمن.','Your personal data; keep it somewhere safe.')),onTap:busy?null:exportBackup),
      const Divider(),
      ListTile(leading:const Icon(Icons.file_download_outlined),title:Text(t('استعادة من ملف','Restore from file')),onTap:busy?null:()=>importBackup()),
      ListTile(leading:const Icon(Icons.copy),title:Text(t('نسخ البيانات إلى الحافظة','Copy backup to clipboard')),onTap:busy?null:()async{await Clipboard.setData(ClipboardData(text:WorkStore.backup(s)));toast(t('تم النسخ','Copied'));}),
      ListTile(leading:const Icon(Icons.paste),title:Text(t('استعادة من الحافظة','Restore from clipboard')),onTap:busy?null:()=>importBackup(clipboard:true)),
    ])),
    panel(Column(children:[Image.asset('assets/icon/app_icon.png',width:76,height:76),
      const Text('Our Team 1.1.0',style:TextStyle(fontWeight:FontWeight.bold)),
      Text(t('البيانات تُخزن محليًا. نظام الورديات الأصلي محفوظ.','Data stays on your device. Original shift cycle retained.')),
      Text(t('الأعياد الهجرية محسوبة وليست إعلانًا رسميًا.','Calculated Hijri holidays are not official announcements.'),style:Theme.of(context).textTheme.bodySmall),
    ])),
  ]);
  @override Widget build(BuildContext context){
    final titles=[t('نظرة عامة','Overview'),t('جدول العمل','Calendar'),t('السجلات','Records'),t('الإعدادات','Settings')];
    return Scaffold(
      appBar:AppBar(title:Row(children:[
        Image.asset('assets/icon/app_icon.png',width:40,height:40),const SizedBox(width:9),
        const Text('Our Team',style:TextStyle(fontWeight:FontWeight.w800)),
      ]),actions:[if(busy)const Padding(padding:EdgeInsets.all(16),child:SizedBox(width:20,height:20,child:CircularProgressIndicator(strokeWidth:2))),
        if(!busy)IconButton(tooltip:t('الإعدادات','Settings'),onPressed:()=>setState(()=>tab=3),icon:const Icon(Icons.settings_outlined))]),
      body:SafeArea(child:KeyedSubtree(key:ValueKey(tab),child:switch(tab){0=>dashboard(),1=>calendarPage(),2=>recordsPage(),_=>settingsPage()})),
      bottomNavigationBar:NavigationBar(selectedIndex:tab,onDestinationSelected:(v)=>setState(()=>tab=v),destinations:[
        NavigationDestination(icon:const Icon(Icons.dashboard_outlined),selectedIcon:const Icon(Icons.dashboard),label:titles[0]),
        NavigationDestination(icon:const Icon(Icons.calendar_month_outlined),selectedIcon:const Icon(Icons.calendar_month),label:titles[1]),
        NavigationDestination(icon:const Icon(Icons.receipt_long_outlined),selectedIcon:const Icon(Icons.receipt_long),label:titles[2]),
        NavigationDestination(icon:const Icon(Icons.settings_outlined),selectedIcon:const Icon(Icons.settings),label:titles[3]),
      ]),
    );
  }
}
