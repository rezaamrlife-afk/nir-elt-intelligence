import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/models.dart';
import '../data/modes.dart';
import '../data/samples.dart';
import '../services/ai_service.dart';
import '../services/nir_cloud_service.dart';
import '../services/niron_local_store.dart';
import '../services/groq_ai_service.dart';
import 'web_sync.dart' as web;

enum Section { chat, history, modes, nirvo, niron, nira, nirve, nirev, niras, nirsim, profile, settings }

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
    NironLocalStore.onChanged = s._scheduleCloudSync;
    if (NirCloudService.instance.currentUser != null) {
      s._scheduleCloudSync();
    }
    return s;
  }

  void _restore() {
    _applyStoredSettings();

    final stored = _readChats();
    if (stored != null) {
      chats = stored;
    } else {
      chats = seedChats();
      if (_p.getString('chats') == null) _saveChats(); // never overwrite unreadable data
    }
    _sort();

    // Restore the session after a reload / app update.
    draftText = _p.getString('draft_text') ?? '';
    final navMode = _p.getString('nav_mode') ?? 'general';
    draft = Chat(id: _id(), modeId: kModes.any((m) => m.id == navMode) ? navMode : 'general');
    final navChat = _p.getString('nav_chat');
    if (navChat != null && chats.any((c) => c.id == navChat)) activeId = navChat;
    final navSection = _p.getString('nav');
    final restoredSection = Section.values.firstWhere(
      (s) => s.name == navSection,
      orElse: () => Section.chat,
    );
    // Migrate older sessions that stored NIR SIM as a chat mode to its
    // dedicated module page instead of restoring the generic chat screen.
    section = restoredSection == Section.chat && navMode == 'sim'
        ? Section.nirsim
        : restoredSection;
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
      _scheduleCloudSync();
      return;
    }
    _p.setString('chats', jsonEncode(chats.map((c) => c.toJson()).toList()));
    _scheduleCloudSync();
  }

  /// Debounced, best-effort cloud sync. Local persistence always happens first.
  void _scheduleCloudSync() {
    if (NirCloudService.instance.currentUser == null) return;
    if (_cloudSyncInProgress) {
      _cloudSyncPending = true;
      return;
    }
    _cloudSyncDebounce?.cancel();
    _cloudSyncDebounce = Timer(const Duration(seconds: 2), () async {
      if (NirCloudService.instance.currentUser == null) return;
      if (_cloudSyncInProgress) {
        _cloudSyncPending = true;
        return;
      }
      _cloudSyncInProgress = true;
      try {
        final result = await NirCloudService.instance.sync(
          localStore: NironLocalStore(),
          chats: chats.map((chat) => chat.toJson()).toList(),
          profile: {
            'display_name': profileName,
            'level': profileLevel,
            'goal': profileGoal,
            'role': role,
            'role_fields': pf,
            'preferences': prefs,
          },
        );
        restoreCloudProfile(result.profile);
        restoreCloudChats(result.chats);
      } catch (_) {
        // Offline/auth/cloud failures must never interrupt local app use.
      } finally {
        _cloudSyncInProgress = false;
        if (_cloudSyncPending) {
          _cloudSyncPending = false;
          _scheduleCloudSync();
        }
      }
    });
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
    _saveNav();
    _maybeApplyUpdate(requireHidden: false);
  }

  void newChat({String? mode}) {
    // A fresh chat always starts in General; module modes are opt-in.
    final m = mode ?? 'general';
    draft = Chat(id: _id(), modeId: m);
    activeId = null;
    selections.clear();
    section = Section.chat;
    notifyListeners();
    _saveNav();
    _maybeApplyUpdate(requireHidden: false);
  }

  void openChat(String id) {
    activeId = id;
    selections.clear();
    section = Section.chat;
    notifyListeners();
    _saveNav();
    _maybeApplyUpdate(requireHidden: false);
  }

  void setMode(String id) {
    final c = current;
    if (c.messages.isEmpty) {
      c.modeId = id;
      selections.clear();
      notifyListeners();
      _saveNav();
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
    _saveNav();
    busy = true;
    notifyListeners();
    _saveChats();

    AiReply? reply;
    Object? sendError;
    try {
      reply = await ai.send(AiRequest(
        modeId: chat.modeId,
        prompt: t,
        options: meta,
        history: List<Message>.of(chat.messages),
        preferences: {...pf, ...prefs, 'role': role, 'uiLanguage': locale.languageCode},
      ));
    } catch (error) {
      sendError = error;
    }

    if (_resyncPending) {
      _resyncPending = false;
      await _resync(); // merge changes from other tabs before writing
    }
    Chat? live;
    for (final c in chats) {
      if (c.id == chat.id) live = c;
    }
    if (live != null) {
      live.messages.add(Message(
        id: _id(),
        kind: reply == null
            ? MsgKind.assistant
            : (reply.prototype ? MsgKind.prototype : MsgKind.assistant),
        text: reply?.text ?? 'AI connection error: $sendError',
        meta: meta,
      ));
      live.updated = DateTime.now();
    }
    busy = false;
    notifyListeners();
    _saveChats();
    _maybeApplyUpdate();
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
    _scheduleCloudSync();
    notifyListeners();
  }

  /// Merges cloud chats with local chats by stable ID and persists the
  /// additive result so a manual restore survives a reload.
  void restoreCloudChats(List<Map<String, dynamic>> cloudChats) {
    final merged = <String, Chat>{
      for (final raw in cloudChats)
        if (raw['id'] is String) raw['id'] as String: Chat.fromJson(raw),
    };
    for (final local in chats) {
      final cloud = merged[local.id];
      if (cloud == null || local.updated.isAfter(cloud.updated)) {
        merged[local.id] = local;
      }
    }
    chats = merged.values.toList()
      ..sort((a, b) => b.updated.compareTo(a.updated));
    if (activeId != null && !chats.any((chat) => chat.id == activeId)) {
      activeId = null;
    }
    if (saveHistory) {
      _p.setString('chats', jsonEncode(chats.map((chat) => chat.toJson()).toList()));
    }
    notifyListeners();
  }

  /// Applies a cloud-merged profile to this device without touching learning
  /// collections or navigation state.
  void restoreCloudProfile(Map<String, dynamic> profile) {
    profileName = (profile['display_name'] ?? profileName).toString();
    profileLevel = (profile['level'] ?? profileLevel).toString();
    profileGoal = (profile['goal'] ?? profileGoal).toString();
    role = (profile['role'] ?? role).toString();

    final cloudFields = profile['role_fields'];
    if (cloudFields is Map) {
      pf = {
        ...pf,
        ...cloudFields.map((key, value) => MapEntry(key.toString(), value.toString())),
      };
    }
    final cloudPreferences = profile['preferences'];
    if (cloudPreferences is Map) {
      prefs = {
        ...prefs,
        ...cloudPreferences.map((key, value) => MapEntry(key.toString(), value.toString())),
      };
    }

    _p.setString('p_name', profileName);
    _p.setString('p_level', profileLevel);
    _p.setString('p_goal', profileGoal);
    _p.setString('role', role);
    _writeMap('pf', pf);
    _writeMap('prefs', prefs);
    notifyListeners();
  }

  void saveRoleProfile(String newRole, Map<String, String> data) {
    role = newRole;
    pf = {...pf, ...data};
    _p.setString('role', role);
    _writeMap('pf', pf);
    _scheduleCloudSync();
    notifyListeners();
  }

  void setPref(String key, String value) {
    prefs[key] = value;
    _writeMap('prefs', prefs);
    if (key == 'saveHistory') _saveChats();
    _scheduleCloudSync();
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

  // ---- web sync / updates ---------------------------------------------
  /// Keys whose changes in another tab are mirrored here (navigation and the
  /// composer draft are deliberately excluded so tabs never steer each other).
  static const _syncKeys = {
    'chats', 'theme', 'lang', 'p_name', 'p_level', 'p_goal', 'role', 'pf', 'prefs',
  };

  bool online = true;
  bool updateReady = false;
  bool updateBlocked = false;
  String draftText = '';
  bool _resyncPending = false;
  Timer? _syncDebounce;
  Timer? _cloudSyncDebounce;
  bool _cloudSyncInProgress = false;
  bool _cloudSyncPending = false;
  final Set<bool Function()> _dirtyProbes = {};

  /// Starts browser event listeners (no-op outside the web).
  void initWebSync() {
    web.start(
      onStorage: _onStorage,
      onOnline: (v) {
        final back = v && !online;
        online = v;
        notifyListeners();
        if (back) {
          _scheduleResync();
          web.checkForUpdate();
        }
      },
      onUpdateReady: () {
        updateReady = true;
        notifyListeners();
        _maybeApplyUpdate();
      },
      onVisibility: (hidden) {
        if (hidden) {
          _maybeApplyUpdate();
        } else {
          web.checkForUpdate();
        }
      },
    );
  }

  void _onStorage(String? key) {
    if (key != null) {
      final k = key.startsWith('flutter.') ? key.substring(8) : key;
      if (!_syncKeys.contains(k)) return;
    }
    _scheduleResync();
  }

  void _scheduleResync() {
    _syncDebounce?.cancel();
    _syncDebounce = Timer(const Duration(milliseconds: 150), () {
      if (busy) {
        _resyncPending = true; // applied right after the in-flight reply
      } else {
        _resync();
      }
    });
  }

  Future<void> _resync() async {
    await _p.reload();
    _applyStoredSettings();
    final remote = _readChats();
    if (remote != null) _mergeRemoteChats(remote);
    notifyListeners();
  }

  /// The other tab always writes a full snapshot, so it is authoritative, except
  /// that a locally newer copy of the same chat is kept (never lose a fresh message).
  void _mergeRemoteChats(List<Chat> remote) {
    final local = {for (final c in chats) c.id: c};
    chats = [
      for (final r in remote)
        (local[r.id] != null && local[r.id]!.updated.isAfter(r.updated)) ? local[r.id]! : r,
    ];
    _sort();
    if (activeId != null && !chats.any((c) => c.id == activeId)) activeId = null;
  }

  /// Forms that hold edits which would not survive a reload (e.g. the Profile screen).
  void registerDirtyProbe(bool Function() probe) => _dirtyProbes.add(probe);
  void unregisterDirtyProbe(bool Function() probe) => _dirtyProbes.remove(probe);
  bool get _formsDirty => _dirtyProbes.any((p) => p());

  /// True while an automatic reload could disturb the user.
  bool get hasUnsavedWork => busy || _formsDirty || draftText.trim().isNotEmpty;

  void saveDraftText(String text) {
    draftText = text;
    if (text.isEmpty) {
      _p.remove('draft_text');
    } else {
      _p.setString('draft_text', text);
    }
    if (text.trim().isEmpty) _maybeApplyUpdate();
  }

  void _saveNav() {
    _p.setString('nav', section.name);
    _p.setString('nav_mode', current.modeId);
    if (activeId != null) {
      _p.setString('nav_chat', activeId!);
    } else {
      _p.remove('nav_chat');
    }
  }

  /// Reloads automatically only when safe: no unsaved work, and (by default)
  /// while the page is in the background so the user never sees it happen.
  void _maybeApplyUpdate({bool requireHidden = true}) {
    if (!updateReady || hasUnsavedWork) return;
    if (requireHidden && !web.pageHidden()) return;
    web.applyUpdate();
  }

  /// "Update" button. The composer draft and navigation are persisted, so only
  /// a reply in flight or unsaved profile edits block it.
  void applyUpdateNow() {
    if (busy || _formsDirty) {
      updateBlocked = true;
      notifyListeners();
      return;
    }
    updateBlocked = false;
    web.applyUpdate();
  }

  void _applyStoredSettings() {
    final tm = _p.getString('theme');
    themeMode = ThemeMode.values.firstWhere((e) => e.name == tm, orElse: () => ThemeMode.light);
    locale = Locale(_p.getString('lang') ?? 'en');
    profileName = _p.getString('p_name') ?? '';
    profileLevel = _p.getString('p_level') ?? 'B1';
    profileGoal = _p.getString('p_goal') ?? '';
    role = _p.getString('role') ?? 'general';
    pf = _readMap('pf');
    prefs = _readMap('prefs');
  }

  List<Chat>? _readChats() {
    final raw = _p.getString('chats');
    if (raw == null) return null;
    try {
      return (jsonDecode(raw) as List)
          .map((e) => Chat.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (_) {
      return null;
    }
  }

  int get messageCount => chats.fold(0, (n, c) => n + c.messages.length);

  LearningMode get currentMode => modeById(current.modeId);
}
