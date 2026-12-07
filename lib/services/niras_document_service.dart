import 'dart:convert';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:flutter/material.dart';
import 'package:flutter_ocr/flutter_ocr.dart';
import 'package:pdf_reader/pdf_reader.dart';
import 'package:xml/xml.dart';

class NirasPdfChapter {
  const NirasPdfChapter({required this.title, required this.startPage, required this.endPage});
  final String title;
  final int startPage;
  final int endPage;
}

class NirasPdfAnalysis {
  const NirasPdfAnalysis({required this.pages, required this.chapters});
  final List<String> pages;
  final List<NirasPdfChapter> chapters;
  String get fullText => pages.asMap().entries
      .where((e) => e.value.trim().isNotEmpty)
      .map((e) => 'Page ${e.key + 1}\\n${e.value}')
      .join('\\n\\n');
  String textForChapters(Set<int> selected) {
    final ranges = selected.where((i) => i >= 0 && i < chapters.length)
        .map((i) => chapters[i]).toList();
    if (ranges.isEmpty) return '';
    final chosen = <String>[];
    for (final chapter in ranges) {
      for (var page = chapter.startPage; page <= chapter.endPage; page++) {
        final text = pages[page - 1].trim();
        if (text.isNotEmpty) chosen.add('Page $page\\n$text');
      }
    }
    return chosen.join('\\n\\n');
  }
  int pagesForChapters(Set<int> selected) => selected
      .where((i) => i >= 0 && i < chapters.length)
      .fold<int>(0, (total, i) => total + chapters[i].endPage - chapters[i].startPage + 1);
}

class NirasDocumentService {
  const NirasDocumentService();

  Future<String> extractDocx(Uint8List bytes) async {
    final archive = ZipDecoder().decodeBytes(bytes);
    final file = archive.findFile('word/document.xml');
    if (file == null) throw const FormatException('This DOCX file has no Word document body.');
    final xml = XmlDocument.parse(utf8.decode(file.content as List<int>));
    final paragraphs = xml.findAllElements('w:p').map((paragraph) {
      return paragraph.findAllElements('w:t').map((node) => node.innerText).join();
    }).where((text) => text.trim().isNotEmpty);
    final result = paragraphs.join('\n');
    if (result.trim().isEmpty) throw const FormatException('No readable text was found in this Word document.');
    return result;
  }

  Future<String> extractImage(Uint8List bytes) async {
    final recognizer = OcrRecognizer();
    try {
      final result = await recognizer.recognizeBytes(bytes);
      final text = result.text.toString().trim();
      if (text.isEmpty) {
        throw const FormatException('No readable text was detected in this image. Try a sharper image or paste the text.');
      }
      return text;
    } finally {
      recognizer.dispose();
    }
  }

  NirasPdfAnalysis analyzePdf(Uint8List bytes) {
    final document = PdfDocument.fromBytes(bytes);
    final pages = List<String>.generate(document.pageCount,
        (i) => document.extractText(pageNumber: i + 1).trim());
    final heading = RegExp(
      r'^(?:CHAPTER|Chapter|UNIT|Unit|SECTION|Section|PART|Part)\\s+(?:\\d+|[IVXLCDM]+)(?:\\s*[:.\\-–—]?\\s*.*)? {required int startPage, required int endPage}) {
    final document = PdfDocument.fromBytes(bytes);
    if (startPage < 1 || endPage < startPage || startPage > document.pageCount) {
      throw RangeError('PDF page range must start within 1..${document.pageCount} and end after its start.');
    }
    final lastPage = endPage > document.pageCount ? document.pageCount : endPage;
    final pages = <String>[];
    for (var page = startPage; page <= lastPage; page++) {
      final text = document.extractText(pageNumber: page).trim();
      if (text.isNotEmpty) pages.add('Page ${page}\\n${text}');
    }
    final result = pages.join('\\n\\n');
    if (result.trim().isEmpty) {
      throw const FormatException('No selectable text was found in the selected PDF pages.');
    }
    return result;
  }

  String extractPlainText(Uint8List bytes) => utf8.decode(bytes, allowMalformed: true).trim();
}

class NirasPdfTextExtractionView extends StatefulWidget {
  const NirasPdfTextExtractionView({
    super.key,
    required this.bytes,
    required this.onExtracted,
    required this.onError,
  });

  final Uint8List bytes;
  final ValueChanged<String> onExtracted;
  final ValueChanged<String> onError;

  @override
  State<NirasPdfTextExtractionView> createState() => _NirasPdfTextExtractionViewState();
}

class _NirasPdfTextExtractionViewState extends State<NirasPdfTextExtractionView> {
  late final PdfViewerController _controller;
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    _controller = PdfViewerController();
    WidgetsBinding.instance.addPostFrameCallback((_) => _extractWhenReady());
  }

