import 'dart:convert';

String nirasId(String prefix) => '${DateTime.now().microsecondsSinceEpoch}_${prefix}';

class NirasExam {
  NirasExam({
    this.id,
    this.title = 'Untitled Exam',
    this.subject,
    this.level,
    this.bookName,
    this.unitLesson,
    this.topic,
    this.exportCount = 0,
    this.createdAt,
    this.updatedAt,
    List<Map<String, dynamic>>? sections,
    this.totalScore,
    this.timeLimit,
  }) : sections = sections ?? [];

  String? id;
  String title;
  String? subject;
  String? level;
  String? bookName;
  String? unitLesson;
  String? topic;
  int exportCount;
  DateTime? createdAt;
  DateTime? updatedAt;
  int? totalScore;
  int? timeLimit;
  final List<Map<String, dynamic>> sections;

  factory NirasExam.fromRow(Map<String, dynamic> row) {
    final content = row['content'] is Map
        ? Map<String, dynamic>.from(row['content'] as Map)
        : <String, dynamic>{};
    final rawSections = content['sections'];
    return NirasExam(
      id: row['id']?.toString(),
      title: (row['title'] ?? 'Untitled Exam').toString(),
      subject: row['subject']?.toString(),
      level: row['level']?.toString(),
      bookName: row['book_name']?.toString(),
      unitLesson: row['unit_lesson']?.toString(),
      topic: row['topic']?.toString(),
      exportCount: int.tryParse((row['export_count'] ?? 0).toString()) ?? 0,
      createdAt: DateTime.tryParse((row['created_at'] ?? '').toString()),
      updatedAt: DateTime.tryParse((row['updated_at'] ?? '').toString()),
      totalScore: int.tryParse((content['total_score'] ?? '').toString()),
      timeLimit: int.tryParse((content['time_limit'] ?? '').toString()),
      sections: rawSections is List
          ? rawSections.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
          : [],
    );
  }

  factory NirasExam.blank() => NirasExam();

  factory NirasExam.fromJson(Map<String, dynamic> json) {
    final sections = json['sections'];
    return NirasExam(
      id: json['id']?.toString(),
      title: (json['title'] ?? 'Untitled Exam').toString(),
      subject: json['subject']?.toString(),
      level: json['level']?.toString(),
      bookName: json['book']?.toString(),
      unitLesson: json['unit']?.toString(),
      topic: json['topic']?.toString(),
      totalScore: int.tryParse((json['total_score'] ?? '').toString()),
      timeLimit: int.tryParse((json['time_limit'] ?? '').toString()),
      sections: sections is List
          ? sections.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
          : [],
    );
  }

  Map<String, dynamic> toDatabaseRow(String userId) => {
        'user_id': userId,
        'title': title.trim().isEmpty ? 'Untitled Exam' : title.trim(),
        'subject': _nullable(subject),
        'level': _nullable(level),
        'book_name': _nullable(bookName),
        'unit_lesson': _nullable(unitLesson),
        'topic': _nullable(topic),
        'content': {
          'sections': sections,
          if (totalScore != null) 'total_score': totalScore,
          if (timeLimit != null) 'time_limit': timeLimit,
        },
      };

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'subject': subject,
        'level': level,
        'book': bookName,
        'unit': unitLesson,
        'topic': topic,
        'total_score': totalScore,
        'time_limit': timeLimit,
        'sections': sections,
      };

  int get questionCount {
    var count = 0;
    for (final section in sections) {
      final blocks = section['blocks'];
      if (blocks is! List) continue;
      for (final block in blocks.whereType<Map>()) {
        if (block['type'] == 'question') count++;
        if (block['type'] == 'reading_task' && block['questions'] is List) {
          count += (block['questions'] as List).length;
        }
      }
    }
    return count;
  }

  int get calculatedScore {
    var score = 0;
    for (final section in sections) {
      final blocks = section['blocks'];
      if (blocks is! List) continue;
      for (final block in blocks.whereType<Map>()) {
        if (block['type'] == 'question') {
          score += int.tryParse((block['points'] ?? 1).toString()) ?? 1;
        }
        if (block['type'] == 'reading_task' && block['questions'] is List) {
          for (final q in (block['questions'] as List).whereType<Map>()) {
            score += int.tryParse((q['points'] ?? 1).toString()) ?? 1;
          }
        }
      }
    }
    return score;
  }

  static String? _nullable(String? value) {
    final text = value?.trim() ?? '';
    return text.isEmpty ? null : text;
  }
}

