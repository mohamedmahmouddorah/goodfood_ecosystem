import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ThemeCubit extends Cubit<ThemeMode> {
  ThemeCubit(this._preferences)
    : super(
        _preferences.getBool(preferenceKey) == true
            ? ThemeMode.light
            : ThemeMode.dark,
      );

  static const preferenceKey = 'goodfood_light_theme';
  final SharedPreferences _preferences;
  Future<void> _pendingSave = Future.value();

  Future<void> toggle() {
    final light = state != ThemeMode.light;
    emit(light ? ThemeMode.light : ThemeMode.dark);
    final save = _pendingSave.then((_) async {
      if (!await _preferences.setBool(preferenceKey, light)) {
        throw StateError('Could not save theme preference');
      }
    });
    _pendingSave = save.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return save;
  }
}
