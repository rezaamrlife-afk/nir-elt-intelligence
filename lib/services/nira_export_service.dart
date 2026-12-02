import 'dart:convert';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:universal_html/html.dart' as html;

class NiraExportService {
  NiraExportService._();

  static String _clean(String value) => value.replaceAll(
      RegExp(r'\{\{IMAGE:[a-z0-9_-]+\}\}', caseSensitive: false), '').trim();

  static List<List<String>> _parseTable(List<String> lines) {
    final rows = <List<String>>[];
    for (final line in lines) {
      if (RegExp(r'^\|[\s\-:|]+\|$').hasMatch(line.trim())) continue;
      rows.add(line.trim().replaceFirst(RegExp(r'^\|'), '')
          .replaceFirst(RegExp(r'\|$'), '').split('|').map((v) => v.trim()).toList());
    }
    return rows;
  }

  static Future<void> exportPdf({required String title, required String content}) async {
    final raw = _clean(content);
    if (raw.isEmpty) throw ArgumentError('There is no generated output to export.');
    final lines = raw.split('\n');
    final widgets = <pw.Widget>[
      pw.Text(title, style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold)),
      pw.Text('NIR Academy · NIR Intelligence', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
      pw.Divider(),
    ];
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i].trim();
      if (line.startsWith('|')) {
        final group = <String>[line];
        while (i + 1 < lines.length && lines[i + 1].trim().startsWith('|')) {
          group.add(lines[++i].trim());
        }
        final rows = _parseTable(group);
        if (rows.isNotEmpty) {
          widgets.add(pw.Table(
            border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
            children: [
              for (var r = 0; r < rows.length; r++)
                pw.TableRow(children: [
                  for (final cell in rows[r])
                    pw.Container(
                      padding: const pw.EdgeInsets.all(5),
                      color: r == 0 ? PdfColors.grey200 : null,
                      child: pw.Text(cell, style: pw.TextStyle(fontSize: 8,
                          fontWeight: r == 0 ? pw.FontWeight.bold : pw.FontWeight.normal)),
                    ),
                ]),
            ],
          ));
        }
      } else if (line.isEmpty) {
        widgets.add(pw.SizedBox(height: 5));
      } else if (line.startsWith('#')) {
        final size = line.startsWith('###') ? 13.0 : line.startsWith('##') ? 15.0 : 17.0;
        widgets.add(pw.Padding(
          padding: const pw.EdgeInsets.only(top: 9, bottom: 4),
          child: pw.Text(line.replaceFirst(RegExp(r'^#+\s*'), ''),
              style: pw.TextStyle(fontSize: size, fontWeight: pw.FontWeight.bold)),
        ));
      } else if (line.startsWith('- ') || line.startsWith('* ')) {
        widgets.add(pw.Padding(padding: const pw.EdgeInsets.only(left: 12, bottom: 3),
            child: pw.Text('• ${line.substring(2)}', style: const pw.TextStyle(fontSize: 10))));
      } else if (RegExp(r'^\d+\. ').hasMatch(line)) {
        widgets.add(pw.Padding(padding: const pw.EdgeInsets.only(left: 12, bottom: 3),
            child: pw.Text(line, style: const pw.TextStyle(fontSize: 10))));
      } else if (line == '---' || line == '***') {
        widgets.add(pw.Divider());
      } else {
        widgets.add(pw.Padding(padding: const pw.EdgeInsets.only(bottom: 4),
            child: pw.Text(line.replaceAll('**', '').replaceAll(String.fromCharCode(96), ''),
                style: const pw.TextStyle(fontSize: 10, lineSpacing: 3))));
      }
    }
    final pdf = pw.Document();
    pdf.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(42),
      footer: (ctx) => pw.Align(alignment: pw.Alignment.centerRight,
          child: pw.Text('Page ${ctx.pageNumber} of ${ctx.pagesCount}',
              style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600))),
      build: (_) => widgets,
    ));
    final bytes = await pdf.save();
    await Printing.layoutPdf(name: '${_base(title)}.pdf', onLayout: (_) async => bytes);
  }

  static Future<void> exportWord({required String title, required String content}) async {
    final raw = _clean(content);
    if (raw.isEmpty) throw ArgumentError('There is no generated output to export.');
    final lines = raw.split('\n');
    final body = StringBuffer()
      ..write(_paragraph(title, 'Title'))
      ..write(_paragraph('NIR Academy · NIR Intelligence', 'Subtitle'));
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i].trim();
      if (line.startsWith('|')) {
        final group = <String>[line];
        while (i + 1 < lines.length && lines[i + 1].trim().startsWith('|')) {
          group.add(lines[++i].trim());
        }
        final rows = _parseTable(group);
        if (rows.isNotEmpty) body.write(_wordTable(rows));
      } else if (line.isEmpty) {
        body.write(_paragraph(''));
      } else if (line.startsWith('#### ')) {
        body.write(_paragraph(line.substring(5), 'Heading3'));
      } else if (line.startsWith('### ')) {
        body.write(_paragraph(line.substring(4), 'Heading2'));
      } else if (line.startsWith('## ')) {
        body.write(_paragraph(line.substring(3), 'Heading1'));
      } else if (line.startsWith('# ')) {
        body.write(_paragraph(line.substring(2), 'Heading1'));
      } else if (line.startsWith('- ') || line.startsWith('* ')) {
        body.write(_paragraph('• ${line.substring(2)}'));
      } else if (line == '---' || line == '***') {
        body.write(_paragraph('────────────────────────────────────'));
      } else {
        body.write(_paragraph(line.replaceAll('**', '').replaceAll(String.fromCharCode(96), '')));
      }
    }
    final documentXml = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"><w:body>
