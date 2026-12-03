import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

/// NIRVO-only persistence namespace. Never mutates another module's data.
class NirvoStore {
 static const _sessions='nirvo_native_sessions_v1',_memory='nirvo_native_memory_v1',_path='nirvo_native_path_v1';
 Future<List<Map<String,dynamic>>> sessions() async {final p=await SharedPreferences.getInstance();try{final v=jsonDecode(p.getString(_sessions)??'[]');return v is List?v.whereType<Map>().map((e)=>Map<String,dynamic>.from(e)).toList():[];}catch(_){return [];}}
 Future<void> saveSession(Map<String,dynamic> value) async {final p=await SharedPreferences.getInstance();final list=await sessions();final i=list.indexWhere((e)=>e['id']==value['id']);if(i<0){list.insert(0,value);}else{list[i]=value;}await p.setString(_sessions,jsonEncode(list.take(300).toList()));}
 Future<Map<String,dynamic>> _read(String key) async {final p=await SharedPreferences.getInstance();try{final v=jsonDecode(p.getString(key)??'{}');return v is Map?Map<String,dynamic>.from(v):{};}catch(_){return {};}}
 Future<void> _write(String key,Map<String,dynamic> value) async =>(await SharedPreferences.getInstance()).setString(key,jsonEncode(value));
 Future<Map<String,dynamic>> memory()=>_read(_memory);
 Future<void> saveMemory(Map<String,dynamic> value)=>_write(_memory,value);
 Future<Map<String,dynamic>> learningPath()=>_read(_path);
 Future<void> saveLearningPath(Map<String,dynamic> value)=>_write(_path,value);
}