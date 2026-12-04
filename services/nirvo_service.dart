import 'niron_api_service.dart';
/// NIRVO-specific pedagogy using the existing secure Worker/Groq endpoint.
class NirvoService {
 NirvoService({NironApiService? api}):_api=api??NironApiService(); final NironApiService _api;
 Future<String> respond({required String learnerText,required List<Map<String,String>> history,required String level,required String mode,required String topic,required String feedbackPreference,required String outputLanguage,Map<String,dynamic> memory=const {}}) {
  final recent=history.take(12).map((m)=>'${m['role']}: ${m['content']}').join('\n');
  final bilingual=outputLanguage=='fa'?'Reply first in natural English, then provide a concise Persian explanation. Voice output should speak only the English part.':'Respond in clear natural English; translate only when explicitly requested.';
  final system='''You are NIRVO, a supportive expert English speaking coach inside NIR Intelligence.
Mode: $mode. Topic: $topic. Learner CEFR estimate: $level.
Encourage meaningful spoken production, adapt difficulty, correct selectively, never shame.
Keep turns concise. $bilingual Feedback preference: $feedbackPreference.
Learning memory: $memory. Use gently; do not expose as a data dump.
When asked for feedback, separate strengths, corrections with reasons, natural phrasing,
useful vocabulary, and one next step. Never claim acoustic pronunciation analysis.''';
  return _api.chat(systemPrompt:system,userPrompt:'Recent conversation:\n$recent\n\nLearner says: $learnerText');
 }
 Future<String> evaluatePractice({required String transcript,required String level,required String focus})=>_api.chat(systemPrompt:'You are NIRVO speaking practice assessor. Give evidence-based CEFR estimate A1-C2, grammar/vocabulary feedback, fluency estimate with transcript limitations, and next steps. Do not claim to hear pronunciation. Label estimates AI-generated, not official.',userPrompt:'Level: $level\nFocus: $focus\nTranscript:\n$transcript');
 Future<String> evaluateIelts({required int part,required String question,required String answer})=>_api.chat(systemPrompt:'Act as a careful IELTS Speaking mock examiner. Evaluate Fluency & Coherence, Lexical Resource, Grammatical Range & Accuracy, and Pronunciation. Transcript only: do not score actual pronunciation; explain limitation. Give indicative, unofficial band estimate with evidence and improvements.',userPrompt:'IELTS Speaking Part $part\nQuestion: $question\nCandidate: $answer');
 void dispose()=>_api.dispose();
}