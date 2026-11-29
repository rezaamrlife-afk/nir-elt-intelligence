import 'package:flutter/material.dart';

import 'app_state.dart';
import 'l10n.dart';
import 'theme.dart';

extension NirContext on BuildContext {
  AppState get app => AppScope.of(this);
  NirColors get nir => Theme.of(this).extension<NirColors>()!;
  ColorScheme get cs => Theme.of(this).colorScheme;
  String t(String key) => L.t(this, key);
}
