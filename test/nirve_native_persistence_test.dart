import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nir_academy_ai/features/nirve/nirve_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final service = NirveService.instance;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await service.signOut();
  });

  group('NIRVE native local persistence', () {
    test('keeps the full essay, complete report and run metadata in the local archive', () async {
      const essay = 'A complete student essay with a clear argument and supporting evidence.';
      final analysis = NirveAnalysis(
        result: {
          'band': 7.5,
          'writing_score': 8.1,
          'thinking_score': 7.2,
          'scores': {'TR': 8, 'CC': 7, 'LR': 8, 'GA': 7},
          'thinking_gaps': ['The second claim needs stronger evidence.'],
          'examiner': {'verdict': 'Strong response'},
        },
        runId: 'run-test-123',
        plan: 'pro',
        used: 3,
        limit: 15,
      );

      await service.saveEssayArchive(
        essay: essay,
        context: 'ielts_t2',
        wordCount: 12,
        analysis: analysis,
      );

      final rows = await service.loadEssayArchive();
      expect(rows, hasLength(1));
      expect(rows.first['essay'], essay);
      expect(rows.first['ctx'], 'ielts_t2');
      expect(rows.first['result']['examiner']['verdict'], 'Strong response');
      expect(rows.first['run_id'], 'run-test-123');
      expect(rows.first['plan'], 'pro');
      expect(rows.first['used'], 3);
      expect(rows.first['limit'], 15);
    });

    test('retains only the newest 100 complete local reports', () async {
      for (var i = 0; i < 101; i++) {
        await service.saveEssayArchive(
          essay: 'Essay number $i with enough content to identify it.',
          context: 'free',
          wordCount: 10 + i,
          analysis: NirveAnalysis(result: {'band': 5 + i / 100}),
        );
      }

      final rows = await service.loadEssayArchive();
      expect(rows, hasLength(100));
      expect(rows.first['essay'], contains('Essay number 100'));
      expect(rows.last['essay'], contains('Essay number 1'));
    });

    test('builds and reloads six local Writing DNA dimensions and weakness memory', () async {
      await service.saveLearningProfile({
        'band': 7.0,
        'writing_score': 8.0,
        'thinking_score': 7.5,
        'scores': {'TR': 7, 'CC': 8, 'LR': 8, 'GA': 7},
        'cognitive': {
          'reasoning': 8,
          'structure': 7,
          'idea_quality': 8,
        },
        'thinking_gaps': ['Claims need stronger evidence'],
        'examiner': {'weakness': 'Counterarguments are underdeveloped'},
      });

      final profile = await service.loadLearningProfile();
      final dna = Map<String, dynamic>.from(profile['dna'] as Map);
      final weaknesses = List<Map<String, dynamic>>.from(
        (profile['weaknesses'] as List).map((item) => Map<String, dynamic>.from(item as Map)),
      );

      expect(dna.keys, containsAll([
        'analytical', 'academic', 'persuasive',
        'structural', 'evidence', 'vocabulary',
      ]));
      for (final value in dna.values) {
        expect(value, inInclusiveRange(0, 100));
      }
      expect(weaknesses, hasLength(2));
      expect(weaknesses.map((item) => item['label']), contains('Claims need stronger evidence'));
      expect(weaknesses.map((item) => item['label']), contains('Counterarguments are underdeveloped'));
    });
  });
}
