import 'dart:convert';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:flutter/material.dart';
import 'package:flutter_ocr/flutter_ocr.dart';
import 'package:pdf_reader/pdf_reader.dart';
import 'package:xml/xml.dart';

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
