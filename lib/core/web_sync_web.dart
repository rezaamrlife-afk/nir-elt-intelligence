// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:html' as html;

/// Subscribes to browser events. Everything here is event-driven (no timers).
void start({
  required void Function(String? key) onStorage,
  required void Function(bool online) onOnline,
  required void Function() onUpdateReady,
  required void Function(bool hidden) onVisibility,
}) {
  // Fires in OTHER tabs/windows (including an installed PWA window) when storage changes.
  html.window.onStorage.listen((e) => onStorage(e.key));
  html.window.onOnline.listen((_) => onOnline(true));
  html.window.onOffline.listen((_) => onOnline(false));
  html.document.onVisibilityChange.listen((_) => onVisibility(pageHidden()));
  // Dispatched by the script in web/index.html when a new deployment is detected.
  html.window.on['nir-update-ready'].listen((_) => onUpdateReady());
  onOnline(html.window.navigator.onLine ?? true);
}

/// Asks index.html to look for a new deployment (it throttles itself).
void checkForUpdate() => html.window.dispatchEvent(html.CustomEvent('nir-check-update'));

/// Asks index.html to activate the new service worker and reload.
void applyUpdate() => html.window.dispatchEvent(html.CustomEvent('nir-apply-update'));

bool pageHidden() => html.document.hidden ?? false;