${body.toString()}
<w:sectPr><w:pgSz w:w="11906" w:h="16838"/><w:pgMar w:top="1134" w:right="1134" w:bottom="1134" w:left="1134"/></w:sectPr>
</w:body></w:document>''';
    final stylesXml = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<w:styles xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">
<w:style w:type="paragraph" w:default="1" w:styleId="Normal"><w:name w:val="Normal"/><w:rPr><w:rFonts w:ascii="Arial" w:hAnsi="Arial"/><w:sz w:val="22"/></w:rPr></w:style>
<w:style w:type="paragraph" w:styleId="Title"><w:name w:val="Title"/><w:rPr><w:b/><w:color w:val="1B2A4A"/><w:sz w:val="36"/></w:rPr></w:style>
<w:style w:type="paragraph" w:styleId="Subtitle"><w:name w:val="Subtitle"/><w:rPr><w:color w:val="888888"/><w:sz w:val="18"/></w:rPr></w:style>
<w:style w:type="paragraph" w:styleId="Heading1"><w:name w:val="heading 1"/><w:rPr><w:b/><w:color w:val="1B2A4A"/><w:sz w:val="30"/></w:rPr></w:style>
<w:style w:type="paragraph" w:styleId="Heading2"><w:name w:val="heading 2"/><w:rPr><w:b/><w:color w:val="2C3E50"/><w:sz w:val="26"/></w:rPr></w:style>
<w:style w:type="paragraph" w:styleId="Heading3"><w:name w:val="heading 3"/><w:rPr><w:b/><w:color w:val="2C3E50"/><w:sz w:val="23"/></w:rPr></w:style>
</w:styles>''';
    final archive = Archive()
      ..addFile(_zipFile('[Content_Types].xml', '''<?xml version="1.0" encoding="UTF-8"?>
<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/><Override PartName="/word/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.styles+xml"/></Types>'''))
      ..addFile(_zipFile('_rels/.rels', '''<?xml version="1.0" encoding="UTF-8"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/></Relationships>'''))
      ..addFile(_zipFile('word/_rels/document.xml.rels', '''<?xml version="1.0" encoding="UTF-8"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/></Relationships>'''))
      ..addFile(_zipFile('word/document.xml', documentXml))
      ..addFile(_zipFile('word/styles.xml', stylesXml));
    final bytes = Uint8List.fromList(ZipEncoder().encode(archive) ?? <int>[]);
    _download(bytes, '${_base(title)}.docx',
        'application/vnd.openxmlformats-officedocument.wordprocessingml.document');
  }

  static String _wordTable(List<List<String>> rows) {
    final out = StringBuffer();
    for (var r = 0; r < rows.length; r++) {
      out.write('<w:tr>');
      for (final cell in rows[r]) {
        final bold = r == 0 ? '<w:rPr><w:b/></w:rPr>' : '';
        out.write('<w:tc><w:tcPr><w:tcW w:w="0" w:type="auto"/></w:tcPr>'
            '<w:p><w:r>$bold<w:t xml:space="preserve">${_xml(cell)}</w:t></w:r></w:p></w:tc>');
      }
      out.write('</w:tr>');
    }
    return '<w:tbl><w:tblPr><w:tblW w:w="5000" w:type="pct"/>'
        '<w:tblBorders><w:top w:val="single" w:sz="4" w:color="AAAAAA"/>'
        '<w:left w:val="single" w:sz="4" w:color="AAAAAA"/>'
        '<w:bottom w:val="single" w:sz="4" w:color="AAAAAA"/>'
        '<w:right w:val="single" w:sz="4" w:color="AAAAAA"/>'
        '<w:insideH w:val="single" w:sz="4" w:color="AAAAAA"/>'
        '<w:insideV w:val="single" w:sz="4" w:color="AAAAAA"/></w:tblBorders>'
        '</w:tblPr>${out.toString()}</w:tbl>';
  }

  static ArchiveFile _zipFile(String name, String value) {
    final data = utf8.encode(value);
    return ArchiveFile(name, data.length, data);
  }

  static String _paragraph(String value, [String? style]) {
    final p = style == null ? '' : '<w:pPr><w:pStyle w:val="$style"/></w:pPr>';
    return '<w:p>$p<w:r><w:t xml:space="preserve">${_xml(value)}</w:t></w:r></w:p>';
  }

  static String _xml(String value) => value.replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;').replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;').replaceAll("'", '&apos;');

  static String _base(String title) {
    final safe = title.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    final stem = safe.isEmpty ? 'nira_output' : safe;
    final date = DateTime.now().toIso8601String().substring(0, 10);
    return '${stem}_$date';
  }

  static void _download(Uint8List bytes, String filename, String mime) {
    final blob = html.Blob([bytes], mime);
    final url = html.Url.createObjectUrlFromBlob(blob);
    final anchor = html.AnchorElement(href: url)..download = filename..style.display = 'none';
    html.document.body?.children.add(anchor);
    anchor.click();
    anchor.remove();
    Future<void>.delayed(const Duration(seconds: 1), () => html.Url.revokeObjectUrl(url));
  }
}
