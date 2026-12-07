import 'dart:convert';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:cross_file/cross_file.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import '../features/niras/niras_models.dart';

class NirasExportService {
  const NirasExportService();

  Future<Uint8List> buildPdf(NirasExam exam, {required bool teacher}) async {
    final doc = pw.Document();
    doc.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(42),
      header: (ctx) => pw.Container(alignment: pw.Alignment.centerRight,
        margin: const pw.EdgeInsets.only(bottom: 18),
        child: pw.Text('NIRAS | ${teacher ? 'TEACHER KEY' : 'STUDENT COPY'}',
          style: pw.TextStyle(fontSize: 8, color: PdfColors.grey600))),
      footer: (ctx) => pw.Container(alignment: pw.Alignment.center,
        margin: const pw.EdgeInsets.only(top: 18),
        child: pw.Text('Page ${ctx.pageNumber} of ${ctx.pagesCount}',
          style: pw.TextStyle(fontSize: 8, color: PdfColors.grey600))),
      build: (_) => _pdfContent(exam, teacher),
    ));
    return doc.save();
  }

  List<pw.Widget> _pdfContent(NirasExam exam, bool teacher) {
    final out = <pw.Widget>[
      pw.Text(exam.title.isEmpty ? 'Exam' : exam.title,
        style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold)),
      pw.SizedBox(height: 8),
      pw.Text([
        if ((exam.subject ?? '').isNotEmpty) exam.subject!,
        if ((exam.level ?? '').isNotEmpty) exam.level!,
        if ((exam.topic ?? '').isNotEmpty) exam.topic!,
        if (exam.totalScore != null) 'Total score: ${exam.totalScore}',
        if (exam.timeLimit != null) 'Time: ${exam.timeLimit} min',
      ].join(' | '), style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700)),
      if ((exam.bookName ?? '').isNotEmpty || (exam.unitLesson ?? '').isNotEmpty)
        pw.Text([
          if ((exam.bookName ?? '').isNotEmpty) 'Book: ${exam.bookName}',
          if ((exam.unitLesson ?? '').isNotEmpty) 'Unit: ${exam.unitLesson}',
        ].join(' | '), style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
      pw.SizedBox(height: 14),
    ];
    var number = 0;
    for (final section in exam.sections) {
      out.add(pw.Container(width: double.infinity,
        padding: const pw.EdgeInsets.symmetric(vertical: 7, horizontal: 10),
        margin: const pw.EdgeInsets.only(top: 12, bottom: 8),
        color: PdfColors.grey200,
        child: pw.Text((section['title'] ?? 'Section').toString(),
          style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold))));
      final blocks = section['blocks'];
      if (blocks is! List) continue;
      for (final raw in blocks.whereType<Map>()) {
        final b = Map<String, dynamic>.from(raw);
        switch (b['type']) {
          case 'instruction':
            out.add(pw.Text((b['text'] ?? '').toString(),
              style: pw.TextStyle(fontSize: 10, fontStyle: pw.FontStyle.italic)));
            break;
          case 'passage':
            out.addAll(_passage(b['title']?.toString() ?? '', b['text']?.toString() ?? ''));
            break;
          case 'reading_task':
            out.addAll(_passage(b['title']?.toString() ?? '', b['passage']?.toString() ?? '', numberParagraphs: b['para_numbers'] == true));
            final qs = b['questions'];
            if (qs is List) for (final rawQuestion in qs.whereType<Map>()) {
              number++;
              final question = Map<String, dynamic>.from(rawQuestion);
              question['stem'] = question['text'] ?? question['stem'] ?? '';
              out.addAll(_question(question, number, teacher));
            }
            break;
          case 'writing_task':
            out.addAll(_writing(b, teacher));
            break;
          case 'speaking_task':
            out.addAll(_speaking(b, teacher));
            break;
          case 'question':
            number++;
            out.addAll(_question(b, number, teacher));
            break;
          case 'divider':
            out.add(pw.Divider());
            break;
        }
      }
    }
    return out;
  }

  String _formatPassage(String text, bool numbered) {
    if (!numbered) return text;
    final paragraphs = text.split(RegExp(r'\n\s*\n')).where((p) => p.trim().isNotEmpty).toList();
    return paragraphs.asMap().entries.map((entry) {
      final index = entry.key;
      final label = index < 26 ? String.fromCharCode(65 + index) : (index + 1).toString();
      return '$label. ${entry.value.trim()}';
    }).join('\n\n');
  }

  List<pw.Widget> _passage(String title, String text, {bool numberParagraphs = false}) {
    final formatted = _formatPassage(text, numberParagraphs);
    return [
      if (title.trim().isNotEmpty) pw.Text(title, style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
      if (formatted.trim().isNotEmpty) pw.Padding(padding: const pw.EdgeInsets.only(top: 5, bottom: 10),
        child: pw.Text(formatted, style: const pw.TextStyle(fontSize: 10, lineSpacing: 3))),
    ];
  }

  List<pw.Widget> _question(Map<String, dynamic> q, int number, bool teacher) {
    final out = <pw.Widget>[
      pw.Text('$number. ${q['stem'] ?? ''}', style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
    ];
    final type = q['qtype'];
    if (type == 'mcq' || type == 'multiple_select') {
      final options = q['options'];
      if (options is List) for (var i = 0; i < options.length; i++) {
        final correct = type == 'mcq' ? q['correct_index'] == i
          : (q['correct_indices'] is List && (q['correct_indices'] as List).contains(i));
        out.add(_small('${String.fromCharCode(65 + i.toInt())}. ${options[i]}${teacher && correct ? ' [correct]' : ''}'));
      }
    } else if (type == 'matching') {
      final pairs = q['pairs'];
      if (pairs is List) for (final p in pairs.whereType<List>()) {
        if (p.length > 1) out.add(_small(teacher ? '${p[0]} -> ${p[1]}' : '${p[0]} -> ______'));
      }
    } else if (type == 'ordering') {
      final items = q['items'];
      if (items is List) for (var i = 0; i < items.length; i++) {
        out.add(_small('${teacher ? i + 1 : '___'}. ${items[i]}'));
      }
    } else if (type == 'true_false') {
      out.add(_small('[ ] True     [ ] False'));
    } else {
      out.add(_small('Answer: ______________________________'));
    }
    if (teacher) {
      final answer = _answer(q);
      if (answer.isNotEmpty) out.add(_small('Answer key: $answer'));
      if ((q['explanation'] ?? '').toString().isNotEmpty) out.add(_small('Explanation: ${q['explanation']}'));
    }
    out.add(pw.SizedBox(height: 10));
    return out;
  }

  String _answer(Map<String, dynamic> q) {
    switch (q['qtype']) {
      case 'mcq':
        final opts = q['options']; final index = int.tryParse((q['correct_index'] ?? '').toString());
        return opts is List && index != null && index >= 0 && index < opts.length
          ? '${String.fromCharCode(65 + index)}. ${opts[index]}' : '';
      case 'multiple_select':
        final opts = q['options']; final ids = q['correct_indices'];
        return opts is List && ids is List ? ids.whereType<num>().where((i) => i >= 0 && i < opts.length)
          .map((i) => '${String.fromCharCode(65 + i.toInt())}. ${opts[i.toInt()]}').join('; ') : '';
      case 'matching':
        final pairs = q['pairs'];
        return pairs is List ? pairs.whereType<List>().where((p) => p.length > 1).map((p) => '${p[0]} -> ${p[1]}').join('; ') : '';
      case 'ordering':
        final items = q['items']; return items is List ? items.join(' -> ') : '';
      default:
        return (q['correct_answer'] ?? '').toString();
    }
  }

  List<pw.Widget> _writing(Map<String, dynamic> b, bool teacher) => [
    pw.Text('Writing task | ${b['task_type'] ?? ''}', style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
    pw.Text((b['prompt'] ?? '').toString(), style: const pw.TextStyle(fontSize: 10)),
    if ((b['instructions'] ?? '').toString().isNotEmpty) pw.Text((b['instructions'] ?? '').toString(), style: const pw.TextStyle(fontSize: 9)),
    _small('Word limit: ${b['word_limit'] ?? 250}'),
    if (teacher && b['rubric_on'] == true) ..._rubric(b),
    pw.SizedBox(height: 10),
  ];

  List<pw.Widget> _speaking(Map<String, dynamic> b, bool teacher) {
    final out = <pw.Widget>[
      pw.Text('Speaking | ${b['part'] ?? ''}', style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
      pw.Text((b['prompt'] ?? '').toString(), style: const pw.TextStyle(fontSize: 10)),
    ];
    final qs = b['questions'];
    if (qs is List) for (final q in qs.whereType<Map>()) out.add(_small('- ${q['text'] ?? ''}'));
    if (teacher && (b['examiner_notes'] ?? '').toString().isNotEmpty) out.add(_small('Examiner notes: ${b['examiner_notes']}'));
    if (teacher && b['rubric_on'] == true) out.addAll(_rubric(b));
    out.add(pw.SizedBox(height: 10));
    return out;
  }

  List<pw.Widget> _rubric(Map<String, dynamic> b) {
    final rows = b['rubric'];
    if (rows is! List) return [];
    return [pw.Text('Assessment rubric', style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold)),
      ...rows.whereType<Map>().map((r) => _small('${r['name']}: ${r['score']}'))];
  }

  pw.Widget _small(String text) => pw.Padding(
    padding: const pw.EdgeInsets.only(left: 14, top: 2),
    child: pw.Text(text, style: const pw.TextStyle(fontSize: 9)));

  Future<void> sharePdf(NirasExam exam, {required bool teacher}) async {
    final bytes = await buildPdf(exam, teacher: teacher);
    await Printing.sharePdf(bytes: bytes, filename: '${_safeName(exam.title)}-${teacher ? 'teacher-key' : 'student-copy'}.pdf');
  }

  Future<Uint8List> buildDocx(NirasExam exam, {required bool teacher}) async {
    final paragraphs = <String>[];
    void add(String text, {String style = 'Normal'}) {
      paragraphs.add('<w:p><w:pPr><w:pStyle w:val="$style"/></w:pPr><w:r><w:t xml:space="preserve">${_xml(text)}</w:t></w:r></w:p>');
    }
    add(exam.title.isEmpty ? 'Exam' : exam.title, style: 'Title');
    add([if ((exam.subject ?? '').isNotEmpty) exam.subject!, if ((exam.level ?? '').isNotEmpty) exam.level!, if ((exam.topic ?? '').isNotEmpty) exam.topic!, if (exam.totalScore != null) 'Total score: ${exam.totalScore}', if (exam.timeLimit != null) 'Time: ${exam.timeLimit} min'].join(' | '));
    if (teacher) add('TEACHER KEY');
    var number = 0;
    for (final section in exam.sections) {
      add((section['title'] ?? 'Section').toString(), style: 'Heading1');
      final blocks = section['blocks'];
      if (blocks is! List) continue;
      for (final raw in blocks.whereType<Map>()) {
        final b = Map<String, dynamic>.from(raw);
        switch (b['type']) {
          case 'instruction': add((b['text'] ?? '').toString()); break;
          case 'passage':
            if ((b['title'] ?? '').toString().isNotEmpty) add(b['title'].toString(), style: 'Heading2');
            add((b['text'] ?? '').toString()); break;
          case 'reading_task':
            if ((b['title'] ?? '').toString().isNotEmpty) add(b['title'].toString(), style: 'Heading2');
            add(_formatPassage((b['passage'] ?? '').toString(), b['para_numbers'] == true));
            final qs = b['questions'];
            if (qs is List) for (final rawQuestion in qs.whereType<Map>()) {
              number++;
              final question = Map<String, dynamic>.from(rawQuestion);
              add('$number. ${question['text'] ?? question['stem'] ?? ''}');
              _appendQuestion(add, question, teacher);
            }
            break;
          case 'writing_task':
            add('Writing task | ${b['task_type'] ?? ''}', style: 'Heading2');
            add((b['prompt'] ?? '').toString()); add((b['instructions'] ?? '').toString());
            add('Word limit: ${b['word_limit'] ?? 250}');
            if (teacher && b['rubric_on'] == true) _appendRubric(add, b);
            break;
          case 'speaking_task':
            add('Speaking | ${b['part'] ?? ''}', style: 'Heading2');
            add((b['prompt'] ?? '').toString());
            final qs = b['questions'];
            if (qs is List) for (final q in qs.whereType<Map>()) add('- ${q['text'] ?? ''}');
            if (teacher && (b['examiner_notes'] ?? '').toString().isNotEmpty) add('Examiner notes: ${b['examiner_notes']}');
            if (teacher && b['rubric_on'] == true) _appendRubric(add, b);
            break;
          case 'question':
            number++; add('$number. ${b['stem'] ?? ''}'); _appendQuestion(add, b, teacher); break;
          case 'divider': add('---'); break;
        }
      }
    }
    final documentXml = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"><w:body>${paragraphs.join()}<w:sectPr><w:pgSz w:w="11906" w:h="16838"/><w:pgMar w:top="1134" w:right="1134" w:bottom="1134" w:left="1134"/></w:sectPr></w:body></w:document>''';
    final archive = Archive();
    final files = <String, String>{
      '[Content_Types].xml': '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/></Types>''',
      '_rels/.rels': '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/></Relationships>''',
      'word/document.xml': documentXml,
    };
    for (final entry in files.entries) {
      final bytes = utf8.encode(entry.value);
      archive.addFile(ArchiveFile(entry.key, bytes.length, bytes));
    }
    return Uint8List.fromList(ZipEncoder().encode(archive)!);
  }

  void _appendQuestion(void Function(String) add, Map<String, dynamic> q, bool teacher) {
    final type = q['qtype'];
    if (type == 'mcq' || type == 'multiple_select') {
      final options = q['options'];
      if (options is List) for (var i = 0; i < options.length; i++) {
        final correct = type == 'mcq' ? q['correct_index'] == i
          : (q['correct_indices'] is List && (q['correct_indices'] as List).contains(i));
        add('${String.fromCharCode(65 + i.toInt())}. ${options[i]}${teacher && correct ? ' [correct]' : ''}');
      }
    } else if (type == 'matching') {
      final pairs = q['pairs'];
      if (pairs is List) for (final p in pairs.whereType<List>()) {
        if (p.length > 1) add(teacher ? '${p[0]} -> ${p[1]}' : '${p[0]} -> ______');
      }
    } else if (type == 'ordering') {
      final items = q['items'];
      if (items is List) for (var i = 0; i < items.length; i++) add('${teacher ? i + 1 : '___'}. ${items[i]}');
    } else if (type == 'true_false') {
      add('[ ] True     [ ] False');
    } else {
      add('Answer: __________________________');
    }
    if (teacher) {
      final answer = _answer(q);
      if (answer.isNotEmpty) add('Answer key: $answer');
      if ((q['explanation'] ?? '').toString().isNotEmpty) add('Explanation: ${q['explanation']}');
    }
  }

  void _appendRubric(void Function(String) add, Map<String, dynamic> b) {
    final rows = b['rubric'];
    if (rows is List) for (final row in rows.whereType<Map>()) add('${row['name']}: ${row['score']}');
  }

  Future<void> shareExtractedTextDocx(String text, {String title = 'Extracted source text'}) async {
    if (text.trim().isEmpty) throw const FormatException('There is no extracted text to export.');
    final exam = NirasExam(title: title, sections: [
      {'id': 'source-text', 'title': 'Extracted source text', 'blocks': [
        {'id': 'source-content', 'type': 'instruction', 'text': text}
      ]}
    ]);
    await shareDocx(exam, teacher: false);
  }

  Future<void> shareDocx(NirasExam exam, {required bool teacher}) async {
    final bytes = await buildDocx(exam, teacher: teacher);
    await Share.shareXFiles([
      XFile.fromData(bytes, name: '${_safeName(exam.title)}-${teacher ? 'teacher-key' : 'student-copy'}.docx',
        mimeType: 'application/vnd.openxmlformats-officedocument.wordprocessingml.document'),
    ], text: 'NIRAS exam export');
  }

  String _safeName(String value) {
    final safe = value.trim().replaceAll(RegExp(r'[^A-Za-z0-9_-]+'), '-').replaceAll(RegExp(r'-+'), '-');
    return safe.isEmpty ? 'NIRAS-exam' : safe.substring(0, safe.length > 80 ? 80 : safe.length);
  }

  String _xml(String value) => value.replaceAll('&', '&amp;').replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;').replaceAll('"', '&quot;').replaceAll("'", '&apos;');
}
