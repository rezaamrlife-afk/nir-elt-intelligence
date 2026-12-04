import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../services/nirev_service.dart';
import '../shell/shell_scaffold.dart';

class NirevScreen extends StatefulWidget {
  const NirevScreen({super.key});
  @override State<NirevScreen> createState()=>_NirevScreenState();
}
class _NirevScreenState extends State<NirevScreen> {
  final api=NirevService.instance;
  final email=TextEditingController(),password=TextEditingController(),name=TextEditingController();
  final answer=TextEditingController(),className=TextEditingController(),classCode=TextEditingController();
  final profileName=TextEditingController(),goal=TextEditingController();
  bool signup=false,busy=false,statusIsError=true;
  String role='learner',skill='grammar',type='practice',level='B1',status='',page='Dashboard';
  List<Map<String,dynamic>> assessments=[],scores=[],questions=[],classes=[],assignments=[],members=[];
  Map<String,dynamic>? profile,selectedClass,latestResult;
  int index=0; String? assessmentId,assignmentId;
  final Map<int,String> answers={};
  final Stopwatch questionClock=Stopwatch();
  static const levels=['A1','A2','B1','B2','C1','C2'];
  @override void initState(){super.initState();_load();}
  @override void dispose(){email.dispose();password.dispose();name.dispose();answer.dispose();className.dispose();classCode.dispose();profileName.dispose();goal.dispose();super.dispose();}
  String get _role=>(profile?['role']??api.user?.userMetadata?['role']??'learner').toString();
  Future<void> _load() async {
    try {
      await api.initialize();
      if(api.user==null){if(mounted)setState((){});return;}
      final u=api.user!;
      final p=await api.client.from('profiles').select('*').eq('id',u.id).maybeSingle();
      final a=await api.client.from('assessments').select('*').eq('user_id',u.id).order('created_at',ascending:false).limit(100);
      final s=await api.client.from('scores').select('*').eq('user_id',u.id).order('created_at',ascending:false).limit(100);
      final asg=await api.client.from('assignments').select('*').eq('student_id',u.id).order('created_at',ascending:false).limit(100);
      if(mounted)setState((){
        profile=p==null?{'full_name':u.userMetadata?['full_name']??'','email':u.email??'','role':u.userMetadata?['role']??'learner','level':'B1','goal':''}:Map<String,dynamic>.from(p);
        assessments=a.map((e)=>Map<String,dynamic>.from(e)).toList();
        scores=s.map((e)=>Map<String,dynamic>.from(e)).toList();
        assignments=asg.map((e)=>Map<String,dynamic>.from(e)).toList();
        profileName.text=(profile?['full_name']??'').toString();goal.text=(profile?['goal']??'').toString();
      });
      await _loadClasses();
    } catch(e){if(mounted)setState(()=>status='NIREV data could not be loaded: $e');}
  }
  bool get _validEmail {
    final value=email.text.trim();
    final at=value.indexOf('@');
    return at>0 && at==value.lastIndexOf('@') && value.substring(at+1).contains('.') && !value.contains(' ');
  }
  Future<void> _loadClasses() async {
    final u=api.user;if(u==null)return;
    try{
      if(_role=='teacher'){
        final r=await api.client.from('classes').select('*, class_members(count)').eq('teacher_id',u.id).order('created_at',ascending:false);
        if(mounted)setState(()=>classes=r.map((e)=>Map<String,dynamic>.from(e)).toList());
      }else{
        final r=await api.client.from('class_members').select('joined_at, classes(id,name,code,profiles(full_name))').eq('student_id',u.id).order('joined_at',ascending:false);
        if(mounted)setState(()=>classes=r.map((e)=>Map<String,dynamic>.from(e)).toList());
      }
    }catch(e){if(mounted)setState(()=>status='Classroom: $e');}
  }
  Future<void> _start() async {
    final u=api.user;if(u==null)return;
    setState(() { busy=true; status=''; questions=[]; answers.clear(); index=0; });
    try{
      final count=type=='practice'?5:type=='placement'?8:10;
      final recent=scores.where((s)=>s['skill']==skill).take(5).expand((s)=>(s['details']?['questions'] as List? ?? const [])).map((e)=>e.toString()).toList();
      final prompt='You are an expert CEFR English assessment designer. Generate exactly $count questions for $skill at CEFR $level, assessment type $type. Return ONLY a JSON array. Each object must have "question", "type" ("multiple-choice","short-answer","essay"), "options" (four A-D options for multiple choice, otherwise null), "difficulty" (1-5), "rubric". Avoid repeating: ${recent.join(' | ')}. Make a balanced progression of difficulty. No answers or explanations.';
      final raw=await api.ask('Return valid JSON only.',prompt);
      final clean=raw.replaceAll('```json','').replaceAll('```','').trim();
      final parsed=jsonDecode(clean);
      if(parsed is! List||parsed.length<count)throw Exception('NIREV did not return the complete question set.');
      final qs=parsed.take(count).map((e)=>Map<String,dynamic>.from(e as Map)).toList();
      for(final q in qs){q['text']??=q['question'];q['type']??='short-answer';q['options']??=null;q['rubric']??='Assess accuracy, range, appropriacy and completeness.';}
      final row=await api.client.from('assessments').insert({'user_id':u.id,'type':type,'skill':skill,'status':'active','started_at':DateTime.now().toUtc().toIso8601String()}).select().single();
      if(mounted)setState(() { questions=qs; assessmentId=row['id'].toString(); page='Assessment'; answer.clear(); });
      questionClock..reset()..start();
    }catch(e){if(mounted)setState(()=>status='Assessment could not start: $e');}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> _next() async {
    final value=answer.text.trim();
    if(value.isEmpty){setState(()=>status='Please answer the question before continuing.');return;}
    answers[index]=value;
    if(index<questions.length-1){setState(() { index++; answer.text=answers[index]??''; status=''; });questionClock..reset()..start();return;}
    questionClock.stop();setState(() { busy=true; status='Scoring each response…'; });
    try{
      final graded=<Map<String,dynamic>>[];
      for(var i=0;i<questions.length;i++){
        final item=questions[i],response=answers[i]??'';
        final scoringPrompt='Assess this English response strictly. Skill: $skill. Level: $level. Question type: ${item['type']}. Question: ${item['text']}. Options: ${item['options']}. Learner answer: $response. Rubric: ${item['rubric']}. For multiple choice score 100 if correct and 0 if wrong. Return only JSON {"score":0,"rationale":"one or two specific sentences","tags":["strength or issue"]}. Score 0-100.';
        var parsed=await _score(scoringPrompt);
        if(parsed==null)parsed=await _score(scoringPrompt);
        if(parsed==null)throw Exception('AI scoring failed for question ${i+1}; no incomplete score has been saved.');
        graded.add({'questionId':'q${i+1}','normalised':_clamp(parsed['score']), 'rationale':parsed['rationale']??'', 'tags':(parsed['tags'] is List?parsed['tags']:[]), 'answer':response,'question':item['text']});
        if(mounted)setState(()=>status='Scoring response ${i+1} of ${questions.length}…');
      }
      final total=graded.map((e)=>(e['normalised'] as num).toDouble()).reduce((a,b)=>a+b)/graded.length;
      final cefr=_cefr(total),band=_ielts(total);
      final detail={'perQuestion':graded,'bySubSkill':<String,dynamic>{},'questions':questions.map((q)=>q['text']??q['question']).toList(),'ieltsBand':band,'assessmentType':type,'levelTarget':level};
      await api.client.from('assessments').update({'status':'completed','completed_at':DateTime.now().toUtc().toIso8601String()}).eq('id',assessmentId!);
      final saved=await api.client.from('scores').insert({'user_id':api.user!.id,'assessment_id':assessmentId,'skill':skill,'score':double.parse(total.toStringAsFixed(2)),'band':band,'cefr_level':cefr,'details':detail}).select().single();
      latestResult=Map<String,dynamic>.from(saved);
      if(assignmentId!=null){await api.client.from('assignments').update({'status':'completed'}).eq('id',assignmentId!);}
      await _load();
      if(mounted)setState(() { questions=[]; page='Reports'; status='Assessment saved successfully.'; });
      if(mounted)await showDialog(context:context,builder:(_)=>AlertDialog(title:const Text('NIREV assessment result'),content:Text('Score: ${total.toStringAsFixed(1)}/100\nCEFR: $cefr\nIELTS estimate: $band\n\n${graded.map((e)=>e['rationale']).join('\n\n')}\n\nIndicative assessment only; not an official IELTS certificate.'),actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('Close'))]));
    }catch(e){if(mounted)setState(()=>status=e.toString());}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<Map<String,dynamic>?> _score(String prompt) async {
    try{final raw=await api.ask('Return valid JSON only with numeric score, rationale and tags.',prompt);final m=RegExp(r'\{[\s\S]*\}').firstMatch(raw);if(m==null)return null;final d=Map<String,dynamic>.from(jsonDecode(m.group(0)!) as Map);if(d['score'] is! num)return null;return d;}catch(_){return null;}
  }
  double _clamp(dynamic v)=>((v is num?v.toDouble():0).clamp(0,100)).toDouble();
  String _cefr(double s)=>s>=90?'C2':s>=80?'C1':s>=70?'B2':s>=55?'B1':s>=40?'A2':'A1';
  String _ielts(double s)=>s>=95?'9.0':s>=87?'8.5':s>=80?'8.0':s>=73?'7.5':s>=66?'7.0':s>=60?'6.5':s>=53?'6.0':s>=46?'5.5':s>=40?'5.0':s>=33?'4.5':s>=26?'4.0':'3.5';
  Future<void> _abandon() async {
    if(assessmentId!=null){try{await api.client.from('assessments').update({'status':'abandoned','completed_at':DateTime.now().toUtc().toIso8601String()}).eq('id',assessmentId!);}catch(_){}}
    setState(() { questions=[]; assignmentId=null; page='Assessment'; status='Assessment abandoned.'; });
  }
  Future<void> _saveProfile() async {
    try{setState(()=>busy=true);final u=api.user!;final updates={'full_name':profileName.text.trim(),'level':(profile?['level']??'B1').toString(),'goal':goal.text.trim(),'updated_at':DateTime.now().toUtc().toIso8601String()};await api.client.from('profiles').update(updates).eq('id',u.id);await _load();if(mounted)setState(()=>status='Profile updated.');}
    catch(e){if(mounted)setState(()=>status='Profile update failed: $e');}finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> _joinClass() async {
    final code=classCode.text.trim().toUpperCase();if(code.length<4){setState(()=>status='Enter the class code.');return;}
    try{setState(()=>busy=true);final cls=await api.client.from('classes').select('id,name').eq('code',code).single();await api.client.from('class_members').insert({'class_id':cls['id'],'student_id':api.user!.id});classCode.clear();await _loadClasses();if(mounted)setState(()=>status='Joined ${cls['name']} successfully.');}
    catch(e){if(mounted)setState(()=>status='Could not join class: $e');}finally{if(mounted)setState(()=>busy=false);}
  }
  String _newCode(){const chars='ABCDEFGHJKLMNPQRSTUVWXYZ23456789';final r=Random.secure();return List.generate(6,(_)=>chars[r.nextInt(chars.length)]).join();}
  Future<void> _createClass() async {
    final n=className.text.trim();if(n.isEmpty)return;
    try{setState(()=>busy=true);await api.client.from('classes').insert({'teacher_id':api.user!.id,'name':n,'code':_newCode()});className.clear();await _loadClasses();if(mounted)setState(()=>status='Class created. Share its six-character code with learners.');}
    catch(e){if(mounted)setState(()=>status='Class creation failed: $e');}finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> _deleteClass(Map<String,dynamic> cls) async {
    final ok=await showDialog<bool>(context:context,builder:(_)=>AlertDialog(title:const Text('Delete class?'),content:Text('Delete "${cls['name']}" and its class memberships?'),actions:[TextButton(onPressed:()=>Navigator.pop(context,false),child:const Text('Cancel')),TextButton(onPressed:()=>Navigator.pop(context,true),child:const Text('Delete'))]));
    if(ok!=true)return;
    try{await api.client.from('class_members').delete().eq('class_id',cls['id']);await api.client.from('classes').delete().eq('id',cls['id']);await _loadClasses();if(mounted)setState(()=>status='Class deleted.');}catch(e){if(mounted)setState(()=>status='Delete failed: $e');}
  }
  Future<void> _openClass(Map<String,dynamic> cls) async {
    final id=cls['id'];selectedClass=cls;
    try{
      final mem=await api.client.from('class_members').select('student_id,joined_at').eq('class_id',id).order('joined_at',ascending:false);
      final ids=mem.map((e)=>e['student_id'].toString()).toList();
      final prof=ids.isEmpty?[]:await api.client.from('profiles').select('id,full_name,email,level').inFilter('id',ids);
      final scr=ids.isEmpty?[]:await api.client.from('scores').select('user_id,score,skill,cefr_level,created_at').inFilter('user_id',ids).order('created_at',ascending:false);
      final asg=ids.isEmpty?[]:await api.client.from('assignments').select('id,student_id,skill,level,message,status,created_at').eq('teacher_id',api.user!.id).inFilter('student_id',ids).order('created_at',ascending:false);
      if(mounted)setState(() { members=mem.map((e)=>Map<String,dynamic>.from(e)).toList(); _classProfiles=prof.map((e)=>Map<String,dynamic>.from(e)).toList(); _classScores=scr.map((e)=>Map<String,dynamic>.from(e)).toList(); _classAssignments=asg.map((e)=>Map<String,dynamic>.from(e)).toList(); page='Class Details'; });
    }catch(e){if(mounted)setState(()=>status='Could not load class: $e');}
  }
  List<Map<String,dynamic>> _classProfiles=[],_classScores=[],_classAssignments=[];
  Future<void> _assign(Map<String,dynamic> student) async {
    var s='grammar',l='B1';final msg=TextEditingController();
    final chosen=await showDialog<Map<String,String>>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setD)=>AlertDialog(title:Text('Assign to ${student['full_name']??'learner'}'),content:Column(mainAxisSize:MainAxisSize.min,children:[
      DropdownButtonFormField<String>(value:s,decoration:const InputDecoration(labelText:'Skill'),items:const ['grammar','vocabulary','writing','reading','listening','speaking'].map((x)=>DropdownMenuItem(value:x,child:Text(x))).toList(),onChanged:(v)=>setD(()=>s=v??'grammar')),
      DropdownButtonFormField<String>(value:l,decoration:const InputDecoration(labelText:'CEFR level'),items:levels.map((x)=>DropdownMenuItem(value:x,child:Text(x))).toList(),onChanged:(v)=>setD(()=>l=v??'B1')),
      TextField(controller:msg,decoration:const InputDecoration(labelText:'Message (optional)'))
    ]),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(ctx,{'skill':s,'level':l,'message':msg.text.trim()}),child:const Text('Send'))])));
    msg.dispose();if(chosen==null)return;
    try{await api.client.from('assignments').insert({'teacher_id':api.user!.id,'student_id':student['id'],'skill':chosen['skill'],'level':chosen['level'],'message':chosen['message']!.isEmpty?null:chosen['message'],'status':'pending'});if(mounted)setState(()=>status='Assignment sent.');}
    catch(e){if(mounted)setState(()=>status='Assignment failed: $e');}
  }
  Future<void> _openAssignment(Map<String,dynamic> a) async {
    setState(() { skill=(a['skill']??'grammar').toString(); level=(a['level']??'B1').toString(); assignmentId=a['id'].toString(); type='practice'; page='Assessment'; status='Assigned assessment: ${a['message']??'Complete the assigned skill.'}'; });
  }
  Future<void> _exportPdf(Map<String,dynamic> score) async {
    final d=Map<String,dynamic>.from(score['details'] is Map?score['details']:{});final per=d['perQuestion'] is List?d['perQuestion'] as List:[];
    final doc=pw.Document();
    doc.addPage(pw.MultiPage(build:(_)=>[
      pw.Header(level:0,child:pw.Text('NIREV AI — Assessment Report')),
      pw.Text('Skill: ${score['skill']??'—'}    Score: ${score['score']??'—'}/100'),
      pw.Text('CEFR: ${score['cefr_level']??'—'}    IELTS estimate: ${score['band']??d['ieltsBand']??'—'}'),
      pw.Text('Date: ${score['created_at']??'—'}'),
      pw.SizedBox(height:12),
      ...per.map((e){final q=Map<String,dynamic>.from(e as Map);return pw.Container(margin:const pw.EdgeInsets.only(bottom:10),child:pw.Column(crossAxisAlignment:pw.CrossAxisAlignment.start,children:[pw.Text(q['question']?.toString()??'Question'),pw.Text('Answer: ${q['answer']??'—'}'),pw.Text('Score: ${q['normalised']??'—'}/100'),pw.Text(q['rationale']?.toString()??'')]));})
    ]));
    await Printing.layoutPdf(onLayout:(_)=>doc.save());
  }
  @override Widget build(BuildContext context)=>ShellScaffold(title:'NIREV · Evaluation & Validation',body:api.user==null?_authView():_workspace());
  Widget _authView()=>Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:460),child:SingleChildScrollView(padding:const EdgeInsets.all(20),child:Card(child:Padding(padding:const EdgeInsets.all(22),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    const Icon(Icons.assessment_outlined,size:46,color:Color(0xFFE87500)),const Text('NIREV AI',textAlign:TextAlign.center,style:TextStyle(fontSize:26,fontWeight:FontWeight.bold)),
    if(signup)TextField(controller:name,decoration:const InputDecoration(labelText:'Full name')),
    TextField(controller:email,keyboardType:TextInputType.emailAddress,decoration:const InputDecoration(labelText:'Email')),TextField(controller:password,obscureText:true,decoration:const InputDecoration(labelText:'Password')),
    if(signup)DropdownButtonFormField<String>(value:role,items:const [DropdownMenuItem(value:'learner',child:Text('Learner')),DropdownMenuItem(value:'teacher',child:Text('Teacher'))],onChanged:(v)=>setState(()=>role=v??'learner')),
    FilledButton(onPressed:busy?null:_auth,child:Text(busy?'Please wait…':signup?'Create account':'Sign in')),
    if(!signup)Align(alignment:Alignment.centerRight,child:TextButton(onPressed:busy?null:_forgotPassword,child:const Text('Forgot password?'))),
    TextButton(onPressed:busy?null:()=>setState(() { signup=!signup; status=''; }),child:Text(signup?'Sign in':'Create account')),
    if(status.isNotEmpty)Text(status,style:TextStyle(color:statusIsError?Colors.red:Colors.green)),
    const Text('NIREV uses its own account and data. It is independent of NIR Intelligence and other modules.')
  ]))))));
  Widget _workspace(){
    final pages=_role=='teacher'?['Dashboard','Assessment','Analytics','Progress','Reports','Classroom','Settings']:['Dashboard','Assessment','Analytics','Progress','Reports','Classroom','Settings'];
    return Column(children:[
      SizedBox(height:52,child:ListView(scrollDirection:Axis.horizontal,padding:const EdgeInsets.symmetric(horizontal:8),children:[for(final p in pages)Padding(padding:const EdgeInsets.all(4),child:ChoiceChip(label:Text(p),selected:page==p||page=='Class Details'&&p=='Classroom',onSelected:(_)=>setState(() { page=p; status=''; }))),TextButton(onPressed:()async{await api.signOut();if(mounted)setState(() { profile=null; status=''; page='Dashboard'; });},child:const Text('Sign out'))])),
      if(status.isNotEmpty)Padding(padding:const EdgeInsets.symmetric(horizontal:14,vertical:5),child:Text(status,style:TextStyle(color:status.toLowerCase().contains('failed')||status.toLowerCase().contains('could not')?Colors.red:const Color(0xFFE87500)))),
      Expanded(child:_body())
    ]);
  }
  Widget _body(){
    if(page=='Assessment')return _assessmentBody();
    if(page=='Classroom')return _classroomBody();
    if(page=='Class Details')return _classDetails();
    if(page=='Settings')return _settingsBody();
    if(page=='Analytics'||page=='Progress'||page=='Reports')return _recordsBody();
    final avg=scores.isEmpty?0.0:scores.map((e)=>(e['score'] as num?)?.toDouble()??0).reduce((a,b)=>a+b)/scores.length;
    final recent=scores.take(5).toList();
    return _content([
      const Text('NIREV Dashboard',style:TextStyle(fontSize:25,fontWeight:FontWeight.bold)),
      Wrap(spacing:10,runSpacing:10,children:[_stat('Assessments',assessments.length.toString()),_stat('Completed scores',scores.length.toString()),_stat('Average score',avg.toStringAsFixed(1)),_stat('Current CEFR',scores.isEmpty?'—':scores.first['cefr_level'].toString())]),
      const Text('CEFR-aligned assessment across Grammar, Vocabulary, Writing and Reading, with AI-assisted scoring, IELTS band estimates and progress analytics.'),
      FilledButton(onPressed:()=>setState(()=>page='Assessment'),child:const Text('Start new assessment')),
      const Text('Recent results',style:TextStyle(fontSize:19,fontWeight:FontWeight.bold)),
      if(recent.isEmpty)const Text('No completed assessments yet.') else ...recent.map(_scoreTile)
    ]);
  }
  Widget _assessmentBody(){
    if(questions.isNotEmpty){
      final q=questions[index];final opts=q['options'] is List?(q['options'] as List).map((e)=>e.toString()).toList():<String>[];
      return _content([
        Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[Text('Question ${index+1} / ${questions.length}'),Text('${q['difficulty']??3}/5 difficulty')]),
        LinearProgressIndicator(value:(index+1)/questions.length,color:const Color(0xFFE87500)),
        Text(q['text']?.toString()??q['question']?.toString()??'',style:const TextStyle(fontSize:20,fontWeight:FontWeight.w600)),
        if(opts.isNotEmpty)...opts.map((o)=>RadioListTile<String>(value:o,groupValue:answer.text,title:Text(o),onChanged:(v)=>setState(()=>answer.text=v??''))),
        if(opts.isEmpty)TextField(controller:answer,minLines:q['type']=='essay'?6:3,maxLines:10,decoration:const InputDecoration(labelText:'Your answer',border:OutlineInputBorder())),
        Row(children:[TextButton(onPressed:_abandon,child:const Text('Abandon')),const Spacer(),FilledButton(onPressed:busy?null:_next,child:Text(index==questions.length-1?'Submit & score':'Next question'))])
      ]);
    }
    return _content([
      const Text('New assessment',style:TextStyle(fontSize:24,fontWeight:FontWeight.bold)),
      DropdownButtonFormField<String>(value:type,decoration:const InputDecoration(labelText:'Assessment type'),items:const [DropdownMenuItem(value:'practice',child:Text('Practice · 5 questions')),DropdownMenuItem(value:'placement',child:Text('Placement · 8 questions')),DropdownMenuItem(value:'mock',child:Text('Mock · 10 questions'))],onChanged:(v)=>setState(()=>type=v??'practice')),
      DropdownButtonFormField<String>(value:skill,decoration:const InputDecoration(labelText:'Skill'),items:const ['grammar','vocabulary','writing','reading'].map((v)=>DropdownMenuItem(value:v,child:Text(v[0].toUpperCase()+v.substring(1)))).toList(),onChanged:(v)=>setState(()=>skill=v??'grammar')),
      DropdownButtonFormField<String>(value:level,decoration:const InputDecoration(labelText:'Target CEFR level'),items:levels.map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),onChanged:(v)=>setState(()=>level=v??'B1')),
      if(assignmentId!=null)const Text('This assessment is linked to a classroom assignment.'),
      FilledButton(onPressed:busy?null:_start,child:Text(busy?'Generating…':'Generate assessment'))
    ]);
  }
  Widget _recordsBody(){
    if(page=='Reports')return _content([
      const Text('Assessment Reports',style:TextStyle(fontSize:24,fontWeight:FontWeight.bold)),
      if(scores.isEmpty)const Text('No reports yet.'),
      ...scores.map((s)=>Card(child:ExpansionTile(
        title:Text('${s['skill']} · ${s['score']}/100'),
        subtitle:Text('CEFR ${s['cefr_level']} · IELTS estimate ${s['band']??s['details']?['ieltsBand']??'—'} · ${s['created_at']??''}'),
        children:[
          ...(s['details']?['perQuestion'] as List? ?? const []).map((e){final q=Map<String,dynamic>.from(e as Map);return ListTile(title:Text(q['question']?.toString()??'Question'),subtitle:Text(q['rationale']?.toString()??''),trailing:Text('${q['normalised']??'—'}/100'));}),
          Align(alignment:Alignment.centerRight,child:TextButton.icon(onPressed:()=>_exportPdf(s),icon:const Icon(Icons.picture_as_pdf),label:const Text('Export PDF')))
        ]
      )))
    ]);
    final vals=scores.reversed.toList();
    final values=vals.map((e)=>(e['score'] as num?)?.toDouble()??0).toList();
    final avg=values.isEmpty?0.0:values.reduce((a,b)=>a+b)/values.length;
    final best=values.isEmpty?0.0:values.reduce(max);
    final bySkill=<String,List<double>>{};
    for(final row in scores){bySkill.putIfAbsent((row['skill']??'Other').toString(),()=>[]).add((row['score'] as num?)?.toDouble()??0);}
    final trend=values.length<2?0.0:(values.last-values.first)/(values.length-1);
    final consistency=values.length<2?0: max(0,100-sqrt(values.map((v)=>pow(v-avg,2)).reduce((a,b)=>a+b)/values.length).round());
    final current=_cefr(avg);
    const threshold={'A1':40.0,'A2':55.0,'B1':70.0,'B2':80.0,'C1':90.0,'C2':100.0};
    const order=['A1','A2','B1','B2','C1','C2'];
    final nextIndex=order.indexOf(current)+1;
    final next=nextIndex<order.length?order[nextIndex]:null;
    final target=next==null?100.0:threshold[next]!;
    final slope=trend;
    final sessionsPerWeek=trend < -1 ? 5 : trend.abs()<1 ? 4 : avg<60 ? 4 : 3;
    final days=slope>0&&target>avg?max(1,(((target-avg)/slope)/sessionsPerWeek*7).ceil()):null;
    final confidence=values.length<3?'low':values.length<10?'medium':'high';
    final gaps=bySkill.entries.map((e){
      final mean=e.value.reduce((a,b)=>a+b)/e.value.length;
      final cefr=_cefr(mean);final i=order.indexOf(cefr)+1;
      final goal=i<order.length?threshold[order[i]]!:100.0;
      return {'skill':e.key,'average':mean,'gap':max(0,goal-mean)};
    }).toList()..sort((a,b)=>(b['gap'] as num).compareTo(a['gap'] as num));
    return _content([
      Text(page,style:const TextStyle(fontSize:24,fontWeight:FontWeight.bold)),
      Wrap(spacing:10,runSpacing:10,children:[
        _stat('Average',avg.toStringAsFixed(1)),
        _stat('Best',values.isEmpty?'—':best.toStringAsFixed(1)),
        _stat('Sessions',scores.length.toString()),
        _stat('Consistency','${consistency}%'),
      ]),
      if(page=='Progress')...[
        const Text('Progress & CEFR prediction',style:TextStyle(fontWeight:FontWeight.bold,fontSize:18)),
        Text('Current estimated level: $current'),
        Text(next==null?'You have reached the highest CEFR level in this scoring model.':'Next milestone: $next · target score ${target.toStringAsFixed(0)}'),
        Text(days==null?'A reliable date estimate is not available yet; keep completing assessments.':'Estimated time to next level: about $days days at $sessionsPerWeek sessions per week.'),
        Text('Prediction confidence: $confidence · based on ${scores.length} completed assessments.'),
        const Text('CEFR milestones'),
        ...order.map((l){final reached=avg>=threshold[l]!;return Row(children:[Icon(reached?Icons.check_circle:Icons.radio_button_unchecked,size:18,color:reached?const Color(0xFFE87500):null),const SizedBox(width:8),Expanded(child:Text('$l · ${threshold[l]!.toStringAsFixed(0)} points')),Text(reached?'Reached':'In progress')]);}),
        const Text('Recommended focus skills',style:TextStyle(fontWeight:FontWeight.bold)),
        if(gaps.isEmpty)const Text('Complete more assessments to identify skill gaps.'),
        ...gaps.take(2).map((g)=>Text('${g['skill']}: ${(g['average'] as num).toStringAsFixed(1)} average · ${(g['gap'] as num).toStringAsFixed(1)} points to next level')),
      ]else...[
        const Text('Performance by skill',style:TextStyle(fontWeight:FontWeight.bold,fontSize:18)),
        ...bySkill.entries.map((e){final mean=e.value.reduce((a,b)=>a+b)/e.value.length;return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('${e.key} · ${mean.toStringAsFixed(1)}%'),LinearProgressIndicator(value:mean/100,color:const Color(0xFFE87500)),const SizedBox(height:8)]);}),
        Text('Overall trajectory: ${trend>1?'improving':trend< -1?'declining':'stable'} · consistency $consistency%'),
        const Text('Recent score history',style:TextStyle(fontWeight:FontWeight.bold)),
        ...vals.take(12).map((e)=>Row(children:[SizedBox(width:100,child:Text((e['skill']??'Assessment').toString())),Expanded(child:LinearProgressIndicator(value:((e['score'] as num?)?.toDouble()??0)/100,color:const Color(0xFFE87500))),const SizedBox(width:8),Text('${e['score']}')]))
      ],
      const Text('Score history',style:TextStyle(fontWeight:FontWeight.bold,fontSize:18)),
      ...scores.map(_scoreTile)
    ]);
  }
  Widget _scoreTile(Map<String,dynamic> s)=>ListTile(leading:CircleAvatar(backgroundColor:const Color(0x22E87500),child:Text((s['score']??'—').toString())),title:Text('${s['skill']??'Assessment'}'),subtitle:Text('CEFR ${s['cefr_level']??'—'} · ${s['created_at']??''}'));
  Widget _teacherClassCard(Map<String,dynamic> c) {
    final rows=c['class_members'] is List?c['class_members'] as List:[];
    final count=rows.isNotEmpty?(rows.first['count']??0):0;
    return Card(child:ListTile(
      title:Text((c['name']??'Class').toString()),
      subtitle:Text('Code: ${c['code']} · $count learners'),
      onTap:()=>_openClass(c),
      trailing:IconButton(icon:const Icon(Icons.delete_outline),onPressed:()=>_deleteClass(c)),
    ));
  }
  Widget _learnerClassCard(Map<String,dynamic> m) {
    final c=m['classes'] is Map?Map<String,dynamic>.from(m['classes'] as Map):<String,dynamic>{};
    final p=c['profiles'] is Map?Map<String,dynamic>.from(c['profiles'] as Map):<String,dynamic>{};
    return Card(child:ListTile(
      title:Text((c['name']??'Class').toString()),
      subtitle:Text('Teacher: ${p['full_name']??'—'} · Code: ${c['code']??''}'),
    ));
  }
  Widget _classroomBody(){
    if(_role=='teacher')return _content([
      const Text('My Classes',style:TextStyle(fontSize:24,fontWeight:FontWeight.bold)),
      TextField(controller:className,decoration:const InputDecoration(labelText:'New class name',hintText:'e.g. Intermediate B1 — Monday Group')),
      FilledButton(onPressed:busy?null:_createClass,child:const Text('Create class')),
      if(classes.isEmpty)const Text('No classes yet. Create a class to generate a shareable code.'),
      ...classes.map((c)=>_teacherClassCard(c))
    ]);
    return _content([
      const Text('Join a Class',style:TextStyle(fontSize:24,fontWeight:FontWeight.bold)),
      TextField(controller:classCode,textCapitalization:TextCapitalization.characters,decoration:const InputDecoration(labelText:'Class code',hintText:'AB12CD')),
      FilledButton(onPressed:busy?null:_joinClass,child:const Text('Join class')),
      const Text('My Classes',style:TextStyle(fontSize:18,fontWeight:FontWeight.bold)),
      if(classes.isEmpty)const Text('You have not joined a class yet.'),
      ...classes.map((m)=>_learnerClassCard(m)),
      const Text('Assignments',style:TextStyle(fontSize:18,fontWeight:FontWeight.bold)),
      if(assignments.isEmpty)const Text('No assignments yet.'),
      ...assignments.map((a)=>Card(child:ListTile(
        title:Text('${a['skill']} · ${a['level']}'),
        subtitle:Text('${a['message']??'No message'} · ${a['status']}'),
        trailing:a['status']=='pending'?FilledButton(onPressed:()=>_openAssignment(a),child:const Text('Start')):const Icon(Icons.check_circle_outline),
      )))
    ]);
  }
  Widget _classDetails()=>_content([
    Row(children:[
      IconButton(onPressed:()=>setState(()=>page='Classroom'),icon:const Icon(Icons.arrow_back)),
      Expanded(child:Text(selectedClass?['name']?.toString()??'Class',style:const TextStyle(fontSize:23,fontWeight:FontWeight.bold))),
      TextButton(onPressed:()=>showDialog(context:context,builder:(_)=>AlertDialog(title:const Text('Class code'),content:SelectableText(selectedClass?['code']?.toString()??''),actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('Close'))])),child:const Text('Show code'))
    ]),
    Text('${members.length} enrolled learners · ${_classAssignments.length} assignments'),
    if(_classScores.isNotEmpty)Text('Class average: ${(_classScores.map((e)=>(e['score'] as num).toDouble()).reduce((a,b)=>a+b)/_classScores.length).toStringAsFixed(1)}%'),
    if(members.isEmpty)const Text('No students have joined this class yet.'),
    ...members.map((m)=>_memberCard(m))
  ]);
  Widget _memberCard(Map<String,dynamic> m) {
    final id=m['student_id'];
    final found=_classProfiles.where((x)=>x['id']==id);
    final p=found.isEmpty?<String,dynamic>{}:found.first;
    final own=_classScores.where((x)=>x['user_id']==id).toList();
    final avg=own.isEmpty?'—':(own.map((e)=>(e['score'] as num).toDouble()).reduce((a,b)=>a+b)/own.length).toStringAsFixed(1);
    final current=p['level']??(own.isNotEmpty?own.first['cefr_level']:'—');
    final bySkill=<String,List<double>>{};
    for(final row in own){bySkill.putIfAbsent((row['skill']??'Other').toString(),()=>[]).add((row['score'] as num).toDouble());}
    final history=_classAssignments.where((a)=>a['student_id']==id).toList();
    return Card(child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Row(children:[Expanded(child:Text((p['full_name']??p['email']??'Learner').toString(),style:const TextStyle(fontWeight:FontWeight.bold))),Text('CEFR $current')]),
      Text('${own.length} assessments · average $avg'),
      ...bySkill.entries.map((e){final mean=e.value.reduce((a,b)=>a+b)/e.value.length;return Padding(padding:const EdgeInsets.only(top:5),child:Row(children:[SizedBox(width:92,child:Text(e.key)),Expanded(child:LinearProgressIndicator(value:mean/100,color:const Color(0xFFE87500))),const SizedBox(width:8),Text(mean.toStringAsFixed(0))]));}),
      if(history.isNotEmpty)Padding(padding:const EdgeInsets.only(top:8),child:Text('Assignments: ${history.map((a)=>'${a['skill']} ${a['level']} · ${a['status']}').join(' | ')}')),
      Align(alignment:Alignment.centerRight,child:TextButton.icon(onPressed:()=>_assign(p.isEmpty?{'id':id}:p),icon:const Icon(Icons.assignment_add),label:const Text('Assign assessment')))
    ])));
  }
  Widget _settingsBody()=>_content([
    const Text('Account Settings',style:TextStyle(fontSize:24,fontWeight:FontWeight.bold)),
    Text('Email: ${api.user?.email??''}'),
    Text('Role: $_role (fixed at registration)'),
    TextField(controller:profileName,decoration:const InputDecoration(labelText:'Full name')),
    if(_role=='learner')DropdownButtonFormField<String>(
      initialValue:(profile?['level'] as String?)??'B1',
      decoration:const InputDecoration(labelText:'CEFR level'),
      items:levels.map((e)=>DropdownMenuItem(value:e,child:Text(e))).toList(),
      onChanged:(v)=>setState(()=>profile?['level']=v??'B1'),
    ),
    TextField(controller:goal,decoration:const InputDecoration(labelText:'Learning goal')),
    FilledButton(onPressed:busy?null:_saveProfile,child:const Text('Save settings')),
    OutlinedButton(onPressed:()=>api.client.auth.resetPasswordForEmail(api.user!.email!),child:const Text('Send password reset email'))
  ]);
  Widget _content(List<Widget> c)=>SingleChildScrollView(padding:const EdgeInsets.all(18),child:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:940),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[for(final w in c)Padding(padding:const EdgeInsets.only(bottom:14),child:w)]))));
  Widget _stat(String label,String value)=>SizedBox(width:145,child:Card(child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(label,style:const TextStyle(fontSize:13)),Text(value,style:const TextStyle(fontSize:23,fontWeight:FontWeight.bold,color:Color(0xFFE87500)))]))));
}
).hasMatch(email.text.trim());
  String _authError(Object error) {
    if(error is AuthException){
      final message=error.message.trim();
      if(message.toLowerCase().contains('invalid login credentials'))return 'Email or password is incorrect.';
      if(message.toLowerCase().contains('email not confirmed'))return 'Please confirm your email address before signing in.';
      if(message.toLowerCase().contains('user already registered'))return 'This email is already registered. Please sign in instead.';
      if(message.toLowerCase().contains('password'))return message;
      return message;
    }
    return error.toString().replaceFirst('Exception: ', '');
  }
  Future<void> _auth() async {
    if(!_validEmail){setState(()=>status='Please enter a valid email address.');return;}
    if(password.text.length<8){setState(()=>status='Password must contain at least 8 characters.');return;}
    if(signup&&name.text.trim().isEmpty){setState(()=>status='Please enter your full name.');return;}
    setState(() { busy=true; status=''; statusIsError=true; });
    try{
      if(signup){
        final hasSession=await api.signUp(email.text,password.text,name.text,role);
        if(!hasSession){
          if(mounted)setState((){
            signup=false;
            status='Your NIREV account has been created. Check your email and confirm your address, then sign in.';
            statusIsError=false;
          });
          return;
        }
      }else{
        await api.signIn(email.text,password.text);
      }
      await _load();
      if(mounted&&api.user==null){
        setState(()=>status='Authentication completed, but no active session was returned. Please sign in again.');
      }
    }catch(e){if(mounted)setState(()=>status=_authError(e));}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> _forgotPassword() async {
    if(!_validEmail){setState(()=>status='Enter your account email first, then choose Forgot password.');return;}
    setState(()=>busy=true);
    try{
      await api.sendPasswordReset(email.text);
      if(mounted)setState((){
        status='If an account exists for this email, a password reset link has been sent.';
        statusIsError=false;
      });
    }catch(e){if(mounted)setState(()=>status=_authError(e));}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> _loadClasses() async {
    final u=api.user;if(u==null)return;
    try{
      if(_role=='teacher'){
        final r=await api.client.from('classes').select('*, class_members(count)').eq('teacher_id',u.id).order('created_at',ascending:false);
        if(mounted)setState(()=>classes=r.map((e)=>Map<String,dynamic>.from(e)).toList());
      }else{
        final r=await api.client.from('class_members').select('joined_at, classes(id,name,code,profiles(full_name))').eq('student_id',u.id).order('joined_at',ascending:false);
        if(mounted)setState(()=>classes=r.map((e)=>Map<String,dynamic>.from(e)).toList());
      }
    }catch(e){if(mounted)setState(()=>status='Classroom: $e');}
  }
  Future<void> _start() async {
    final u=api.user;if(u==null)return;
    setState(() { busy=true; status=''; questions=[]; answers.clear(); index=0; });
    try{
      final count=type=='practice'?5:type=='placement'?8:10;
      final recent=scores.where((s)=>s['skill']==skill).take(5).expand((s)=>(s['details']?['questions'] as List? ?? const [])).map((e)=>e.toString()).toList();
      final prompt='You are an expert CEFR English assessment designer. Generate exactly $count questions for $skill at CEFR $level, assessment type $type. Return ONLY a JSON array. Each object must have "question", "type" ("multiple-choice","short-answer","essay"), "options" (four A-D options for multiple choice, otherwise null), "difficulty" (1-5), "rubric". Avoid repeating: ${recent.join(' | ')}. Make a balanced progression of difficulty. No answers or explanations.';
      final raw=await api.ask('Return valid JSON only.',prompt);
      final clean=raw.replaceAll('```json','').replaceAll('```','').trim();
      final parsed=jsonDecode(clean);
      if(parsed is! List||parsed.length<count)throw Exception('NIREV did not return the complete question set.');
      final qs=parsed.take(count).map((e)=>Map<String,dynamic>.from(e as Map)).toList();
      for(final q in qs){q['text']??=q['question'];q['type']??='short-answer';q['options']??=null;q['rubric']??='Assess accuracy, range, appropriacy and completeness.';}
      final row=await api.client.from('assessments').insert({'user_id':u.id,'type':type,'skill':skill,'status':'active','started_at':DateTime.now().toUtc().toIso8601String()}).select().single();
      if(mounted)setState(() { questions=qs; assessmentId=row['id'].toString(); page='Assessment'; answer.clear(); });
      questionClock..reset()..start();
    }catch(e){if(mounted)setState(()=>status='Assessment could not start: $e');}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> _next() async {
    final value=answer.text.trim();
    if(value.isEmpty){setState(()=>status='Please answer the question before continuing.');return;}
    answers[index]=value;
    if(index<questions.length-1){setState(() { index++; answer.text=answers[index]??''; status=''; });questionClock..reset()..start();return;}
    questionClock.stop();setState(() { busy=true; status='Scoring each response…'; });
    try{
      final graded=<Map<String,dynamic>>[];
      for(var i=0;i<questions.length;i++){
        final item=questions[i],response=answers[i]??'';
        final scoringPrompt='Assess this English response strictly. Skill: $skill. Level: $level. Question type: ${item['type']}. Question: ${item['text']}. Options: ${item['options']}. Learner answer: $response. Rubric: ${item['rubric']}. For multiple choice score 100 if correct and 0 if wrong. Return only JSON {"score":0,"rationale":"one or two specific sentences","tags":["strength or issue"]}. Score 0-100.';
        var parsed=await _score(scoringPrompt);
        if(parsed==null)parsed=await _score(scoringPrompt);
        if(parsed==null)throw Exception('AI scoring failed for question ${i+1}; no incomplete score has been saved.');
        graded.add({'questionId':'q${i+1}','normalised':_clamp(parsed['score']), 'rationale':parsed['rationale']??'', 'tags':(parsed['tags'] is List?parsed['tags']:[]), 'answer':response,'question':item['text']});
        if(mounted)setState(()=>status='Scoring response ${i+1} of ${questions.length}…');
      }
      final total=graded.map((e)=>(e['normalised'] as num).toDouble()).reduce((a,b)=>a+b)/graded.length;
      final cefr=_cefr(total),band=_ielts(total);
      final detail={'perQuestion':graded,'bySubSkill':<String,dynamic>{},'questions':questions.map((q)=>q['text']??q['question']).toList(),'ieltsBand':band,'assessmentType':type,'levelTarget':level};
      await api.client.from('assessments').update({'status':'completed','completed_at':DateTime.now().toUtc().toIso8601String()}).eq('id',assessmentId!);
      final saved=await api.client.from('scores').insert({'user_id':api.user!.id,'assessment_id':assessmentId,'skill':skill,'score':double.parse(total.toStringAsFixed(2)),'band':band,'cefr_level':cefr,'details':detail}).select().single();
      latestResult=Map<String,dynamic>.from(saved);
      if(assignmentId!=null){await api.client.from('assignments').update({'status':'completed'}).eq('id',assignmentId!);}
      await _load();
      if(mounted)setState(() { questions=[]; page='Reports'; status='Assessment saved successfully.'; });
      if(mounted)await showDialog(context:context,builder:(_)=>AlertDialog(title:const Text('NIREV assessment result'),content:Text('Score: ${total.toStringAsFixed(1)}/100\nCEFR: $cefr\nIELTS estimate: $band\n\n${graded.map((e)=>e['rationale']).join('\n\n')}\n\nIndicative assessment only; not an official IELTS certificate.'),actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('Close'))]));
    }catch(e){if(mounted)setState(()=>status=e.toString());}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<Map<String,dynamic>?> _score(String prompt) async {
    try{final raw=await api.ask('Return valid JSON only with numeric score, rationale and tags.',prompt);final m=RegExp(r'\{[\s\S]*\}').firstMatch(raw);if(m==null)return null;final d=Map<String,dynamic>.from(jsonDecode(m.group(0)!) as Map);if(d['score'] is! num)return null;return d;}catch(_){return null;}
  }
  double _clamp(dynamic v)=>((v is num?v.toDouble():0).clamp(0,100)).toDouble();
  String _cefr(double s)=>s>=90?'C2':s>=80?'C1':s>=70?'B2':s>=55?'B1':s>=40?'A2':'A1';
  String _ielts(double s)=>s>=95?'9.0':s>=87?'8.5':s>=80?'8.0':s>=73?'7.5':s>=66?'7.0':s>=60?'6.5':s>=53?'6.0':s>=46?'5.5':s>=40?'5.0':s>=33?'4.5':s>=26?'4.0':'3.5';
  Future<void> _abandon() async {
    if(assessmentId!=null){try{await api.client.from('assessments').update({'status':'abandoned','completed_at':DateTime.now().toUtc().toIso8601String()}).eq('id',assessmentId!);}catch(_){}}
    setState(() { questions=[]; assignmentId=null; page='Assessment'; status='Assessment abandoned.'; });
  }
  Future<void> _saveProfile() async {
    try{setState(()=>busy=true);final u=api.user!;final updates={'full_name':profileName.text.trim(),'level':(profile?['level']??'B1').toString(),'goal':goal.text.trim(),'updated_at':DateTime.now().toUtc().toIso8601String()};await api.client.from('profiles').update(updates).eq('id',u.id);await _load();if(mounted)setState(()=>status='Profile updated.');}
    catch(e){if(mounted)setState(()=>status='Profile update failed: $e');}finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> _joinClass() async {
    final code=classCode.text.trim().toUpperCase();if(code.length<4){setState(()=>status='Enter the class code.');return;}
    try{setState(()=>busy=true);final cls=await api.client.from('classes').select('id,name').eq('code',code).single();await api.client.from('class_members').insert({'class_id':cls['id'],'student_id':api.user!.id});classCode.clear();await _loadClasses();if(mounted)setState(()=>status='Joined ${cls['name']} successfully.');}
    catch(e){if(mounted)setState(()=>status='Could not join class: $e');}finally{if(mounted)setState(()=>busy=false);}
  }
  String _newCode(){const chars='ABCDEFGHJKLMNPQRSTUVWXYZ23456789';final r=Random.secure();return List.generate(6,(_)=>chars[r.nextInt(chars.length)]).join();}
  Future<void> _createClass() async {
    final n=className.text.trim();if(n.isEmpty)return;
    try{setState(()=>busy=true);await api.client.from('classes').insert({'teacher_id':api.user!.id,'name':n,'code':_newCode()});className.clear();await _loadClasses();if(mounted)setState(()=>status='Class created. Share its six-character code with learners.');}
    catch(e){if(mounted)setState(()=>status='Class creation failed: $e');}finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> _deleteClass(Map<String,dynamic> cls) async {
    final ok=await showDialog<bool>(context:context,builder:(_)=>AlertDialog(title:const Text('Delete class?'),content:Text('Delete "${cls['name']}" and its class memberships?'),actions:[TextButton(onPressed:()=>Navigator.pop(context,false),child:const Text('Cancel')),TextButton(onPressed:()=>Navigator.pop(context,true),child:const Text('Delete'))]));
    if(ok!=true)return;
    try{await api.client.from('class_members').delete().eq('class_id',cls['id']);await api.client.from('classes').delete().eq('id',cls['id']);await _loadClasses();if(mounted)setState(()=>status='Class deleted.');}catch(e){if(mounted)setState(()=>status='Delete failed: $e');}
  }
  Future<void> _openClass(Map<String,dynamic> cls) async {
    final id=cls['id'];selectedClass=cls;
    try{
      final mem=await api.client.from('class_members').select('student_id,joined_at').eq('class_id',id).order('joined_at',ascending:false);
      final ids=mem.map((e)=>e['student_id'].toString()).toList();
      final prof=ids.isEmpty?[]:await api.client.from('profiles').select('id,full_name,email,level').inFilter('id',ids);
      final scr=ids.isEmpty?[]:await api.client.from('scores').select('user_id,score,skill,cefr_level,created_at').inFilter('user_id',ids).order('created_at',ascending:false);
      final asg=ids.isEmpty?[]:await api.client.from('assignments').select('id,student_id,skill,level,message,status,created_at').eq('teacher_id',api.user!.id).inFilter('student_id',ids).order('created_at',ascending:false);
      if(mounted)setState(() { members=mem.map((e)=>Map<String,dynamic>.from(e)).toList(); _classProfiles=prof.map((e)=>Map<String,dynamic>.from(e)).toList(); _classScores=scr.map((e)=>Map<String,dynamic>.from(e)).toList(); _classAssignments=asg.map((e)=>Map<String,dynamic>.from(e)).toList(); page='Class Details'; });
    }catch(e){if(mounted)setState(()=>status='Could not load class: $e');}
  }
  List<Map<String,dynamic>> _classProfiles=[],_classScores=[],_classAssignments=[];
  Future<void> _assign(Map<String,dynamic> student) async {
    var s='grammar',l='B1';final msg=TextEditingController();
    final chosen=await showDialog<Map<String,String>>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setD)=>AlertDialog(title:Text('Assign to ${student['full_name']??'learner'}'),content:Column(mainAxisSize:MainAxisSize.min,children:[
      DropdownButtonFormField<String>(value:s,decoration:const InputDecoration(labelText:'Skill'),items:const ['grammar','vocabulary','writing','reading','listening','speaking'].map((x)=>DropdownMenuItem(value:x,child:Text(x))).toList(),onChanged:(v)=>setD(()=>s=v??'grammar')),
      DropdownButtonFormField<String>(value:l,decoration:const InputDecoration(labelText:'CEFR level'),items:levels.map((x)=>DropdownMenuItem(value:x,child:Text(x))).toList(),onChanged:(v)=>setD(()=>l=v??'B1')),
      TextField(controller:msg,decoration:const InputDecoration(labelText:'Message (optional)'))
    ]),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(ctx,{'skill':s,'level':l,'message':msg.text.trim()}),child:const Text('Send'))])));
    msg.dispose();if(chosen==null)return;
    try{await api.client.from('assignments').insert({'teacher_id':api.user!.id,'student_id':student['id'],'skill':chosen['skill'],'level':chosen['level'],'message':chosen['message']!.isEmpty?null:chosen['message'],'status':'pending'});if(mounted)setState(()=>status='Assignment sent.');}
    catch(e){if(mounted)setState(()=>status='Assignment failed: $e');}
  }
  Future<void> _openAssignment(Map<String,dynamic> a) async {
    setState(() { skill=(a['skill']??'grammar').toString(); level=(a['level']??'B1').toString(); assignmentId=a['id'].toString(); type='practice'; page='Assessment'; status='Assigned assessment: ${a['message']??'Complete the assigned skill.'}'; });
  }
  Future<void> _exportPdf(Map<String,dynamic> score) async {
    final d=Map<String,dynamic>.from(score['details'] is Map?score['details']:{});final per=d['perQuestion'] is List?d['perQuestion'] as List:[];
    final doc=pw.Document();
    doc.addPage(pw.MultiPage(build:(_)=>[
      pw.Header(level:0,child:pw.Text('NIREV AI — Assessment Report')),
      pw.Text('Skill: ${score['skill']??'—'}    Score: ${score['score']??'—'}/100'),
      pw.Text('CEFR: ${score['cefr_level']??'—'}    IELTS estimate: ${score['band']??d['ieltsBand']??'—'}'),
      pw.Text('Date: ${score['created_at']??'—'}'),
      pw.SizedBox(height:12),
      ...per.map((e){final q=Map<String,dynamic>.from(e as Map);return pw.Container(margin:const pw.EdgeInsets.only(bottom:10),child:pw.Column(crossAxisAlignment:pw.CrossAxisAlignment.start,children:[pw.Text(q['question']?.toString()??'Question'),pw.Text('Answer: ${q['answer']??'—'}'),pw.Text('Score: ${q['normalised']??'—'}/100'),pw.Text(q['rationale']?.toString()??'')]));})
    ]));
    await Printing.layoutPdf(onLayout:(_)=>doc.save());
  }
  @override Widget build(BuildContext context)=>ShellScaffold(title:'NIREV · Evaluation & Validation',body:api.user==null?_authView():_workspace());
  Widget _authView()=>Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:460),child:SingleChildScrollView(padding:const EdgeInsets.all(20),child:Card(child:Padding(padding:const EdgeInsets.all(22),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    const Icon(Icons.assessment_outlined,size:46,color:Color(0xFFE87500)),const Text('NIREV AI',textAlign:TextAlign.center,style:TextStyle(fontSize:26,fontWeight:FontWeight.bold)),
    if(signup)TextField(controller:name,decoration:const InputDecoration(labelText:'Full name')),
    TextField(controller:email,keyboardType:TextInputType.emailAddress,decoration:const InputDecoration(labelText:'Email')),TextField(controller:password,obscureText:true,decoration:const InputDecoration(labelText:'Password')),
    if(signup)DropdownButtonFormField<String>(value:role,items:const [DropdownMenuItem(value:'learner',child:Text('Learner')),DropdownMenuItem(value:'teacher',child:Text('Teacher'))],onChanged:(v)=>setState(()=>role=v??'learner')),
    FilledButton(onPressed:busy?null:_auth,child:Text(busy?'Please wait…':signup?'Create account':'Sign in')),
    TextButton(onPressed:()=>setState(()=>signup=!signup),child:Text(signup?'Sign in':'Create account')),
    if(status.isNotEmpty)Text(status,style:const TextStyle(color:Colors.red)),
    const Text('NIREV uses its own account and data. It is independent of NIR Intelligence and other modules.')
  ]))))));
  Widget _workspace(){
    final pages=_role=='teacher'?['Dashboard','Assessment','Analytics','Progress','Reports','Classroom','Settings']:['Dashboard','Assessment','Analytics','Progress','Reports','Classroom','Settings'];
    return Column(children:[
      SizedBox(height:52,child:ListView(scrollDirection:Axis.horizontal,padding:const EdgeInsets.symmetric(horizontal:8),children:[for(final p in pages)Padding(padding:const EdgeInsets.all(4),child:ChoiceChip(label:Text(p),selected:page==p||page=='Class Details'&&p=='Classroom',onSelected:(_)=>setState(() { page=p; status=''; }))),TextButton(onPressed:()async{await api.signOut();if(mounted)setState(() { profile=null; status=''; page='Dashboard'; });},child:const Text('Sign out'))])),
      if(status.isNotEmpty)Padding(padding:const EdgeInsets.symmetric(horizontal:14,vertical:5),child:Text(status,style:TextStyle(color:status.toLowerCase().contains('failed')||status.toLowerCase().contains('could not')?Colors.red:const Color(0xFFE87500)))),
      Expanded(child:_body())
    ]);
  }
  Widget _body(){
    if(page=='Assessment')return _assessmentBody();
    if(page=='Classroom')return _classroomBody();
    if(page=='Class Details')return _classDetails();
    if(page=='Settings')return _settingsBody();
    if(page=='Analytics'||page=='Progress'||page=='Reports')return _recordsBody();
    final avg=scores.isEmpty?0.0:scores.map((e)=>(e['score'] as num?)?.toDouble()??0).reduce((a,b)=>a+b)/scores.length;
    final recent=scores.take(5).toList();
    return _content([
      const Text('NIREV Dashboard',style:TextStyle(fontSize:25,fontWeight:FontWeight.bold)),
      Wrap(spacing:10,runSpacing:10,children:[_stat('Assessments',assessments.length.toString()),_stat('Completed scores',scores.length.toString()),_stat('Average score',avg.toStringAsFixed(1)),_stat('Current CEFR',scores.isEmpty?'—':scores.first['cefr_level'].toString())]),
      const Text('CEFR-aligned assessment across Grammar, Vocabulary, Writing and Reading, with AI-assisted scoring, IELTS band estimates and progress analytics.'),
      FilledButton(onPressed:()=>setState(()=>page='Assessment'),child:const Text('Start new assessment')),
      const Text('Recent results',style:TextStyle(fontSize:19,fontWeight:FontWeight.bold)),
      if(recent.isEmpty)const Text('No completed assessments yet.') else ...recent.map(_scoreTile)
    ]);
  }
  Widget _assessmentBody(){
    if(questions.isNotEmpty){
      final q=questions[index];final opts=q['options'] is List?(q['options'] as List).map((e)=>e.toString()).toList():<String>[];
      return _content([
        Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[Text('Question ${index+1} / ${questions.length}'),Text('${q['difficulty']??3}/5 difficulty')]),
        LinearProgressIndicator(value:(index+1)/questions.length,color:const Color(0xFFE87500)),
        Text(q['text']?.toString()??q['question']?.toString()??'',style:const TextStyle(fontSize:20,fontWeight:FontWeight.w600)),
        if(opts.isNotEmpty)...opts.map((o)=>RadioListTile<String>(value:o,groupValue:answer.text,title:Text(o),onChanged:(v)=>setState(()=>answer.text=v??''))),
        if(opts.isEmpty)TextField(controller:answer,minLines:q['type']=='essay'?6:3,maxLines:10,decoration:const InputDecoration(labelText:'Your answer',border:OutlineInputBorder())),
        Row(children:[TextButton(onPressed:_abandon,child:const Text('Abandon')),const Spacer(),FilledButton(onPressed:busy?null:_next,child:Text(index==questions.length-1?'Submit & score':'Next question'))])
      ]);
    }
    return _content([
      const Text('New assessment',style:TextStyle(fontSize:24,fontWeight:FontWeight.bold)),
      DropdownButtonFormField<String>(value:type,decoration:const InputDecoration(labelText:'Assessment type'),items:const [DropdownMenuItem(value:'practice',child:Text('Practice · 5 questions')),DropdownMenuItem(value:'placement',child:Text('Placement · 8 questions')),DropdownMenuItem(value:'mock',child:Text('Mock · 10 questions'))],onChanged:(v)=>setState(()=>type=v??'practice')),
      DropdownButtonFormField<String>(value:skill,decoration:const InputDecoration(labelText:'Skill'),items:const ['grammar','vocabulary','writing','reading'].map((v)=>DropdownMenuItem(value:v,child:Text(v[0].toUpperCase()+v.substring(1)))).toList(),onChanged:(v)=>setState(()=>skill=v??'grammar')),
      DropdownButtonFormField<String>(value:level,decoration:const InputDecoration(labelText:'Target CEFR level'),items:levels.map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),onChanged:(v)=>setState(()=>level=v??'B1')),
      if(assignmentId!=null)const Text('This assessment is linked to a classroom assignment.'),
      FilledButton(onPressed:busy?null:_start,child:Text(busy?'Generating…':'Generate assessment'))
    ]);
  }
  Widget _recordsBody(){
    if(page=='Reports')return _content([
      const Text('Assessment Reports',style:TextStyle(fontSize:24,fontWeight:FontWeight.bold)),
      if(scores.isEmpty)const Text('No reports yet.'),
      ...scores.map((s)=>Card(child:ExpansionTile(
        title:Text('${s['skill']} · ${s['score']}/100'),
        subtitle:Text('CEFR ${s['cefr_level']} · IELTS estimate ${s['band']??s['details']?['ieltsBand']??'—'} · ${s['created_at']??''}'),
        children:[
          ...(s['details']?['perQuestion'] as List? ?? const []).map((e){final q=Map<String,dynamic>.from(e as Map);return ListTile(title:Text(q['question']?.toString()??'Question'),subtitle:Text(q['rationale']?.toString()??''),trailing:Text('${q['normalised']??'—'}/100'));}),
          Align(alignment:Alignment.centerRight,child:TextButton.icon(onPressed:()=>_exportPdf(s),icon:const Icon(Icons.picture_as_pdf),label:const Text('Export PDF')))
        ]
      )))
    ]);
    final vals=scores.reversed.toList();
    final values=vals.map((e)=>(e['score'] as num?)?.toDouble()??0).toList();
    final avg=values.isEmpty?0.0:values.reduce((a,b)=>a+b)/values.length;
    final best=values.isEmpty?0.0:values.reduce(max);
    final bySkill=<String,List<double>>{};
    for(final row in scores){bySkill.putIfAbsent((row['skill']??'Other').toString(),()=>[]).add((row['score'] as num?)?.toDouble()??0);}
    final trend=values.length<2?0.0:(values.last-values.first)/(values.length-1);
    final consistency=values.length<2?0: max(0,100-sqrt(values.map((v)=>pow(v-avg,2)).reduce((a,b)=>a+b)/values.length).round());
    final current=_cefr(avg);
    const threshold={'A1':40.0,'A2':55.0,'B1':70.0,'B2':80.0,'C1':90.0,'C2':100.0};
    const order=['A1','A2','B1','B2','C1','C2'];
    final nextIndex=order.indexOf(current)+1;
    final next=nextIndex<order.length?order[nextIndex]:null;
    final target=next==null?100.0:threshold[next]!;
    final slope=trend;
    final sessionsPerWeek=trend < -1 ? 5 : trend.abs()<1 ? 4 : avg<60 ? 4 : 3;
    final days=slope>0&&target>avg?max(1,(((target-avg)/slope)/sessionsPerWeek*7).ceil()):null;
    final confidence=values.length<3?'low':values.length<10?'medium':'high';
    final gaps=bySkill.entries.map((e){
      final mean=e.value.reduce((a,b)=>a+b)/e.value.length;
      final cefr=_cefr(mean);final i=order.indexOf(cefr)+1;
      final goal=i<order.length?threshold[order[i]]!:100.0;
      return {'skill':e.key,'average':mean,'gap':max(0,goal-mean)};
    }).toList()..sort((a,b)=>(b['gap'] as num).compareTo(a['gap'] as num));
    return _content([
      Text(page,style:const TextStyle(fontSize:24,fontWeight:FontWeight.bold)),
      Wrap(spacing:10,runSpacing:10,children:[
        _stat('Average',avg.toStringAsFixed(1)),
        _stat('Best',values.isEmpty?'—':best.toStringAsFixed(1)),
        _stat('Sessions',scores.length.toString()),
        _stat('Consistency','${consistency}%'),
      ]),
      if(page=='Progress')...[
        const Text('Progress & CEFR prediction',style:TextStyle(fontWeight:FontWeight.bold,fontSize:18)),
        Text('Current estimated level: $current'),
        Text(next==null?'You have reached the highest CEFR level in this scoring model.':'Next milestone: $next · target score ${target.toStringAsFixed(0)}'),
        Text(days==null?'A reliable date estimate is not available yet; keep completing assessments.':'Estimated time to next level: about $days days at $sessionsPerWeek sessions per week.'),
        Text('Prediction confidence: $confidence · based on ${scores.length} completed assessments.'),
        const Text('CEFR milestones'),
        ...order.map((l){final reached=avg>=threshold[l]!;return Row(children:[Icon(reached?Icons.check_circle:Icons.radio_button_unchecked,size:18,color:reached?const Color(0xFFE87500):null),const SizedBox(width:8),Expanded(child:Text('$l · ${threshold[l]!.toStringAsFixed(0)} points')),Text(reached?'Reached':'In progress')]);}),
        const Text('Recommended focus skills',style:TextStyle(fontWeight:FontWeight.bold)),
        if(gaps.isEmpty)const Text('Complete more assessments to identify skill gaps.'),
        ...gaps.take(2).map((g)=>Text('${g['skill']}: ${(g['average'] as num).toStringAsFixed(1)} average · ${(g['gap'] as num).toStringAsFixed(1)} points to next level')),
      ]else...[
        const Text('Performance by skill',style:TextStyle(fontWeight:FontWeight.bold,fontSize:18)),
        ...bySkill.entries.map((e){final mean=e.value.reduce((a,b)=>a+b)/e.value.length;return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('${e.key} · ${mean.toStringAsFixed(1)}%'),LinearProgressIndicator(value:mean/100,color:const Color(0xFFE87500)),const SizedBox(height:8)]);}),
        Text('Overall trajectory: ${trend>1?'improving':trend< -1?'declining':'stable'} · consistency $consistency%'),
        const Text('Recent score history',style:TextStyle(fontWeight:FontWeight.bold)),
        ...vals.take(12).map((e)=>Row(children:[SizedBox(width:100,child:Text((e['skill']??'Assessment').toString())),Expanded(child:LinearProgressIndicator(value:((e['score'] as num?)?.toDouble()??0)/100,color:const Color(0xFFE87500))),const SizedBox(width:8),Text('${e['score']}')]))
      ],
      const Text('Score history',style:TextStyle(fontWeight:FontWeight.bold,fontSize:18)),
      ...scores.map(_scoreTile)
    ]);
  }
  Widget _scoreTile(Map<String,dynamic> s)=>ListTile(leading:CircleAvatar(backgroundColor:const Color(0x22E87500),child:Text((s['score']??'—').toString())),title:Text('${s['skill']??'Assessment'}'),subtitle:Text('CEFR ${s['cefr_level']??'—'} · ${s['created_at']??''}'));
  Widget _teacherClassCard(Map<String,dynamic> c) {
    final rows=c['class_members'] is List?c['class_members'] as List:[];
    final count=rows.isNotEmpty?(rows.first['count']??0):0;
    return Card(child:ListTile(
      title:Text((c['name']??'Class').toString()),
      subtitle:Text('Code: ${c['code']} · $count learners'),
      onTap:()=>_openClass(c),
      trailing:IconButton(icon:const Icon(Icons.delete_outline),onPressed:()=>_deleteClass(c)),
    ));
  }
  Widget _learnerClassCard(Map<String,dynamic> m) {
    final c=m['classes'] is Map?Map<String,dynamic>.from(m['classes'] as Map):<String,dynamic>{};
    final p=c['profiles'] is Map?Map<String,dynamic>.from(c['profiles'] as Map):<String,dynamic>{};
    return Card(child:ListTile(
      title:Text((c['name']??'Class').toString()),
      subtitle:Text('Teacher: ${p['full_name']??'—'} · Code: ${c['code']??''}'),
    ));
  }
  Widget _classroomBody(){
    if(_role=='teacher')return _content([
      const Text('My Classes',style:TextStyle(fontSize:24,fontWeight:FontWeight.bold)),
      TextField(controller:className,decoration:const InputDecoration(labelText:'New class name',hintText:'e.g. Intermediate B1 — Monday Group')),
      FilledButton(onPressed:busy?null:_createClass,child:const Text('Create class')),
      if(classes.isEmpty)const Text('No classes yet. Create a class to generate a shareable code.'),
      ...classes.map((c)=>_teacherClassCard(c))
    ]);
    return _content([
      const Text('Join a Class',style:TextStyle(fontSize:24,fontWeight:FontWeight.bold)),
      TextField(controller:classCode,textCapitalization:TextCapitalization.characters,decoration:const InputDecoration(labelText:'Class code',hintText:'AB12CD')),
      FilledButton(onPressed:busy?null:_joinClass,child:const Text('Join class')),
      const Text('My Classes',style:TextStyle(fontSize:18,fontWeight:FontWeight.bold)),
      if(classes.isEmpty)const Text('You have not joined a class yet.'),
      ...classes.map((m)=>_learnerClassCard(m)),
      const Text('Assignments',style:TextStyle(fontSize:18,fontWeight:FontWeight.bold)),
      if(assignments.isEmpty)const Text('No assignments yet.'),
      ...assignments.map((a)=>Card(child:ListTile(
        title:Text('${a['skill']} · ${a['level']}'),
        subtitle:Text('${a['message']??'No message'} · ${a['status']}'),
        trailing:a['status']=='pending'?FilledButton(onPressed:()=>_openAssignment(a),child:const Text('Start')):const Icon(Icons.check_circle_outline),
      )))
    ]);
  }
  Widget _classDetails()=>_content([
    Row(children:[
      IconButton(onPressed:()=>setState(()=>page='Classroom'),icon:const Icon(Icons.arrow_back)),
      Expanded(child:Text(selectedClass?['name']?.toString()??'Class',style:const TextStyle(fontSize:23,fontWeight:FontWeight.bold))),
      TextButton(onPressed:()=>showDialog(context:context,builder:(_)=>AlertDialog(title:const Text('Class code'),content:SelectableText(selectedClass?['code']?.toString()??''),actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('Close'))])),child:const Text('Show code'))
    ]),
    Text('${members.length} enrolled learners · ${_classAssignments.length} assignments'),
    if(_classScores.isNotEmpty)Text('Class average: ${(_classScores.map((e)=>(e['score'] as num).toDouble()).reduce((a,b)=>a+b)/_classScores.length).toStringAsFixed(1)}%'),
    if(members.isEmpty)const Text('No students have joined this class yet.'),
    ...members.map((m)=>_memberCard(m))
  ]);
  Widget _memberCard(Map<String,dynamic> m) {
    final id=m['student_id'];
    final found=_classProfiles.where((x)=>x['id']==id);
    final p=found.isEmpty?<String,dynamic>{}:found.first;
    final own=_classScores.where((x)=>x['user_id']==id).toList();
    final avg=own.isEmpty?'—':(own.map((e)=>(e['score'] as num).toDouble()).reduce((a,b)=>a+b)/own.length).toStringAsFixed(1);
    final current=p['level']??(own.isNotEmpty?own.first['cefr_level']:'—');
    final bySkill=<String,List<double>>{};
    for(final row in own){bySkill.putIfAbsent((row['skill']??'Other').toString(),()=>[]).add((row['score'] as num).toDouble());}
    final history=_classAssignments.where((a)=>a['student_id']==id).toList();
    return Card(child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Row(children:[Expanded(child:Text((p['full_name']??p['email']??'Learner').toString(),style:const TextStyle(fontWeight:FontWeight.bold))),Text('CEFR $current')]),
      Text('${own.length} assessments · average $avg'),
      ...bySkill.entries.map((e){final mean=e.value.reduce((a,b)=>a+b)/e.value.length;return Padding(padding:const EdgeInsets.only(top:5),child:Row(children:[SizedBox(width:92,child:Text(e.key)),Expanded(child:LinearProgressIndicator(value:mean/100,color:const Color(0xFFE87500))),const SizedBox(width:8),Text(mean.toStringAsFixed(0))]));}),
      if(history.isNotEmpty)Padding(padding:const EdgeInsets.only(top:8),child:Text('Assignments: ${history.map((a)=>'${a['skill']} ${a['level']} · ${a['status']}').join(' | ')}')),
      Align(alignment:Alignment.centerRight,child:TextButton.icon(onPressed:()=>_assign(p.isEmpty?{'id':id}:p),icon:const Icon(Icons.assignment_add),label:const Text('Assign assessment')))
    ])));
  }
  Widget _settingsBody()=>_content([
    const Text('Account Settings',style:TextStyle(fontSize:24,fontWeight:FontWeight.bold)),
    Text('Email: ${api.user?.email??''}'),
    Text('Role: $_role (fixed at registration)'),
    TextField(controller:profileName,decoration:const InputDecoration(labelText:'Full name')),
    if(_role=='learner')DropdownButtonFormField<String>(
      initialValue:(profile?['level'] as String?)??'B1',
      decoration:const InputDecoration(labelText:'CEFR level'),
      items:levels.map((e)=>DropdownMenuItem(value:e,child:Text(e))).toList(),
      onChanged:(v)=>setState(()=>profile?['level']=v??'B1'),
    ),
    TextField(controller:goal,decoration:const InputDecoration(labelText:'Learning goal')),
    FilledButton(onPressed:busy?null:_saveProfile,child:const Text('Save settings')),
    OutlinedButton(onPressed:()=>api.client.auth.resetPasswordForEmail(api.user!.email!),child:const Text('Send password reset email'))
  ]);
  Widget _content(List<Widget> c)=>SingleChildScrollView(padding:const EdgeInsets.all(18),child:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:940),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[for(final w in c)Padding(padding:const EdgeInsets.only(bottom:14),child:w)]))));
  Widget _stat(String label,String value)=>SizedBox(width:145,child:Card(child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(label,style:const TextStyle(fontSize:13)),Text(value,style:const TextStyle(fontSize:23,fontWeight:FontWeight.bold,color:Color(0xFFE87500)))]))));
}
