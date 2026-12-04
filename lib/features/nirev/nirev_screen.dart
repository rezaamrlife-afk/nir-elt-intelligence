import 'dart:convert';
import 'package:flutter/material.dart';
import '../../services/nirev_service.dart';
import '../shell/shell_scaffold.dart';

class NirevScreen extends StatefulWidget {
  const NirevScreen({super.key});
  @override State<NirevScreen> createState()=>_NirevScreenState();
}
class _NirevScreenState extends State<NirevScreen> {
  final api=NirevService.instance;
  final email=TextEditingController(),password=TextEditingController(),name=TextEditingController(),answer=TextEditingController();
  bool signup=false,busy=false;
  String role='learner',skill='grammar',type='practice',level='B1',status='',page='Dashboard';
  List<Map<String,dynamic>> assessments=[],scores=[],questions=[];
  int index=0; String? assessmentId;
  final Map<int,String> answers={};
  @override void initState(){super.initState();_load();}
  @override void dispose(){email.dispose();password.dispose();name.dispose();answer.dispose();super.dispose();}
  Future<void> _load() async {
    try{await api.initialize();if(api.user!=null){final a=await api.rows('assessments'),s=await api.rows('scores');if(mounted)setState(() { assessments=a; scores=s; });}}
    catch(e){if(mounted)setState(()=>status=e.toString());}
  }
  Future<void> _auth() async {
    setState(() { busy=true; status=''; });
    try{if(signup){await api.signUp(email.text,password.text,name.text,role);}else{await api.signIn(email.text,password.text);}await _load();}
    catch(e){if(mounted)setState(()=>status=e.toString());}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> _start() async {
    setState(() { busy=true; status=''; questions=[]; });
    try{
      final raw=await api.ask('You are NIREV CEFR assessment designer. Return only JSON: {"questions":[{"question":"...","options":["..."],"rubric":"..."}]}.',
        'Create five '+skill+' questions at CEFR '+level+' for a '+type+' assessment. Use multiple choice where appropriate. Return valid JSON only.');
      final m=RegExp(r'\{[\s\S]*\}').firstMatch(raw);if(m==null)throw Exception('Question response invalid');
      final q=jsonDecode(m.group(0)!)['questions'];if(q is! List||q.isEmpty)throw Exception('No questions generated');
      final u=api.user!;final row=await api.client.from('assessments').insert({'user_id':u.id,'type':type,'skill':skill,'status':'active','started_at':DateTime.now().toUtc().toIso8601String()}).select().single();
      if(mounted)setState(() { questions=q.whereType<Map>().map((e)=>Map<String,dynamic>.from(e)).toList(); assessmentId=row['id'].toString(); index=0; answers.clear(); page='Assessment'; });
    }catch(e){if(mounted)setState(()=>status=e.toString());}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> _next() async {
    answers[index]=answer.text.trim();
    if(index<questions.length-1){setState(() { index++; answer.text=answers[index]??''; });return;}
    setState(() { busy=true; status='Scoring…'; });
    try{
      final payload=questions.asMap().entries.map((e)=>{'question':e.value['question'],'answer':answers[e.key]??'','rubric':e.value['rubric']}).toList();
      final raw=await api.ask('You are NIREV scorer. Return JSON only: {"total_score":0,"cefr_level":"A1|A2|B1|B2|C1|C2","feedback":"...","breakdown":{}}. Score 0-100. Results are indicative, not official.',
        'Skill '+skill+', target '+level+'. Responses: '+jsonEncode(payload));
      final m=RegExp(r'\{[\s\S]*\}').firstMatch(raw);if(m==null)throw Exception('Invalid scoring response');
      final d=Map<String,dynamic>.from(jsonDecode(m.group(0)!));final u=api.user!;
      await api.client.from('assessments').update({'status':'completed','completed_at':DateTime.now().toUtc().toIso8601String()}).eq('id',assessmentId!);
      await api.client.from('scores').insert({'user_id':u.id,'assessment_id':assessmentId,'skill':skill,'score':d['total_score']??0,'cefr_level':d['cefr_level']??level,'details':d});
      await _load();if(mounted)setState(() { questions=[]; page='Reports'; status='Indicative result — not an official certification.'; });
      if(mounted)showDialog(context:context,builder:(_)=>AlertDialog(title:const Text('NIREV result'),content:Text('Score: '+(d['total_score']??'—').toString()+'/100\nCEFR: '+(d['cefr_level']??level).toString()+'\n\n'+(d['feedback']??'').toString()),actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('Close'))]));
    }catch(e){if(mounted)setState(()=>status=e.toString());}
    finally{if(mounted)setState(()=>busy=false);}
  }
  @override Widget build(BuildContext context)=>ShellScaffold(title:'NIREV · Evaluation & Validation',body:api.user==null?_authView():_workspace());
  Widget _authView()=>Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:440),child:SingleChildScrollView(padding:const EdgeInsets.all(20),child:Card(child:Padding(padding:const EdgeInsets.all(22),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    const Icon(Icons.assessment_outlined,size:44,color:Color(0xFFE87500)),const Text('NIREV AI',textAlign:TextAlign.center,style:TextStyle(fontSize:26,fontWeight:FontWeight.bold)),
    if(signup)TextField(controller:name,decoration:const InputDecoration(labelText:'Full name')),
    TextField(controller:email,decoration:const InputDecoration(labelText:'Email')),TextField(controller:password,obscureText:true,decoration:const InputDecoration(labelText:'Password')),
    if(signup)DropdownButtonFormField<String>(value:role,items:const [DropdownMenuItem(value:'learner',child:Text('Learner')),DropdownMenuItem(value:'teacher',child:Text('Teacher'))],onChanged:(v)=>setState(()=>role=v??'learner')),
    FilledButton(onPressed:busy?null:_auth,child:Text(signup?'Create account':'Sign in')),
    TextButton(onPressed:()=>setState(()=>signup=!signup),child:Text(signup?'Sign in':'Create account')),
    if(status.isNotEmpty)Text(status,style:const TextStyle(color:Colors.red)),
    const Text('NIREV identity and records remain separate from other NIR modules.')
  ]))))));
  Widget _workspace(){
    const pages=['Dashboard','Assessment','Analytics','Progress','Reports','Classroom','Settings'];
    return Column(children:[
      SizedBox(height:54,child:ListView(scrollDirection:Axis.horizontal,children:[for(final p in pages)Padding(padding:const EdgeInsets.all(4),child:ChoiceChip(label:Text(p),selected:page==p,onSelected:(_)=>setState(()=>page=p))),TextButton(onPressed:()async{await api.signOut();if(mounted)setState(()=>{});},child:const Text('Sign out'))])),
      if(status.isNotEmpty)Padding(padding:const EdgeInsets.all(8),child:Text(status,style:const TextStyle(color:Colors.orange))),
      Expanded(child:_body())
    ]);
  }
  Widget _body(){
    if(page=='Assessment'){
      if(questions.isNotEmpty){final q=questions[index];final opts=q['options'] is List?(q['options'] as List).map((e)=>e.toString()).toList():<String>[];
        return _content([Text('Question '+(index+1).toString()+' / '+questions.length.toString()),LinearProgressIndicator(value:(index+1)/questions.length),Text(q['question']?.toString()??'',style:const TextStyle(fontSize:20,fontWeight:FontWeight.bold)),
          if(opts.isNotEmpty)...opts.map((o)=>RadioListTile<String>(value:o,groupValue:answer.text,title:Text(o),onChanged:(v)=>setState(()=>answer.text=v??''))),
          if(opts.isEmpty)TextField(controller:answer,minLines:3,maxLines:8,decoration:const InputDecoration(labelText:'Your answer',border:OutlineInputBorder())),
          FilledButton(onPressed:busy?null:_next,child:Text(index==questions.length-1?'Submit assessment':'Next question'))]);
      }
      return _content([const Text('New assessment',style:TextStyle(fontSize:24,fontWeight:FontWeight.bold)),
        DropdownButtonFormField<String>(value:type,decoration:const InputDecoration(labelText:'Type'),items:const [DropdownMenuItem(value:'practice',child:Text('Practice')),DropdownMenuItem(value:'placement',child:Text('Placement')),DropdownMenuItem(value:'mock',child:Text('Mock'))],onChanged:(v)=>setState(()=>type=v??'practice')),
        DropdownButtonFormField<String>(value:skill,decoration:const InputDecoration(labelText:'Skill'),items:const [DropdownMenuItem(value:'grammar',child:Text('Grammar')),DropdownMenuItem(value:'vocabulary',child:Text('Vocabulary')),DropdownMenuItem(value:'writing',child:Text('Writing')),DropdownMenuItem(value:'reading',child:Text('Reading'))],onChanged:(v)=>setState(()=>skill=v??'grammar')),
        DropdownButtonFormField<String>(value:level,decoration:const InputDecoration(labelText:'CEFR level'),items:const ['A1','A2','B1','B2','C1','C2'].map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),onChanged:(v)=>setState(()=>level=v??'B1')),
        FilledButton(onPressed:busy?null:_start,child:Text(busy?'Generating…':'Generate assessment'))]);
    }
    if(page=='Classroom')return _content([const Text('Classroom',style:TextStyle(fontSize:24,fontWeight:FontWeight.bold)),const Text('The original NIREV classroom includes teacher classes, learner membership and assignments. This native classroom view still needs full feature parity.')]);
    if(page=='Settings')return _content([const Text('Settings',style:TextStyle(fontSize:24,fontWeight:FontWeight.bold)),Text('Email: '+(api.user?.email??'')),Text('Role: '+(api.user?.userMetadata?['role']?.toString()??'learner'))]);
    if(page=='Analytics'||page=='Progress'||page=='Reports')return _content([Text(page,style:const TextStyle(fontSize:24,fontWeight:FontWeight.bold)),if(scores.isEmpty)const Text('Your assessment records will appear here.'),...scores.map((s)=>ListTile(title:Text((s['skill']??'Assessment').toString()),subtitle:Text('CEFR '+(s['cefr_level']??'—').toString()),trailing:Text((s['score']??'—').toString()+' / 100')))]);
    final avg=scores.isEmpty?0.0:scores.map((e)=>(e['score'] as num?)?.toDouble()??0).reduce((a,b)=>a+b)/scores.length;
    return _content([const Text('NIREV Dashboard',style:TextStyle(fontSize:24,fontWeight:FontWeight.bold)),
      Wrap(spacing:12,children:[_stat('Assessments',assessments.length.toString()),_stat('Scores',scores.length.toString()),_stat('Average',avg.toStringAsFixed(1))]),
      const Text('CEFR-aligned Grammar, Vocabulary, Writing and Reading assessment with AI-assisted scoring and progress records.'),
      FilledButton(onPressed:()=>setState(()=>page='Assessment'),child:const Text('Start assessment'))]);
  }
  Widget _content(List<Widget> c)=>SingleChildScrollView(padding:const EdgeInsets.all(18),child:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:900),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[for(final w in c)Padding(padding:const EdgeInsets.only(bottom:14),child:w)]))));
  Widget _stat(String label,String value)=>SizedBox(width:130,child:Card(child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(label),Text(value,style:const TextStyle(fontSize:24,fontWeight:FontWeight.bold,color:Color(0xFFE87500)))]))));
}