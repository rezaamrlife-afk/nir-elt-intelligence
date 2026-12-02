/// Trend and forecast calculations used by NIRVE's native progress dashboard.
/// Predictions are descriptive estimates from the learner's own history.
class NirveBandProgress {
  const NirveBandProgress({
    required this.sessionCount,
    required this.currentBand,
    required this.currentAverage,
    required this.trendDelta,
    required this.trendDirection,
    required this.trendRate,
    required this.predictionTrend,
    required this.confidence,
    required this.prediction10,
    required this.prediction20,
    required this.recentBands,
  });

  final int sessionCount;
  final double currentBand;
  final double currentAverage;
  final double trendDelta;
  final String trendDirection;
  final double trendRate;
  final String predictionTrend;
  final String confidence;
  final double? prediction10;
  final double? prediction20;
  final List<double> recentBands;

  static NirveBandProgress? fromRows(List<Map<String, dynamic>> rows) {
    final ordered = rows.asMap().entries.toList()
      ..sort((a, b) {
        final left = _dateOf(a.value);
        final right = _dateOf(b.value);
        final comparison = left.compareTo(right);
        return comparison == 0 ? a.key.compareTo(b.key) : comparison;
      });

    final bands = <double>[];
    for (final entry in ordered) {
      final raw = entry.value['band'] ??
          (entry.value['result'] is Map
              ? (entry.value['result'] as Map)['band']
              : null);
      final band = raw is num ? raw.toDouble() : double.tryParse(raw?.toString() ?? '');
      if (band != null && band.isFinite) bands.add(band);
    }
    if (bands.length < 2) return null;

    final firstCount = bands.length < 3 ? bands.length : 3;
    final recentStart = bands.length > 5 ? bands.length - 5 : 0;
    final first = bands.take(firstCount).toList();
    final recent = bands.skip(recentStart).toList();
    final firstAverage = _average(first);
    final currentAverage = _average(recent);
    final delta = currentAverage - firstAverage;
    final regression = _regression(bands);
    final trendRate = regression?.slope ?? 0.0;

    return NirveBandProgress(
      sessionCount: bands.length,
      currentBand: bands.last,
      currentAverage: currentAverage,
      trendDelta: delta,
      trendDirection: delta > 0
          ? 'improving'
          : delta < 0
              ? 'declining'
              : 'stable',
      trendRate: trendRate,
      predictionTrend: trendRate > 0.03
          ? 'improving'
          : trendRate < -0.03
              ? 'declining'
              : 'stable',
      confidence: bands.length >= 10
          ? 'High'
          : bands.length >= 5
              ? 'Medium'
              : 'Low',
      prediction10: bands.length >= 3 ? _predict(regression, bands.length, 10) : null,
      prediction20: bands.length >= 3 ? _predict(regression, bands.length, 20) : null,
      recentBands: bands.skip(bands.length > 12 ? bands.length - 12 : 0).toList(),
    );
  }

  static DateTime _dateOf(Map<String, dynamic> row) {
    final raw = row['created_at'] ?? row['createdAt'];
    return raw is String
        ? DateTime.tryParse(raw) ?? DateTime.fromMillisecondsSinceEpoch(0)
        : DateTime.fromMillisecondsSinceEpoch(0);
  }

  static double _average(List<double> values) =>
      values.reduce((a, b) => a + b) / values.length;

  static ({double slope, double intercept})? _regression(List<double> values) {
    if (values.length < 2) return null;
    final n = values.length.toDouble();
    var sumX = 0.0;
    var sumY = 0.0;
    var sumXY = 0.0;
    var sumX2 = 0.0;
    for (var i = 0; i < values.length; i++) {
      final x = i.toDouble();
      sumX += x;
      sumY += values[i];
      sumXY += x * values[i];
      sumX2 += x * x;
    }
    final denominator = n * sumX2 - sumX * sumX;
    if (denominator == 0) return null;
    final slope = (n * sumXY - sumX * sumY) / denominator;
    final intercept = (sumY - slope * sumX) / n;
    return (slope: slope, intercept: intercept);
  }

  static double? _predict(
    ({double slope, double intercept})? regression,
    int sessionCount,
    int futureSteps,
  ) {
    if (regression == null) return null;
    final projected =
        regression.intercept + regression.slope * (sessionCount - 1 + futureSteps);
    return (projected * 2).roundToDouble().clamp(8, 18).toDouble() / 2;
  }
}
