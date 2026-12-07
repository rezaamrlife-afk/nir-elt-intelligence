// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:html' as html;

void clearRecoveryFragment() {
  final current = Uri.base;
  if (current.fragment.isEmpty) return;
  final query = Map<String, String>.from(current.queryParameters)..remove('niras_recovery');
  html.window.history.replaceState(null, '', current.replace(
    fragment: '',
    queryParameters: query.isEmpty ? null : query,
  ).toString());
}
