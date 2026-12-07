// ignore: avoid_web_libraries_in_flutter
import 'dart:html' as html;

bool _registered = false;

/// Browsers do not deliver Flutter lifecycle events when a tab/window closes,
/// so listen to the page-unload events directly (best effort).
void registerUnloadHook(void Function() onUnload) {
  if (_registered) return;
  _registered = true;
  html.window.addEventListener('pagehide', (_) => onUnload());
  html.window.addEventListener('beforeunload', (_) => onUnload());
}
