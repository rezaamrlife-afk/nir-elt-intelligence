import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../services/nirev_service.dart';
import '../shell/shell_scaffold.dart';

class NirevScreen extends StatefulWidget {
  const NirevScreen({super.key});
  @override State<NirevScreen> createState()=>_NirevScreenState();
}
class _NirevScreenState extends State<NirevScreen> {
  final api=NirevService.instance;
  final email=TextEditingController(),password=TextEditingController(),name=TextEditingController();
  final newPassword=TextEditingController(),confirmPassword=TextEditingController();
  late final StreamSubscription<AuthState> _authSubscription;
  final answer=TextEditingController(),className=TextEditingController(),classCode=TextEditingController();
  final profileName=TextEditingController(),goal=TextEditingController();
  bool signup=false,busy=false,statusIsError=true,resettingPassword=false,focusMode=false,busyFeedback=false,darkTheme=false;
  int accentValue=0xFFE87500;
  Map<String,dynamic>? aiFeedback;
  String role='learner',skill='grammar',type='practice',level='B1',status='',page='Dashboard';
  List<Map<String,dynamic>> assessments=[],scores=[],questions=[],classes=[],assignments=[],members=[];
  Map<String,dynamic>? profile,selectedClass,latestResult;
  int index=0; String? assessmentId,assignmentId;
  final Map<int,String> answers={};
  final Stopwatch questionClock=Stopwatch();
  static const levels=['A1','A2','B1','B2','C1','C2'];
  @override void initState(){
    super.initState();
    // Keep the email blank so either registered NIREV account can sign in.
    _authSubscription=api.client.auth.onAuthStateChange.listen((state){
      if(state.event==AuthChangeEvent.passwordRecovery&&mounted){
        setState((){
          resettingPassword=true;
          busy=false;
          status='Choose a new password for your NIREV account.';
          statusIsError=false;
        });
      }
    });
    _loadAppearance();
    _load();
  }
  @override void dispose(){
    _authSubscription.cancel();
    email.dispose();password.dispose();name.dispose();newPassword.dispose();confirmPassword.dispose();
    answer.dispose();className.dispose();classCode.dispose();profileName.dispose();goal.dispose();
    super.dispose();
  }
  String get _role=>(profile?['role']??api.user?.userMetadata?['role']??'learner').toString();
  Future<void> _load() async {
    try {
      await api.initialize();
      if(mounted&&api.passwordRecoveryPending){
        setState(()=>resettingPassword=true);
      }
      if(api.user==null){if(mounted)setState((){});return;}
      final u=api.user!;
      final p=await api.client.from('profiles').select('*').eq('id',u.id).maybeSingle();
      final a=await api.client.from('assessments').select('*').eq('user_id',u.id).order('created_at',ascending:false).limit(100);
      final s=await api.client.from('scores').select('*').eq('user_id',u.id).order('created_at',ascending:false).limit(100);
      final currentRole=(p?['role']??u.userMetadata?['role']??'learner').toString();
      final asg=await api.client.from('assignments').select('*').eq(currentRole=='teacher'?'teacher_id':'student_id',u.id).order('created_at',ascending:false).limit(100);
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
  String _authError(Object error) {
    if(error is AuthException){
      final message=error.message.trim();
      final lower=message.toLowerCase();
      if(lower.contains('redirect')&&lower.contains('not allowed')){
        return 'Password reset redirect is not allowed yet. Add the NIR Intelligence production URL to Supabase Auth → URL Configuration → Redirect URLs, then request a new reset link.';
      }
      if(lower.contains('invalid login credentials'))return 'Email or password is incorrect.';
      if(message.toLowerCase().contains('email not confirmed'))return 'Please confirm your email address before signing in.';
      if(message.toLowerCase().contains('user already registered'))return 'This email is already registered. Please sign in instead.';
      if(message.toLowerCase().contains('password'))return message;
      return message;
    }
    return error.toString().replaceFirst('Exception: ', '');
  }
  Future<void> _auth() async {
    if(!_validEmail){setState(() { status='Please enter a valid email address.'; statusIsError=true; });return;}
    if(password.text.isEmpty){setState(() { status='Please enter your password.'; statusIsError=true; });return;}
    if(signup&&password.text.length<8){setState(() { status='Password must contain at least 8 characters for a new account.'; statusIsError=true; });return;}
    if(signup&&name.text.trim().isEmpty){setState(() { status='Please enter your full name.'; statusIsError=true; });return;}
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
    if(!_validEmail){
      setState(()=>status='Enter a valid account email first, then choose Forgot password.');
      statusIsError=true;
      return;
    }
    setState(()=>busy=true);
    try{
      await api.sendPasswordReset(email.text);
      if(mounted)setState((){
        status='If an account exists for this email, a password reset link has been sent. Open it in this browser, then return to NIREV to choose a new password.';
        statusIsError=false;
      });
    }catch(e){
      if(mounted)setState((){
        status=_authError(e);
        statusIsError=true;
      });
    }finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> _sendResetForCurrentUser() async {
    final currentEmail=api.user?.email;
    if(currentEmail==null||currentEmail.trim().isEmpty){
      setState((){
        status='No email address is available for this NIREV session. Sign in again and retry.';
        statusIsError=true;
      });
      return;
    }
    email.text=currentEmail;
    await _forgotPassword();
  }
  Future<void> _saveNewPassword() async {
    if(newPassword.text.length<8){
      setState((){
        status='Your new password must contain at least 8 characters.';
        statusIsError=true;
      });
      return;
    }
    if(newPassword.text!=confirmPassword.text){
      setState((){
        status='The password confirmation does not match.';
        statusIsError=true;
      });
      return;
    }
    setState(()=>busy=true);
    try{
      await api.updatePassword(newPassword.text);
      newPassword.clear();
      confirmPassword.clear();
      if(mounted)setState((){
        resettingPassword=false;
        status='Your NIREV password has been updated successfully.';
        statusIsError=false;
      });
      await _load();
    }catch(e){
      if(mounted)setState((){
        status=_authError(e);
        statusIsError=true;
      });
    }finally{if(mounted)setState(()=>busy=false);}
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
    setState(() { busy=true;status='';questions=[];answers.clear();index=0;aiFeedback=null; });
    try{
      final count=type=='practice'?5:type=='placement'?8:10;
      final recent=scores.where((s)=>s['skill']==skill).take(5).expand((s)=>(s['details']?['questions'] as List? ?? const [])).map((e)=>e.toString()).toList();
      final prompt='You are an expert CEFR English assessment designer. Generate exactly '+count.toString()+' questions for '+skill+' at CEFR '+level+', assessment type '+type+'. Return ONLY a JSON array. Each object must have question, type, options, answer, difficulty and rubric. For multiple-choice provide four options and the exact correct option text in answer. For short-answer provide a concise expected answer. For essay answer must be null. Avoid repeating: '+recent.join(' | ')+'. Make a balanced progression of difficulty.';
      List<Map<String,dynamic>> qs;
      try{
        final raw=await api.ask('Return valid JSON only.',prompt),parsed=jsonDecode(raw.trim());
        if(parsed is! List||parsed.length<count)throw const FormatException('Incomplete NIREV question set');
        qs=parsed.take(count).map((e)=>Map<String,dynamic>.from(e as Map)).toList();
        for(final q in qs){
          q['text']??=q['question'];q['type']??='short-answer';q['rubric']??='Assess accuracy, range, appropriacy and completeness.';
          if(q['type']=='multiple-choice'&&(q['options'] is! List||q['answer']==null))throw const FormatException('Question answer key missing');
        }
      }catch(_){
        qs=_fallbackQuestions(skill,count);
        if(mounted)setState(()=>status='AI question generation unavailable. NIREV built-in assessment questions are being used.');
      }
      final row=await api.client.from('assessments').insert({'user_id':u.id,'type':type,'skill':skill,'status':'active','started_at':DateTime.now().toUtc().toIso8601String()}).select().single();
      if(mounted)setState(() { questions=qs;assessmentId=row['id'].toString();page='Assessment';answer.clear(); });
      questionClock..reset()..start();
    }catch(e){if(mounted)setState(()=>status='Assessment could not start: $e');}
    finally{if(mounted)setState(()=>busy=false);}
  }
  List<Map<String,dynamic>> _fallbackQuestions(String selectedSkill,int count){
    final banks=<String,List<Map<String,dynamic>>>{
      'grammar':[
        {'text':'Complete: If I ___ the answer, I would tell you.','type':'short-answer','difficulty':3,'answer':'knew','rubric':'Correct second conditional form.'},
        {'text':'Choose the correct sentence.','type':'multiple-choice','difficulty':2,'options':["A) She don't like coffee","B) She doesn't like coffee","C) She not like coffee","D) She isn't likes coffee"],'answer':"B) She doesn't like coffee",'rubric':'Correct third-person singular negative.'},
        {'text':'Correct the error: Yesterday I have seen a great movie.','type':'short-answer','difficulty':3,'answer':'Yesterday I saw a great movie.','rubric':'Correct past simple form.'},
        {'text':'Write a sentence using the present perfect about a recent experience.','type':'essay','difficulty':3,'answer':null,'rubric':'Present perfect form, accuracy and relevance.'},
        {'text':'Choose the correct passive sentence.','type':'multiple-choice','difficulty':4,'options':['A) The book was read by her.','B) She was read the book.','C) The book read by her.','D) The book has read by her.'],'answer':'A) The book was read by her.','rubric':'Correct passive construction.'}
      ],
      'vocabulary':[
        {'text':'Explain the meaning of eloquent and use it in a sentence.','type':'short-answer','difficulty':3,'answer':'Fluent or persuasive in speaking or writing.','rubric':'Meaning and appropriate use.'},
        {'text':'Choose the best synonym for ambitious.','type':'multiple-choice','difficulty':2,'options':['A) Lazy','B) Driven','C) Careless','D) Timid'],'answer':'B) Driven','rubric':'Accurate synonym selection.'},
        {'text':'Complete: The scientist made a _____ discovery that changed the field.','type':'short-answer','difficulty':3,'answer':'groundbreaking','rubric':'Appropriate advanced adjective.'},
        {'text':'Explain the difference between affect and effect with examples.','type':'short-answer','difficulty':4,'answer':'Affect is usually a verb; effect is usually a noun.','rubric':'Distinction and examples.'},
        {'text':'Use however, therefore and moreover in three separate sentences.','type':'essay','difficulty':4,'answer':null,'rubric':'Accurate discourse marker use.'}
      ],
      'writing':[
        {'text':'Write a paragraph about the advantages of learning a second language.','type':'essay','difficulty':3,'answer':null,'rubric':'Task response, coherence, vocabulary and grammar.'},
        {'text':'Describe your ideal study environment in 3–4 sentences.','type':'essay','difficulty':2,'answer':null,'rubric':'Clarity, detail and accurate language.'},
        {'text':'Technology has made our lives better. Give your opinion and two reasons.','type':'essay','difficulty':4,'answer':null,'rubric':'Position, support, cohesion and range.'},
        {'text':'Write a short email to your teacher explaining an absence.','type':'essay','difficulty':3,'answer':null,'rubric':'Register, purpose, organisation and accuracy.'},
        {'text':'Summarise an important benefit of education in your own words.','type':'essay','difficulty':3,'answer':null,'rubric':'Paraphrasing, clarity and grammar.'}
      ],
      'reading':[
        {'text':'In Despite the heavy rain, the match continued, what does despite indicate?','type':'multiple-choice','difficulty':2,'options':['A) Cause','B) Contrast','C) Addition','D) Result'],'answer':'B) Contrast','rubric':'Correct interpretation of a contrast marker.'},
        {'text':'State the main idea: Renewable energy is becoming more important as fossil fuels deplete.','type':'short-answer','difficulty':3,'answer':'Renewable energy is increasingly important as fossil fuels become scarce.','rubric':'Accurate identification of the main idea.'},
        {'text':'True or false: The passive voice is used when the subject performs the action. Explain.','type':'short-answer','difficulty':3,'answer':'False. In passive voice, the subject receives the action.','rubric':'Correct inference and explanation.'},
        {'text':'What can you infer about someone arriving at an interview in a tailored suit with a briefcase?','type':'short-answer','difficulty':4,'answer':'They are prepared and presenting themselves professionally.','rubric':'Reasonable inference supported by details.'},
        {'text':'Identify the tone: The so-called expert clearly had no idea what he was talking about.','type':'short-answer','difficulty':4,'answer':'Sarcastic or critical.','rubric':'Tone identification with justification.'}
      ]
    };
    final bank=banks[selectedSkill]??banks['grammar']!;
    return List.generate(count,(i){final q=Map<String,dynamic>.from(bank[i%bank.length]);q['id']='fallback-'+i.toString();q['skill']=selectedSkill;return q;});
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
        final expected=item['answer']?.toString().trim();
        Map<String,dynamic>? parsed;
        if(item['type']=='multiple-choice'&&expected!=null&&expected.isNotEmpty){
          final correct=response.trim().toLowerCase()==expected.toLowerCase();
          parsed={'score':correct?100:0,'rationale':correct?'Correct answer.':'Expected answer: '+expected,'tags':[correct?'accurate response':'review this concept']};
        }else{
          final scoringPrompt='Assess this English response strictly. Skill: '+skill+'. Level: '+level+'. Question type: '+item['type'].toString()+'. Question: '+item['text'].toString()+'. Expected answer/key: '+(expected??'not applicable')+'. Learner answer: '+response+'. Rubric: '+item['rubric'].toString()+'. Return only JSON with numeric score 0-100, rationale and tags.';
          parsed=await _score(scoringPrompt);if(parsed==null)parsed=await _score(scoringPrompt);
        }
        if(parsed==null)throw Exception('AI scoring failed for question '+(i+1).toString()+'; no incomplete score has been saved.');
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
  Future<void> _loadAppearance() async {
    final p=await SharedPreferences.getInstance();if(!mounted)return;
    setState(() { darkTheme=p.getBool('nirev_module_dark')??false;accentValue=p.getInt('nirev_module_accent')??0xFFE87500; });
  }
  Future<void> _saveAppearance({bool? dark,int? accent}) async {
    final p=await SharedPreferences.getInstance();
    if(dark!=null)await p.setBool('nirev_module_dark',dark);
    if(accent!=null)await p.setInt('nirev_module_accent',accent);
    if(!mounted)return;setState(() { if(dark!=null)darkTheme=dark;if(accent!=null)accentValue=accent; });
  }
  int _computeStreak(){
    final days=scores.map((s)=>DateTime.tryParse((s['created_at']??'').toString())).whereType<DateTime>().map((d)=>DateTime(d.year,d.month,d.day)).toSet();
    var day=DateTime.now();if(!days.contains(day))day=day.subtract(const Duration(days:1));var n=0;
    while(days.contains(day)){n++;day=day.subtract(const Duration(days:1));}return n;
  }
  Map<String,List<double>> _skillScores(){
    final out=<String,List<double>>{};
    for(final row in scores){final v=row['score'];if(v is num)out.putIfAbsent((row['skill']??'general').toString(),()=>[]).add(v.toDouble());}
    return out;
  }
  List<Map<String,dynamic>> _skillGaps(){
    const t={'A1':40.0,'A2':55.0,'B1':70.0,'B2':80.0,'C1':90.0,'C2':100.0};const lv=['A1','A2','B1','B2','C1','C2'];
    return _skillScores().entries.map((e){
      final mean=e.value.reduce((a,b)=>a+b)/e.value.length,idx=lv.indexOf(_cefr(mean))+1;
      final target=idx<lv.length?t[lv[idx]]!:100.0;
      return {'skill':e.key,'average':mean,'gap':max(0.0,target-mean),'priority':target-mean>20?'high':target-mean>10?'medium':'low'};
    }).toList()..sort((a,b)=>(b['gap'] as num).compareTo(a['gap'] as num));
  }
  double _linearSlope(List<double> v){
    if(v.length<2)return 0;final n=v.length.toDouble(),mx=(n-1)/2,my=v.reduce((a,b)=>a+b)/n;var a=0.0,b=0.0;
    for(var i=0;i<v.length;i++){a+=(i-mx)*(v[i]-my);b+=(i-mx)*(i-mx);}return b==0?0:a/b;
  }
  double _regressionR2(List<double> v){
    if(v.length<2)return 0;final m=_linearSlope(v),n=v.length.toDouble(),mx=(n-1)/2,my=v.reduce((a,b)=>a+b)/n,inter=my-m*mx,total=v.fold<double>(0,(a,b)=>a+pow(b-my,2));
    if(total==0)return 0;final residual=v.asMap().entries.fold<double>(0,(a,e)=>a+pow(e.value-(inter+m*e.key),2));return (1-residual/total).clamp(0.0,1.0);
  }
  Future<void> _exportAllPdf() async {
    if(scores.isEmpty)return;final doc=pw.Document();
    doc.addPage(pw.MultiPage(build:(_)=>[
      pw.Header(level:0,child:pw.Text('NIREV AI — Complete Assessment History')),
      pw.Text('Learner: '+(profile?['full_name']??api.user?.email??'Learner').toString()),
      pw.Text('Completed assessments: '+scores.length.toString()),
      ...scores.map((s){
        final d=Map<String,dynamic>.from(s['details'] is Map?s['details']:{}),per=d['perQuestion'] is List?d['perQuestion'] as List:[];
        return pw.Container(margin:const pw.EdgeInsets.only(bottom:14),child:pw.Column(crossAxisAlignment:pw.CrossAxisAlignment.start,children:[
          pw.Text((s['skill']??'Assessment').toString()+' · '+(s['score']??'—').toString()+'/100',style:pw.TextStyle(fontWeight:pw.FontWeight.bold)),
          pw.Text('CEFR '+(s['cefr_level']??'—').toString()+' · IELTS '+(s['band']??d['ieltsBand']??'—').toString()+' · '+(s['created_at']??'').toString()),
          ...per.map((e){final q=Map<String,dynamic>.from(e as Map);return pw.Text('Q: '+(q['question']??'').toString()+' | '+(q['normalised']??'—').toString()+'/100 | '+(q['rationale']??'').toString());})
        ]));
      }),
    ]));await Printing.layoutPdf(onLayout:(_)=>doc.save());
  }
  Future<void> _generateAiFeedback() async {
    if(scores.isEmpty)return;setState(()=>busyFeedback=true);
    try{
      final score=scores.first,d=Map<String,dynamic>.from(score['details'] is Map?score['details']:{}),per=d['perQuestion'] is List?d['perQuestion'] as List:[];
      final evidence=per.asMap().entries.map((e){final q=Map<String,dynamic>.from(e.value as Map);return 'Q'+(e.key+1).toString()+': '+(q['normalised']??0).toString()+'/100 — '+(q['rationale']??'').toString();}).join('\n');
      final prompt='Give personalised English-teacher feedback. Skill: '+(score['skill']??'').toString()+'; score: '+(score['score']??0).toString()+'/100; CEFR: '+(score['cefr_level']??'—').toString()+'. Evidence:\n'+evidence+'\nReturn ONLY JSON with strengths, weaknesses, tips, summary, cefrComment and nextSteps. Use arrays for strengths, weaknesses, tips and nextSteps. Be specific and actionable.';
      final raw=await api.ask('You are an expert English language teacher. Return valid JSON only.',prompt);
      final parsed=jsonDecode(raw.trim());
      if(parsed is! Map)throw const FormatException('Invalid feedback response');
      if(mounted)setState(()=>aiFeedback=Map<String,dynamic>.from(parsed));
    }catch(e){if(mounted)setState(()=>status='AI feedback could not be generated: '+e.toString());}
    finally{if(mounted)setState(()=>busyFeedback=false);}
  }
  @override Widget build(BuildContext context){
    final base=Theme.of(context),brightness=darkTheme?Brightness.dark:Brightness.light;
    final scheme=ColorScheme.fromSeed(seedColor:Color(accentValue),brightness:brightness);
    return Theme(data:base.copyWith(colorScheme:scheme,brightness:brightness,scaffoldBackgroundColor:darkTheme?const Color(0xFF111111):null),child:ShellScaffold(title:'NIREV · Evaluation & Validation',body:resettingPassword?_passwordRecoveryView():api.user==null?_authView():_workspace()));
  }
  Widget _passwordRecoveryView()=>Center(
    child:ConstrainedBox(
      constraints:const BoxConstraints(maxWidth:460),
      child:SingleChildScrollView(
        padding:const EdgeInsets.all(20),
        child:Card(
          child:Padding(
            padding:const EdgeInsets.all(22),
            child:Column(
              crossAxisAlignment:CrossAxisAlignment.stretch,
              children:[
                const Icon(Icons.lock_reset_outlined,size:46,color:Color(0xFFE87500)),
                const Text('Set a new NIREV password',textAlign:TextAlign.center,style:TextStyle(fontSize:23,fontWeight:FontWeight.bold)),
                const SizedBox(height:12),
                Text('Account: ${api.client.auth.currentUser?.email??email.text.trim()}',textAlign:TextAlign.center),
                const SizedBox(height:18),
                TextField(controller:newPassword,obscureText:true,autocorrect:false,enableSuggestions:false,decoration:const InputDecoration(labelText:'New password')),
                TextField(controller:confirmPassword,obscureText:true,autocorrect:false,enableSuggestions:false,decoration:const InputDecoration(labelText:'Confirm new password')),
                const SizedBox(height:12),
                FilledButton(onPressed:busy?null:_saveNewPassword,child:Text(busy?'Please wait…':'Save new password')),
                if(status.isNotEmpty)Padding(padding:const EdgeInsets.only(top:12),child:Text(status,style:TextStyle(color:statusIsError?Colors.red:Colors.green))),
                const Text('Use at least 8 characters. Your existing NIREV learning records remain unchanged.'),
              ],
            ),
          ),
        ),
      ),
    ),
  );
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
    const pages=['Dashboard','Assessment','Analytics','Progress','Reports','Classroom','Settings'];
    final completed=_role=='teacher'?assignments.where((a)=>a['status']=='completed').length:0;
    if(focusMode)return Column(children:[
      Padding(padding:const EdgeInsets.symmetric(horizontal:12,vertical:6),child:Row(children:[const Icon(Icons.center_focus_strong,color:Color(0xFFE87500)),const SizedBox(width:8),const Expanded(child:Text('Assessment Focus Mode',style:TextStyle(fontWeight:FontWeight.w600))),TextButton.icon(onPressed:()=>setState(()=>focusMode=false),icon:const Icon(Icons.close),label:const Text('Exit focus'))])),
      Expanded(child:_body())
    ]);
    return Column(children:[
      SizedBox(height:52,child:ListView(scrollDirection:Axis.horizontal,padding:const EdgeInsets.symmetric(horizontal:8),children:[
        for(final p in pages)Padding(padding:const EdgeInsets.all(4),child:ChoiceChip(label:Text(p=='Classroom'&&completed>0?'Classroom · '+completed.toString():p),selected:page==p||page=='Class Details'&&p=='Classroom',onSelected:(_)=>setState(()=>{page=p,status='',focusMode=false}))),
        if(page=='Assessment')TextButton.icon(onPressed:()=>setState(()=>focusMode=true),icon:const Icon(Icons.center_focus_strong),label:const Text('Focus mode')),
        TextButton.icon(onPressed:()async{await api.signOut();if(mounted)setState(()=>{profile=null,status='',page='Dashboard',focusMode=false});},icon:const Icon(Icons.logout),label:const Text('Sign out'))
      ])),
      if(status.isNotEmpty)Padding(padding:const EdgeInsets.symmetric(horizontal:14,vertical:5),child:Text(status,style:TextStyle(color:statusIsError?Colors.red:const Color(0xFFE87500)))),
      Expanded(child:_body())
    ]);
  }
  Widget _body(){
    if(page=='Assessment')return _assessmentBody();
    if(page=='Classroom')return _classroomBody();
    if(page=='Class Details')return _classDetails();
    if(page=='Settings')return _settingsBody();
    if(page=='Analytics'||page=='Progress'||page=='Reports')return _recordsBody();
    final vals=scores.map((e)=>(e['score'] as num?)?.toDouble()??0).toList();
    final avg=vals.isEmpty?0.0:vals.reduce((a,b)=>a+b)/vals.length,best=vals.isEmpty?0.0:vals.reduce(max);
    final pending=assignments.where((a)=>a['status']=='pending').toList(),completed=assignments.where((a)=>a['status']=='completed').length;
    final ordered=scores.reversed.map((e)=>(e['score'] as num?)?.toDouble()??0).toList(),trend=ordered.length<2?0.0:ordered.last-ordered.first,gaps=_skillGaps();
    return _content([
      Text('Welcome, '+(profile?['full_name']??api.user?.email?.split('@').first??'Learner').toString(),style:const TextStyle(fontSize:25,fontWeight:FontWeight.bold)),
      const Text('NIREV AI · Language assessment, evaluation and validation'),
      Wrap(spacing:10,runSpacing:10,children:[_stat('Assessments',assessments.length.toString()),_stat('Completed',scores.length.toString()),_stat('Average',avg.toStringAsFixed(1)),_stat('Best',best.toStringAsFixed(1)),_stat('Learning streak',_computeStreak().toString()+' days'),_stat('Current CEFR',scores.isEmpty?'—':_cefr(avg))]),
      Wrap(spacing:8,runSpacing:8,children:[
        FilledButton.icon(onPressed:()=>setState(()=>page='Assessment'),icon:const Icon(Icons.add_task),label:const Text('Start assessment')),
        OutlinedButton.icon(onPressed:()=>setState(()=>page='Analytics'),icon:const Icon(Icons.analytics_outlined),label:const Text('Analytics')),
        OutlinedButton.icon(onPressed:()=>setState(()=>page='Progress'),icon:const Icon(Icons.trending_up),label:const Text('Progress')),
        OutlinedButton.icon(onPressed:()=>setState(()=>page='Reports'),icon:const Icon(Icons.picture_as_pdf_outlined),label:const Text('Reports')),
        OutlinedButton.icon(onPressed:()=>setState(()=>page='Classroom'),icon:const Icon(Icons.groups_outlined),label:const Text('Classroom')),
      ]),
      if(pending.isNotEmpty)...[Text('Pending assignments ('+pending.length.toString()+')',style:const TextStyle(fontSize:19,fontWeight:FontWeight.bold)),...pending.take(4).map((a)=>Card(child:ListTile(leading:const Icon(Icons.assignment_outlined),title:Text((a['skill']??'Assessment').toString()+' · '+(a['level']??'B1').toString()),subtitle:Text((a['message']??'Assigned by your teacher').toString()),trailing:TextButton(onPressed:()=>_openAssignment(a),child:const Text('Start')))))],
      if(_role=='teacher'&&completed>0)Card(child:ListTile(leading:const Icon(Icons.notifications_active_outlined),title:Text(completed.toString()+' completed assignment(s) need review'),subtitle:const Text('Learner submissions are available in Classroom.'),onTap:()=>setState(()=>page='Classroom'))),
      const Text('Intelligence insights',style:TextStyle(fontSize:19,fontWeight:FontWeight.bold)),
      if(scores.isEmpty)const Text('Complete your first assessment to unlock performance insights and CEFR predictions.'),
      if(scores.isNotEmpty)Card(child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('Performance trajectory: '+(trend>5?'Improving':trend< -5?'Declining':'Stable'),style:const TextStyle(fontWeight:FontWeight.bold)),Text(trend>5?'Your recent scores show positive progress.':trend< -5?'Review recent feedback and increase practice consistency.':'Your performance is stable. Regular practice can help move to the next level.'),if(gaps.isNotEmpty)Text('Priority skill: '+gaps.first['skill'].toString()+' · average '+(gaps.first['average'] as num).toStringAsFixed(1)+' · gap '+(gaps.first['gap'] as num).toStringAsFixed(1)+' points')]))),
      const Text('Recent activity',style:TextStyle(fontSize:19,fontWeight:FontWeight.bold)),
      if(scores.isEmpty)const Text('No completed assessments yet.') else ...scores.take(5).map(_scoreTile),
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
    final chronological=scores.reversed.toList(),values=chronological.map((e)=>(e['score'] as num?)?.toDouble()??0).toList();
    final raw=scores.map((e)=>(e['score'] as num?)?.toDouble()??0).toList();
    final avg=raw.isEmpty?0.0:raw.reduce((a,b)=>a+b)/raw.length,best=raw.isEmpty?0.0:raw.reduce(max);
    final std=raw.length<2?0.0:sqrt(raw.map((v)=>pow(v-avg,2)).reduce((a,b)=>a+b)/raw.length),consistency=max(0,100-std).round();
    final first=values.take(values.length~/2).toList(),second=values.skip(values.length~/2).toList();
    final delta=first.isEmpty||second.isEmpty?0.0:second.reduce((a,b)=>a+b)/second.length-first.reduce((a,b)=>a+b)/first.length;
    final trajectory=values.length<2?'plateauing':delta>5?'improving':delta< -5?'declining':'plateauing';
    final current=_cefr(avg);const targets={'A1':40.0,'A2':55.0,'B1':70.0,'B2':80.0,'C1':90.0,'C2':100.0};const order=['A1','A2','B1','B2','C1','C2'];
    final ni=order.indexOf(current)+1,next=ni<order.length?order[ni]:null,target=next==null?100.0:targets[next]!;
    final slope=_linearSlope(values),r2=_regressionR2(values),frequency=trajectory=='declining'?5:trajectory=='plateauing'?4:avg<60?4:3;
    final days=slope>0&&target>avg?max(1,(((target-avg)/slope)/frequency*7).ceil()):null;
    final confidence=values.length<3?20:values.length<10?min(69,(20+(values.length-3)*8+r2*20).round()):min(100,(70+r2*30).round());
    final gaps=_skillGaps(),bySkill=_skillScores();
    if(page=='Reports')return _content([
      const Text('Assessment Reports',style:TextStyle(fontSize:24,fontWeight:FontWeight.bold)),
      Row(children:[Expanded(child:Text(scores.length.toString()+' completed assessment reports')),OutlinedButton.icon(onPressed:scores.isEmpty?null:_exportAllPdf,icon:const Icon(Icons.picture_as_pdf),label:const Text('Export all'))]),
      if(scores.isEmpty)const Text('No reports yet.'),
      ...scores.map((s)=>Card(child:ExpansionTile(
        leading:CircleAvatar(backgroundColor:const Color(0x22E87500),child:Text(((s['score'] as num?)?.round()??0).toString())),
        title:Text((s['skill']??'Assessment').toString()+' · '+(s['score']??'—').toString()+'/100'),
        subtitle:Text('CEFR '+(s['cefr_level']??'—').toString()+' · IELTS '+(s['band']??s['details']?['ieltsBand']??'—').toString()+' · '+(s['created_at']??'').toString()),
        children:[
          ...(s['details']?['perQuestion'] as List? ?? const []).map((e){final q=Map<String,dynamic>.from(e as Map);return ListTile(title:Text(q['question']?.toString()??'Question'),subtitle:Text((q['answer']??'').toString()+'\n'+(q['rationale']??'').toString()),trailing:Text((q['normalised']??'—').toString()+'/100'));}),
          Align(alignment:Alignment.centerRight,child:TextButton.icon(onPressed:()=>_exportPdf(s),icon:const Icon(Icons.picture_as_pdf),label:const Text('Export PDF'))),
        ],
      ))),
    ]);
    if(page=='Progress')return _content([
      const Text('Progress & CEFR Prediction',style:TextStyle(fontSize:24,fontWeight:FontWeight.bold)),
      Wrap(spacing:10,runSpacing:10,children:[_stat('Current CEFR',current),_stat('Next level',next??'C2'),_stat('Confidence','$confidence%'),_stat('Streak',_computeStreak().toString()+' days')]),
      Card(child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text('Trajectory: '+trajectory,style:const TextStyle(fontSize:18,fontWeight:FontWeight.bold)),
        Text(next==null?'You have reached the highest CEFR level.':'Next milestone: '+next+' · target '+target.toStringAsFixed(0)),
        Text(days==null?'A reliable date estimate is not available yet.':'Estimated time to next level: about '+days.toString()+' days at '+frequency.toString()+' sessions per week.'),
        Text('Prediction confidence: '+confidence.toString()+'% · regression fit '+(r2*100).round().toString()+'%.'),
        if(values.isNotEmpty)SizedBox(height:140,child:CustomPaint(painter:_NirevLineChartPainter(values,Color(accentValue)),size:Size.infinite)),
      ]))),
      const Text('CEFR milestones',style:TextStyle(fontSize:18,fontWeight:FontWeight.bold)),
      ...order.map((l){final reached=avg>=targets[l]!,progress=(avg/targets[l]!).clamp(0.0,1.0);return Card(child:Padding(padding:const EdgeInsets.all(12),child:Column(children:[
        Row(children:[Icon(reached?Icons.check_circle:Icons.radio_button_unchecked,color:reached?Color(accentValue):null),const SizedBox(width:8),Expanded(child:Text(l+' · target '+targets[l]!.toStringAsFixed(0))),Text(reached?'Reached':(progress*100).round().toString()+'%')]),
        LinearProgressIndicator(value:progress,color:Color(accentValue)),
      ])));}),
      const Text('Recommended focus skills',style:TextStyle(fontSize:18,fontWeight:FontWeight.bold)),
      if(gaps.isEmpty)const Text('Complete more assessments to identify skill gaps.'),
      ...gaps.take(2).map((g)=>Card(child:ListTile(title:Text(g['skill'].toString()+' · '+g['priority'].toString()+' priority'),subtitle:Text('Average '+(g['average'] as num).toStringAsFixed(1)+' · '+(g['gap'] as num).toStringAsFixed(1)+' points to next level')))),
      Text('Suggested practice frequency: '+frequency.toString()+' sessions per week.'),
    ]);
    final radar=bySkill.entries.map((e)=>MapEntry(e.key,e.value.reduce((a,b)=>a+b)/e.value.length)).toList();
    return _content([
      const Text('Performance Analytics',style:TextStyle(fontSize:24,fontWeight:FontWeight.bold)),
      Wrap(spacing:10,runSpacing:10,children:[_stat('Average',avg.toStringAsFixed(1)),_stat('Best',best.toStringAsFixed(1)),_stat('Sessions',scores.length.toString()),_stat('Consistency',consistency.toString()+'%')]),
      Card(child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        const Text('Performance trajectory',style:TextStyle(fontSize:18,fontWeight:FontWeight.bold)),
        Text('Overall trend: '+trajectory+' · change '+(values.length<2?'—':(values.last-values.first).toStringAsFixed(1))+' points'),
        if(values.isNotEmpty)SizedBox(height:160,child:CustomPaint(painter:_NirevLineChartPainter(values,Color(accentValue)),size:Size.infinite)),
      ]))),
      const Text('Performance by skill',style:TextStyle(fontSize:18,fontWeight:FontWeight.bold)),
      if(bySkill.isEmpty)const Text('No skill results yet.'),
      ...bySkill.entries.map((e){final mean=e.value.reduce((a,b)=>a+b)/e.value.length;return Card(child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Row(children:[Expanded(child:Text(e.key,style:const TextStyle(fontWeight:FontWeight.bold))),Text(mean.toStringAsFixed(1)+'% · '+e.value.length.toString()+' sessions')]),
        LinearProgressIndicator(value:(mean/100).clamp(0.0,1.0),color:Color(accentValue)),
      ])));}),
      Card(child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        const Text('Skill balance & gaps',style:TextStyle(fontSize:18,fontWeight:FontWeight.bold)),
        if(radar.isNotEmpty)SizedBox(height:210,child:CustomPaint(painter:_NirevRadarChartPainter(radar,Color(accentValue)),size:Size.infinite)),
        ...gaps.map((g)=>ListTile(title:Text(g['skill'].toString()),subtitle:Text(g['priority'].toString()+' priority · '+(g['gap'] as num).toStringAsFixed(1)+' points to next level'),trailing:Text((g['average'] as num).toStringAsFixed(0)+'%'))),
      ]))),
      Card(child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        const Text('AI-powered learner feedback',style:TextStyle(fontSize:18,fontWeight:FontWeight.bold)),
        if(aiFeedback==null)const Text('Generate specific strengths, weaknesses, practical tips and next steps from your latest assessment.'),
        if(aiFeedback!=null)...[
          Text((aiFeedback!['summary']??'').toString()),
          for(final key in ['strengths','weaknesses','tips','nextSteps'])if(aiFeedback![key] is List)...[
            Text(key[0].toUpperCase()+key.substring(1),style:const TextStyle(fontWeight:FontWeight.bold)),
            ...(aiFeedback![key] as List).map((item)=>Text('• '+item.toString())),
          ],
          Text((aiFeedback!['cefrComment']??'').toString()),
        ],
        Align(alignment:Alignment.centerRight,child:FilledButton.icon(onPressed:busyFeedback?null:_generateAiFeedback,icon:busyFeedback?const SizedBox(width:16,height:16,child:CircularProgressIndicator(strokeWidth:2)):const Icon(Icons.auto_awesome),label:Text(busyFeedback?'Generating…':'Generate AI feedback'))),
      ]))),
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
    const Text('Account & Preferences',style:TextStyle(fontSize:24,fontWeight:FontWeight.bold)),
    Card(child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text('Email: '+(api.user?.email??'')),Text('Role: '+_role+' (fixed at registration)'),
      TextField(controller:profileName,decoration:const InputDecoration(labelText:'Full name')),
      if(_role=='learner')DropdownButtonFormField<String>(value:(profile?['level'] as String?)??'B1',decoration:const InputDecoration(labelText:'CEFR level'),items:levels.map((e)=>DropdownMenuItem(value:e,child:Text(e))).toList(),onChanged:(v)=>setState(()=>profile?['level']=v??'B1')),
      TextField(controller:goal,decoration:const InputDecoration(labelText:'Learning goal')),
      Wrap(spacing:8,runSpacing:6,children:[for(final g in const {'ielts':'IELTS Preparation','academic':'Academic English','business':'Business English','general':'General Improvement','teaching':'Teacher Development'}.entries)ActionChip(label:Text(g.value),onPressed:()=>setState(()=>goal.text=g.key))]),
      FilledButton(onPressed:busy?null:_saveProfile,child:const Text('Save profile')),
      OutlinedButton(onPressed:busy?null:_sendResetForCurrentUser,child:const Text('Send password reset email')),
    ]))),
    Card(child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      const Text('Appearance',style:TextStyle(fontSize:18,fontWeight:FontWeight.bold)),
      SwitchListTile(contentPadding:EdgeInsets.zero,title:const Text('Dark mode'),subtitle:const Text('Applies to NIREV only'),value:darkTheme,onChanged:(v)=>_saveAppearance(dark:v)),
      const Text('Accent colour'),
      Wrap(spacing:12,children:[for(final c in const [0xFFE87500,0xFFD4AF37,0xFF2E8B75,0xFF5577CC])InkWell(onTap:()=>_saveAppearance(accent:c),child:CircleAvatar(radius:18,backgroundColor:Color(c),child:accentValue==c?const Icon(Icons.check,color:Colors.white):null))]),
    ]))),
    const Text('NIREV identity, assessment history, scores and classroom data remain in the original NIREV Supabase project. Appearance preferences are local to this module.'),
  ]);
  Widget _content(List<Widget> c)=>SingleChildScrollView(padding:const EdgeInsets.all(18),child:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:940),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[for(final w in c)Padding(padding:const EdgeInsets.only(bottom:14),child:w)]))));
  Widget _stat(String label,String value)=>SizedBox(width:145,child:Card(child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(label,style:const TextStyle(fontSize:13)),Text(value,style:const TextStyle(fontSize:23,fontWeight:FontWeight.bold,color:Color(0xFFE87500)))]))));
}
class _NirevLineChartPainter extends CustomPainter {
  final List<double> values;final Color color;_NirevLineChartPainter(this.values,this.color);
  @override void paint(Canvas canvas,Size size){
    if(values.isEmpty||size.width<=0||size.height<=0)return;
    const l=12.0,r=12.0,t=12.0,b=18.0;final w=size.width-l-r,h=size.height-t-b;
    final grid=Paint()..color=Colors.grey.withOpacity(.22)..strokeWidth=1;
    for(var i=0;i<=4;i++){final y=t+h*i/4;canvas.drawLine(Offset(l,y),Offset(size.width-r,y),grid);}
    final lo=max(0.0,values.reduce(min)-8),hi=min(100.0,values.reduce(max)+8),range=max(1.0,hi-lo);
    final pts=<Offset>[];
    for(var i=0;i<values.length;i++){final x=values.length==1?l+w/2:l+w*i/(values.length-1),y=t+h-(values[i]-lo)/range*h;pts.add(Offset(x,y));}
    final path=Path()..moveTo(pts.first.dx,pts.first.dy);for(final q in pts.skip(1))path.lineTo(q.dx,q.dy);
    canvas.drawPath(path,Paint()..color=color..strokeWidth=2.8..style=PaintingStyle.stroke..strokeCap=StrokeCap.round);
    final dot=Paint()..color=color;for(final q in pts)canvas.drawCircle(q,3.5,dot);
  }
  @override bool shouldRepaint(covariant _NirevLineChartPainter old)=>old.values!=values||old.color!=color;
}
class _NirevRadarChartPainter extends CustomPainter {
  final List<MapEntry<String,double>> entries;final Color color;_NirevRadarChartPainter(this.entries,this.color);
  @override void paint(Canvas canvas,Size size){
    if(entries.isEmpty)return;final n=entries.length,cx=size.width/2,cy=size.height/2,r=min(size.width*.31,size.height*.34);
    Offset p(int i,double f){final a=-pi/2+2*pi*i/n;return Offset(cx+cos(a)*r*f,cy+sin(a)*r*f);}
    final grid=Paint()..color=Colors.grey.withOpacity(.28)..style=PaintingStyle.stroke;
    for(final f in [.25,.5,.75,1.0]){final path=Path();for(var i=0;i<n;i++){final q=p(i,f);if(i==0)path.moveTo(q.dx,q.dy);else path.lineTo(q.dx,q.dy);}path.close();canvas.drawPath(path,grid);}
    for(var i=0;i<n;i++){final q=p(i,1);canvas.drawLine(Offset(cx,cy),q,grid);}
    final data=Path();for(var i=0;i<n;i++){final q=p(i,entries[i].value.clamp(0,100)/100);if(i==0)data.moveTo(q.dx,q.dy);else data.lineTo(q.dx,q.dy);}data.close();
    canvas.drawPath(data,Paint()..color=color.withOpacity(.16));canvas.drawPath(data,Paint()..color=color..style=PaintingStyle.stroke..strokeWidth=2);
    final tp=TextPainter(textDirection:TextDirection.ltr);
    for(var i=0;i<n;i++){final q=p(i,1.22);tp.text=TextSpan(text:entries[i].key,style:const TextStyle(fontSize:11,color:Colors.grey));tp.layout(maxWidth:84);tp.paint(canvas,Offset(q.dx-tp.width/2,q.dy-tp.height/2));}
  }
  @override bool shouldRepaint(covariant _NirevRadarChartPainter old)=>old.entries!=entries||old.color!=color;
}
