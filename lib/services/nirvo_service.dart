import '../data/models.dart';
import 'ai_service.dart';
import 'groq_ai_service.dart';

/// NIRVO prompts routed through NIR Intelligence's existing secure AI service.
class NirvoService {
 NirvoService({GroqAiService? ai}):_ai=ai??GroqAiService();
 final GroqAiService _ai;
 Future<String> reply({required List<Message> history,required String level,required String mode,required String topic,required String feedback,required String language,required Map<String,dynamic> memory}) async {
  final system='''You are NIRVO, an expert and encouraging English speaking coach within NIR Intelligence.
Mode: $mode. Topic: $topic. Learner CEFR level: $level. Feedback preference: $feedback.
Use communicative, learner-centred pedagogy. Adapt your language and challenge to the learner.
Keep free conversation natural; do not interrupt every turn with corrections.
When feedback is requested, provide: strengths, corrections with short reasons, natural alternatives,
useful vocabulary, and one practical next step. Use memory discreetly.
Output language: $language. For Persian bilingual mode, give English first and a concise Persian explanation second.
Do not claim acoustic pronunciation analysis from text. Never invent official scores.''';
  final reply=await _ai.send(AiRequest(modeId:'nirvo',prompt:'Continue the speaking conversation naturally.',options:'Level: $level · Mode: $mode · Topic: $topic',history:history,preferences:{'aiLang':language=='fa'?'ui':'en','uiLanguage':language,'customSystemPrompt':system,'memoryContext':memory.toString()}));
  // The shared chat engine is used to reach the existing secured /api/chat route.
  return reply.text;
 }
 Future<String> assess({required String transcript,required String level,required String focus}) async {
  final request=AiRequest(modeId:'nirvo',preferences:{'customSystemPrompt':'You are NIRVO, a cautious speaking assessor. Give transcript-based evidence only. Do not claim to hear pronunciation or present estimates as official.'},prompt:'Assess this speaking transcript. Give a cautious CEFR estimate A1-C2 with linguistic evidence, grammar and vocabulary feedback, transcript-based fluency observations, and a short action plan. State that estimates are AI-generated and that pronunciation cannot be judged from transcript.\nFocus: $focus\nLearner level: $level\nTranscript:\n$transcript',options:'Speaking practice assessment',history:[]);
  return (await _ai.send(request)).text;
 }
 Future<String> assessIelts({required int part,required String question,required String answer}) async {
  final request=AiRequest(modeId:'nirvo',preferences:{'customSystemPrompt':'You are an IELTS Speaking mock examiner. Use the four IELTS criteria carefully, but do not score actual pronunciation from text. Scores are indicative and unofficial.'},prompt:'Act as an IELTS Speaking mock examiner for Part $part. Question: $question\nCandidate: $answer\nEvaluate Fluency & Coherence, Lexical Resource, Grammatical Range & Accuracy, and Pronunciation. Since only text is available, do not score actual pronunciation. Give indicative unofficial band estimate, evidence, and improvements.',options:'IELTS Speaking mock assessment',history:[]);
  return (await _ai.send(request)).text;
 }
 void dispose(){}
}