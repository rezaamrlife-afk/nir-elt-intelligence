import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/models.dart';
import '../data/modes.dart';
import '../data/samples.dart';
import '../services/ai_service.dart';
import '../services/groq_ai_service.dart';

enum Section { chat, history, modes, niron, profile, settings }

class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState notifier, required super.child})
      : super(notifier: notifier);

  static AppState of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;
}

class AppState extends ChangeNotifier {
  AppState._(this._p);

  final SharedPreferences _p;

  /// Swap this for a real implementation later (see ai_service.dart).
  AiService ai = GroqAiService();

  ThemeMode themeMode = ThemeMode.light;
  Locale locale = const Locale('en');
  Section section = Section.chat;

  List<Chat> chats = [];
  String? activeId;
  late Chat draft;
  bool busy = false;

  /// Option selections for the current mode, e.g. {'Level': 'B1'}.
  final Map<String, String> selections = {};

  String profileName = '';
  String profileLevel = 'B1';
  String profileGoal = '';

  /// 'general' | 'teacher' | 'learner'
  String role = 'general';

  /// Role-specific profile fields (keys such as tSpec, lTarget, gEmail).
  Map<String, String> pf = {};

  /// Settings preferences (notifications, accessibility, AI, privacy).
  Map<String, String> prefs = {};

  static Future<AppState> load() async {
    final p = await SharedPreferences.getInstance();
    final s = AppState._(p);
    s._restore();
    return s;
  }

