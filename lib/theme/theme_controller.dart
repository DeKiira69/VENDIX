import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

/// Controlador reactivo del tema visual de Vendix (Modo Claro / Modo Oscuro)
/// con persistencia local en disco para recordar la preferencia del usuario.
class ThemeController {
  ThemeController._();

  static const String _prefFileName = 'vendix_theme_mode.txt';

  static final ValueNotifier<ThemeMode> mode = ValueNotifier<ThemeMode>(
    ThemeMode.light,
  );

  static bool get isDark => mode.value == ThemeMode.dark;

  /// Carga la preferencia de tema guardada al iniciar la aplicación.
  static Future<void> init() async {
    if (kIsWeb) return;
    try {
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}/$_prefFileName');
      if (await file.exists()) {
        final raw = (await file.readAsString()).trim().toLowerCase();
        if (raw == 'dark') {
          mode.value = ThemeMode.dark;
        } else if (raw == 'light') {
          mode.value = ThemeMode.light;
        }
      }
    } catch (_) {
      // Si no se puede leer el disco, conservar modo claro por defecto.
    }
  }

  /// Alterna entre modo claro y modo oscuro y guarda la preferencia.
  static Future<void> toggle() =>
      setMode(isDark ? ThemeMode.light : ThemeMode.dark);

  /// Establece explícitamente el tema y persiste la preferencia en disco.
  static Future<void> setMode(ThemeMode newMode) async {
    if (mode.value == newMode) return;
    mode.value = newMode;
    if (kIsWeb) return;
    try {
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}/$_prefFileName');
      await file.writeAsString(
        newMode == ThemeMode.dark ? 'dark' : 'light',
        flush: true,
      );
    } catch (_) {
      // No interrumpir el cambio visual si falla la escritura local.
    }
  }
}
