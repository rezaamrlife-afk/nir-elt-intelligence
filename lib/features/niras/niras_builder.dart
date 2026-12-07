import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:pdf_reader/pdf_reader.dart';
import '../../services/niras_service.dart';
import '../../services/niras_document_service.dart';
import '../../services/niras_export_service.dart';
import 'niras_models.dart';

class NirasBuilder extends StatefulWidget {
  const NirasBuilder({super.key,required this.exam,required this.onBack,required this.onSave,required this.onExport});
  final NirasExam exam; final Future<void> Function() onBack;
  final Future<void> Function(NirasExam) onSave; final Future<void> Function(NirasExam) onExport;
  @override State<NirasBuilder> createState()=>_NirasBuilderState();
}
class _NirasBuilderState extends State<NirasBuilder>{
  final api=NirasService.instance; final docs=const NirasDocumentService();
  Timer? timer; bool dirty=false,saving=false,working=false; String status='Saved'; String? progress;
  NirasExam get exam=>widget.exam;
  void changed(){dirty=true;setState(()=>status='Unsaved');timer?.cancel();timer=Timer(const Duration(milliseconds:900),save);}
  Future<void> save()async{if(!dirty||saving)return;timer?.cancel();setState(()=>saving=true);try{await widget.onSave(exam);dirty=false;setState(()=>status='Saved');}catch(_){setState(()=>status='Save failed');}finally{setState(()=>saving=false);}}
  Future<void> back()async{timer?.cancel();await save();await widget.onBack();}
  @override void dispose(){timer?.cancel();super.dispose();}
  void toast(String s,{bool error=false}){ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(s),backgroundColor:error?Theme.of(context).colorScheme.error:null));}
  Widget field(String id,String label,String value,ValueChanged<String> fn,{int lines=1})=>TextFormField(key:ValueKey(id),initialValue:value,minLines:lines==1?1:lines,maxLines:lines,onChanged:fn,decoration:InputDecoration(labelText:label,isDense:true));
  void setMeta(String k,String v){switch(k){case'title':exam.title=v;break;case'subject':exam.subject=v;break;case'level':exam.level=v;break;case'topic':exam.topic=v;break;case'book':exam.bookName=v;break;case'unit':exam.unitLesson=v;break;case'score':exam.totalScore=int.tryParse(v);break;case'time':exam.timeLimit=int.tryParse(v);break;}changed();}
  void setB(Map<String,dynamic>b,String k,dynamic v){b[k]=v;changed();}
  List<List<String>> parsePairs(String value)=>value.split('\n').where((x)=>x.trim().isNotEmpty).map((line){final p=line.split('->');return [p.first.trim(),p.length>1?p.skip(1).join('->').trim():''];}).toList();
  List<String> parseItems(String value)=>value.split('\n').map((x)=>x.trim()).where((x)=>x.isNotEmpty).toList();
  List<Map<String,dynamic>> parseReadingQuestions(String value)=>value.split('\n').map((x)=>x.trim()).where((x)=>x.isNotEmpty).map((x)=>{'id':nirasId('rq'),'text':x,'qtype':'short_answer'}).toList();
  List<Map<String,dynamic>> parseSpeakingQuestions(String value)=>value.split('\n').map((x)=>x.trim()).where((x)=>x.isNotEmpty).map((x)=>{'id':nirasId('sq'),'text':x,'type':'main'}).toList();
  Future<void> smartFill()async{
    if(exam.title.trim().isEmpty){toast('Enter an exam title first',error:true);return;}
    setState(()=>working=true);
    try{final m=await api.smartFill(exam.title);exam.subject=(m['subject']??exam.subject??'').toString();exam.topic=(m['topic']??exam.topic??'').toString();exam.bookName=(m['book_hint']??exam.bookName??'').toString();exam.level=(m['level']??exam.level??'').toString();changed();setState((){});toast('Smart Fill complete');}
    catch(e){toast(e.toString(),error:true);}finally{if(mounted)setState(()=>working=false);}
  }
  Future<void> addSection()async{final t=await showModalBottomSheet<String>(context:context,builder:(c)=>Column(mainAxisSize:MainAxisSize.min,children:[for(final x in const ['questions','reading','writing','speaking','custom'])ListTile(title:Text(x),onTap:()=>Navigator.pop(c,x))]));if(t!=null){setState(()=>exam.sections.add(NirasQuestionTypes.createSection(t)));changed();}}
  Future<void> addBlock(Map<String,dynamic>s)async{final t=await showModalBottomSheet<String>(context:context,builder:(c)=>Column(mainAxisSize:MainAxisSize.min,children:[for(final x in const ['question','instruction','passage','reading_task','writing_task','speaking_task','divider'])ListTile(title:Text(x),onTap:()=>Navigator.pop(c,x))]));if(t!=null){final a=(s['blocks'] as List?)??[];a.add(t=='question'?NirasQuestionTypes.block():NirasQuestionTypes.createBlock(t));s['blocks']=a;setState((){});changed();}}
  Widget question(Map<String,dynamic>b){
    final id=b['id'].toString(),type=(b['qtype']??'mcq').toString(),opts=List<dynamic>.from((b['options'] as List?)??['','','','']);
    return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      DropdownButtonFormField<String>(value:NirasQuestionTypes.all.contains(type)?type:'mcq',decoration:const InputDecoration(labelText:'Question type'),
        items:NirasQuestionTypes.all.map((v)=>DropdownMenuItem(value:v,child:Text(NirasQuestionTypes.labels[v]!))).toList(),onChanged:(v){if(v!=null){setB(b,'qtype',v);setState((){});}}),
      DropdownButtonFormField<String>(value:['easy','medium','hard'].contains(b['difficulty'])?b['difficulty']:'medium',decoration:const InputDecoration(labelText:'Difficulty'),
        items:const['easy','medium','hard'].map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),onChanged:(v){if(v!=null)setB(b,'difficulty',v);}),
      field('stem-'+id,'Question prompt',(b['text']??b['stem']??'').toString(),(v){setB(b,'stem',v);if(b.containsKey('text'))setB(b,'text',v);},lines:2),
      if(type=='mcq'||type=='multiple_select')...[
        for(var i=0;i<opts.length;i++)Row(children:[
          if(type=='mcq')Radio<int>(value:i,groupValue:int.tryParse((b['correct_index']??'').toString()),onChanged:(v)=>setB(b,'correct_index',v))
          else Checkbox(value:((b['correct_indices'] as List? ?? []).contains(i)),onChanged:(v){final a=List<dynamic>.from((b['correct_indices'] as List?)??[]);if(v==true)a.add(i);else a.remove(i);setB(b,'correct_indices',a);}),
          Expanded(child:field('opt-'+id+i.toString(),'Option '+String.fromCharCode(65+i),opts[i].toString(),(v){opts[i]=v;setB(b,'options',opts);})),
          if(opts.length>2)IconButton(tooltip:'Remove option',onPressed:(){opts.removeAt(i);setB(b,'options',opts);setState((){});},icon:const Icon(Icons.close,size:18)),
        ]),
        TextButton(onPressed:(){opts.add('');setB(b,'options',opts);setState((){});},child:const Text('Add option')),
      ],
      if(type=='true_false')Wrap(children:[ChoiceChip(label:const Text('True'),selected:b['correct_answer']=='true',onSelected:(_)=>setB(b,'correct_answer','true')),ChoiceChip(label:const Text('False'),selected:b['correct_answer']=='false',onSelected:(_)=>setB(b,'correct_answer','false'))]),
      if(['short_answer','fill_blank'].contains(type))field('ans-'+id,'Answer key',(b['correct_answer']??'').toString(),(v)=>setB(b,'correct_answer',v)),
      if(type=='matching')field('pairs-'+id,'Pairs (one pair per line: item -> match)',((b['pairs'] as List? ?? []).map((p)=>(p as List).join(' -> ')).join('\n')),(v)=>setB(b,'pairs',parsePairs(v)),lines:3),
      if(type=='ordering')field('items-'+id,'Items in correct order (one per line)',((b['items'] as List? ?? []).join('\n')),(v)=>setB(b,'items',parseItems(v)),lines:3),
      field('points-'+id,'Points',(b['points']??1).toString(),(v)=>setB(b,'points',int.tryParse(v)??1)),
      field('explain-'+id,'Explanation',(b['explanation']??'').toString(),(v)=>setB(b,'explanation',v),lines:2),
    ]);
  }
  Widget block(Map<String,dynamic>b){
    final type=b['type'],id=b['id'].toString();
    if(type=='question')return question(b);
    if(type=='instruction')return field('ins-'+id,'Instruction',(b['text']??'').toString(),(v)=>setB(b,'text',v),lines:3);
    if(type=='passage')return Column(children:[
      field('pt-'+id,'Passage title',(b['title']??'').toString(),(v)=>setB(b,'title',v)),
      field('pb-'+id,'Passage text',(b['text']??'').toString(),(v)=>setB(b,'text',v),lines:6),
    ]);
    if(type=='reading_task')return readingBlock(b);
    if(type=='writing_task')return writingBlock(b);
    if(type=='speaking_task')return speakingBlock(b);
    return const Divider();
  }

  Widget readingBlock(Map<String,dynamic>b){
    final qs=List<dynamic>.from((b['questions'] as List?)??[]);
    return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      field('rt-'+b['id'].toString(),'Passage title',(b['title']??'').toString(),(v)=>setB(b,'title',v)),
      field('rp-'+b['id'].toString(),'Reading passage',(b['passage']??'').toString(),(v)=>setB(b,'passage',v),lines:7),
      SwitchListTile.adaptive(contentPadding:EdgeInsets.zero,title:const Text('Number paragraphs'),
        value:b['para_numbers']==true,onChanged:(v)=>setB(b,'para_numbers',v)),
      const Divider(),
      const Text('Comprehension questions',style:TextStyle(fontWeight:FontWeight.bold)),
      for(var i=0;i<qs.length;i++)Card(child:Padding(padding:const EdgeInsets.all(10),child:Column(children:[
        Text('Question '+(i+1).toString()),
        question(qs[i] as Map<String,dynamic>),
        Align(alignment:Alignment.centerRight,child:TextButton.icon(
          onPressed:(){qs.removeAt(i);setB(b,'questions',qs);setState((){});},
          icon:const Icon(Icons.delete_outline),label:const Text('Remove'))),
      ]))),
      TextButton.icon(onPressed:(){
        final q=NirasQuestionTypes.block();q.remove('type');q['text']='';
        qs.add(q);setB(b,'questions',qs);setState((){});
      },icon:const Icon(Icons.add),label:const Text('Add comprehension question')),
      FilledButton.tonal(onPressed:()=>skill('reading',b),child:const Text('AI generate reading')),
    ]);
  }

  Widget writingBlock(Map<String,dynamic>b)=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    DropdownButtonFormField<String>(value:['task1','task2','essay','letter','report'].contains(b['task_type'])?b['task_type']:'task2',
      decoration:const InputDecoration(labelText:'Writing task type'),
      items:const['task1','task2','essay','letter','report','custom'].map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),
      onChanged:(v){if(v!=null)setB(b,'task_type',v);}),
    field('wp-'+b['id'].toString(),'Writing prompt',(b['prompt']??'').toString(),(v)=>setB(b,'prompt',v),lines:3),
    field('wi-'+b['id'].toString(),'Student instructions',(b['instructions']??'').toString(),(v)=>setB(b,'instructions',v),lines:2),
    field('wl-'+b['id'].toString(),'Word limit',(b['word_limit']??250).toString(),(v)=>setB(b,'word_limit',int.tryParse(v)??250)),
    SwitchListTile.adaptive(contentPadding:EdgeInsets.zero,title:const Text('Include scoring rubric'),
      value:b['rubric_on']==true,onChanged:(v)=>setB(b,'rubric_on',v)),
    if(b['rubric_on']==true)rubricEditor(b),
    FilledButton.tonal(onPressed:()=>skill('writing',b),child:const Text('AI generate writing')),
  ]);

  Widget speakingBlock(Map<String,dynamic>b){
    final qs=List<dynamic>.from((b['questions'] as List?)??[]);
    return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      DropdownButtonFormField<String>(value:['part1','part2','part3','custom'].contains(b['part'])?b['part']:'part2',
        decoration:const InputDecoration(labelText:'Speaking part'),
        items:const['part1','part2','part3','custom'].map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),
        onChanged:(v){if(v!=null)setB(b,'part',v);}),
      field('sp-'+b['id'].toString(),'Speaking prompt / cue card',(b['prompt']??'').toString(),(v)=>setB(b,'prompt',v),lines:3),
      field('timer-'+b['id'].toString(),'Timer seconds',(b['timer']??0).toString(),(v)=>setB(b,'timer',int.tryParse(v)??0)),
      for(var i=0;i<qs.length;i++)Row(children:[
        Expanded(child:field('sq-'+b['id'].toString()+i.toString(),'Question '+(i+1).toString(),
          (qs[i] as Map)['text']?.toString()??'',(v){(qs[i] as Map)['text']=v;setB(b,'questions',qs);})),
        SizedBox(width:125,child:DropdownButtonFormField<String>(
          value:(qs[i] as Map)['type']=='followup'?'followup':'main',
          decoration:const InputDecoration(isDense:true),
          items:const[DropdownMenuItem(value:'main',child:Text('Main')),DropdownMenuItem(value:'followup',child:Text('Follow-up'))],
          onChanged:(v){if(v!=null){(qs[i] as Map)['type']=v;setB(b,'questions',qs);}})),
      ]),
      TextButton.icon(onPressed:(){qs.add({'id':nirasId('sq'),'text':'','type':'main'});setB(b,'questions',qs);setState((){});},
        icon:const Icon(Icons.add),label:const Text('Add speaking question')),
      field('examiner-'+b['id'].toString(),'Examiner notes',(b['examiner_notes']??'').toString(),(v)=>setB(b,'examiner_notes',v),lines:2),
      SwitchListTile.adaptive(contentPadding:EdgeInsets.zero,title:const Text('Include scoring rubric'),
        value:b['rubric_on']==true,onChanged:(v)=>setB(b,'rubric_on',v)),
      if(b['rubric_on']==true)rubricEditor(b),
      FilledButton.tonal(onPressed:()=>skill('speaking',b),child:const Text('AI generate speaking')),
    ]);
  }

  Widget rubricEditor(Map<String,dynamic>b){
    final rows=List<dynamic>.from((b['rubric'] as List?)??[]);
    return Column(children:[
      for(var i=0;i<rows.length;i++)Row(children:[
        Expanded(child:Text((rows[i] as Map)['name'].toString())),
        SizedBox(width:90,child:field('rubric-'+b['id'].toString()+i.toString(),'Score',
          (rows[i] as Map)['score'].toString(),(v){(rows[i] as Map)['score']=int.tryParse(v)??0;setB(b,'rubric',rows);})),
      ]),
    ]);
  }

  void moveBlock(Map<String,dynamic>s,int index,int delta){
    final list=List<Map<String,dynamic>>.from((s['blocks'] as List? ?? []).whereType<Map>().map((e)=>Map<String,dynamic>.from(e)));
    final next=index+delta;if(next<0||next>=list.length)return;
    final item=list.removeAt(index);list.insert(next,item);s['blocks']=list;setState((){});changed();
  }
  void removeBlock(Map<String,dynamic>s,int index){
    final list=List<Map<String,dynamic>>.from((s['blocks'] as List? ?? []).whereType<Map>().map((e)=>Map<String,dynamic>.from(e)));
    list.removeAt(index);s['blocks']=list;setState((){});changed();
  }

  Future<void> aiGenerator()async{
    final topic=TextEditingController(text:exam.topic??'');String type='mixed',difficulty='medium';String targetSectionId=exam.sections.isNotEmpty?exam.sections.first['id'].toString():'';int count=5;bool busy=false;List<Map<String,dynamic>> result=[];final selected=<int>{};
    await showDialog<void>(context:context,builder:(dc)=>StatefulBuilder(builder:(c,sd){
      Future<void> go()async{sd(()=>busy=true);try{result=await api.generateQuestions(topic:topic.text,questionType:type,difficulty:difficulty,count:count);sd((){selected..clear()..addAll(List.generate(result.length,(i)=>i));});}catch(e){toast(e.toString(),error:true);}finally{sd(()=>busy=false);}}
      void insert(){final targetIndex=exam.sections.indexWhere((s)=>s['id'].toString()==targetSectionId);if(targetIndex<0){toast('Select a target section first',error:true);return;}final target=exam.sections[targetIndex];final a=(target['blocks'] as List?)??[];for(final i in selected.toList())if(i>=0&&i<result.length)a.add(NirasQuestionTypes.block(source:result[i]));target['blocks']=a;changed();Navigator.pop(dc);}
      return AlertDialog(title:const Text('AI Question Generator'),content:SizedBox(width:560,child:Column(mainAxisSize:MainAxisSize.min,children:[
        TextField(controller:topic,decoration:const InputDecoration(labelText:'Topic / passage')),
        if(exam.sections.isNotEmpty)DropdownButtonFormField<String>(value:targetSectionId,decoration:const InputDecoration(labelText:'Insert into section'),items:exam.sections.map((s)=>DropdownMenuItem(value:s['id'].toString(),child:Text((s['title']??'Section').toString()))).toList(),onChanged:(v){if(v!=null)sd(()=>targetSectionId=v);}),
        DropdownButtonFormField<String>(value:type,items:const['mixed','mcq','true_false','short_answer','fill_blank','matching','ordering','multiple_select'].map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),onChanged:(v){if(v!=null)sd(()=>type=v);}),
        DropdownButtonFormField<String>(value:difficulty,items:const['mixed','easy','medium','hard'].map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),onChanged:(v){if(v!=null)sd(()=>difficulty=v);}),
        DropdownButtonFormField<int>(value:count,items:[3,5,8,10,15,20,25,30].map((v)=>DropdownMenuItem(value:v,child:Text(v.toString()))).toList(),onChanged:(v){if(v!=null)sd(()=>count=v);}),
        if(busy)const LinearProgressIndicator(),if(result.isNotEmpty)Wrap(spacing:8,children:[TextButton(onPressed:()=>sd(()=>selected.addAll(List.generate(result.length,(i)=>i))),child:const Text('Select all')),TextButton(onPressed:()=>sd(selected.clear),child:const Text('None'))]),for(var i=0;i<result.length;i++)CheckboxListTile(value:selected.contains(i),title:Text((result[i]['stem']??'').toString()),subtitle:Text((result[i]['qtype']??'').toString()),onChanged:(v)=>sd(()=>v==true?selected.add(i):selected.remove(i))),
      ])),actions:[TextButton(onPressed:()=>Navigator.pop(dc),child:const Text('Close')),if(result.isEmpty)FilledButton(onPressed:busy?null:go,child:const Text('Generate')),if(result.isNotEmpty)FilledButton(onPressed:selected.isEmpty?null:insert,child:Text('Insert selected (${selected.length})'))]);
    }));
    topic.dispose();
  }
  Future<void> skill(String type,Map<String,dynamic>b)async{
    final topic=TextEditingController(text:exam.topic??'');
    final customExam=TextEditingController();
    String examType='IELTS Academic',level=exam.level??'B2',passageLength='medium',
      questionType='mixed',writingTaskType=(b['task_type']??'task2').toString(),
      speakingPart=(b['part']??'part2').toString();
    int questionCount=5,wordLimit=int.tryParse((b['word_limit']??250).toString())??250;
    bool rubricOn=true, busy=false;Map<String,dynamic>? result;
    const exams=['IELTS Academic','IELTS General','TOEFL iBT','Cambridge B2','Cambridge C1','Cambridge C2','General English','School Exam','Custom'];
    const levels=['A1','A2','B1','B2','C1','C2','Band 5','Band 6','Band 7','Band 8'];
    await showDialog<void>(context:context,builder:(dc)=>StatefulBuilder(builder:(c,sd){
      Future<void> go()async{
        if(examType=='Custom'&&customExam.text.trim().isEmpty){toast('Enter the custom exam name first',error:true);return;}
        sd(()=>busy=true);
        try{
          result=await api.generateSkillContent(
            skill:type,examType:examType,customExamType:customExam.text.trim(),level:level,topic:topic.text.trim(),
            passageLength:passageLength,questionCount:questionCount,questionType:questionType,includeRubric:rubricOn,
            writingTaskType:writingTaskType,wordLimit:wordLimit,speakingPart:speakingPart);
          sd((){});
        }catch(e){toast(e.toString(),error:true);}
        finally{sd(()=>busy=false);}
      }
      void insert(){
        final v=result!;
        if(type=='reading'){
          b['title']=v['title']??'';b['passage']=v['passage']??'';
          b['questions']=(v['questions'] as List? ?? []).whereType<Map>().map((q)=>{...Map<String,dynamic>.from(q),'id':q['id']??nirasId('rq')}).toList();
        }else if(type=='writing'){
          b['task_type']=v['task_type']??writingTaskType;
          b['prompt']=v['prompt']??'';b['instructions']=v['instructions']??'';
          b['word_limit']=v['word_limit']??wordLimit;b['rubric_on']=rubricOn;if(v['rubric'] is List)b['rubric']=List<Map<String,dynamic>>.from((v['rubric'] as List).whereType<Map>().map((x)=>Map<String,dynamic>.from(x)));
        }else{
          b['part']=v['part']??speakingPart;b['prompt']=v['prompt']??'';
          b['questions']=(v['questions'] as List? ?? []).whereType<Map>().map((q)=>{...Map<String,dynamic>.from(q),'id':q['id']??nirasId('sq')}).toList();b['timer']=v['timer']??b['timer']??0;
          b['examiner_notes']=v['examiner_notes']??b['examiner_notes']??'';
          b['rubric_on']=rubricOn;if(v['rubric'] is List)b['rubric']=List<Map<String,dynamic>>.from((v['rubric'] as List).whereType<Map>().map((x)=>Map<String,dynamic>.from(x)));
        }
        changed();Navigator.pop(dc);setState((){});
      }
      Widget choice(String label,String value,List<String> values,ValueChanged<String?> onChanged)=>
        DropdownButtonFormField<String>(value:values.contains(value)?value:values.first,
          decoration:InputDecoration(labelText:label),items:values.map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),onChanged:onChanged);
      return AlertDialog(title:Text('Generate '+type),content:SizedBox(width:520,
        child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
          choice('Exam type',examType,exams,(v){if(v!=null)sd(()=>examType=v);}),
          if(examType=='Custom')TextField(controller:customExam,decoration:const InputDecoration(labelText:'Custom exam name',hintText:'Enter exam name')),
          choice('CEFR / exam level',level,levels,(v){if(v!=null)sd(()=>level=v);}),
          TextField(controller:topic,decoration:const InputDecoration(labelText:'Topic / theme (optional)')),
          if(type=='reading')...[
            choice('Passage length',passageLength,['short','medium','long'],(v){if(v!=null)sd(()=>passageLength=v);}),
            DropdownButtonFormField<int>(value:questionCount,decoration:const InputDecoration(labelText:'Question count'),
              items:const[3,5,8,10].map((v)=>DropdownMenuItem(value:v,child:Text('$v'))).toList(),
              onChanged:(v){if(v!=null)sd(()=>questionCount=v);}),
            choice('Question type',questionType,['mixed','mcq','true_false','short_answer','fill_blank','matching'],(v){if(v!=null)sd(()=>questionType=v);}),
          ],
          if(type=='writing')...[
            choice('Writing task',writingTaskType,['task1','task2','essay','letter','report','custom'],(v){if(v!=null)sd(()=>writingTaskType=v);}),
            DropdownButtonFormField<int>(value:[150,250,350].contains(wordLimit)?wordLimit:250,
              decoration:const InputDecoration(labelText:'Word limit'),
              items:const[150,250,350].map((v)=>DropdownMenuItem(value:v,child:Text('$v words'))).toList(),
              onChanged:(v){if(v!=null)sd(()=>wordLimit=v);}),
          ],
          if(type=='speaking')...[
            choice('Speaking part',speakingPart,['part1','part2','part3','custom'],(v){if(v!=null)sd(()=>speakingPart=v);}),
            DropdownButtonFormField<int>(value:questionCount,decoration:const InputDecoration(labelText:'Question count'),
              items:const[3,5,7].map((v)=>DropdownMenuItem(value:v,child:Text('$v'))).toList(),
              onChanged:(v){if(v!=null)sd(()=>questionCount=v);}),
          ],
          if(type!='reading')SwitchListTile.adaptive(contentPadding:EdgeInsets.zero,title:const Text('Include scoring rubric'),value:rubricOn,onChanged:(v)=>sd(()=>rubricOn=v)),
          if(busy)const LinearProgressIndicator(),
          if(result!=null)Text(result.toString(),maxLines:5,overflow:TextOverflow.ellipsis),
        ]))),
        actions:[TextButton(onPressed:busy?null:()=>Navigator.pop(dc),child:const Text('Close')),
          if(result==null)FilledButton(onPressed:busy?null:go,child:const Text('Generate')),
          if(result!=null)FilledButton(onPressed:insert,child:const Text('Insert'))]);
    }));
    topic.dispose();customExam.dispose();
  }
  Future<({String text, int pages})?> selectPdfScope(NirasPdfAnalysis analysis) async {
    final selected = <int>{...List.generate(analysis.chapters.length, (i) => i)};
    return showDialog<({String text, int pages})>(
      context: context,
      builder: (dc) => StatefulBuilder(builder: (c, sd) => AlertDialog(
        title: const Text('Choose document scope'),
        content: SizedBox(width: 560, child: SingleChildScrollView(child: Column(
          mainAxisSize: MainAxisSize.min, children: [
            Text('${analysis.pages.length} PDF pages · ${analysis.chapters.length} detected sections'),
            Wrap(spacing: 8, children: [
              TextButton(onPressed: () => sd(() => selected.addAll(
                List.generate(analysis.chapters.length, (i) => i))),
                child: const Text('Select all')),
              TextButton(onPressed: () => sd(selected.clear),
                child: const Text('Select none')),
            ]),
            for (var i = 0; i < analysis.chapters.length; i++)
              CheckboxListTile(
                dense: true, value: selected.contains(i),
                title: Text(analysis.chapters[i].title),
                subtitle: Text('Pages ${analysis.chapters[i].startPage}–${analysis.chapters[i].endPage}'),
                onChanged: (v) => sd(() => v == true ? selected.add(i) : selected.remove(i)),
              ),
          ],
        ))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dc), child: const Text('Cancel')),
          FilledButton(
            onPressed: selected.isEmpty ? null : () {
              final text = analysis.textForChapters(selected);
              Navigator.pop(dc, (text: text, pages: analysis.pagesForChapters(selected)));
            },
            child: Text('Use selected (${selected.length})'),
          ),
        ],
      )),
    );
  }

  Future<void> source()async{
    final paste=TextEditingController();
    PlatformFile? file;
    String type='mixed',difficulty='medium',mode='auto';
    String targetSectionId=exam.sections.isNotEmpty?exam.sections.first['id'].toString():'';
    int count=10,fromPage=1,toPage=10;
    await showDialog<void>(context:context,builder:(dc)=>StatefulBuilder(builder:(c,sd){
      Future<void> pick()async{
        final r=await FilePicker.platform.pickFiles(type:FileType.custom,
          allowedExtensions:['pdf','docx','txt','md','png','jpg','jpeg','webp'],withData:true);
        if(r!=null&&r.files.isNotEmpty)sd(()=>file=r.files.first);
      }
      Future<void> go()async{
        Navigator.pop(dc);
        try{
          var text=paste.text.trim();
          var sourcePageCount=0;
          if(file!=null){
            final bytes=file!.bytes;
            if(bytes==null)throw Exception('The selected file could not be read.');
            final ext=(file!.extension??'').toLowerCase();
            String extracted;
            if(ext=='pdf'&&mode=='page_range'){
              extracted=docs.extractPdfRange(bytes,startPage:fromPage,endPage:toPage);
              sourcePageCount=toPage-fromPage+1;
            }else if(ext=='pdf'&&mode=='chapter_scope'){
              final analysis=docs.analyzePdf(bytes);
              if(analysis.pages.every((p)=>p.trim().isEmpty))throw Exception('No selectable PDF text was found. Scanned PDF OCR is not available in this native flow yet.');
              final scope=await selectPdfScope(analysis);
              if(scope==null)return;
              extracted=scope.text;sourcePageCount=scope.pages;
            }else if(ext=='pdf'){
              final r=await showDialog<String>(context:context,barrierDismissible:false,
                builder:(pc)=>Dialog(child:SizedBox(width:760,height:620,child:NirasPdfTextExtractionView(
                  bytes:bytes,onExtracted:(v)=>Navigator.pop(pc,v),onError:(v)=>Navigator.pop(pc,'ERR:'+v)))));
              if(r==null||r.startsWith('ERR:'))throw Exception(r??'PDF text extraction failed.');
              extracted=r;
              sourcePageCount=docs.analyzePdf(bytes).pages.length;
            }else if(ext=='docx'){if(mode=='page_range'||mode=='chapter_scope')throw Exception('PDF scope selection is available for PDF files only.');extracted=await docs.extractDocx(bytes);}
            else if(['png','jpg','jpeg','webp'].contains(ext)){extracted=await docs.extractImage(bytes);}
            else{extracted=docs.extractPlainText(bytes);}
            text=[text,extracted].where((v)=>v.trim().isNotEmpty).join('\n\n');
          }
          if(mode=='page_range'&&file==null)throw Exception('Select a PDF file to use page-range analysis.');
          if(mode=='chapter_scope'&&(file==null||file!.extension?.toLowerCase()!='pdf'))throw Exception('Select a PDF file to use chapter / section analysis.');
          if(text.length<80)throw Exception('Choose a readable source file or paste at least 80 characters.');
          if(sourcePageCount==0&&file!=null&&file!.extension?.toLowerCase()=='pdf'&&mode!='page_range')sourcePageCount=docs.analyzePdf(file!.bytes!).pages.length;
          setState(()=>working=true);setState(()=>progress='Analysing source document…');
          final qs=await api.generateFromDocument(content:text,questionType:type,difficulty:difficulty,count:count,processingMode:mode=='page_range'?'standard':mode,
            onProgress:(v){if(mounted)setState(()=>progress=v);});
          if(mounted)await review(qs,sourceText:text,questionType:type,difficulty:difficulty,targetSectionId:targetSectionId,sourcePageCount:sourcePageCount);
        }catch(e){if(mounted)toast(e.toString(),error:true);}
        finally{if(mounted)setState(()=>working=false);setState(()=>progress=null);}
      }
      return AlertDialog(title:const Text('Source document analysis'),
        content:SizedBox(width:560,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
          OutlinedButton.icon(onPressed:pick,icon:const Icon(Icons.attach_file),label:Text(file?.name??'Select PDF / DOCX / TXT / image')),
          if(file!=null)Text(file!.name+' · '+(file!.size/1024).toStringAsFixed(1)+' KB'),
          TextField(controller:paste,maxLines:4,decoration:const InputDecoration(labelText:'Or paste source text')),
          if(exam.sections.isNotEmpty)DropdownButtonFormField<String>(value:targetSectionId,decoration:const InputDecoration(labelText:'Insert into section'),items:exam.sections.map((s)=>DropdownMenuItem(value:s['id'].toString(),child:Text((s['title']??'Section').toString()))).toList(),onChanged:(v){if(v!=null)sd(()=>targetSectionId=v);}),
          DropdownButtonFormField<String>(value:type,decoration:const InputDecoration(labelText:'Question type'),
            items:const['mixed','mcq','true_false','short_answer','fill_blank','matching','ordering'].map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),
            onChanged:(v){if(v!=null)sd(()=>type=v);}),
          DropdownButtonFormField<String>(value:difficulty,decoration:const InputDecoration(labelText:'Difficulty'),
            items:const['mixed','easy','medium','hard'].map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),
            onChanged:(v){if(v!=null)sd(()=>difficulty=v);}),
          DropdownButtonFormField<int>(value:count,decoration:const InputDecoration(labelText:'Question count'),
            items:[3,5,8,10,15,20,30].map((v)=>DropdownMenuItem(value:v,child:Text(v.toString()))).toList(),
            onChanged:(v){if(v!=null)sd(()=>count=v);}),
          DropdownButtonFormField<String>(value:mode,decoration:const InputDecoration(labelText:'Document processing mode'),
            items:const[
              DropdownMenuItem(value:'auto',child:Text('Automatic')),
              DropdownMenuItem(value:'quick',child:Text('Quick')),
              DropdownMenuItem(value:'standard',child:Text('Standard')),
              DropdownMenuItem(value:'deep',child:Text('Deep')),
              DropdownMenuItem(value:'page_range',child:Text('PDF page range')),
              DropdownMenuItem(value:'chapter_scope',child:Text('PDF chapters / sections')),
            ],onChanged:(v){if(v!=null)sd(()=>mode=v);}),
          if(mode=='page_range')Row(children:[
            Expanded(child:TextFormField(initialValue:fromPage.toString(),keyboardType:TextInputType.number,
              decoration:const InputDecoration(labelText:'From page'),onChanged:(v)=>fromPage=int.tryParse(v)??1)),
            const SizedBox(width:12),
            Expanded(child:TextFormField(initialValue:toPage.toString(),keyboardType:TextInputType.number,
              decoration:const InputDecoration(labelText:'To page'),onChanged:(v)=>toPage=int.tryParse(v)??10)),
          ]),
        ]))),
        actions:[TextButton(onPressed:()=>Navigator.pop(dc),child:const Text('Cancel')),
          FilledButton(onPressed:go,child:const Text('Analyse & generate'))]);
    }));
    paste.dispose();
  }
  Future<void> review(List<Map<String,dynamic>> generated,{required String sourceText,required String questionType,required String difficulty,required String targetSectionId,required int sourcePageCount})async{
    final qs=generated.map((q)=>Map<String,dynamic>.from(q)).toList();
    final selected=<int>{...List.generate(qs.length,(i)=>i)};
    bool busy=false;
    Future<void> exportSource() async {
      try {
        await const NirasExportService().shareExtractedTextDocx(sourceText,
          title: exam.title.isEmpty ? 'NIRAS extracted source' : '${exam.title} source');
        toast('Source text Word export prepared');
      } catch (e) { toast(e.toString(), error: true); }
    }
    await showDialog<void>(context:context,builder:(dc)=>StatefulBuilder(builder:(c,sd){
      Future<void> regenerate(int index)async{
        sd(()=>busy=true);
        try{
          final replacement=await api.generateFromDocument(content:sourceText,questionType:qs[index]['qtype']?.toString()??questionType,
            difficulty:qs[index]['difficulty']?.toString()??difficulty,count:1,processingMode:'quick');
          if(replacement.isNotEmpty){qs[index]=replacement.first;sd((){});}
        }catch(e){toast('Regeneration failed: $e',error:true);}
        finally{sd(()=>busy=false);}
      }
      void insert(){
        final targetIndex=exam.sections.indexWhere((s)=>s['id'].toString()==targetSectionId);
        if(targetIndex<0){toast('Select a target section first',error:true);return;}
        final target=exam.sections[targetIndex];
        final a=(target['blocks'] as List?)??[];
        for(final i in selected.where((i)=>i>=0&&i<qs.length).toList())a.add(NirasQuestionTypes.block(source:qs[i]));
        target['blocks']=a;changed();Navigator.pop(dc);
      }
      return AlertDialog(title:const Text('Review generated questions'),content:SizedBox(width:650,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        Card(child:ListTile(
          leading:const Icon(Icons.analytics_outlined),
          title:const Text('Source coverage'),
          subtitle:Text('${sourcePageCount>0?'$sourcePageCount selected PDF pages':'Text source'} · ${sourceText.length} characters · ${qs.length} generated questions'),
          trailing:TextButton.icon(onPressed:exportSource,icon:const Icon(Icons.description_outlined),label:const Text('Word')),
        )),
        Wrap(spacing:8,children:[
          TextButton(onPressed:()=>sd(()=>selected.addAll(List.generate(qs.length,(i)=>i))),child:const Text('Select all')),
          TextButton(onPressed:()=>sd(selected.clear),child:const Text('Select none')),
        ]),
        for(var i=0;i<qs.length;i++)Card(child:Padding(padding:const EdgeInsets.all(8),child:Column(children:[
          CheckboxListTile(dense:true,value:selected.contains(i),title:Text('Q${i+1} · ${qs[i]['qtype']??'question'}'),subtitle:Text((qs[i]['stem']??'').toString()),
            onChanged:(v)=>sd(()=>v==true?selected.add(i):selected.remove(i))),
          Row(mainAxisAlignment:MainAxisAlignment.end,children:[
            TextButton.icon(onPressed:busy?null:()=>regenerate(i),icon:const Icon(Icons.refresh),label:const Text('Regenerate')),
            TextButton.icon(onPressed:()=>sd((){qs.removeAt(i);final shifted=selected.where((x)=>x!=i).map((x)=>x>i?x-1:x).toSet();selected..clear()..addAll(shifted);}),icon:const Icon(Icons.delete_outline),label:const Text('Delete')),
          ]),
        ]))),
        if(busy)const LinearProgressIndicator(),
      ]))),actions:[TextButton(onPressed:()=>Navigator.pop(dc),child:const Text('Discard')),FilledButton(onPressed:selected.isEmpty?null:insert,child:Text('Insert selected (${selected.length})'))]);
    }));
  }
  Future<void> preview()async{
    String mode='student';
    Future<Uint8List> pdfFuture=const NirasExportService().buildPdf(exam,teacher:false);
    await showDialog<void>(context:context,builder:(dc)=>StatefulBuilder(builder:(c,sd)=>Dialog(
      child:SizedBox(width:900,height:MediaQuery.sizeOf(c).height*.9,child:Column(children:[
        Row(children:[
          const Expanded(child:Padding(padding:EdgeInsets.all(12),child:Text('Exam preview',style:TextStyle(fontWeight:FontWeight.bold)))),
          SegmentedButton<String>(segments:const[
            ButtonSegment(value:'student',label:Text('Student')),
            ButtonSegment(value:'teacher',label:Text('Teacher key')),
          ],selected:{mode},onSelectionChanged:(v)=>sd((){
            mode=v.first;
            pdfFuture=const NirasExportService().buildPdf(exam,teacher:mode=='teacher');
          })),
          IconButton(onPressed:()=>Navigator.pop(dc),icon:const Icon(Icons.close)),
        ]),
        const Divider(height:1),
        Expanded(child:FutureBuilder<Uint8List>(future:pdfFuture,builder:(context,snapshot){
          if(snapshot.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator());
          if(snapshot.hasError)return Center(child:Text('Preview failed: '+snapshot.error.toString()));
          if(snapshot.data==null)return const Center(child:Text('No preview available'));
          return PdfViewer.fromBytes(snapshot.data!,title:'NIRAS exam preview',showSupportBadge:false,
            theme:Theme.of(context).brightness==Brightness.dark
              ?PdfViewerTheme.dark(accentColor:Theme.of(context).colorScheme.primary)
              :PdfViewerTheme.light(accentColor:Theme.of(context).colorScheme.primary));
        })),
      ])),
    )));
  }
  Future<void> export()async{
    final v=await showModalBottomSheet<String>(context:context,builder:(c)=>Column(mainAxisSize:MainAxisSize.min,children:[
      for(final e in const {'sp':'Student PDF','tp':'Teacher PDF','sw':'Student Word','tw':'Teacher Word'}.entries)ListTile(title:Text(e.value),onTap:()=>Navigator.pop(c,e.key)),
    ]));
    if(v==null)return;final teacher=v.startsWith('t'),word=v.endsWith('w');
    try{if(word)await const NirasExportService().shareDocx(exam,teacher:teacher);else await const NirasExportService().sharePdf(exam,teacher:teacher);if(exam.id!=null)await api.incrementExportCount(exam.id!,exam.exportCount);toast('Export prepared');}catch(e){toast(e.toString(),error:true);}
  }
  @override Widget build(BuildContext context){
    final wide=MediaQuery.sizeOf(context).width>1050;
    return Column(children:[
      Material(color:Theme.of(context).colorScheme.surface,child:Row(children:[
        IconButton(onPressed:back,icon:const Icon(Icons.arrow_back)),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(exam.title),Text(status,style:Theme.of(context).textTheme.labelSmall)])),
        IconButton(onPressed:preview,icon:const Icon(Icons.visibility_outlined)),IconButton(onPressed:aiGenerator,icon:const Icon(Icons.auto_awesome)),
        IconButton(onPressed:source,icon:const Icon(Icons.upload_file)),IconButton(onPressed:export,icon:const Icon(Icons.file_download)),
        FilledButton(onPressed:save,child:Text(saving?'Saving':'Save')),
      ])),
      if(working)const LinearProgressIndicator(),if(progress!=null)Text(progress!),
      Expanded(child:SingleChildScrollView(padding:const EdgeInsets.all(16),child:wide?Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
        SizedBox(width:300,child:metadata()),const SizedBox(width:16),Expanded(child:canvas()),
      ]):Column(children:[metadata(),const SizedBox(height:12),canvas()]))),
    ]);
  }
  Widget metadata()=>Card(child:Padding(padding:const EdgeInsets.all(14),child:Column(children:[
    Row(children:[const Expanded(child:Text('Exam details')),IconButton(onPressed:smartFill,icon:const Icon(Icons.auto_awesome))]),
    field('title','Title',exam.title,(v)=>setMeta('title',v)),
    field('subject','Subject',exam.subject??'',(v)=>setMeta('subject',v)),
    field('level','Level',exam.level??'',(v)=>setMeta('level',v)),
    field('book','Book',exam.bookName??'',(v)=>setMeta('book',v)),
    field('unit','Unit',exam.unitLesson??'',(v)=>setMeta('unit',v)),
    field('topic','Topic',exam.topic??'',(v)=>setMeta('topic',v)),
    field('score','Total score',exam.totalScore?.toString()??'',(v)=>setMeta('score',v)),
    field('time','Time limit',exam.timeLimit?.toString()??'',(v)=>setMeta('time',v)),
  ])));
  Widget canvas()=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    Text('Exam structure',style:Theme.of(context).textTheme.titleLarge),
    for(var i=0;i<exam.sections.length;i++)section(exam.sections[i],i),
    OutlinedButton.icon(onPressed:addSection,icon:const Icon(Icons.add),label:const Text('Add section')),
  ]);
  Widget section(Map<String,dynamic>s,int index){
    final blocks=(s['blocks'] as List? ?? []).whereType<Map<String,dynamic>>().toList();
    return Card(key:ValueKey(s['id']??index),child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      Row(children:[
        Expanded(child:field('section-'+s['id'].toString(),'Section title',(s['title']??'').toString(),(v){s['title']=v;changed();})),
        PopupMenuButton<String>(onSelected:(v){
          if(v=='up'&&index>0){final item=exam.sections.removeAt(index);exam.sections.insert(index-1,item);}
          if(v=='down'&&index<exam.sections.length-1){final item=exam.sections.removeAt(index);exam.sections.insert(index+1,item);}
          if(v=='delete')exam.sections.removeAt(index);
          setState((){});changed();
        },itemBuilder:(_)=>const[
          PopupMenuItem(value:'up',child:Text('Move section up')),
          PopupMenuItem(value:'down',child:Text('Move section down')),
          PopupMenuItem(value:'delete',child:Text('Delete section')),
        ]),
      ]),
      for(var i=0;i<blocks.length;i++)Card(child:Padding(padding:const EdgeInsets.all(10),child:Column(children:[
        Row(children:[
          Expanded(child:Text((blocks[i]['type']??'').toString())),
          IconButton(onPressed:i==0?null:()=>moveBlock(s,i,-1),icon:const Icon(Icons.arrow_upward)),
          IconButton(onPressed:i==blocks.length-1?null:()=>moveBlock(s,i,1),icon:const Icon(Icons.arrow_downward)),
          IconButton(onPressed:(){
            final list=List<Map<String,dynamic>>.from((s['blocks'] as List? ?? []).whereType<Map>().map((x)=>Map<String,dynamic>.from(x)));
            final copy=jsonDecode(jsonEncode(list[i])) as Map<String,dynamic>;
            copy['id']=nirasId('block');list.insert(i+1,copy);s['blocks']=list;setState((){});changed();
          },icon:const Icon(Icons.copy_outlined)),
          IconButton(onPressed:()=>removeBlock(s,i),icon:const Icon(Icons.delete_outline)),
        ]),
        block(blocks[i]),
      ]))),
      TextButton.icon(onPressed:()=>addBlock(s),icon:const Icon(Icons.add),label:const Text('Add block')),
    ])));
  }
}
