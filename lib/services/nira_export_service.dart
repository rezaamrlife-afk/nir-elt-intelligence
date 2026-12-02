import 'dart:convert';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:universal_html/html.dart' as html;

class NiraExportService {
  NiraExportService._();

  static String _clean(String value) => value
      .replaceAll(RegExp(r'\{\{IMAGE:[a-z0-9_-]+\}\}', caseSensitive: false), '')
      .trim();

  static Future<void> exportPdf({required String title, required String content}) async {
    final raw = _clean(content);
    if (raw.isEmpty) throw ArgumentError('There is no generated output to export.');
    final widgets = <pw.Widget>[
      pw.Text(title, style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold)),
      pw.Text('NIR Academy · NIR Intelligence', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
      pw.Divider(),
    ];
    final pdfLines = raw.split('\\n');
    for (var index = 0; index < pdfLines.length; index++) {
      final line = pdfLines[index].trim();
      if (line.startsWith('|')) {
        final tableLines = <String>[line];
        while (index + 1 < pdfLines.length && pdfLines[index + 1].trim().startsWith('|')) {
          tableLines.add(pdfLines[++index].trim());
        }
        final rows = _tableRows(tableLines);
        if (rows.isNotEmpty) {
          widgets.add(pw.Table(
            border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
            children: [
              for (var rowIndex = 0; rowIndex < rows.length; rowIndex++)
                pw.TableRow(children: [
                  for (final cell in rows[rowIndex])
                    pw.Container(
                      padding: const pw.EdgeInsets.all(5),
                      color: rowIndex == 0 ? PdfColors.grey200 : null,
                      child: pw.Text(cell, style: pw.TextStyle(
                        fontSize: 8,
                        fontWeight: rowIndex == 0 ? pw.FontWeight.bold : pw.FontWeight.normal,
                      )),
                    ),
                ]),
            ],
          ));
          widgets.add(pw.SizedBox(height: 6));
        }
        continue;
      }
      if (line.isEmpty) {
        widgets.add(pw.SizedBox(height: 5));
      } else if (line.startsWith('#')) {
        final level = line.startsWith('###') ? 13.0 : line.startsWith('##') ? 15.0 : 17.0;
        widgets.add(pw.Padding(
          padding: const pw.EdgeInsets.only(top: 9, bottom: 4),
          child: pw.Text(line.replaceFirst(RegExp(r'^#+\\s*'), ''),
              style: pw.TextStyle(fontSize: level, fontWeight: pw.FontWeight.bold)),
        ));
      } else if (line.startsWith('- ') || line.startsWith('* ')) {
        widgets.add(pw.Padding(
          padding: const pw.EdgeInsets.only(left: 12, bottom: 3),
          child: pw.Text('• ${line.substring(2)}', style: const pw.TextStyle(fontSize: 10)),
        ));
      } else if (RegExp(r'^\\d+\\. ').hasMatch(line)) {
        widgets.add(pw.Padding(
          padding: const pw.EdgeInsets.only(left: 12, bottom: 3),
          child: pw.Text(line, style: const pw.TextStyle(fontSize: 10)),
        ));
      } else if (line == '---' || line == '***') {
        widgets.add(pw.Divider());
      } else {
        widgets.add(pw.Padding(
          padding: const pw.EdgeInsets.only(bottom: 4),
          child: pw.Text(line.replaceAll('**', '').replaceAll(String.fromCharCode(96), ''),
              style: const pw.TextStyle(fontSize: 10, lineSpacing: 3)),
        ));
      }
    }
    final pdf = pw.Document();
    pdf.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(42),
      footer: (ctx) => pw.Align(
        alignment: pw.Alignment.centerRight,
        child: pw.Text('Page ${ctx.pageNumber} of ${ctx.pagesCount}',
            style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600)),
      ),
      build: (_) => widgets,
    ));
    final bytes = await pdf.save();
    await Printing.layoutPdf(name: '${_base(title)}.pdf', onLayout: (_) async => bytes);
  }

  static Future<void> exportWord({required String title, required String content}) async {
    final raw = _clean(content);
    if (raw.isEmpty) throw ArgumentError('There is no generated output to export.');
    final body = StringBuffer()
      ..write(_paragraph(title, 'Title'))
      ..write(_paragraph('NIR Academy · NIR Intelligence', 'Subtitle'));
    final wordLines = raw.split('\\n');
    for (var index = 0; index < wordLines.length; index++) {
      final line = wordLines[index].trimRight();
      final t = line.trim();
      if (t.startsWith('|')) {
        final tableLines = <String>[t];
        while (index + 1 < wordLines.length && wordLines[index + 1].trim().startsWith('|')) {
          tableLines.add(wordLines[++index].trim());
        }
        final rows = _tableRows(tableLines);
        if (rows.isNotEmpty) body.write(_wordTable(rows));
        continue;
      }
      if (t.isEmpty) {
        body.write(_paragraph(''));
      } else if (t.startsWith('#### ')) {
        body.write(_paragraph(t.substring(5), 'Heading3'));
      } else if (t.startsWith('### ')) {
        body.write(_paragraph(t.substring(4), 'Heading2'));
      } else if (t.startsWith('## ')) {
        body.write(_paragraph(t.substring(3), 'Heading1'));
      } else if (t.startsWith('# ')) {
        body.write(_paragraph(t.substring(2), 'Heading1'));
      } else if (t.startsWith('- ') || t.startsWith('* ')) {
        body.write(_paragraph('• ${t.substring(2)}'));
      } else if (t == '---' || t == '***') {
        body.write(_paragraph('────────────────────────────────────'));
      } else {
        body.write(_paragraph(t.replaceAll('**', '').replaceAll(String.fromCharCode(96), '')));
      }
    }
    final doc = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"><w:body>
${body.toString()}
<w:sectPr><w:pgSz w:w="11906" w:h="16838"/><w:pgMar w:top="1134" w:right="1134" w:bottom="1134" w:left="1134"/></w:sectPr>
</w:body></w:document>''';
    final styles = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<w:styles xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">
<w:style w:type="paragraph" w:default="1" w:styleId="Normal"><w:name w:val="Normal"/><w:rPr><w:rFonts w:ascii="Arial" w:hAnsi="Arial"/><w:sz w:val="22"/></w:rPr></w:style>
<w:style w:type="paragraph" w:styleId="Title"><w:name w:val="Title"/><w:rPr><w:b/><w:color w:val="1B2A4A"/><w:sz w:val="36"/></w:rPr></w:style>
<w:style w:type="paragraph" w:styleId="Subtitle"><w:name w:val="Subtitle"/><w:rPr><w:color w:val="888888"/><w:sz w:val="18"/></w:rPr></w:style>
<w:style w:type="paragraph" w:styleId="Heading1"><w:name w:val="heading 1"/><w:rPr><w:b/><w:color w:val="1B2A4A"/><w:sz w:val="30"/></w:rPr></w:style>
<w:style w:type="paragraph" w:styleId="Heading2"><w:name w:val="heading 2"/><w:rPr><w:b/><w:color w:val="2C3E50"/><w:sz w:val="26"/></w:rPr></w:style>
<w:style w:type="paragraph" w:styleId="Heading3"><w:name w:val="heading 3"/><w:rPr><w:b/><w:color w:val="2C3E50"/><w:sz w:val="23"/></w:rPr></w:style>
</w:styles>''';
    final archive = Archive()
      ..addFile(_zip('[Content_Types].xml', '''<?xml version="1.0" encoding="UTF-8"?>
<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/><Override PartName="/word/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.styles+xml"/></Types>'''))
      ..addFile(_zip('_rels/.rels', '''<?xml version="1.0" encoding="UTF-8"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/></Relationships>'''))
      ..addFile(_zip('word/_rels/document.xml.rels', '''<?xml version="1.0" encoding="UTF-8"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/></Relationships>'''))
      ..addFile(_zip('word/document.xml', doc))
      ..addFile(_zip('word/styles.xml', styles));
    final bytes = Uint8List.fromList(ZipEncoder().encode(archive) ?? <int>[]);
    _download(bytes, '${_base(title)}.docx',
        'application/vnd.openxmlformats-officedocument.wordprocessingml.document');
  }

  static List<List<String>> _tableRows(List<String> lines) {
    return lines
        .where((line) => !RegExp(r'^\\|[\\s\\-:|]+\\|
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
    return '${safe.isEmpty ? 'nira_output' : safe}_${DateTime.now().toIso8601String().substring(0, 10)}';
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
).hasMatch(line))
        .map((line) => line.replaceFirst(RegExp(r'^\\|'), '')
            .replaceFirst(RegExp(r'\\|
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
    return '${safe.isEmpty ? 'nira_output' : safe}_${DateTime.now().toIso8601String().substring(0, 10)}';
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
), '')
            .split('|').map((cell) => cell.trim()).toList())
        .where((row) => row.isNotEmpty)
        .toList();
  }

  static String _wordTable(List<List<String>> rows) {
    final cells = StringBuffer();
    for (var rowIndex = 0; rowIndex < rows.length; rowIndex++) {
      cells.write('<w:tr>');
      for (final value in rows[rowIndex]) {
        final bold = rowIndex == 0 ? '<w:rPr><w:b/></w:rPr>' : '';
        cells.write('<w:tc><w:tcPr><w:tcW w:w="0" w:type="auto"/></w:tcPr>'
            '<w:p><w:r>$bold<w:t xml:space="preserve">${_xml(value)}</w:t></w:r></w:p></w:tc>');
      }
      cells.write('</w:tr>');
    }
    return '<w:tbl><w:tblPr><w:tblW w:w="5000" w:type="pct"/>'
        '<w:tblBorders><w:top w:val="single" w:sz="4" w:color="AAAAAA"/>'
        '<w:left w:val="single" w:sz="4" w:color="AAAAAA"/>'
        '<w:bottom w:val="single" w:sz="4" w:color="AAAAAA"/>'
        '<w:right w:val="single" w:sz="4" w:color="AAAAAA"/>'
        '<w:insideH w:val="single" w:sz="4" w:color="AAAAAA"/>'
        '<w:insideV w:val="single" w:sz="4" w:color="AAAAAA"/></w:tblPr>$cells</w:tbl>';
  }

  static ArchiveFile _zip(String name, String value) {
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
    return '${safe.isEmpty ? 'nira_output' : safe}_${DateTime.now().toIso8601String().substring(0, 10)}';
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
