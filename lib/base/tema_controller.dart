import 'package:bipenc/utilidades/registro_app.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Controlador global de apariencia para alternar entre modo claro y oscuro.
class TemaController extends ChangeNotifier {
  /// Clave de persistencia del modo de tema en [SharedPreferences].
  static const String clavePreferencia = 'bipenc_theme_mode';

  ThemeMode _themeMode = ThemeMode.light;

  /// Modo de tema activo en la aplicación.
  ThemeMode get themeMode => _themeMode;

  /// Indica si el modo oscuro está activo.
  bool get isDarkMode => _themeMode == ThemeMode.dark;

  /// Carga la preferencia de tema almacenada localmente.
  Future<void> cargar() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final valor = prefs.getString(clavePreferencia);
      _themeMode = valor == 'dark' ? ThemeMode.dark : ThemeMode.light;
      notifyListeners();
    } on Exception catch (e) {
      RegistroApp.warn('Error cargando preferencia de tema',
          tag: 'TEMA', error: e);
      _themeMode = ThemeMode.light;
    }
  }

  /// Actualiza el modo de tema en memoria y lo persiste en [SharedPreferences].
  Future<void> setDarkMode(bool isDark) async {
    final nuevoModo = isDark ? ThemeMode.dark : ThemeMode.light;
    if (_themeMode == nuevoModo) return;
    _themeMode = nuevoModo;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(clavePreferencia, isDark ? 'dark' : 'light');
    } on Exception catch (e) {
      RegistroApp.warn('Error guardando preferencia de tema',
          tag: 'TEMA', error: e);
    }
  }
}
