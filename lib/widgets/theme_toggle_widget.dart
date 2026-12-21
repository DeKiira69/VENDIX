import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/theme_controller.dart';

/// Tarjeta elegante para alternar entre Modo Claro y Modo Oscuro
/// desde las pantallas de Perfil y Configuración de cada rol.
class ThemeModeCardTile extends StatelessWidget {
  final bool compact;

  const ThemeModeCardTile({super.key, this.compact = false});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: ThemeController.mode,
      builder: (context, mode, _) {
        final isDark = mode == ThemeMode.dark;
        final accent = AppTheme.accent(context);

        return Container(
          decoration: AppTheme.cardDecoration(context, radius: 16),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(16),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => ThemeController.toggle(),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: compact ? 8 : 12,
                ),
                child: Row(
                  children: [
                    Container(
                      padding: EdgeInsets.all(compact ? 7 : 9),
                      decoration: BoxDecoration(
                        color: AppTheme.accentSoft(context),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Icon(
                        isDark
                            ? Icons.dark_mode_rounded
                            : Icons.light_mode_rounded,
                        color: accent,
                        size: compact ? 18 : 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Apariencia',
                            style: TextStyle(
                              fontSize: compact ? 13 : 14,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textPrimary(context),
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            isDark ? 'Modo oscuro activado' : 'Modo claro activado',
                            style: TextStyle(
                              fontSize: compact ? 11 : 12,
                              color: AppTheme.textMuted(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Switch.adaptive(
                      value: isDark,
                      onChanged: (val) => ThemeController.setMode(
                        val ? ThemeMode.dark : ThemeMode.light,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Botón compacto para alternar entre Modo Claro y Modo Oscuro en encabezados
/// (Login, Hub de bienvenida, Panel de Administrador).
class ThemeModeIconButton extends StatelessWidget {
  final bool onBrandSurface;

  const ThemeModeIconButton({super.key, this.onBrandSurface = false});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: ThemeController.mode,
      builder: (context, mode, _) {
        final isDark = mode == ThemeMode.dark;
        final bgColor = onBrandSurface
            ? Colors.white.withValues(alpha: 0.16)
            : AppTheme.accentSoft(context);
        final iconColor = onBrandSurface
            ? Colors.white
            : AppTheme.accent(context);

        return Tooltip(
          message: isDark ? 'Cambiar a modo claro' : 'Cambiar a modo oscuro',
          child: Material(
            color: bgColor,
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => ThemeController.toggle(),
              child: Padding(
                padding: const EdgeInsets.all(9),
                child: Icon(
                  isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
                  size: 19,
                  color: iconColor,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
