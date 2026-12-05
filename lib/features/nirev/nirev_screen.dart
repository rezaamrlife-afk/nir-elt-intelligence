import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../services/nirev_service.dart';
import 'nirev_assessment_logic.dart';
import '../../core/theme.dart';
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
  bool signup=false,busy=false,statusIsError=true,resettingPassword=false,_authReady=false;
  bool _showPassword=false,_showNewPassword=false,_showConfirmPassword=false;
  String role='learner',skill='grammar',type='practice',level='B1',status='',page='Dashboard';
  List<Map<String,dynamic>> assessments=[],scores=[],questions=[],classes=[],assignments=[],members=[];
  String? readingPassage,readingPassageTitle;
  Map<String,dynamic>? profile,selectedClass,latestResult;
  int index=0; String? assessmentId,assignmentId;
  final Map<int,String> answers={};
  bool _nirevFocus=false;
  final Stopwatch questionClock=Stopwatch();
  static const levels=['A1','A2','B1','B2','C1','C2'];
  @override void initState(){
    super.initState();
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
    _load();
  }
  @override void dispose(){
    _authSubscription.cancel();
    email.dispose();password.dispose();name.dispose();newPassword.dispose();confirmPassword.dispose();
    answer.dispose();className.dispose();classCode.dispose();profileName.dispose();goal.dispose();
    super.dispose();
  }
  String get _role=>(profile?['role']??api.user?.userMetadata?['role']??'learner').toString();
  void _selectPage(String nextPage) {
    setState(() {
      if (nextPage == 'Assessment' && page != 'Assessment') assignmentId = null;
      page = nextPage;
      status = '';
    });
  }
  Future<void> _load() async {
    try {
      await api.initialize();
      if(mounted) setState(()=>_authReady=true);
      if(mounted&&api.passwordRecoveryPending){
        setState(()=>resettingPassword=true);
      }
      if(api.user==null){if(mounted)setState((){});return;}
      final u=api.user!;
      final p=await api.client.from('profiles').select('*').eq('id',u.id).maybeSingle();
      final a=await api.client.from('assessments').select('*').eq('user_id',u.id).order('created_at',ascending:false).limit(100);
      final s=await api.client.from('scores').select('*').eq('user_id',u.id).order('created_at',ascending:false).limit(100);
      final currentRole=(p?['role']??u.userMetadata?['role']??'learner').toString();
      final assignmentOwnerColumn=currentRole=='teacher'?'teacher_id':'student_id';
      final asg=await api.client.from('assignments').select('*').eq(assignmentOwnerColumn,u.id).order('created_at',ascending:false).limit(100);
      if(mounted)setState((){
        profile=p==null?{'full_name':u.userMetadata?['full_name']??'','email':u.email??'','role':u.userMetadata?['role']??'learner','level':'B1','goal':''}:Map<String,dynamic>.from(p);
        assessments=a.map((e)=>Map<String,dynamic>.from(e)).toList();
        scores=s.map((e)=>Map<String,dynamic>.from(e)).toList();
        assignments=asg.map((e)=>Map<String,dynamic>.from(e)).toList();
        profileName.text=(profile?['full_name']??'').toString();goal.text=(profile?['goal']??'').toString();
      });
      await _loadClasses();
    } catch(e){if(mounted)setState(()=>status='NIREV data could not be loaded: $e'); if(mounted)setState(()=>_authReady=true);}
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
  String get _writingWordTarget {
    if (level == 'A1') return '60–80';
    if (level == 'A2') return '80–100';
    if (level == 'B1') return '120–160';
    if (level == 'B2') return '180–220';
    return '250–300';
  }
  int _wordCount(String value) => value.trim().isEmpty ? 0 : value.trim().split(RegExp(r'\s+')).length;

  Future<void> _start() async {
    final u=api.user;if(u==null)return;
    if(!['grammar','vocabulary','writing','reading'].contains(skill)){
      setState(()=>status='This NIREV assessment skill is not supported in the integrated workspace. Ask your teacher to assign Grammar, Vocabulary, Writing or Reading.');
      return;
    }
    final count=skill=='writing'?1:type=='practice'?5:type=='placement'?8:10;
    final previousId=assessmentId;
    if(previousId!=null){try{await api.client.from('assessments').update({'status':'abandoned','completed_at':DateTime.now().toUtc().toIso8601String()}).eq('id',previousId);}catch(_){}}
    setState((){busy=true;status='';questions=[];readingPassage=null;readingPassageTitle=null;answers.clear();index=0;assessmentId=null;});
    try{
      final recent=scores.where((s)=>s['skill']==skill).take(5).expand((s)=>(s['details']?['questions'] as List? ?? const [])).map((e)=>e.toString()).toList();
      final isReading=skill=='reading',isWriting=skill=='writing';
      final prompt=isReading
        ? 'You are an expert CEFR academic reading assessment designer. Create one original, self-contained academic reading assessment for CEFR $level ($type). Return ONLY one JSON object with "passageTitle", "passage" (450–650 words, coherent and divided into informative paragraphs), and "questions" (exactly $count). Each question must contain "question", "type" ("multiple-choice" or "short-answer"), "options" (exactly four A-D options for multiple-choice, otherwise null), "difficulty" (1–5), "rubric", "correctAnswer" (exact full option text for MCQ or accepted answer for short-answer), "evidence" (short exact supporting phrase or paragraph reference), and "subSkill". Every question must be answerable only from the passage. Never refer to external articles, charts or outside knowledge. Do not reveal answers in question text. Avoid repeating: ${recent.join(' | ')}. Progress difficulty gradually.'
        : isWriting
          ? 'You are an expert CEFR writing assessment designer. Create exactly ONE original purposeful writing task for a CEFR $level learner. Return ONLY a JSON array with one object containing "question" (clear task, audience, context and required points), "type":"essay", "options":null, "difficulty" (1–5), "subSkill":"writing", and "rubric". Target length: $_writingWordTarget words. Make it suitable for the level and do not require charts or missing visual material. Ask for one complete response, not several unrelated answers. Feedback may use IELTS Writing criteria but never claim this is an official IELTS test. Avoid repeating: ${recent.join(' | ')}.'
          : 'You are an expert CEFR English assessment designer. Generate exactly $count questions for $skill at CEFR $level, assessment type $type. Return ONLY a JSON array. Each question must contain "question", "type" ("multiple-choice" or "short-answer"), "options" (four A-D options for MCQ, otherwise null), "correctAnswer" (exact full correct option text for MCQ; accepted reference answer for short-answer), "explanation" (brief reason the answer is correct), "subSkill" (specific grammar or vocabulary target), "difficulty" (1–5), and "rubric". Every question must have one unambiguous answer key. Do not create essay questions for Grammar or Vocabulary. Avoid repeating: ${recent.join(' | ')}. Make difficulty progress gradually.';
      final raw=await api.ask('Return valid JSON only. Follow the requested schema exactly. Never omit required answer keys.',prompt);
      final clean=raw.replaceAll('```json','').replaceAll('```','').trim();
      final parsed=jsonDecode(clean);
      String? generatedPassage,generatedPassageTitle;
      List<dynamic> questionData;
      if(isReading){
        if(parsed is! Map)throw Exception('NIREV Reading did not return a complete passage assessment. Please try again.');
        generatedPassage=(parsed['passage']??'').toString().trim();
        generatedPassageTitle=(parsed['passageTitle']??'Reading Passage').toString().trim();
        final generated=parsed['questions'];
        if(generatedPassage.length<250)throw Exception('The Reading passage was missing or incomplete. No questions were started.');
        if(generated is! List||generated.length<count)throw Exception('NIREV Reading did not return all $count questions.');
        questionData=generated;
      }else{
        if(parsed is! List||parsed.length<count)throw Exception('NIREV did not return the complete question set.');
        questionData=parsed;
      }
      final qs=questionData.take(count).map((e)=>Map<String,dynamic>.from(e as Map)).toList();
      final seen=<String>{};
      for(var i=0;i<qs.length;i++){
        final q=qs[i];
        q['text']=(q['text']??q['question']??'').toString().trim();
        if((q['text'] as String).isEmpty)throw Exception('Question ${i+1} is empty.');
        if(!seen.add((q['text'] as String).toLowerCase()))throw Exception('The generated assessment contains duplicate questions.');
        q['type']=NirevAssessmentLogic.normalizeQuestionType(q['type']);
        q['options']??=null;
        q['rubric']??='Assess accuracy, range, appropriacy and completeness.';
        q['subSkill']??=skill;
        if(isWriting){q['type']='essay';q['options']=null;}
        else{
          final key=NirevAssessmentLogic.normalizeCorrectAnswer(q);
          if(key==null)throw Exception('Question ${i+1} is missing a valid answer key. No assessment was started.');
          q['correctAnswer']=key;
          if(q['type']=='multiple-choice'){
            if(q['options'] is! List||(q['options'] as List).length!=4||(q['options'] as List).map((v)=>v.toString().trim().toLowerCase()).toSet().length!=4)throw Exception('Question ${i+1} must contain exactly four distinct multiple-choice options.');
          }else if(q['type']!='short-answer')throw Exception('Question ${i+1} has an unsupported question type.');
        }
        if(isReading){
          final evidence=(q['evidence']??'').toString().trim();
          if(evidence.isEmpty)throw Exception('Reading question ${i+1} is missing passage evidence.');
          final paragraphReference=RegExp(r'^(paragraph|para\.?)',caseSensitive:false).hasMatch(evidence);
          if(!paragraphReference&&!generatedPassage!.toLowerCase().contains(evidence.toLowerCase()))throw Exception('Reading question ${i+1} cites evidence that is not present in the passage. Please regenerate the assessment.');
        }
      }
      final row=await api.client.from('assessments').insert({'user_id':u.id,'type':type,'skill':skill,'status':'active','started_at':DateTime.now().toUtc().toIso8601String()}).select().single();
      if(!mounted)return;
      setState(() {
        questions=qs;
        readingPassage=generatedPassage;
        readingPassageTitle=generatedPassageTitle;
        assessmentId=row['id'].toString();
        page='Assessment';
        answer.clear();
      });
      questionClock..reset()..start();
    }catch(e){if(mounted)setState(()=>status='Assessment could not start: $e');}
    finally{if(mounted)setState(()=>busy=false);}
  }

  Future<void> _next() async {
    final value=answer.text.trim();
    if(value.isEmpty){setState(()=>status='Please answer the question before continuing.');return;}
    answers[index]=value;
    if(index<questions.length-1){setState(() { index++; answer.text=answers[index]??''; status=''; });questionClock..reset()..start();return;}
    questionClock.stop();
    setState(() { busy=true; status='Scoring each response…'; });
    try{
      final graded=<Map<String,dynamic>>[];
      final subSkillScores=<String,List<double>>{};
      String? writingBand;
      for(var i=0;i<questions.length;i++){
        final item=questions[i],response=answers[i]??'';
        final subSkill=(item['subSkill']??skill).toString();
        double score;String rationale;List<dynamic> tags=[];Map<String,dynamic>? criteria;
        if(skill=='writing'){
          const promptLead='You are a rigorous CEFR writing assessor and IELTS Writing examiner. Assess the complete response against the task and target level.';
          final prompt='''
$promptLead
Target CEFR: $level. Target length: $_writingWordTarget words.
Task: ${item['text']}
Learner response:
$response
Return ONLY JSON:
{"score":0,"rationale":"specific actionable overall feedback","tags":["specific strength or improvement"],"criteria":{
"task_achievement":{"score":0,"band":0,"feedback":"evidence-based feedback"},
"coherence_cohesion":{"score":0,"band":0,"feedback":"evidence-based feedback"},
"lexical_resource":{"score":0,"band":0,"feedback":"evidence-based feedback"},
"grammatical_range_accuracy":{"score":0,"band":0,"feedback":"evidence-based feedback"}}}
Each criterion score must be 0–100; each indicative IELTS-style band 0–9 in 0.5 increments. Assess task fulfilment, organisation/cohesion, vocabulary range/precision, and grammatical range/accuracy separately. Penalise irrelevant, memorised, under-length or incomplete responses appropriately. Do not invent errors. Overall score must equal the mean of the four criterion scores. This is an educational estimate, never an official IELTS result.
''';
          var parsed=await _score(prompt);
          if(parsed==null||NirevAssessmentLogic.writingScore(parsed['criteria'])==null||NirevAssessmentLogic.writingBandEstimate(parsed['criteria'])==null||!NirevAssessmentLogic.writingFeedbackComplete(parsed['criteria']))parsed=await _score(prompt);
          if(parsed==null||NirevAssessmentLogic.writingScore(parsed['criteria'])==null||NirevAssessmentLogic.writingBandEstimate(parsed['criteria'])==null||!NirevAssessmentLogic.writingFeedbackComplete(parsed['criteria']))throw Exception('Writing assessment could not produce all four valid criterion scores and feedback. Your result was not saved; please retry.');
          score=NirevAssessmentLogic.writingScore(parsed['criteria'])!;
          writingBand=NirevAssessmentLogic.writingBandEstimate(parsed['criteria']);
          criteria=Map<String,dynamic>.from(parsed['criteria'] as Map);
          rationale=(parsed['rationale']??'').toString().trim();
          tags=parsed['tags'] is List?parsed['tags'] as List:[];
        }else if(item['type']=='multiple-choice'){
          final correct=NirevAssessmentLogic.isCorrectChoice(response,item);
          score=correct?100:0;
          final key=item['correctAnswer'].toString();
          rationale=correct?'Correct. $key is the answer supported by the assessment.':'Not correct. The correct answer is $key. ${item['explanation']??''}'.trim();
          tags=[correct?'correct_answer':'incorrect_answer'];
        }else{
          final passage=skill=='reading'?'Reading passage title: ${readingPassageTitle??'Reading Passage'}. Full passage: ${readingPassage??''}. ':'';
          final accepted='Accepted reference answer: ${item['correctAnswer']}. ${item['explanation']??''} ${skill=='reading'?'Supporting passage evidence: ${item['evidence']}.':''}';
          final prompt='''
Assess this learner's short answer strictly and fairly.
Skill: $skill. Target CEFR: $level.
$passage
Question: ${item['text']}
$accepted
Learner answer: $response
Rubric: ${item['rubric']}
Award credit for accurate equivalent wording; do not require verbatim copying. For Reading, the answer must be supported by the supplied passage. For Grammar, evaluate the target structure and grammatical accuracy. For Vocabulary, evaluate meaning, appropriacy and use in context.
Return only JSON: {"score":0,"rationale":"specific feedback explaining the score","tags":["specific strength or issue"]}. Score 0–100. Do not award full marks for an incomplete or materially inaccurate answer.
''';
          var parsed=await _score(prompt);if(parsed==null)parsed=await _score(prompt);
          if(parsed==null)throw Exception('AI scoring failed for question ${i+1}; no incomplete result was saved.');
          score=_clamp(parsed['score']);rationale=(parsed['rationale']??'').toString();tags=parsed['tags'] is List?parsed['tags'] as List:[];
        }
        subSkillScores.putIfAbsent(subSkill,()=>[]);subSkillScores[subSkill]!.add(score);
        graded.add({'questionId':'q${i+1}','normalised':_clamp(score),'rationale':rationale,'tags':tags,'answer':response,'question':item['text'],'correctAnswer':item['correctAnswer'],'evidence':skill=='reading'?item['evidence']:null,'subSkill':subSkill,if(criteria!=null)'criteria':criteria,if(writingBand!=null)'writingBand':writingBand});
        if(mounted)setState(()=>status='Scoring response ${i+1} of ${questions.length}…');
      }
      final total=graded.map((e)=>(e['normalised'] as num).toDouble()).reduce((a,b)=>a+b)/graded.length;
      final cefr=_cefr(total);
      final bySubSkill=<String,dynamic>{for(final entry in subSkillScores.entries)entry.key:double.parse((entry.value.reduce((a,b)=>a+b)/entry.value.length).toStringAsFixed(2))};
      if(skill=='writing'&&graded.first['criteria'] is Map){
        final criterionScores=NirevAssessmentLogic.writingCriterionScores(graded.first['criteria']);
        if(criterionScores!=null)bySubSkill.addAll(criterionScores);
      }
      final detail={'perQuestion':graded,'bySubSkill':bySubSkill,'questions':questions.map((q)=>q['text']??q['question']).toList(),'readingPassage':readingPassage,'readingPassageTitle':readingPassageTitle,'ieltsWritingBandEstimate':writingBand,'assessmentType':type,'levelTarget':level,'rubricVersion':'nirev-assessment-v2'};
      // Save the score first. A retry after a later status-update failure reuses this score.
      final existing=await api.client.from('scores').select('*').eq('assessment_id',assessmentId!).maybeSingle();
      final Map<String,dynamic> saved;
      if(existing!=null){saved=Map<String,dynamic>.from(existing);}
      else{
        final inserted=await api.client.from('scores').insert({'user_id':api.user!.id,'assessment_id':assessmentId,'skill':skill,'score':double.parse(total.toStringAsFixed(2)),'band':writingBand,'cefr_level':cefr,'details':detail}).select().single();
        saved=Map<String,dynamic>.from(inserted);
      }
      await api.client.from('assessments').update({'status':'completed','completed_at':DateTime.now().toUtc().toIso8601String()}).eq('id',assessmentId!);
      if(assignmentId!=null)await api.client.from('assignments').update({'status':'completed'}).eq('id',assignmentId!).eq('student_id',api.user!.id);
      latestResult=saved;
      await _load();
      if(mounted)setState(() {
        questions=[];
        readingPassage=null;
        readingPassageTitle=null;
        assessmentId=null;
        assignmentId=null;
        answers.clear();
        index=0;
        page='Reports';
        status='Assessment saved successfully.';
      });
      if(mounted){
        final bandMessage=writingBand==null?'IELTS band estimate is not reported for this skill.':'Indicative IELTS Writing band: $writingBand (not an official result).';
        await showDialog(context:context,builder:(_)=>AlertDialog(title:const Text('NIREV assessment result'),content:Text('Score: ${total.toStringAsFixed(1)}/100\nCEFR: $cefr\n$bandMessage\n\n${graded.map((e)=>e['rationale']).join('\n\n')}'),actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('Close'))]));
      }
    }catch(e){if(mounted)setState(()=>status=e.toString());}
    finally{if(mounted)setState(()=>busy=false);}
  }

  Future<Map<String,dynamic>?> _score(String prompt) async {
    try{
      final raw=await api.ask('Return valid JSON only with a numeric score from 0 to 100 and a non-empty rationale.',prompt);
      final clean=raw.replaceAll('```json','').replaceAll('```','').trim();
      dynamic decoded;
      try{decoded=jsonDecode(clean);}catch(_){
        final first=clean.indexOf('{'),last=clean.lastIndexOf('}');
        if(first<0||last<=first)return null;
        decoded=jsonDecode(clean.substring(first,last+1));
      }
      if(decoded is! Map)return null;
      final data=Map<String,dynamic>.from(decoded),rawScore=data['score'];
      if(rawScore is! num||!rawScore.isFinite||rawScore<0||rawScore>100||(data['rationale']??'').toString().trim().isEmpty)return null;
      return data;
    }catch(_){return null;}
  }
  double _clamp(dynamic value)=>((value is num?value.toDouble():0).clamp(0,100)).toDouble();
  String _cefr(double score)=>NirevAssessmentLogic.cefrForScore(score);

  Future<void> _abandon() async {
    final currentId=assessmentId;
    if(currentId!=null){try{await api.client.from('assessments').update({'status':'abandoned','completed_at':DateTime.now().toUtc().toIso8601String()}).eq('id',currentId);}catch(_){}}
    if(!mounted)return;
    setState(() {
      questions=[];
      readingPassage=null;
      readingPassageTitle=null;
      assessmentId=null;
      assignmentId=null;
      answers.clear();
      answer.clear();
      index=0;
      page='Assessment';
      status='Assessment abandoned.';
    });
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
      DropdownButtonFormField<String>(value:s,decoration:const InputDecoration(labelText:'Skill'),items:const ['grammar','vocabulary','writing','reading'].map((x)=>DropdownMenuItem(value:x,child:Text(x))).toList(),onChanged:(v)=>setD(()=>s=v??'grammar')),
      DropdownButtonFormField<String>(value:l,decoration:const InputDecoration(labelText:'CEFR level'),items:levels.map((x)=>DropdownMenuItem(value:x,child:Text(x))).toList(),onChanged:(v)=>setD(()=>l=v??'B1')),
      TextField(controller:msg,decoration:const InputDecoration(labelText:'Message (optional)'))
    ]),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(ctx,{'skill':s,'level':l,'message':msg.text.trim()}),child:const Text('Send'))])));
    msg.dispose();if(chosen==null)return;
    try{await api.client.from('assignments').insert({'teacher_id':api.user!.id,'student_id':student['id'],'skill':chosen['skill'],'level':chosen['level'],'message':chosen['message']!.isEmpty?null:chosen['message'],'status':'pending'});if(mounted)setState(()=>status='Assignment sent.');}
    catch(e){if(mounted)setState(()=>status='Assignment failed: $e');}
  }
  Future<void> _openAssignment(Map<String,dynamic> a) async {
    final assignedSkill=(a['skill']??'grammar').toString();
    if(!['grammar','vocabulary','writing','reading'].contains(assignedSkill)){
      setState(()=>status='This older assignment uses an unsupported skill. Please ask your teacher to reassign it as Grammar, Vocabulary, Writing or Reading.');
      return;
    }
    final assignedLevel=(a['level']??'B1').toString();
    setState(() {
      skill=assignedSkill;
      level=levels.contains(assignedLevel)?assignedLevel:'B1';
      assignmentId=a['id'].toString();
      type='practice';
      questions=[];
      readingPassage=null;
      readingPassageTitle=null;
      answers.clear();
      index=0;
      page='Assessment';
      status='Assigned assessment: ${a['message']??'Complete the assigned skill.'}';
    });
  }
  Future<void> _exportPdf(Map<String,dynamic> score) async {
    final d=Map<String,dynamic>.from(score['details'] is Map?score['details']:{});final per=d['perQuestion'] is List?d['perQuestion'] as List:[];
    final doc=pw.Document();
    doc.addPage(pw.MultiPage(build:(_)=>[
      pw.Header(level:0,child:pw.Text('NIREV AI — Assessment Report')),
      pw.Text('Skill: ${score['skill']??'—'}    Score: ${score['score']??'—'}/100'),
      pw.Text('CEFR: ${score['cefr_level']??'—'}    IELTS Writing estimate: ${score['skill']=='writing'?(score['band']??d['ieltsWritingBandEstimate']??'—'):'—'}'),
      pw.Text('Date: ${score['created_at']??'—'}'),
      if((d['readingPassage']??'').toString().trim().isNotEmpty)...[
        pw.SizedBox(height:14),
        pw.Header(level:1,child:pw.Text((d['readingPassageTitle']??'Reading Passage').toString())),
        pw.Text(d['readingPassage'].toString()),
        pw.SizedBox(height:12),
      ],
      pw.SizedBox(height:12),
      ...per.map((e){final q=Map<String,dynamic>.from(e as Map);final criteria=q['criteria'] is Map?Map<String,dynamic>.from(q['criteria'] as Map):<String,dynamic>{};return pw.Container(margin:const pw.EdgeInsets.only(bottom:10),child:pw.Column(crossAxisAlignment:pw.CrossAxisAlignment.start,children:[pw.Text(q['question']?.toString()??'Question'),pw.Text('Answer: ${q['answer']??'—'}'),pw.Text('Score: ${q['normalised']??'—'}/100'),if(criteria.isNotEmpty)...criteria.entries.map((entry){final value=entry.value is Map?Map<String,dynamic>.from(entry.value as Map):<String,dynamic>{};return pw.Text('${entry.key}: ${value['score']??'—'}/100 · IELTS-style band ${value['band']??'—'} — ${value['feedback']??''}');}),pw.Text(q['rationale']?.toString()??'')]));})
    ]));
    await Printing.layoutPdf(onLayout:(_)=>doc.save());
  }
  @override Widget build(BuildContext context){
    final base=Theme.of(context);
    final themed=base.copyWith(cardTheme:CardThemeData(elevation:0,clipBehavior:Clip.antiAlias,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(22),side:BorderSide(color:base.dividerColor))));
    final signedIn=!resettingPassword&&api.user!=null;
    if(_nirevFocus&&signedIn){
      return Theme(data:themed,child:Scaffold(
        appBar:AppBar(
          leading:IconButton(tooltip:'Exit focus mode',icon:const Icon(Icons.close_fullscreen_rounded),onPressed:()=>setState(()=>_nirevFocus=false)),
          title:Text('NIREV · ${page=='Class Details'?'Classroom':page}',overflow:TextOverflow.ellipsis),
          actions:[
            PopupMenuButton<String>(tooltip:'Switch section',icon:const Icon(Icons.swap_horiz_rounded),onSelected:_selectPage,itemBuilder:(_)=>[for(final p in _pageList)PopupMenuItem(value:p,child:Text(p))]),
            Padding(padding:const EdgeInsetsDirectional.only(end:8),child:TextButton.icon(onPressed:()=>setState(()=>_nirevFocus=false),icon:const Icon(Icons.fullscreen_exit_rounded),label:const Text('Exit focus'))),
          ],
        ),
        body:SafeArea(child:Align(alignment:Alignment.topCenter,child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:880),child:Column(children:[
          if(status.isNotEmpty)Padding(padding:const EdgeInsets.symmetric(horizontal:14,vertical:5),child:Text(status,style:TextStyle(color:status.toLowerCase().contains('failed')||status.toLowerCase().contains('could not')?NirSemanticPalette.error(Theme.of(context).brightness):Theme.of(context).colorScheme.primary))),
          Expanded(child:_body()),
        ])))),
      ));
    }
    return Theme(data:themed,child:ShellScaffold(
      title:'NIREV · Evaluation & Validation',
      actions:[if(signedIn)TextButton(onPressed:_signOut,child:const Text('Sign out')),const SizedBox(width:8)],
      body:!_authReady?const Center(child:CircularProgressIndicator()):resettingPassword?_passwordRecoveryView():api.user==null?_authView():_workspace(),
    ));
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
                Icon(Icons.lock_reset_outlined,size:46,color:Theme.of(context).colorScheme.primary),
                const Text('Set a new NIREV password',textAlign:TextAlign.center,style:TextStyle(fontSize:23,fontWeight:FontWeight.bold)),
                const SizedBox(height:12),
                Text('Account: ${api.client.auth.currentUser?.email??'—'}',textAlign:TextAlign.center),
                const SizedBox(height:18),
                TextField(controller:newPassword,obscureText:!_showNewPassword,autocorrect:false,enableSuggestions:false,decoration:InputDecoration(labelText:'New password',suffixIcon:IconButton(tooltip:_showNewPassword?'Hide password':'Show password',onPressed:()=>setState(()=>_showNewPassword=!_showNewPassword),icon:Icon(_showNewPassword?Icons.visibility_off_outlined:Icons.visibility_outlined)))),
                TextField(controller:confirmPassword,obscureText:!_showConfirmPassword,autocorrect:false,enableSuggestions:false,decoration:InputDecoration(labelText:'Confirm new password',suffixIcon:IconButton(tooltip:_showConfirmPassword?'Hide password':'Show password',onPressed:()=>setState(()=>_showConfirmPassword=!_showConfirmPassword),icon:Icon(_showConfirmPassword?Icons.visibility_off_outlined:Icons.visibility_outlined)))),
                const SizedBox(height:12),
                FilledButton(onPressed:busy?null:_saveNewPassword,child:Text(busy?'Please wait…':'Save new password')),
                if(status.isNotEmpty)Padding(padding:const EdgeInsets.only(top:12),child:Text(status,style:TextStyle(color:statusIsError?NirSemanticPalette.error(Theme.of(context).brightness):NirSemanticPalette.success(Theme.of(context).brightness)))),
                const Text('Use at least 8 characters. Your existing NIREV learning records remain unchanged.'),
              ],
            ),
          ),
        ),
      ),
    ),
  );
  Widget _authView() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.lock_outline_rounded, size: 42, color: Theme.of(context).colorScheme.primary),
                  const SizedBox(height: 12),
                  Text(
                    'NIREV · Evaluation & Validation',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Sign in with your independent NIREV account before entering the assessment workspace.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 22),
                  if (signup)
                    TextField(
                      controller: name,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(labelText: 'Full name'),
                    ),
                  TextField(
                    controller: email,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(labelText: 'Email'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: password,
                    obscureText: !_showPassword,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _auth(),
                    decoration: InputDecoration(
                      labelText: 'Password',
                      suffixIcon: IconButton(
                        tooltip: _showPassword ? 'Hide password' : 'Show password',
                        onPressed: () => setState(() => _showPassword = !_showPassword),
                        icon: Icon(_showPassword ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                      ),
                    ),
                  ),
                  if (signup) ...[
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: role,
                      decoration: const InputDecoration(labelText: 'Account type'),
                      items: const [
                        DropdownMenuItem(value: 'learner', child: Text('Learner')),
                        DropdownMenuItem(value: 'teacher', child: Text('Teacher')),
                      ],
                      onChanged: (v) => setState(() => role = v ?? 'learner'),
                    ),
                  ],
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: busy ? null : _auth,
                    child: Text(busy ? 'Please wait…' : signup ? 'Create account' : 'Sign in'),
                  ),
                  if (!signup)
                    TextButton(
                      onPressed: busy ? null : _forgotPassword,
                      child: const Text('Forgot password?'),
                    ),
                  TextButton(
                    onPressed: busy ? null : () => setState(() {
                      signup = !signup;
                      status = '';
                      _showPassword = false;
                    }),
                    child: Text(signup ? 'I already have an account' : 'Create account'),
                  ),
                  if (status.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        status,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: statusIsError ? NirSemanticPalette.error(Theme.of(context).brightness) : NirSemanticPalette.success(Theme.of(context).brightness)),
                      ),
                    ),
                  const SizedBox(height: 8),
                  Text(
                    'This account and session are independent of NIR Intelligence and all other modules.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
  List<String> get _pageList=>['Dashboard','Assessment','Analytics','Progress','Reports','Classroom','Settings'];
  Future<void> _signOut() async { await api.signOut(); if(mounted)setState(() { profile=null; status=''; page='Dashboard'; _nirevFocus=false; }); }
  Widget _pageChips(List<String> pages)=>Wrap(spacing:6,runSpacing:4,children:[for(final p in pages)ChoiceChip(label:Text(p),visualDensity:VisualDensity.compact,materialTapTargetSize:MaterialTapTargetSize.shrinkWrap,selected:page==p||page=='Class Details'&&p=='Classroom',onSelected:(_)=>_selectPage(p))]);
  Widget _nirevHeader(){
    final c=Theme.of(context).colorScheme;
    return Padding(padding:const EdgeInsets.fromLTRB(12,8,12,4),child:Container(
      padding:const EdgeInsets.fromLTRB(14,10,10,10),
      decoration:BoxDecoration(borderRadius:BorderRadius.circular(20),gradient:LinearGradient(begin:Alignment.topLeft,end:Alignment.bottomRight,colors:[c.primary.withAlpha(24),Theme.of(context).scaffoldBackgroundColor]),border:Border.all(color:Theme.of(context).dividerColor)),
      child:Row(children:[
        Container(width:40,height:40,decoration:BoxDecoration(borderRadius:BorderRadius.circular(12),color:c.primary),child:Icon(Icons.assessment_outlined,color:c.onPrimary,size:22)),
        const SizedBox(width:10),
        const Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,mainAxisSize:MainAxisSize.min,children:[Text('NIREV',style:TextStyle(fontSize:18,fontWeight:FontWeight.w800,letterSpacing:1)),Text('Evaluation & Validation',maxLines:1,overflow:TextOverflow.ellipsis,style:TextStyle(fontSize:12))])),
        FilledButton.icon(onPressed:()=>setState(()=>_nirevFocus=true),icon:const Icon(Icons.center_focus_strong_rounded,size:18),label:const Text('Focus')),
      ]),
    ));
  }
  Widget _workspace(){
    final pages=_role=='teacher'?['Dashboard','Assessment','Analytics','Progress','Reports','Classroom','Settings']:['Dashboard','Assessment','Analytics','Progress','Reports','Classroom','Settings'];
    return Column(children:[
      _nirevHeader(),
      Padding(padding:const EdgeInsets.fromLTRB(12,2,12,4),child:_pageChips(pages)),
      if(status.isNotEmpty)Padding(padding:const EdgeInsets.symmetric(horizontal:14,vertical:5),child:Text(status,style:TextStyle(color:status.toLowerCase().contains('failed')||status.toLowerCase().contains('could not')?NirSemanticPalette.error(Theme.of(context).brightness):Theme.of(context).colorScheme.primary))),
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
      FilledButton(onPressed:()=>_selectPage('Assessment'),child:const Text('Start new assessment')),
      const Text('Recent results',style:TextStyle(fontSize:19,fontWeight:FontWeight.bold)),
      if(recent.isEmpty)const Text('No completed assessments yet.') else ...recent.map(_scoreTile)
    ]);
  }
  Widget _assessmentBody(){
    if(questions.isNotEmpty){
      final q=questions[index];final opts=q['options'] is List?(q['options'] as List).map((e)=>e.toString()).toList():<String>[];
      return _content([
        if(skill=='reading'&&readingPassage==null)const Text('The reading passage is unavailable. Please abandon this assessment and generate it again.'),
        if(skill=='reading'&&readingPassage!=null)...[
          Card(child:Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
            Row(children:[Icon(Icons.menu_book_rounded,color:Theme.of(context).colorScheme.primary),const SizedBox(width:8),Expanded(child:Text(readingPassageTitle?.isNotEmpty==true?readingPassageTitle!:'Reading Passage',style:const TextStyle(fontSize:18,fontWeight:FontWeight.bold)))]),
            const SizedBox(height:12),
            SelectableText(readingPassage!,style:const TextStyle(fontSize:16,height:1.65)),
          ]))),
        ],
        Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[Text('Question ${index+1} / ${questions.length}'),Text('${q['difficulty']??3}/5 difficulty')]),
        LinearProgressIndicator(value:(index+1)/questions.length,color:Theme.of(context).colorScheme.primary),
        Text(q['text']?.toString()??q['question']?.toString()??'',style:const TextStyle(fontSize:20,fontWeight:FontWeight.w600)),
        if(opts.isNotEmpty)...opts.map((o)=>RadioListTile<String>(value:o,groupValue:answer.text,title:Text(o),onChanged:(v)=>setState(()=>answer.text=v??''))),
        if(skill=='writing')Text('Target length: $_writingWordTarget words · Current: ${_wordCount(answer.text)} words',style:const TextStyle(fontWeight:FontWeight.w600)),
        if(opts.isEmpty)TextField(controller:answer,minLines:q['type']=='essay'?8:3,maxLines:14,onChanged:(_)=>setState((){}),decoration:InputDecoration(labelText:skill=='writing'?'Your written response':'Your answer',hintText:skill=='writing'?'Develop your ideas in connected paragraphs…':null,border:const OutlineInputBorder(),helperText:skill=='writing'?'Aim for $_writingWordTarget words. Your response is assessed against four writing criteria.':null)),
        Row(children:[TextButton(onPressed:_abandon,child:const Text('Abandon')),const Spacer(),FilledButton(onPressed:busy||(skill=='reading'&&readingPassage==null)?null:_next,child:Text(index==questions.length-1?'Submit & score':'Next question'))])
      ]);
    }
    return _content([
      const Text('New assessment',style:TextStyle(fontSize:24,fontWeight:FontWeight.bold)),
      DropdownButtonFormField<String>(value:type,decoration:const InputDecoration(labelText:'Assessment type'),items:const [DropdownMenuItem(value:'practice',child:Text('Practice · 5 questions')),DropdownMenuItem(value:'placement',child:Text('Placement · 8 questions')),DropdownMenuItem(value:'mock',child:Text('Mock · 10 questions'))],onChanged:assignmentId!=null?null:(v)=>setState(()=>type=v??'practice')),
      DropdownButtonFormField<String>(value:skill,decoration:const InputDecoration(labelText:'Skill'),items:const ['grammar','vocabulary','writing','reading'].map((v)=>DropdownMenuItem(value:v,child:Text(v[0].toUpperCase()+v.substring(1)))).toList(),onChanged:assignmentId!=null?null:(v)=>setState(()=>skill=v??'grammar')),
      DropdownButtonFormField<String>(value:level,decoration:const InputDecoration(labelText:'Target CEFR level'),items:levels.map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),onChanged:assignmentId!=null?null:(v)=>setState(()=>level=v??'B1')),
      if(assignmentId!=null)const Text('This assessment is linked to a classroom assignment.'),
      FilledButton(onPressed:busy?null:_start,child:Text(busy?'Generating…':'Generate assessment'))
    ]);
  }
  Widget _reportQuestionTile(dynamic rawQuestion) {
    final q=Map<String,dynamic>.from(rawQuestion as Map);
    final criteria=q['criteria'] is Map
        ? Map<String,dynamic>.from(q['criteria'] as Map)
        : <String,dynamic>{};
    return ListTile(
      title:Text(q['question']?.toString()??'Question'),
      subtitle:Column(
        crossAxisAlignment:CrossAxisAlignment.start,
        children:[
          Text(q['rationale']?.toString()??''),
          if(q['answer']!=null)Text('Your answer: ${q['answer']}'),
          if(q['correctAnswer']!=null)Text('Reference answer: ${q['correctAnswer']}'),
          if(q['evidence']!=null)Text('Passage evidence: ${q['evidence']}'),
          ...criteria.entries.map((entry){
            final value=entry.value is Map
                ? Map<String,dynamic>.from(entry.value as Map)
                : <String,dynamic>{};
            return Padding(
              padding:const EdgeInsets.only(top:4),
              child:Text('${entry.key.replaceAll('_',' ')} · ${value['score']??'—'}/100 · IELTS-style ${value['band']??'—'} — ${value['feedback']??''}'),
            );
          }),
        ],
      ),
      trailing:Text('${q['normalised']??'—'}/100'),
    );
  }

  Widget _recordsBody(){
    if(page=='Reports')return _content([
      const Text('Assessment Reports',style:TextStyle(fontSize:24,fontWeight:FontWeight.bold)),
      if(scores.isEmpty)const Text('No reports yet.'),
      ...scores.map((s)=>Card(child:ExpansionTile(
        title:Text('${s['skill']} · ${s['score']}/100'),
        subtitle:Text('CEFR ${s['cefr_level']} · IELTS Writing estimate ${s['skill']=='writing'?(s['band']??s['details']?['ieltsWritingBandEstimate']??'—'):'—'} · ${s['created_at']??''}'),
        children:[
          ...(s['details']?['perQuestion'] as List? ?? const []).map(_reportQuestionTile),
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
    final next=NirevAssessmentLogic.nextCefr(current);
    final target=next==null?null:NirevAssessmentLogic.cefrMilestones[next]!;
    final confidence=values.length<3?'low':values.length<10?'medium':'high';
    final gaps=bySkill.entries.map((e){
      final mean=e.value.reduce((a,b)=>a+b)/e.value.length;
      return {'skill':e.key,'average':mean,'gap':NirevAssessmentLogic.gapToNextLevel(mean)};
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
        Text(next==null?'You have reached the highest CEFR level in this scoring model.':'Next milestone: $next · target score ${target!.toStringAsFixed(0)}'),
        Text('Observed trend: ${trend>1?'improving':trend< -1?'declining':'stable'} · sample-based confidence: $confidence · ${scores.length} completed assessments.'),
        const Text('CEFR milestones'),
        ...NirevAssessmentLogic.cefrMilestones.entries.map((entry){final reached=avg>=entry.value;return Row(children:[Icon(reached?Icons.check_circle:Icons.radio_button_unchecked,size:18,color:reached?Theme.of(context).colorScheme.primary:null),const SizedBox(width:8),Expanded(child:Text('${entry.key} · ${entry.value.toStringAsFixed(0)} points')),Text(reached?'Reached':'In progress')]);}),
        const Text('Recommended focus skills',style:TextStyle(fontWeight:FontWeight.bold)),
        if(gaps.isEmpty)const Text('Complete more assessments to identify skill gaps.'),
        ...gaps.take(2).map((g)=>Text('${g['skill']}: ${(g['average'] as num).toStringAsFixed(1)} average · ${(g['gap'] as num).toStringAsFixed(1)} points to next level')),
      ]else...[
        const Text('Performance by skill',style:TextStyle(fontWeight:FontWeight.bold,fontSize:18)),
        ...bySkill.entries.map((e){final mean=e.value.reduce((a,b)=>a+b)/e.value.length;return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('${e.key} · ${mean.toStringAsFixed(1)}%'),LinearProgressIndicator(value:mean/100,color:Theme.of(context).colorScheme.primary),const SizedBox(height:8)]);}),
        Text('Overall trajectory: ${trend>1?'improving':trend< -1?'declining':'stable'} · consistency $consistency%'),
        const Text('Recent score history',style:TextStyle(fontWeight:FontWeight.bold)),
        ...vals.take(12).map((e)=>Row(children:[SizedBox(width:100,child:Text((e['skill']??'Assessment').toString())),Expanded(child:LinearProgressIndicator(value:((e['score'] as num?)?.toDouble()??0)/100,color:Theme.of(context).colorScheme.primary)),const SizedBox(width:8),Text('${e['score']}')]))
      ],
      const Text('Score history',style:TextStyle(fontWeight:FontWeight.bold,fontSize:18)),
      ...scores.map(_scoreTile)
    ]);
  }
  Widget _scoreTile(Map<String,dynamic> s)=>ListTile(leading:CircleAvatar(backgroundColor:Theme.of(context).colorScheme.primaryContainer,child:Text((s['score']??'—').toString(),style:TextStyle(color:Theme.of(context).colorScheme.onPrimaryContainer))),title:Text('${s['skill']??'Assessment'}'),subtitle:Text('CEFR ${s['cefr_level']??'—'} · ${s['created_at']??''}'));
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
      ...bySkill.entries.map((e){final mean=e.value.reduce((a,b)=>a+b)/e.value.length;return Padding(padding:const EdgeInsets.only(top:5),child:Row(children:[SizedBox(width:92,child:Text(e.key)),Expanded(child:LinearProgressIndicator(value:mean/100,color:Theme.of(context).colorScheme.primary)),const SizedBox(width:8),Text(mean.toStringAsFixed(0))]));}),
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
    OutlinedButton(
      onPressed:busy?null:_sendResetForCurrentUser,
      child:const Text('Send password reset email'),
    )
  ]);
  Widget _content(List<Widget> c)=>SingleChildScrollView(padding:const EdgeInsets.all(18),child:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:940),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[for(final w in c)Padding(padding:const EdgeInsets.only(bottom:14),child:w)]))));
  Widget _stat(String label,String value)=>SizedBox(width:145,child:Card(child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(label,style:const TextStyle(fontSize:13)),Text(value,style:TextStyle(fontSize:23,fontWeight:FontWeight.bold,color:Theme.of(context).colorScheme.primary))]))));
}
