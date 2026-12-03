import 'dart:async';
import 'package:flutter/material.dart';
import '../../data/models.dart';
import '../../services/nirvo_service.dart';
import '../../services/nirvo_store.dart';
import '../../services/nirvo_voice_service.dart';
import '../../services/nir_cloud_service.dart';
import '../shell/shell_scaffold.dart';

enum _Tab { chat, practice, ielts, path, dashboard }

/// Native NIRVO Flutter workspace. It does not embed the standalone website.
class NirvoScreen extends StatefulWidget {
 const NirvoScreen({super.key});
 @override State<NirvoScreen> createState()=>_NirvoScreenState();
}
class _NirvoScreenState extends State<NirvoScreen> {
 final _ai=NirvoService(),_store=NirvoStore(),_voice=NirvoVoiceService();
 final _chatInput=TextEditingController(),_practiceInput=TextEditingController(),_ieltsInput=TextEditingController(),_topic=TextEditingController(text:'Daily Life');
 final List<Message> _messages=[];
 _Tab _tab=_Tab.chat;
 String _level='B1',_mode='Speaking Coach',_focus='Grammar',_language='en',_accent='en-US',_feedback='Selective corrections';
 int _part=1; bool _busy=false,_listening=false,_voiceReady=false; String _error='',_practiceResult='',_ieltsResult='';
 double _confidence=0; List<Map<String,dynamic>> _sessions=[]; Map<String,dynamic> _memory={},_path={};
 static const _modes=['Speaking Coach','Free Conversation','Roleplay','Vocabulary Focus','Weakness Focus'];
 static const _topics=['Daily Life','Business','Travel','Job Interview','Education','Public Speaking'];
 static const _questions={1:['Do you work or study?','What do you enjoy doing in your free time?'],2:['Describe a skill you would like to learn.','Describe a memorable journey.'],3:['Why is lifelong learning important?','How has technology changed communication?']};
 String get _question=>_questions[_part]!.first;
 @override void initState(){super.initState();_restore();_initVoice();}
 Future<void> _restore() async {final s=await _store.sessions(),m=await _store.memory(),p=await _store.learningPath();if(mounted)setState((){_sessions=s;_memory=m;_path=p;});}
 Future<void> _initVoice() async {final ok=await _voice.initialize(onStatus:(s){if(mounted)setState(()=>_listening=s=='listening');},onError:(e){if(mounted)setState(()=>_error='Microphone: '+e);});if(mounted)setState(()=>_voiceReady=ok);}
 @override void dispose(){_chatInput.dispose();_practiceInput.dispose();_ieltsInput.dispose();_topic.dispose();unawaited(_voice.dispose());_ai.dispose();super.dispose();}
 Future<void> _save(String type,String transcript,String feedback) async {
  final record={'id':DateTime.now().microsecondsSinceEpoch.toString(),'type':type,'topic':_topic.text,'level':_level,'createdAt':DateTime.now().toIso8601String(),'feedback':feedback,'transcript':transcript};
  await _store.saveSession(record);
  var s=await _store.sessions();
  if(NirCloudService.instance.currentUser!=null){try{s=await NirCloudService.instance.syncModuleRecords(collection:'nirvo_sessions',localRecords:s);for(final item in s){await _store.saveSession(item);}}catch(_){}}
  if(mounted)setState(()=>_sessions=s);
}
 Future<void> _send() async {final t=_chatInput.text.trim();if(t.isEmpty||_busy)return;setState(()=>{_busy=true,_error=''});_messages.add(Message(id:DateTime.now().microsecondsSinceEpoch.toString(),kind:MsgKind.user,text:t));_chatInput.clear();try{final a=await _ai.reply(history:_messages,level:_level,mode:_mode,topic:_topic.text,feedback:_feedback,language:_language,memory:_memory);if(!mounted)return;setState(()=>_messages.add(Message(id:DateTime.now().microsecondsSinceEpoch.toString(),kind:MsgKind.assistant,text:a)));await _save('Speaking Chat',_messages.map((m)=>m.text).join('\n'),a);}catch(e){if(mounted)setState(()=>_error=e.toString());}finally{if(mounted)setState(()=>_busy=false);}}
 Future<void> _mic(TextEditingController c) async {if(_listening){await _voice.stop();return;}if(!_voiceReady){await _initVoice();if(!_voiceReady){setState(()=>_error='Speech recognition unavailable. Check microphone permission.');return;}}final initial=c.text;final ok=await _voice.listen(locale:_accent,onResult:(words,done,confidence){if(!mounted)return;final v=initial.isEmpty?words:initial+' '+words;setState(()=>_confidence=confidence);c.value=TextEditingValue(text:v,selection:TextSelection.collapsed(offset:v.length));});if(!ok&&mounted)setState(()=>_error='Could not start microphone.');}
 Future<void> _practiceRun() async {final t=_practiceInput.text.trim();if(t.isEmpty||_busy)return;setState(()=>{_busy=true,_error=''});try{final a=await _ai.assess(transcript:t,level:_level,focus:_focus);if(!mounted)return;setState(()=>_practiceResult=a);await _save('Speaking Practice',t,a);final f=List<String>.from(_memory['focusAreas']??[])..add(_focus);_memory={..._memory,'lastPracticeAt':DateTime.now().toIso8601String(),'focusAreas':f.toSet().toList(),'lastTranscript':t};await _store.saveMemory(_memory);if(NirCloudService.instance.currentUser!=null){try{await NirCloudService.instance.syncModuleRecords(collection:'nirvo_memory',localRecords:[{'id':'memory',..._memory}]);}catch(_){}}}catch(e){if(mounted)setState(()=>_error=e.toString());}finally{if(mounted)setState(()=>_busy=false);}}
 Future<void> _ieltsRun() async {final t=_ieltsInput.text.trim();if(t.isEmpty||_busy)return;setState(()=>{_busy=true,_error=''});try{final a=await _ai.assessIelts(part:_part,question:_question,answer:t);if(!mounted)return;setState(()=>_ieltsResult=a);await _save('IELTS Speaking Part '+_part.toString(),_question+'\n'+t,a);}catch(e){if(mounted)setState(()=>_error=e.toString());}finally{if(mounted)setState(()=>_busy=false);}}
 Widget _drop(String label,String value,List<String> items,ValueChanged<String?> changed)=>DropdownButtonFormField<String>(value:value,decoration:InputDecoration(labelText:label,border:const OutlineInputBorder()),items:items.map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),onChanged:changed);
 Widget _panel(String title,String note,Widget child)=>Card(child:Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(title,style:Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight:FontWeight.bold)),const SizedBox(height:5),Text(note,style:Theme.of(context).textTheme.bodySmall),const SizedBox(height:14),child])));
 Widget _result(String v)=>v.isEmpty?const SizedBox.shrink():Container(width:double.infinity,padding:const EdgeInsets.all(14),decoration:BoxDecoration(color:Theme.of(context).colorScheme.surfaceContainerHighest,borderRadius:BorderRadius.circular(12)),child:SelectableText(v));
 Widget _micButton(TextEditingController c)=>OutlinedButton.icon(onPressed:_busy?null:()=>_mic(c),icon:Icon(_listening?Icons.mic_off:Icons.mic),label:Text(_listening?'Stop':'Speak'));
 Widget _chat()=>Column(children:[
  Padding(padding:const EdgeInsets.all(12),child:Wrap(spacing:8,runSpacing:8,children:[
   SizedBox(width:120,child:_drop('CEFR',_level,['A1','A2','B1','B2','C1','C2'],(v)=>setState(()=>_level=v!))),
   SizedBox(width:175,child:_drop('Mode',_mode,_modes,(v)=>setState(()=>_mode=v!))),
   SizedBox(width:175,child:_drop('Topic',_topic.text,_topics,(v)=>setState(()=>_topic.text=v!))),
   SizedBox(width:165,child:_drop('Feedback',_feedback,['Selective corrections','Detailed feedback','Fluency first','Vocabulary first'],(v)=>setState(()=>_feedback=v!))),
   SizedBox(width:130,child:_drop('Language',_language,['en','fa'],(v)=>setState(()=>_language=v!))),
   SizedBox(width:130,child:_drop('Accent',_accent,['en-US','en-GB'],(v)=>setState(()=>_accent=v!))),
  ])),
  Expanded(child:_messages.isEmpty?const Center(child:Text('Start speaking with NIRVO')):ListView(padding:const EdgeInsets.all(14),children:[for(final m in _messages)Align(alignment:m.kind==MsgKind.user?AlignmentDirectional.centerEnd:AlignmentDirectional.centerStart,child:Container(constraints:const BoxConstraints(maxWidth:720),margin:const EdgeInsets.only(bottom:10),padding:const EdgeInsets.all(13),decoration:BoxDecoration(color:m.kind==MsgKind.user?Theme.of(context).colorScheme.primaryContainer:Theme.of(context).colorScheme.surfaceContainerHighest,borderRadius:BorderRadius.circular(12)),child:Row(mainAxisSize:MainAxisSize.min,children:[Flexible(child:SelectableText(m.text)),if(m.kind==MsgKind.assistant)IconButton(tooltip:'Listen to reply',onPressed:()=>_voice.speak(m.text,locale:'en-US'),icon:const Icon(Icons.volume_up_outlined))])))])),
  if(_error.isNotEmpty)Padding(padding:const EdgeInsets.all(8),child:Text(_error,style:TextStyle(color:Theme.of(context).colorScheme.error))),
  Padding(padding:const EdgeInsets.all(12),child:Row(children:[Expanded(child:TextField(controller:_chatInput,minLines:1,maxLines:4,onSubmitted:(_)=>_send(),decoration:const InputDecoration(hintText:'Say something in English…',border:OutlineInputBorder()))),IconButton.filledTonal(onPressed:_busy?null:()=>_mic(_chatInput),icon:Icon(_listening?Icons.mic_off:Icons.mic)),IconButton.filled(onPressed:_busy?null:_send,icon:_busy?const SizedBox(width:18,height:18,child:CircularProgressIndicator(strokeWidth:2)):const Icon(Icons.send))]))
 ]);
 Widget _practiceTab()=>ListView(padding:const EdgeInsets.all(16),children:[_panel('Speaking Practice','Transcript-based CEFR, grammar, vocabulary and fluency feedback.',Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
  _drop('Focus',_focus,['Grammar','Vocabulary','Fluency','Coherence','Confidence'],(v)=>setState(()=>_focus=v!)),const SizedBox(height:12),
  TextField(controller:_practiceInput,minLines:5,maxLines:10,decoration:const InputDecoration(labelText:'Spoken response / transcript',border:OutlineInputBorder())),const SizedBox(height:10),
  Wrap(spacing:8,children:[_micButton(_practiceInput),FilledButton(onPressed:_busy?null:_practiceRun,child:const Text('Analyse speaking'))]),
  if(_confidence>0)Text('Speech recognition confidence: '+(_confidence*100).round().toString()+'% (not a pronunciation score)'),
  const SizedBox(height:12),_result(_practiceResult)
 ]))]);
 Widget _ieltsTab()=>ListView(padding:const EdgeInsets.all(16),children:[_panel('IELTS Speaking Mock Test','Parts 1–3 · indicative AI estimates, not official IELTS scores.',Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
  SegmentedButton<int>(segments:const [ButtonSegment(value:1,label:Text('Part 1')),ButtonSegment(value:2,label:Text('Part 2')),ButtonSegment(value:3,label:Text('Part 3'))],selected:{_part},onSelectionChanged:(v)=>setState(()=>_part=v.first)),
  const SizedBox(height:12),Text(_question,style:Theme.of(context).textTheme.titleMedium),const SizedBox(height:12),
  TextField(controller:_ieltsInput,minLines:5,maxLines:10,decoration:const InputDecoration(labelText:'Candidate response',border:OutlineInputBorder())),
  Wrap(spacing:8,children:[_micButton(_ieltsInput),FilledButton(onPressed:_busy?null:_ieltsRun,child:const Text('Submit response'))]),const SizedBox(height:12),_result(_ieltsResult)
 ]))]);
 Widget _pathTab()=>ListView(padding:const EdgeInsets.all(16),children:[
  _panel('Adaptive Learning Path','Choose a current level and a priority skill.',Column(children:[
   _drop('Current level',_level,['A1','A2','B1','B2','C1','C2'],(v)=>setState(()=>_level=v!)),const SizedBox(height:10),
   _drop('Priority',_focus,['Grammar','Vocabulary','Fluency','Coherence','Confidence'],(v)=>setState(()=>_focus=v!)),
   Align(alignment:AlignmentDirectional.centerEnd,child:FilledButton(onPressed:()async{final p={'currentLevel':_level,'targetLevel':_level=='A1'?'A2':_level=='A2'?'B1':_level=='B1'?'B2':_level=='B2'?'C1':'C2','dailyMinutes':20,'focus':_focus};await _store.saveLearningPath(p);if(NirCloudService.instance.currentUser!=null){try{await NirCloudService.instance.syncModuleRecords(collection:'nirvo_learning_path',localRecords:[{'id':'learning_path',...p}]);}catch(_){}}if(mounted)setState(()=>_path=p);},child:const Text('Save path'))),
   if(_path.isNotEmpty)Text('Target: '+(_path['targetLevel']??'').toString()+' · 20 minutes daily')
  ])),
  _panel('Learning Memory','NIRVO-only saved learning context.',Text('Last practice: '+(_memory['lastPracticeAt']??'Not recorded').toString()+'\nFocus areas: '+List<String>.from(_memory['focusAreas']??[]).join(', ')+'\nLocal device storage; cloud sync has not been enabled for these records.'))
 ]);
 Widget _dashboard()=>ListView(padding:const EdgeInsets.all(16),children:[
  _panel('Speaking Dashboard','Saved NIRVO activity on this device.',Wrap(spacing:24,runSpacing:14,children:[
   _stat('Sessions',_sessions.length.toString()),_stat('Current level',_level),_stat('Focus',_focus)
  ])),
  _panel('Recent Sessions','Saved speaking conversations and practice feedback.',_sessions.isEmpty?const Text('No sessions yet.'):Column(children:[for(final s in _sessions.take(25))ListTile(leading:const Icon(Icons.mic_none),title:Text((s['type']??'Speaking session').toString()),subtitle:Text((s['topic']??'').toString()+' · '+(s['createdAt']??'').toString()),onTap:()=>showDialog(context:context,builder:(_)=>AlertDialog(title:Text((s['type']??'Session').toString()),content:SingleChildScrollView(child:SelectableText((s['feedback']??'').toString())),actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('Close'))])))]))
 ]);
 Widget _stat(String label,String value)=>SizedBox(width:130,child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(value,style:Theme.of(context).textTheme.headlineSmall),Text(label,style:Theme.of(context).textTheme.bodySmall)]));
 @override Widget build(BuildContext context)=>ShellScaffold(title:'NIRVO | Speaking Intelligence',body:Column(children:[
  Padding(padding:const EdgeInsets.all(12),child:Wrap(spacing:8,runSpacing:8,children:[
   for(final t in _Tab.values)ChoiceChip(label:Text(switch(t){_Tab.chat=>'Speaking Chat',_Tab.practice=>'Practice',_Tab.ielts=>'IELTS Mock Test',_Tab.path=>'Learning Path',_Tab.dashboard=>'Dashboard'}),selected:_tab==t,onSelected:(_)=>setState(()=>_tab=t))
  ])),
  Expanded(child:switch(_tab){_Tab.chat=>_chat(),_Tab.practice=>_practiceTab(),_Tab.ielts=>_ieltsTab(),_Tab.path=>_pathTab(),_Tab.dashboard=>_dashboard()})
 ]));
}
