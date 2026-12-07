  Widget speaking(Map<String,dynamic>b){
    final qs=List<dynamic>.from((b['questions'] as List?)??[]);
    return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      DropdownButtonFormField<String>(value:['part1','part2','part3','custom'].contains(b['part'])?b['part']:'part2',
        decoration:const InputDecoration(labelText:'Speaking part'),
        items:const['part1','part2','part3','custom'].map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),
        onChanged:(v){if(v!=null)setB(b,'part',v);}),
      field('sp-'+b['id'].toString(),'Speaking prompt',(b['prompt']??'').toString(),(v)=>setB(b,'prompt',v),lines:3),
      field('timer-'+b['id'].toString(),'Timer seconds',(b['timer']??0).toString(),(v)=>setB(b,'timer',int.tryParse(v)??0)),
      for(var i=0;i<qs.length;i++)Row(children:[
        Expanded(child:field('sq-'+b['id'].toString()+i.toString(),'Question '+(i+1).toString(),(qs[i] as Map)['text']?.toString()??'',
          (v){(qs[i] as Map)['text']=v;setB(b,'questions',qs);})),
        SizedBox(width:125,child:DropdownButtonFormField<String>(
          value:(qs[i] as Map)['type']=='followup'?'followup':'main',
          decoration:const InputDecoration(isDense:true),
          items:const[DropdownMenuItem(value:'main',child:Text('Main')),DropdownMenuItem(value:'followup',child:Text('Follow-up'))],
          onChanged:(v){if(v!=null){(qs[i] as Map)['type']=v;setB(b,'questions',qs);}})),
      ]),
      TextButton.icon(onPressed:(){qs.add({'id':nirasId('sq'),'text':'','type':'main'});setB(b,'questions',qs);setState((){});},
        icon:const Icon(Icons.add),label:const Text('Add speaking question')),
      field('examiner-'+b['id'].toString(),'Examiner notes',(b['examiner_notes']??'').toString(),(v)=>setB(b,'examiner_notes',v),lines:2),
      SwitchListTile(title:const Text('Include rubric'),value:b['rubric_on']==true,onChanged:(v)=>setB(b,'rubric_on',v)),
      if(b['rubric_on']==true)rubricEditor(b),
      FilledButton.tonal(onPressed:()=>skill('speaking',b),child:const Text('AI generate speaking')),
    ]);
  }
  Widget rubricEditor(Map<String,dynamic>b){
    final rows=List<dynamic>.from((b['rubric'] as List?)??[]);
    return Column(children:[
      for(var i=0;i<rows.length;i++)Row(children:[
        Expanded(child:Text((rows[i] as Map)['name'].toString())),
        SizedBox(width:90,child:field('rubric-'+b['id'].toString()+i.toString(),'Score',(rows[i] as Map)['score'].toString(),
          (v){(rows[i] as Map)['score']=int.tryParse(v)??0;setB(b,'rubric',rows);})),
      ]),
    ]);
  }
  Widget reading(Map<String,dynamic>b){
    final qs=List<dynamic>.from((b['questions'] as List?)??[]);
    return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      field('rtitle-'+b['id'].toString(),'Passage title',(b['title']??'').toString(),(v)=>setB(b,'title',v)),
      const SizedBox(height:8),
      field('rpassage-'+b['id'].toString(),'Reading passage',(b['passage']??'').toString(),(v)=>setB(b,'passage',v),lines:7),
      SwitchListTile.adaptive(contentPadding:EdgeInsets.zero,title:const Text('Number paragraphs'),
        value:b['para_numbers']==true,onChanged:(v)=>setB(b,'para_numbers',v)),
      const Divider(),
      const Text('Comprehension questions',style:TextStyle(fontWeight:FontWeight.bold)),
      for(var i=0;i<qs.length;i++)...[
        Text('Question '+(i+1).toString(),style:Theme.of(context).textTheme.labelLarge),
        question(qs[i] as Map<String,dynamic>),
        Align(alignment:Alignment.centerRight,child:TextButton.icon(
          onPressed:(){qs.removeAt(i);setB(b,'questions',qs);setState((){});},
          icon:const Icon(Icons.delete_outline),label:const Text('Remove question'))),
      ],
      TextButton.icon(onPressed:(){
        final q=NirasQuestionTypes.block();
        q.remove('type');q['text']='';
        qs.add(q);setB(b,'questions',qs);setState((){});
      },icon:const Icon(Icons.add),label:const Text('Add comprehension question')),
      FilledButton.tonal(onPressed:()=>skill('reading',b),child:const Text('AI generate reading')),
    ]);
  }