  void _restore() {
    final tm = _p.getString('theme');
    themeMode = ThemeMode.values.firstWhere((e) => e.name == tm, orElse: () => ThemeMode.light);
    locale = Locale(_p.getString('lang') ?? 'en');
    profileName = _p.getString('p_name') ?? '';
    profileLevel = _p.getString('p_level') ?? 'B1';
    profileGoal = _p.getString('p_goal') ?? '';
    role = _p.getString('role') ?? 'general';
    pf = _readMap('pf');
    prefs = _readMap('prefs');

    final raw = _p.getString('chats');
    if (raw == null) {
      chats = seedChats();
      _saveChats();
    } else {
      try {
        chats = (jsonDecode(raw) as List)
            .map((e) => Chat.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
      } catch (_) {
        chats = seedChats();
      }
    }
    _sort();
    draft = Chat(id: _id(), modeId: 'general');
  }

  String _id() => DateTime.now().microsecondsSinceEpoch.toString();

  void _sort() => chats.sort((a, b) => b.updated.compareTo(a.updated));

  Map<String, String> _readMap(String key) {
    final raw = _p.getString(key);
    if (raw == null) return {};
    try {
      return Map<String, String>.from(jsonDecode(raw) as Map);
    } catch (_) {
      return {};
    }
  }

  void _writeMap(String key, Map<String, String> m) => _p.setString(key, jsonEncode(m));

  void _saveChats() {
    if (!saveHistory) {
      _p.setString('chats', '[]');
      return;
    }
    _p.setString('chats', jsonEncode(chats.map((c) => c.toJson()).toList()));
  }

  Chat get current {
    for (final c in chats) {
      if (c.id == activeId) return c;
    }
    return draft;
  }

  // ---- navigation -------------------------------------------------------
  void setSection(Section s) {
    section = s;
    notifyListeners();
  }

  void newChat({String? mode}) {
    final m = mode ?? current.modeId;
    draft = Chat(id: _id(), modeId: m);
    activeId = null;
    selections.clear();
    section = Section.chat;
    notifyListeners();
  }

  void openChat(String id) {
    activeId = id;
    selections.clear();
    section = Section.chat;
    notifyListeners();
  }

  void setMode(String id) {
    final c = current;
    if (c.messages.isEmpty) {
      c.modeId = id;
      selections.clear();
      notifyListeners();
    } else {
      newChat(mode: id);
    }
  }

  void select(String group, String value) {
    selections[group] = value;
    notifyListeners();
  }

  // ---- chat -------------------------------------------------------------
  Future<void> send(String text) async {
    final t = text.trim();
    if (t.isEmpty || busy) return;
    final chat = current;
    final meta = selections.entries.map((e) => '${e.key}: ${e.value}').join(' · ');

    chat.messages.add(Message(id: _id(), kind: MsgKind.user, text: t, meta: meta));
    if (chat.title.isEmpty) {
      chat.title = t.length > 48 ? '${t.substring(0, 48)}…' : t;
    }
    chat.updated = DateTime.now();
    chats.remove(chat);
    chats.insert(0, chat);
    activeId = chat.id;
    busy = true;
    notifyListeners();
    _saveChats();

    try {
      final reply = await ai.send(AiRequest(
        modeId: chat.modeId,
        prompt: t,
        options: meta,
        history: List<Message>.of(chat.messages),
        preferences: {...pf, ...prefs, 'role': role, 'uiLanguage': locale.languageCode},
      ));

      chat.messages.add(Message(
        id: _id(),
        kind: reply.prototype ? MsgKind.prototype : MsgKind.assistant,
        text: reply.text,
        meta: meta,
      ));
    } catch (error) {
      chat.messages.add(Message(
        id: _id(),
        kind: MsgKind.assistant,
        text: 'AI connection error: $error',
        meta: meta,
      ));
    } finally {
      chat.updated = DateTime.now();
      busy = false;
      notifyListeners();
      _saveChats();
    }
  }

  void deleteChat(String id) {
    chats.removeWhere((c) => c.id == id);
    if (activeId == id) activeId = null;
    _saveChats();
    notifyListeners();
  }

  void clearHistory() {
    chats.clear();
    activeId = null;
    _saveChats();
    notifyListeners();
  }

  void restoreSamples() {
    chats.removeWhere((c) => c.isSample);
    chats.addAll(seedChats());
    _sort();
    _saveChats();
    notifyListeners();
  }

  // ---- settings / profile ----------------------------------------------
  void setTheme(ThemeMode m) {
    themeMode = m;
    _p.setString('theme', m.name);
    notifyListeners();
  }

  void setLocale(String code) {
    locale = Locale(code);
    _p.setString('lang', code);
    notifyListeners();
  }

  void saveProfile({required String name, required String level, required String goal}) {
    profileName = name.trim();
    profileLevel = level;
    profileGoal = goal.trim();
    _p.setString('p_name', profileName);
    _p.setString('p_level', profileLevel);
    _p.setString('p_goal', profileGoal);
    notifyListeners();
  }

  void saveRoleProfile(String newRole, Map<String, String> data) {
    role = newRole;
    pf = {...pf, ...data};
    _p.setString('role', role);
    _writeMap('pf', pf);
    notifyListeners();
  }

  void setPref(String key, String value) {
    prefs[key] = value;
    _writeMap('prefs', prefs);
    if (key == 'saveHistory') _saveChats();
    notifyListeners();
  }

  bool pref(String key, {bool def = false}) =>
      prefs.containsKey(key) ? prefs[key] == '1' : def;

  bool get saveHistory => pref('saveHistory', def: true);
  bool get boldText => pref('bold');
  double get textScale => double.tryParse(prefs['textScale'] ?? '') ?? 1.0;

  /// Clears the local profile, role fields and chats (theme and language stay).
  void resetProfileAndData() {
    profileName = '';
    profileLevel = 'B1';
    profileGoal = '';
    role = 'general';
    pf = {};
    chats.clear();
    activeId = null;
    for (final k in ['p_name', 'p_level', 'p_goal', 'role', 'pf']) {
      _p.remove(k);
    }
    _saveChats();
    notifyListeners();
  }

  int get messageCount => chats.fold(0, (n, c) => n + c.messages.length);

  LearningMode get currentMode => modeById(current.modeId);
}
