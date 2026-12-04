void start({
  required void Function(String? key) onStorage,
  required void Function(bool online) onOnline,
  required void Function() onUpdateReady,
  required void Function(bool hidden) onVisibility,
}) {}

void checkForUpdate() {}
void applyUpdate() {}
bool pageHidden() => false;