import 'dart:async';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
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
      field('stem-'+id,'Question prompt',(b['text']??b['stem']??'').toString(),(v){setB(b,'stem',v);if(b.containsKey('text'))setB(b,'text',v);},lines:2),
      if(type=='mcq'||type=='multiple_select')...[
        for(var i=0;i<opts.length;i++)Row(children:[
          if(type=='mcq')Radio<int>(value:i,groupValue:int.tryParse((b['correct_index']??'').toString()),onChanged:(v)=>setB(b,'correct_index',v))
          else Checkbox(value:((b['correct_indices'] as List? ?? []).contains(i)),onChanged:(v){final a=List<dynamic>.from((b['correct_indices'] as List?)??[]);if(v==true)a.add(i);else a.remove(i);setB(b,'correct_indices',a);}),
          Expanded(child:field('opt-'+id+i.toString(),'Option '+String.fromCharCode(65+i),opts[i].toString(),(v){opts[i]=v;setB(b,'options',opts);})),
        ]),
        TextButton(onPressed:(){opts.add('');setB(b,'options',opts);setState((){});},child:const Text('Add option')),
      ],
      if(type=='true_false')Wrap(children:[ChoiceChip(label:const Text('True'),selected:b['correct_answer']=='true',onSelected:(_)=>setB(b,'correct_answer','true')),ChoiceChip(label:const Text('False'),selected:b['correct_answer']=='false',onSelected:(_)=>setB(b,'correct_answer','false'))]),
      if(['short_answer','fill_blank'].contains(type))field('ans-'+id,'Answer key',(b['correct_answer']??'').toString(),(v)=>setB(b,'correct_answer',v)),
      if(type=='matching')field('pairs-'+id,'Pairs (one pair per line: item -> match)',((b['pairs'] as List? ?? []).map((p)=>(p as List).join(' -> ')).join('\n')),(v)=>setB(b,'pairs',parsePairs(v)),lines:3),
      if(type=='ordering')field('items-'+id,'Items in correct order (one per line)',((b['items'] as List? ?? []).join('\n')),(v)=>setB(b,'items',parseItems(v)),lines:3),
      field('points-'+id,'Points',(b['points']??1).toString(),(v)=>setB(b,'points',int.tryParse(v)??1)),
      DropdownButtonFormField<String>(value:['','easy','medium','hard'].contains(b['difficulty'])?(b['difficulty']??'') as String:'',decoration:const InputDecoration(labelText:'Difficulty'),items:const[DropdownMenuItem(value:'',child:Text('Not set')),DropdownMenuItem(value:'easy',child:Text('Easy')),DropdownMenuItem(value:'medium',child:Text('Medium')),DropdownMenuItem(value:'hard',child:Text('Hard'))],onChanged:(v){if(v!=null)setB(b,'difficulty',v);}),
      field('explain-'+id,'Explanation',(b['explanation']??'').toString(),(v)=>setB(b,'explanation',v),lines:2),
    ]);
  }
  Widget block(Map<String,dynamic>b){
    final type=b['type'],id=b['id'].toString();
    if(type=='question')return question(b);
    if(type=='instruction')return field('ins-'+id,'Instruction',(b['text']??'').toString(),(v)=>setB(b,'text',v),lines:3);
    if(type=='passage')return Column(children:[field('pt-'+id,'Title',(b['title']??'').toString(),(v)=>setB(b,'title',v)),field('pb-'+id,'Passage',(b['text']??'').toString(),(v)=>setB(b,'text',v),lines:6)]);
    if(type=='reading_task')return Column(children:[
      field('rt-'+id,'Passage title',(b['title']??'').toString(),(v)=>setB(b,'title',v)),
      field('rp-'+id,'Passage',(b['passage']??'').toString(),(v)=>setB(b,'passage',v),lines:6),
      field('rq-'+id,'Comprehension questions (one per line)',((b['questions'] as List? ?? []).map((q)=>q['text']).join('\n')),(v)=>setB(b,'questions',parseReadingQuestions(v)),lines:4),
      FilledButton.tonal(onPressed:()=>skill('reading',b),child:const Text('AI generate reading')),
    ]);
    if(type=='writing_task')return Column(children:[
      field('wp-'+id,'Writing prompt',(b['prompt']??'').toString(),(v)=>setB(b,'prompt',v),lines:3),
      field('wi-'+id,'Instructions',(b['instructions']??'').toString(),(v)=>setB(b,'instructions',v),lines:2),
      field('wl-'+id,'Word limit',(b['word_limit']??250).toString(),(v)=>setB(b,'word_limit',int.tryParse(v)??250)),
      SwitchListTile(title:const Text('Include rubric'),value:b['rubric_on']==true,onChanged:(v)=>setB(b,'rubric_on',v)),
      FilledButton.tonal(onPressed:()=>skill('writing',b),child:const Text('AI generate writing')),
    ]);
    if(type=='speaking_task')return Column(children:[
      field('sp-'+id,'Speaking prompt',(b['prompt']??'').toString(),(v)=>setB(b,'prompt',v),lines:3),
      field('sq-'+id,'Questions (one per line)',((b['questions'] as List? ?? []).map((q)=>q['text']).join('\n')),(v)=>setB(b,'questions',parseSpeakingQuestions(v)),lines:3),
      field('timer-'+id,'Timer seconds',(b['timer']??0).toString(),(v)=>setB(b,'timer',int.tryParse(v)??0)),
      SwitchListTile(title:const Text('Include rubric'),value:b['rubric_on']==true,onChanged:(v)=>setB(b,'rubric_on',v)),
      FilledButton.tonal(onPressed:()=>skill('speaking',b),child:const Text('AI generate speaking')),
    ]);
    return const Divider();
  }
  Future<void> aiGenerator()async{
    final topic=TextEditingController(text:exam.topic??'');String type='mixed',difficulty='medium';int count=5;bool busy=false;List<Map<String,dynamic>> result=[];
    await showDialog<void>(context:context,builder:(dc)=>StatefulBuilder(builder:(c,sd){
      Future<void> go()async{sd(()=>busy=true);try{result=await api.generateQuestions(topic:topic.text,questionType:type,difficulty:difficulty,count:count);sd((){});}catch(e){toast(e.toString(),error:true);}finally{sd(()=>busy=false);}}
      void insert(){if(exam.sections.isEmpty){toast('Add a section first',error:true);return;}final a=(exam.sections.first['blocks'] as List?)??[];for(final q in result)a.add(NirasQuestionTypes.block(source:q));exam.sections.first['blocks']=a;changed();Navigator.pop(dc);}
      return AlertDialog(title:const Text('AI Question Generator'),content:SizedBox(width:560,child:Column(mainAxisSize:MainAxisSize.min,children:[
        TextField(controller:topic,decoration:const InputDecoration(labelText:'Topic / passage')),
        DropdownButtonFormField<String>(value:type,items:const['mixed','mcq','true_false','short_answer','fill_blank','matching','ordering','multiple_select'].map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),onChanged:(v){if(v!=null)sd(()=>type=v);}),
        DropdownButtonFormField<String>(value:difficulty,items:const['easy','medium','hard'].map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),onChanged:(v){if(v!=null)sd(()=>difficulty=v);}),
        DropdownButtonFormField<int>(value:count,items:[3,5,8,10,15,20].map((v)=>DropdownMenuItem(value:v,child:Text(v.toString()))).toList(),onChanged:(v){if(v!=null)sd(()=>count=v);}),
        if(busy)const LinearProgressIndicator(),for(final q in result)ListTile(title:Text((q['stem']??'').toString()),subtitle:Text((q['qtype']??'').toString())),
      ])),actions:[TextButton(onPressed:()=>Navigator.pop(dc),child:const Text('Close')),if(result.isEmpty)FilledButton(onPressed:busy?null:go,child:const Text('Generate')),if(result.isNotEmpty)FilledButton(onPressed:insert,child:const Text('Insert all'))]);
    }));
    topic.dispose();
  }
  Future<void> skill(String type,Map<String,dynamic>b)async{
    final topic=TextEditingController(text:exam.topic??'');String level=exam.level??'B2';bool busy=false;Map<String,dynamic>? result;
    await showDialog<void>(context:context,builder:(dc)=>StatefulBuilder(builder:(c,sd){
      Future<void> go()async{sd(()=>busy=true);try{result=await api.generateSkillContent(skill:type,examType:'IELTS Academic',level:level,topic:topic.text);sd((){});}catch(e){toast(e.toString(),error:true);}finally{sd(()=>busy=false);}}
      void insert(){final v=result!;if(type=='reading'){b['title']=v['title']??'';b['passage']=v['passage']??'';b['questions']=v['questions']??[];}else{b['prompt']=v['prompt']??'';b['instructions']=v['instructions']??'';b['questions']=v['questions']??[];b['rubric_on']=true;}changed();Navigator.pop(dc);setState((){});}
      return AlertDialog(title:Text('Generate '+type),content:Column(mainAxisSize:MainAxisSize.min,children:[
        TextField(controller:topic,decoration:const InputDecoration(labelText:'Topic')),
        DropdownButtonFormField<String>(value:level,items:const['A1','A2','B1','B2','C1','C2'].map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),onChanged:(v){if(v!=null)sd(()=>level=v);}),
        if(busy)const LinearProgressIndicator(),if(result!=null)Text(result.toString(),maxLines:5,overflow:TextOverflow.ellipsis),
      ]),actions:[TextButton(onPressed:()=>Navigator.pop(dc),child:const Text('Close')),if(result==null)FilledButton(onPressed:busy?null:go,child:const Text('Generate')),if(result!=null)FilledButton(onPressed:insert,child:const Text('Insert'))]);
    }));
    topic.dispose();
  }
  Future<void> source() async {
    final paste = TextEditingController();
    PlatformFile? file;
    String type = 'mixed', difficulty = 'medium';
    int count = 10;
    await showDialog<void>(
      context: context,
      builder: (dc) => StatefulBuilder(builder: (c, sd) {
        Future<void> pick() async {
          final r = await FilePicker.platform.pickFiles(
            type: FileType.custom,
            allowedExtensions: ['pdf','docx','txt','md','png','jpg','jpeg','webp'],
            withData: true,
          );
          if (r != null && r.files.isNotEmpty) sd(() => file = r.files.first);
        }
        Future<void> go() async {
          Navigator.pop(dc);
          try {
            var text = paste.text.trim();
            if (file != null) {
              final bytes = file!.bytes;
              if (bytes == null) throw Exception('The selected file could not be read.');
              final ext = (file!.extension ?? '').toLowerCase();
              String extracted;
              if (ext == 'pdf') {
                final r = await showDialog<String>(
                  context: context,
                  barrierDismissible: false,
                  builder: (pc) => Dialog(child: SizedBox(
                    width: 760, height: 620,
                    child: NirasPdfTextExtractionView(
                      bytes: bytes,
                      onExtracted: (v) => Navigator.pop(pc, v),
                      onError: (v) => Navigator.pop(pc, 'ERR:' + v),
                    ),
                  )),
                );
                if (r == null || r.startsWith('ERR:')) throw Exception(r ?? 'PDF extraction failed.');
                extracted = r;
              } else if (ext == 'docx') {
                extracted = await docs.extractDocx(bytes);
              } else if (['png','jpg','jpeg','webp'].contains(ext)) {
                extracted = await docs.extractImage(bytes);
              } else {
                extracted = docs.extractPlainText(bytes);
              }
              text = [text, extracted].where((v) => v.trim().isNotEmpty).join('\n\n');
            }
            if (text.length < 80) throw Exception('Choose a readable source document or paste at least 80 characters.');
            setState(() { working = true; progress = 'Analysing source…'; });
            final qs = await api.generateFromDocument(
              content: text,
              questionType: type,
              difficulty: difficulty,
              count: count,
              onProgress: (v) { if (mounted) setState(() => progress = v); },
            );
            if (mounted) await review(qs);
          } catch (e) {
            if (mounted) toast(e.toString(), error: true);
          } finally {
            if (mounted) setState(() { working = false; progress = null; });
          }
        }
        return AlertDialog(
          title: const Text('Source document analysis'),
          content: SizedBox(width: 560, child: SingleChildScrollView(child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              OutlinedButton.icon(
                onPressed: pick,
                icon: const Icon(Icons.attach_file),
                label: Text(file?.name ?? 'Select PDF / DOCX / TXT / image'),
              ),
              if (file != null) Text(file!.name + ' · ' + (file!.size / 1024).toStringAsFixed(1) + ' KB'),
              TextField(controller: paste, maxLines: 4,
                decoration: const InputDecoration(labelText: 'Or paste source text')),
              DropdownButtonFormField<String>(
                value: type,
                decoration: const InputDecoration(labelText: 'Question type'),
                items: const ['mixed','mcq','true_false','short_answer','fill_blank','matching','ordering']
                  .map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
                onChanged: (v) { if (v != null) sd(() => type = v); },
              ),
              DropdownButtonFormField<String>(
                value: difficulty,
                decoration: const InputDecoration(labelText: 'Difficulty'),
                items: const ['easy','medium','hard']
                  .map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
                onChanged: (v) { if (v != null) sd(() => difficulty = v); },
              ),
              DropdownButtonFormField<int>(
                value: count,
                decoration: const InputDecoration(labelText: 'Question count'),
                items: [5,10,15,20,30].map((v) => DropdownMenuItem(value: v, child: Text(v.toString()))).toList(),
                onChanged: (v) { if (v != null) sd(() => count = v); },
              ),
            ],
          ))),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dc), child: const Text('Cancel')),
            FilledButton(onPressed: go, child: const Text('Analyse & generate')),
          ],
        );
      }),
    );
    paste.dispose();
  }
  Future<void> review(List<Map<String,dynamic>> qs)async{
    final selected=<int>{...List.generate(qs.length,(i)=>i)};
    await showDialog<void>(context:context,builder:(dc)=>StatefulBuilder(builder:(c,sd){
      void insert(){if(exam.sections.isEmpty){toast('Add a section first',error:true);return;}final a=(exam.sections.first['blocks'] as List?)??[];for(final i in selected)a.add(NirasQuestionTypes.block(source:qs[i]));exam.sections.first['blocks']=a;changed();Navigator.pop(dc);}
      return AlertDialog(title:const Text('Review generated questions'),content:SizedBox(width:600,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        for(var i=0;i<qs.length;i++)CheckboxListTile(value:selected.contains(i),title:Text((qs[i]['stem']??'').toString()),onChanged:(v)=>sd((){if(v==true)selected.add(i);else selected.remove(i);})),
      ]))),actions:[TextButton(onPressed:()=>Navigator.pop(dc),child:const Text('Discard')),FilledButton(onPressed:insert,child:const Text('Insert selected'))]);
    }));
  }
  Future<void> preview() async {
    String mode = 'student';
    await showDialog<void>(
      context: context,
      builder: (dc) => StatefulBuilder(
        builder: (c, sd) => Dialog(
          child: SizedBox(
            width: 900,
            height: MediaQuery.sizeOf(c).height * .9,
            child: Column(children: [
              Row(children: [
                const Expanded(child: Padding(
                  padding: EdgeInsets.all(12),
                  child: Text('Exam preview', style: TextStyle(fontWeight: FontWeight.bold)),
                )),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'student', label: Text('Student')),
                    ButtonSegment(value: 'teacher', label: Text('Teacher key')),
                  ],
                  selected: {mode},
                  onSelectionChanged: (v) => sd(() => mode = v.first),
                ),
                IconButton(onPressed: () => Navigator.pop(dc), icon: const Icon(Icons.close)),
              ]),
              const Divider(height: 1),
              Expanded(child: PdfPreview(
                build: (_) => const NirasExportService().buildPdf(exam, teacher: mode == 'teacher'),
                canChangeOrientation: false,
                canChangePageFormat: false,
                allowPrinting: true,
                allowSharing: true,
              )),
            ]),
          ),
        ),
      ),
    );
  }