  Future<void> _extractWhenReady() async {
    for (var attempt = 0; attempt < 40 && mounted && !_finished; attempt++) {
      await Future<void>.delayed(const Duration(milliseconds: 250));
      try {
        final text = _controller.extractAllText().trim();
        if (text.isNotEmpty) {
          _finished = true;
          widget.onExtracted(text);
          return;
        }
      } catch (_) {}
    }
    if (mounted && !_finished) {
      _finished = true;
      widget.onError('NIRAS could not extract a text layer from this PDF. It may be scanned or image-only.');
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const LinearProgressIndicator(minHeight: 2),
        const Padding(
          padding: EdgeInsets.all(10),
          child: Text('Reading PDF pages and extracting selectable text…'),
        ),
        Expanded(
          child: PdfViewer.fromBytes(
            widget.bytes,
            controller: _controller,
            title: 'NIRAS source document',
          ),
        ),
      ],
    );
  }
}
,
      caseSensitive: false,
    );
    final starts = <MapEntry<int, String>>[];
    for (var i = 0; i < pages.length; i++) {
      final lines = pages[i].split(RegExp(r'\\r?\\n'))
          .map((line) => line.trim()).where((line) => line.isNotEmpty).take(12);
      for (final line in lines) {
        if (line.length <= 100 && heading.hasMatch(line)) {
          if (starts.isEmpty || starts.last.key != i + 1) {
            starts.add(MapEntry(i + 1, line));
          }
          break;
        }
      }
    }
    final chapters = <NirasPdfChapter>[];
    if (starts.isEmpty) {
      for (var i = 0; i < pages.length; i++) {
        chapters.add(NirasPdfChapter(title: 'Page ${i + 1}',
            startPage: i + 1, endPage: i + 1));
      }
    } else {
      if (starts.first.key > 1) {
        chapters.add(NirasPdfChapter(title: 'Introduction / Front matter',
            startPage: 1, endPage: starts.first.key - 1));
      }
      for (var i = 0; i < starts.length; i++) {
        chapters.add(NirasPdfChapter(title: starts[i].value,
            startPage: starts[i].key,
            endPage: i + 1 < starts.length ? starts[i + 1].key - 1 : pages.length));
      }
    }
    return NirasPdfAnalysis(pages: pages, chapters: chapters);
  }

  String extractPdfRange(Uint8List bytes, {required int startPage, required int endPage}) {
    final document = PdfDocument.fromBytes(bytes);
    if (startPage < 1 || endPage < startPage || startPage > document.pageCount) {
      throw RangeError('PDF page range must start within 1..${document.pageCount} and end after its start.');
    }
    final lastPage = endPage > document.pageCount ? document.pageCount : endPage;
    final pages = <String>[];
    for (var page = startPage; page <= lastPage; page++) {
      final text = document.extractText(pageNumber: page).trim();
      if (text.isNotEmpty) pages.add('Page ${page}\\n${text}');
    }
    final result = pages.join('\\n\\n');
    if (result.trim().isEmpty) {
      throw const FormatException('No selectable text was found in the selected PDF pages.');
    }
    return result;
  }

  String extractPlainText(Uint8List bytes) => utf8.decode(bytes, allowMalformed: true).trim();
}

class NirasPdfTextExtractionView extends StatefulWidget {
  const NirasPdfTextExtractionView({
    super.key,
    required this.bytes,
    required this.onExtracted,
    required this.onError,
  });

  final Uint8List bytes;
  final ValueChanged<String> onExtracted;
  final ValueChanged<String> onError;

  @override
  State<NirasPdfTextExtractionView> createState() => _NirasPdfTextExtractionViewState();
}

class _NirasPdfTextExtractionViewState extends State<NirasPdfTextExtractionView> {
  late final PdfViewerController _controller;
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    _controller = PdfViewerController();
    WidgetsBinding.instance.addPostFrameCallback((_) => _extractWhenReady());
  }

  Future<void> _extractWhenReady() async {
    for (var attempt = 0; attempt < 40 && mounted && !_finished; attempt++) {
      await Future<void>.delayed(const Duration(milliseconds: 250));
      try {
        final text = _controller.extractAllText().trim();
        if (text.isNotEmpty) {
          _finished = true;
          widget.onExtracted(text);
          return;
        }
      } catch (_) {}
    }
    if (mounted && !_finished) {
      _finished = true;
      widget.onError('NIRAS could not extract a text layer from this PDF. It may be scanned or image-only.');
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const LinearProgressIndicator(minHeight: 2),
        const Padding(
          padding: EdgeInsets.all(10),
          child: Text('Reading PDF pages and extracting selectable text…'),
        ),
        Expanded(
          child: PdfViewer.fromBytes(
            widget.bytes,
            controller: _controller,
            title: 'NIRAS source document',
          ),
        ),
      ],
    );
  }
}