class NirasQuestionTypes {
  static const all = [
    'mcq',
    'true_false',
    'short_answer',
    'fill_blank',
    'matching',
    'ordering',
    'multiple_select',
  ];

  static const labels = {
    'mcq': 'Multiple Choice',
    'true_false': 'True / False',
    'short_answer': 'Short Answer',
    'fill_blank': 'Fill in the Blank',
    'matching': 'Matching',
    'ordering': 'Ordering',
    'multiple_select': 'Multiple Select',
  };

  static Map<String, dynamic> block({
    String? type,
    Map<String, dynamic>? source,
  }) {
    final qType = type ?? source?['qtype']?.toString() ?? 'mcq';
    final block = <String, dynamic>{
      'id': source?['id'] ?? nirasId('block'),
      'type': 'question',
      'qtype': qType,
      'stem': source?['stem'] ?? '',
      'options': source?['options'] is List
          ? List<dynamic>.from(source!['options'] as List)
          : ['', '', '', ''],
      'correct_index': source?['correct_index'],
      'correct_answer': source?['correct_answer'] ?? '',
      'correct_indices': source?['correct_indices'] is List
          ? List<dynamic>.from(source!['correct_indices'] as List)
          : <int>[],
      'pairs': source?['pairs'] is List
          ? List<dynamic>.from(source!['pairs'] as List)
          : [['', ''], ['', ''], ['', '']],
      'items': source?['items'] is List
          ? List<dynamic>.from(source!['items'] as List)
          : ['', '', ''],
      'explanation': source?['explanation'] ?? '',
      'points': source?['points'] ?? 1,
      'difficulty': source?['difficulty'] ?? '',
    };
    if (source != null) block.addAll(source);
    return block;
  }

  static Map<String, dynamic> createSection(String type) => {
        'id': nirasId('section'),
        'type': type,
        'title': switch (type) {
          'questions' => 'Questions',
          'reading' => 'Reading',
          'writing' => 'Writing',
          'speaking' => 'Speaking',
          _ => 'Custom Section',
        },
        'blocks': <Map<String, dynamic>>[],
      };

  static Map<String, dynamic> createBlock(String type) {
    final id = nirasId('block');
    switch (type) {
      case 'instruction':
        return {'id': id, 'type': type, 'text': ''};
      case 'passage':
        return {'id': id, 'type': type, 'title': '', 'text': ''};
      case 'divider':
        return {'id': id, 'type': type};
      case 'reading_task':
        return {
          'id': id,
          'type': type,
          'title': '',
          'passage': '',
          'para_numbers': false,
          'questions': [
            {'id': nirasId('rq'), 'text': '', 'qtype': 'mcq'}
          ],
        };
      case 'writing_task':
        return {
          'id': id,
          'type': type,
          'task_type': 'task2',
          'prompt': '',
          'instructions': '',
          'word_limit': 250,
          'rubric_on': false,
          'rubric': [
            {'name': 'Task Achievement', 'score': 9},
            {'name': 'Coherence & Cohesion', 'score': 9},
            {'name': 'Lexical Resource', 'score': 9},
            {'name': 'Grammatical Range', 'score': 9},
          ],
        };
      case 'speaking_task':
        return {
          'id': id,
          'type': type,
          'part': 'part2',
          'prompt': '',
          'timer': 0,
          'questions': [
            {'id': nirasId('sq'), 'text': '', 'type': 'main'},
            {'id': nirasId('sq'), 'text': '', 'type': 'followup'},
          ],
          'rubric_on': false,
          'rubric': [
            {'name': 'Fluency & Coherence', 'score': 9},
            {'name': 'Lexical Resource', 'score': 9},
            {'name': 'Grammatical Range', 'score': 9},
            {'name': 'Pronunciation', 'score': 9},
          ],
        };
      default:
        return block();
    }
  }
}

Map<String, dynamic> nirasJsonMap(Object? value) {
  if (value is Map<String, dynamic>) return Map<String, dynamic>.from(value);
  if (value is Map) return value.map((key, value) => MapEntry(key.toString(), value));
  if (value is String) {
    final decoded = jsonDecode(value);
    if (decoded is Map) return nirasJsonMap(decoded);
  }
  throw const FormatException('Expected a JSON object.');
}