import 'dart:async';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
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
      field('stem-'+id,'Question prompt',(b['stem']??'').toString(),(v)=>setB(b,'stem',v),lines:2),
      if(type=='mcq'||type=='multiple_select')...[
        for(var i=0;i<opts.length;i++)Row(children:[
          if(type=='mcq')Radio<int>(value:i,groupValue:int.tryParse((b['correct_index']??'').toString()),onChanged:(v)=>setB(b,'correct_index',v))
          else Checkbox(value:((b['correct_indices'] as List? ?? []).contains(i)),onChanged:(v){final a=List<dynamic>.from((b['correct_indices'] as List?)??[]);if(v==true)a.add(i);else a.remove(i);setB(b,'correct_indices',a);}),
          Expanded(child:field('opt-'+id+i.toString(),'Option '+String.fromCharCode(65+i),opts[i].toString(),(v){opts[i]=v;setB(b,'options',opts);})),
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
    if(type=='passage')return Column(children:[field('pt-'+id,'Title',(b['title']??'').toString(),(v)=>setB(b,'title',v)),field('pb-'+id,'Passage',(b['text']??'').toString(),(v)=>setB(b,'text',v),lines:6)]);
    if(type=='reading_task')return Column(children:[
      field('rt-'+id,'Passage title',(b['title']??'').toString(),(v)=>setB(b,'title',v)),
      field('rp-'+id,'Passage',(b['passage']??'').toString(),(v)=>setB(b,'passage',v),lines:6),
      field('rq-'+id,'Comprehension questions (one per line)',((b['questions'] as List? ?? []).map((q)=>q['text']).join('\n')),(v)=>setB(b,'questions',parseReadingQuestions(v)),lines:4),
      FilledButton.tonal(onPressed:()=>skill('reading',b),child:const Text('AI generate reading')),
    ]);
    if(type=='writing_task')return Column(children:[
      field('wp-'+id,'Writing prompt',(b['prompt']??'').toString(),(v)=>setB(b,'prompt',v),lines:3),
      field('wi-'+id,'Instructions',(b['instructions']??'').toString(),(v)=>setB(b,'instructions',v),lines:2),
      field('wl-'+id,'Word limit',(b['word_limit']??250).toString(),(v)=>setB(b,'word_limit',int.tryParse(v)??250)),
      SwitchListTile(title:const Text('Include rubric'),value:b['rubric_on']==true,onChanged:(v)=>setB(b,'rubric_on',v)),
      FilledButton.tonal(onPressed:()=>skill('writing',b),child:const Text('AI generate writing')),
    ]);
    if(type=='speaking_task')return Column(children:[
      field('sp-'+id,'Speaking prompt',(b['prompt']??'').toString(),(v)=>setB(b,'prompt',v),lines:3),
      field('sq-'+id,'Questions (one per line)',((b['questions'] as List? ?? []).map((q)=>q['text']).join('\n')),(v)=>setB(b,'questions',parseSpeakingQuestions(v)),lines:3),
      field('timer-'+id,'Timer seconds',(b['timer']??0).toString(),(v)=>setB(b,'timer',int.tryParse(v)??0)),
      SwitchListTile(title:const Text('Include rubric'),value:b['rubric_on']==true,onChanged:(v)=>setB(b,'rubric_on',v)),
      FilledButton.tonal(onPressed:()=>skill('speaking',b),child:const Text('AI generate speaking')),
    ]);
    return const Divider();
  }
  Future<void> aiGenerator()async{
    final topic=TextEditingController(text:exam.topic??'');String type='mixed',difficulty='medium';int count=5;bool busy=false;List<Map<String,dynamic>> result=[];
    await showDialog<void>(context:context,builder:(dc)=>StatefulBuilder(builder:(c,sd){
      Future<void> go()async{sd(()=>busy=true);try{result=await api.generateQuestions(topic:topic.text,questionType:type,difficulty:difficulty,count:count);sd((){});}catch(e){toast(e.toString(),error:true);}finally{sd(()=>busy=false);}}
      void insert(){if(exam.sections.isEmpty){toast('Add a section first',error:true);return;}final a=(exam.sections.first['blocks'] as List?)??[];for(final q in result)a.add(NirasQuestionTypes.block(source:q));exam.sections.first['blocks']=a;changed();Navigator.pop(dc);}
      return AlertDialog(title:const Text('AI Question Generator'),content:SizedBox(width:560,child:Column(mainAxisSize:MainAxisSize.min,children:[
        TextField(controller:topic,decoration:const InputDecoration(labelText:'Topic / passage')),
        DropdownButtonFormField<String>(value:type,items:const['mixed','mcq','true_false','short_answer','fill_blank','matching','ordering','multiple_select'].map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),onChanged:(v){if(v!=null)sd(()=>type=v);}),
        DropdownButtonFormField<String>(value:difficulty,items:const['easy','medium','hard'].map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),onChanged:(v){if(v!=null)sd(()=>difficulty=v);}),
        DropdownButtonFormField<int>(value:count,items:[3,5,8,10,15,20].map((v)=>DropdownMenuItem(value:v,child:Text(v.toString()))).toList(),onChanged:(v){if(v!=null)sd(()=>count=v);}),
        if(busy)const LinearProgressIndicator(),for(final q in result)ListTile(title:Text((q['stem']??'').toString()),subtitle:Text((q['qtype']??'').toString())),
      ])),actions:[TextButton(onPressed:()=>Navigator.pop(dc),child:const Text('Close')),if(result.isEmpty)FilledButton(onPressed:busy?null:go,child:const Text('Generate')),if(result.isNotEmpty)FilledButton(onPressed:insert,child:const Text('Insert all'))]);
    }));
    topic.dispose();
  }
  Future<void> skill(String type,Map<String,dynamic>b)async{
    final topic=TextEditingController(text:exam.topic??'');String level=exam.level??'B2';bool busy=false;Map<String,dynamic>? result;
    await showDialog<void>(context:context,builder:(dc)=>StatefulBuilder(builder:(c,sd){
      Future<void> go()async{sd(()=>busy=true);try{result=await api.generateSkillContent(skill:type,examType:'IELTS Academic',level:level,topic:topic.text);sd((){});}catch(e){toast(e.toString(),error:true);}finally{sd(()=>busy=false);}}
      void insert(){final v=result!;if(type=='reading'){b['title']=v['title']??'';b['passage']=v['passage']??'';b['questions']=v['questions']??[];}else{b['prompt']=v['prompt']??'';b['instructions']=v['instructions']??'';b['questions']=v['questions']??[];b['rubric_on']=true;}changed();Navigator.pop(dc);setState((){});}
      return AlertDialog(title:Text('Generate '+type),content:Column(mainAxisSize:MainAxisSize.min,children:[
        TextField(controller:topic,decoration:const InputDecoration(labelText:'Topic')),
        DropdownButtonFormField<String>(value:level,items:const['A1','A2','B1','B2','C1','C2'].map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),onChanged:(v){if(v!=null)sd(()=>level=v);}),
        if(busy)const LinearProgressIndicator(),if(result!=null)Text(result.toString(),maxLines:5,overflow:TextOverflow.ellipsis),
      ]),actions:[TextButton(onPressed:()=>Navigator.pop(dc),child:const Text('Close')),if(result==null)FilledButton(onPressed:busy?null:go,child:const Text('Generate')),if(result!=null)FilledButton(onPressed:insert,child:const Text('Insert'))]);
    }));
    topic.dispose();
  }
  Future<void> source()async{
    final paste=TextEditingController();PlatformFile? file;
    await showDialog<void>(context:context,builder:(dc)=>StatefulBuilder(builder:(c,sd){
      Future<void> pick()async{final r=await FilePicker.platform.pickFiles(type:FileType.custom,allowedExtensions:['pdf','docx','txt','png','jpg','jpeg','webp'],withData:true);if(r!=null&&r.files.isNotEmpty)sd(()=>file=r.files.first);}
      Future<void> go()async{Navigator.pop(dc);try{var text=paste.text;if(file!=null){final bytes=file!.bytes!;final ext=file!.extension!.toLowerCase();if(ext=='pdf'){final r=await showDialog<String>(context:context,barrierDismissible:false,builder:(pc)=>Dialog(child:SizedBox(width:750,height:600,child:NirasPdfTextExtractionView(bytes:bytes,onExtracted:(v)=>Navigator.pop(pc,v),onError:(v)=>Navigator.pop(pc,'ERR:'+v)))));if(r==null||r.startsWith('ERR:'))throw Exception(r??'PDF extraction failed');text+='\n'+r;}else if(ext=='docx'){text+='\n'+await docs.extractDocx(bytes);}else if(['png','jpg','jpeg','webp'].contains(ext)){text+='\n'+await docs.extractImage(bytes);}else{text+='\n'+docs.extractPlainText(bytes);}}
        setState(()=>working=true);setState(()=>progress='Analysing source…');final qs=await api.generateFromDocument(content:text,questionType:'mixed',difficulty:'medium',count:10,onProgress:(v){if(mounted)setState(()=>progress=v);});if(mounted)await review(qs);
      }catch(e){toast(e.toString(),error:true);}finally{if(mounted)setState(()=>working=false);setState(()=>progress=null);}}
      return AlertDialog(title:const Text('Source document'),content:Column(mainAxisSize:MainAxisSize.min,children:[
        OutlinedButton.icon(onPressed:pick,icon:const Icon(Icons.attach_file),label:Text(file?.name??'Select PDF / DOCX / TXT / image')),
        TextField(controller:paste,maxLines:4,decoration:const InputDecoration(labelText:'Or paste text')),
      ]),actions:[TextButton(onPressed:()=>Navigator.pop(dc),child:const Text('Cancel')),FilledButton(onPressed:go,child:const Text('Analyse & generate'))]);
    }));
    paste.dispose();
  }
  Future<void> review(List<Map<String,dynamic>> qs)async{
    final selected=<int>{...List.generate(qs.length,(i)=>i)};
    await showDialog<void>(context:context,builder:(dc)=>StatefulBuilder(builder:(c,sd){
      void insert(){if(exam.sections.isEmpty){toast('Add a section first',error:true);return;}final a=(exam.sections.first['blocks'] as List?)??[];for(final i in selected)a.add(NirasQuestionTypes.block(source:qs[i]));exam.sections.first['blocks']=a;changed();Navigator.pop(dc);}
      return AlertDialog(title:const Text('Review generated questions'),content:SizedBox(width:600,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        for(var i=0;i<qs.length;i++)CheckboxListTile(value:selected.contains(i),title:Text((qs[i]['stem']??'').toString()),onChanged:(v)=>sd((){if(v==true)selected.add(i);else selected.remove(i);})),
      ]))),actions:[TextButton(onPressed:()=>Navigator.pop(dc),child:const Text('Discard')),FilledButton(onPressed:insert,child:const Text('Insert selected'))]);
    }));
  }
  Future<void> preview()async{
    String mode='student';
    await showDialog<void>(context:context,builder:(dc)=>StatefulBuilder(builder:(c,sd)=>Dialog(child:SizedBox(width:850,height:MediaQuery.sizeOf(c).height*.85,child:Column(children:[
      Row(children:[const Expanded(child:Text('Exam preview')),SegmentedButton<String>(segments:const[ButtonSegment(value:'student',label:Text('Student')),ButtonSegment(value:'teacher',label:Text('Teacher'))],selected:{mode},onSelectionChanged:(v)=>sd(()=>mode=v.first)),IconButton(onPressed:()=>Navigator.pop(dc),icon:const Icon(Icons.close))]),
      Expanded(child:ListView(padding:const EdgeInsets.all(20),children:[
        Text(exam.title,style:Theme.of(c).textTheme.headlineMedium),
        for(final s in exam.sections)...[
          Text((s['title']??'').toString(),style:Theme.of(c).textTheme.titleLarge),
          for(final b in (s['blocks'] as List? ?? []).whereType<Map>())Text((b['stem']??b['passage']??b['prompt']??b['text']??'').toString()),
        ],
      ])),
    ])))));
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
    final blocks=(s['blocks'] as List? ?? []).whereType<Map>().map((x)=>Map<String,dynamic>.from(x)).toList();
    return Card(key:ValueKey(s['id']??index),child:Padding(padding:const EdgeInsets.all(12),child:Column(children:[
      field('section-'+s['id'].toString(),'Section title',(s['title']??'').toString(),(v){s['title']=v;changed();}),
      for(var i=0;i<blocks.length;i++)Card(child:Padding(padding:const EdgeInsets.all(10),child:Column(children:[
        Row(children:[Expanded(child:Text((blocks[i]['type']??'').toString())),IconButton(onPressed:()=>moveBlock(s,i,-1),icon:const Icon(Icons.arrow_upward)),IconButton(onPressed:()=>moveBlock(s,i,1),icon:const Icon(Icons.arrow_downward)),IconButton(onPressed:()=>removeBlock(s,i),icon:const Icon(Icons.delete_outline))]),
        block(blocks[i]),
      ]))),
      TextButton.icon(onPressed:()=>addBlock(s),icon:const Icon(Icons.add),label:const Text('Add block')),
    ])));
  }
}
