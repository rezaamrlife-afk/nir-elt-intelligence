import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
/// Isolated local archive for native NIRVO; other modules' keys are untouched.
class NirvoStore {
 static const _sessionsKey='nirvo_native_sessions_v1', _memoryKey='nirvo_native_memory_v1', _pathKey='nirvo_native_learning_path_v1';
 Future<List<Map<String,dynamic>>> sessions() async { final p=await SharedPreferences.getInstance(); try { final v=jsonDecode(p.getString(_sessionsKey)??'[]'); return v is List?v.whereType<Map>().map((e)=>Map<String,dynamic>.from(e)).toList():[]; } catch(_){return [];} }
 Future<void> saveSession(Map<String,dynamic> s) async { final p=await SharedPreferences.getInstance(); final a=await sessions(); final i=a.indexWhere((e)=>e['id']==s['id']); if(i>=0){a[i]=s;}else{a.insert(0,s);} await p.setString(_sessionsKey,jsonEncode(a.take(200).toList())); }
 Future<Map<String,dynamic>> _map(String key) async {final p=await SharedPreferences.getInstance();try{final v=jsonDecode(p.getString(key)??'{}');return v is Map?Map<String,dynamic>.from(v):{};}catch(_){return {};}}
 Future<Map<String,dynamic>> memory()=>_map(_memoryKey);
 Future<Map<String,dynamic>> learningPath()=>_map(_pathKey);
 Future<void> saveMemory(Map<String,dynamic> v) async {(await SharedPreferences.getInstance()).setString(_memoryKey,jsonEncode(v));}
 Future<void> saveLearningPath(Map<String,dynamic> v) async {(await SharedPreferences.getInstance()).setString(_pathKey,jsonEncode(v));}
}