import 'package:flutter_test/flutter_test.dart';
import 'package:nir_academy_ai/features/nirve/nirve_progress.dart';

void main() {
  Map<String, dynamic> row(int day, dynamic band) => {
        'created_at': DateTime.utc(2026, 1, day).toIso8601String(),
        'band': band,
      };

  group('NIRVE band progress', () {
    test('calculates trend and projections from chronological sessions', () {
      final progress = NirveBandProgress.fromRows([
        row(5, 6.8),
        row(1, 6.0),
        row(4, 6.6),
        row(2, 6.2),
        row(3, 6.4),
      ]);

      expect(progress, isNotNull);
      expect(progress!.sessionCount, 5);
      expect(progress.currentBand, 6.8);
      expect(progress.trendDirection, 'improving');
      expect(progress.trendDelta, closeTo(0.2, 0.0001));
      expect(progress.trendRate, closeTo(0.2, 0.0001));
      expect(progress.predictionTrend, 'improving');
      expect(progress.prediction10, 9.0);
      expect(progress.prediction20, 9.0);
      expect(progress.confidence, 'Medium');
    });

    test('shows trend but withholds prediction until three sessions', () {
      final progress = NirveBandProgress.fromRows([
        row(1, '6.0'),
        row(2, '6.5'),
      ]);

      expect(progress, isNotNull);
      expect(progress!.trendDirection, 'stable');
      expect(progress.predictionTrend, 'improving');
      expect(progress.prediction10, isNull);
      expect(progress.prediction20, isNull);
    });

    test('requires at least two valid band records', () {
      expect(NirveBandProgress.fromRows([row(1, 7.0)]), isNull);
      expect(NirveBandProgress.fromRows([row(1, null), row(2, 'n/a')]), isNull);
    });

    test('uses the session count to label confidence', () {
      final rows = List.generate(10, (i) => row(i + 1, 6.0 + i * 0.1));
      final progress = NirveBandProgress.fromRows(rows);
      expect(progress!.confidence, 'High');
      expect(progress.sessionCount, 10);
    });
  });
}
