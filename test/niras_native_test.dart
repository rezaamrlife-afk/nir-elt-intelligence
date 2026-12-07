import 'package:flutter_test/flutter_test.dart';
import 'package:nir_academy_ai/features/niras/niras_models.dart';
import 'package:nir_academy_ai/services/niras_export_service.dart';
import 'package:archive/archive.dart';
import 'dart:convert';
import 'dart:typed_data';
import 'package:pdf/widgets.dart' as pw;
import 'package:nir_academy_ai/services/niras_document_service.dart';

void main() {
  group('NIRAS native data compatibility', () {
    test('reads the original Supabase exam row and preserves section content', () {
      final exam = NirasExam.fromRow({
        'id': 'existing-id',
        'title': 'B2 Reading',
        'subject': 'English',
        'level': 'B2',
        'book_name': 'Academic Skills',
        'unit_lesson': 'Unit 4',
        'topic': 'Climate',
        'export_count': 2,
        'content': {
          'sections': [
            {'id': 's1', 'type': 'questions', 'title': 'Questions', 'blocks': [
              {'id': 'q1', 'type': 'question', 'qtype': 'mcq', 'stem': 'Question?', 'options': ['A','B'], 'correct_index': 1}
            ]}
          ]
        }
      });
      expect(exam.id, 'existing-id');
      expect(exam.sections.single['blocks'], hasLength(1));
      expect(exam.questionCount, 1);
      expect(exam.toDatabaseRow('user-1')['content']['sections'], hasLength(1));
      expect(exam.toDatabaseRow('user-1')['user_id'], 'user-1');
    });

    test('counts questions nested in reading tasks', () {
      final exam = NirasExam(sections: [
        {'id':'s','blocks':[
          {'type':'question','points':2},
          {'type':'reading_task','questions':[{'points':1},{'points':2}]}
        ]}
      ]);
      expect(exam.questionCount, 3);
      expect(exam.calculatedScore, 5);
    });

    test('creates every original question type with stable answer fields', () {
      for (final type in NirasQuestionTypes.all) {
        final block = NirasQuestionTypes.block(type: type);
        expect(block['type'], 'question');
        expect(block['qtype'], type);
        expect(block['stem'], isA<String>());
      }
    });
  });

  group('NIRAS native exports', () {
    test('creates a Word-compatible DOCX containing reading, writing and speaking tasks', () async {
      final exam = NirasExam(title: 'Native parity', sections: [
        {'id':'s1','title':'Integrated skills','blocks':[
          {'id':'r','type':'reading_task','title':'Passage','passage':'Source passage','questions':[{'text':'What?','correct_answer':'Evidence'}]},
          {'id':'w','type':'writing_task','task_type':'task2','prompt':'Write an essay','word_limit':250},
          {'id':'sp','type':'speaking_task','part':'part2','prompt':'Describe a place','questions':[{'text':'Why?'}]},
          {'id':'q','type':'question','qtype':'matching','stem':'Match','pairs':[['A','1'],['B','2']]}
        ]}
      ]);
      final bytes = await const NirasExportService().buildDocx(exam, teacher: true);
      final archive = ZipDecoder().decodeBytes(bytes);
      final file = archive.findFile('word/document.xml');
      expect(file, isNotNull);
      final xml = utf8.decode(file!.content as List<int>);
      expect(xml, contains('Source passage'));
      expect(xml, contains('Write an essay'));
      expect(xml, contains('Describe a place'));
      expect(xml, contains('Answer key: Evidence'));
    });

    test('exports extracted source text to a valid Word document', () async {
      final exam = NirasExam(title: 'Source export', sections: [
        {'id':'source','title':'Extracted source text','blocks':[
          {'id':'text','type':'instruction','text':'Original source paragraph'}
        ]}
      ]);
      final bytes = await const NirasExportService().buildDocx(exam, teacher: false);
      final archive = ZipDecoder().decodeBytes(bytes);
      final file = archive.findFile('word/document.xml');
      expect(file, isNotNull);
      expect(utf8.decode(file!.content as List<int>), contains('Original source paragraph'));
    });

    test('creates a readable PDF signature for student and teacher copies', () async {
      final exam = NirasExam(title: 'PDF parity', sections: [
        {'id':'s1','title':'Questions','blocks':[
          {'id':'q1','type':'question','qtype':'mcq','stem':'Select one','options':['A','B'],'correct_index':1}
        ]}
      ]);
      final bytes = await const NirasExportService().buildPdf(exam, teacher: true);
      expect(utf8.decode(bytes.take(8).toList(), allowMalformed: true), startsWith('%PDF-'));
    });
  });
  group('NIRAS PDF source analysis', () {
    test('extracts only the selected inclusive page range', () async {
      final source = pw.Document();
      source.addPage(pw.Page(build: (_) => pw.Center(child: pw.Text('First page source marker'))));
      source.addPage(pw.Page(build: (_) => pw.Center(child: pw.Text('Second page source marker'))));
      source.addPage(pw.Page(build: (_) => pw.Center(child: pw.Text('Third page source marker'))));
      final bytes = Uint8List.fromList(await source.save());
      final text = const NirasDocumentService().extractPdfRange(bytes, startPage: 2, endPage: 2);
      expect(text, contains('Page 2'));
      expect(text, contains('Second page source marker'));
      expect(text, isNot(contains('First page source marker')));
      expect(text, isNot(contains('Third page source marker')));
    });

    test('detects chapter headings and filters the selected PDF scope', () async {
      final source = pw.Document();
      source.addPage(pw.Page(build: (_) => pw.Center(child: pw.Column(
        mainAxisSize: pw.MainAxisSize.min,
        children: [pw.Text('Chapter 1'), pw.Text('First chapter marker')],
      ))));
      source.addPage(pw.Page(build: (_) => pw.Center(child: pw.Column(
        mainAxisSize: pw.MainAxisSize.min,
        children: [pw.Text('Chapter 2'), pw.Text('Second chapter marker')],
      ))));
      final bytes = Uint8List.fromList(await source.save());
      final analysis = const NirasDocumentService().analyzePdf(bytes);
      expect(analysis.chapters, hasLength(2));
      expect(analysis.textForChapters({1}), contains('Second chapter marker'));
      expect(analysis.textForChapters({1}), isNot(contains('First chapter marker')));
      expect(analysis.pagesForChapters({1}), 1);
    });

    test('rejects invalid PDF page ranges', () async {
      final source = pw.Document();
      source.addPage(pw.Page(build: (_) => pw.Center(child: pw.Text('Only page'))));
      final bytes = Uint8List.fromList(await source.save());
      expect(() => const NirasDocumentService().extractPdfRange(bytes, startPage: 2, endPage: 3), throwsRangeError);
    });
  });

}
