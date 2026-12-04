// Browser bridge (online/offline, cross-tab storage events, update announcements).
// Web builds use the real implementation; Android/other builds get harmless no-ops.
export 'web_sync_stub.dart' if (dart.library.html) 'web_sync_web.dart';
