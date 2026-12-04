import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
/// Native device speech services. STT confidence is not phoneme-level pronunciation analysis.
class NirvoVoiceService {
 final stt.SpeechToText _speech=stt.SpeechToText(); final FlutterTts _tts=FlutterTts(); bool _ready=false;
 bool get isListening=>_speech.isListening;
 Future<bool> initialize({required void Function(String) onStatus,required void Function(String) onError}) async {try{_ready=await _speech.initialize(onStatus:onStatus,onError:(e)=>onError(e.errorMsg));await _tts.awaitSpeakCompletion(true);await _tts.setSpeechRate(0.48);}catch(_){_ready=false;}return _ready;}
 Future<bool> listen({required String locale,required void Function(String,bool,double) onResult}) async {if(!_ready)return false;try{await _tts.stop();await _speech.listen(onResult:(r)=>onResult(r.recognizedWords,r.finalResult,r.confidence),listenOptions:stt.SpeechListenOptions(localeId:locale,listenFor:const Duration(minutes:2),pauseFor:const Duration(seconds:5),partialResults:true,autoPunctuation:true,listenMode:stt.ListenMode.dictation));return true;}catch(_){return false;}}
 Future<void> stopListening() async {try{await _speech.stop();}catch(_){}}
 Future<void> speak(String text,{String locale='en-US'}) async {try{await _speech.stop();await _tts.setLanguage(locale);await _tts.speak(text);}catch(_){}}
 Future<void> stopAll() async {try{await _speech.stop();}catch(_){}try{await _tts.stop();}catch(_){}}
 Future<void> dispose() async=>stopAll();
}