# Análisis de Auditoría (Solo Lectura) — `VendiX_Cambios_UI_ModoOscuro`

**Fecha de auditoría:** 20 de diciembre de 2026  
**Paquete analizado:** `backups/VendiX_Cambios_UI_ModoOscuro/` (46 archivos `.dart` dentro de `lib/`)  
**Proyecto base comparado:** `flutter_application_1/` (rama `main`, commit `9e60991` — `v1.6.0+8`)  
**Modo de intervención:** Estrictamente solo lectura (ningún archivo del proyecto fue modificado, copiado ni eliminado; ningún comando mutador de Git/GitHub fue ejecutado).

---

## 1. Resumen Ejecutivo — ¿Es seguro descomprimir/unir directo?

**NO. Si descomprimes y reemplazas directamente `VendiX_Cambios_UI_ModoOscuro` sobre la carpeta raíz, la aplicación NO COMPILARÁ.**

### Motivo exacto
Aunque el paquete **no toca** `pubspec.yaml`, `firestore.rules`, `functions/`, `lib/secrets.dart` ni `lib/services/*`, y conserva las colecciones renombradas (`emprendedores` y `productos`), el modo privacidad ("ojito"), comprobantes y chat, **Susan generó el ZIP desde una copia paralela de `v1.6.0` cuyos servicios (`ClientService` y `SupportService`) tienen firmas y métodos distintos a los de tu repositorio raíz (`9e60991`)**.

Al omitir `lib/services/*` del ZIP, **10 pantallas del paquete invocan métodos o parámetros que no existen en tu `lib/services/` actual**, lo cual causaría errores inmediatos de compilación en Dart (`The getter/method '...' isn't defined`) y además eliminaría el uso de tu guardia reutilizable `EmprendimientoBloqueadoGuard`.

### Balance general de los 46 archivos
- **2 archivos nuevos** (`Riesgo Bajo`): núcleo del Modo Oscuro (`ThemeController` y `ThemeModeCardTile` / `ThemeModeIconButton`).
- **0 archivos idénticos**.
- **44 archivos modificados**:
  - **34 archivos de Riesgo Bajo:** cambios netamente gráficos/adaptativos al modo oscuro (`AppTheme.bg`, `surface`, `textPrimary`, `ThemeModeCardTile`, `ThemeModeIconButton`).
  - **10 archivos de Riesgo Alto (CONFLICTO CRÍTICO):** rompen compilación por símbolos inexistentes en `ClientService`/`SupportService` o sustituyen `EmprendimientoBloqueadoGuard`.

---

## 2. Tabla Comparativa Completa de los 46 Archivos

| # | Archivo (`lib/...`) | Estado | Resumen Concreto de Cambios | Riesgo |
| :--- | :--- | :--- | :--- | :--- |
| 1 | `lib/theme/theme_controller.dart` | **Nuevo** | `ThemeController` con `ValueNotifier<ThemeMode>` y persistencia local (`vendix_theme_mode.txt` vía `path_provider`). | **Bajo** |
| 2 | `lib/widgets/theme_toggle_widget.dart` | **Nuevo** | Widgets `ThemeModeCardTile` (switch en Perfil/Configuración) y `ThemeModeIconButton` (botón en encabezados). | **Bajo** |
| 3 | `lib/main.dart` | Modificado | Inicializa `ThemeController.init()`, envuelve `MaterialApp` en `ValueListenableBuilder<ThemeMode>` con `darkTheme: AppTheme.darkTheme`. | **Bajo** |
| 4 | `lib/theme/app_theme.dart` | Modificado | Paleta Modo Oscuro (`darkBackground`, `darkSurface`, `darkBorder`, etc.), `AppTheme.darkTheme` y helpers adaptativos (`bg`, `surface`, `textPrimary`, `accent`, `cardDecoration`). | **Bajo** |
| 5 | `lib/screens/admin/admin_home_screen.dart` | Modificado | Modo oscuro + **CONFLICTO:** llama a `ClientService.registroPerteneceATienda` (inexistente en raíz) y reemplaza `EmprendimientoBloqueadoGuard`. | **Alto** |
| 6 | `lib/screens/secretary/secretary_shell.dart` | Modificado | Modo oscuro + **CONFLICTO:** elimina `EmprendimientoBloqueadoGuard` y lo reemplaza por `StreamBuilder` inline distinto. | **Alto** |
| 7 | `lib/screens/client/client_welcome_hub_screen.dart` | Modificado | Modo oscuro + **CONFLICTO:** llama a `SupportService.verificarBloqueoEmprendimiento` y `ClientService.streamSaldoClientePorTienda` (inexistentes en raíz); elimina `_SaldoTiendaBadge` y `_cancelarEsperaDesdeHub`. | **Alto** |
| 8 | `lib/screens/client/entrepreneur_status_screen.dart` | Modificado | Modo oscuro + **CONFLICTO:** llama a `SupportService.cancelarEsperaEmprendimiento` (en raíz se llama `cancelarSolicitudEmprendimiento`). | **Alto** |
| 9 | `lib/screens/secretary/clients_screen.dart` | Modificado | Modo oscuro + **CONFLICTO:** llama a `ClientService.registroPerteneceATienda` (inexistente en raíz). | **Alto** |
| 10 | `lib/screens/secretary/home_screen.dart` | Modificado | Modo oscuro + **CONFLICTO:** llama a `ClientService.registroPerteneceATienda` (inexistente en raíz). | **Alto** |
| 11 | `lib/screens/secretary/payments_screen.dart` | Modificado | Modo oscuro + **CONFLICTO:** llama a `ClientService.registroPerteneceATienda` (inexistente en raíz). | **Alto** |
| 12 | `lib/screens/secretary/statistics_screen.dart` | Modificado | Modo oscuro + **CONFLICTO:** llama a `ClientService.registroPerteneceATienda` (inexistente en raíz). | **Alto** |
| 13 | `lib/screens/support/support_request_detail_screen.dart` | Modificado | Modo oscuro + **CONFLICTO:** usa `SupportService.motivosRapidosBloqueo` (inexistente) y parámetros `dataEmprendimiento`/`motivoBloqueo` (en raíz son `dataSolicitud`/`motivo`). | **Alto** |
| 14 | `lib/screens/support/support_tracking_detail_screen.dart` | Modificado | Modo oscuro + **CONFLICTO:** usa `SupportService.motivosRapidosBloqueo` y parámetros `dataEmprendimiento`/`motivoBloqueo` incompatibles con raíz. | **Alto** |
| 15 | `lib/screens/admin/admin_more_screen.dart` | Modificado | Adaptación visual a `AppTheme.*` para modo claro/oscuro sin alterar lógica de secretarios ni comprobantes. | **Bajo** |
| 16 | `lib/screens/admin/admin_profile_screen.dart` | Modificado | Adaptación visual a modo oscuro e inclusión de `ThemeModeCardTile`. | **Bajo** |
| 17 | `lib/screens/admin/revisar_comprobantes_screen.dart` | Modificado | Colores y tarjetas adaptativas a modo oscuro. | **Bajo** |
| 18 | `lib/screens/auth/login_screen.dart` | Modificado | Modo oscuro + botón `ThemeModeIconButton` en encabezado, conservando enrutamiento y `emprendedores`. | **Bajo** |
| 19 | `lib/screens/auth/register_admin_screen.dart` | Modificado | Colores y campos adaptativos a modo oscuro. | **Bajo** |
| 20 | `lib/screens/auth/register_client_screen.dart` | Modificado | Colores y campos adaptativos a modo oscuro. | **Bajo** |
| 21 | `lib/screens/auth/register_entrepreneur_screen.dart` | Modificado | Colores y campos adaptativos a modo oscuro. | **Bajo** |
| 22 | `lib/screens/chat/store_chats_list_screen.dart` | Modificado | Fondos, textos y bordes adaptativos a modo oscuro. | **Bajo** |
| 23 | `lib/screens/chat/store_chat_detail_screen.dart` | Modificado | Burbujas, barra de entrada y fondos adaptativos a modo oscuro. | **Bajo** |
| 24 | `lib/screens/client/client_balance_screen.dart` | Modificado | Colores adaptativos a modo oscuro (conserva `compras(id, adminId: adminId)` y `pagos(id, adminId: adminId)`). | **Bajo** |
| 25 | `lib/screens/client/client_home_screen.dart` | Modificado | Modo oscuro conservando el "ojito" (`_mostrarImportes`), `emprendedores` y aislamiento por `adminId`. | **Bajo** |
| 26 | `lib/screens/client/client_profile_screen.dart` | Modificado | Modo oscuro + `ThemeModeCardTile` para alternar tema desde Perfil del Cliente. | **Bajo** |
| 27 | `lib/screens/client/client_purchases_screen.dart` | Modificado | Colores adaptativos a modo oscuro (conserva `compras(..., adminId: adminId)`). | **Bajo** |
| 28 | `lib/screens/client/client_shell.dart` | Modificado | `Scaffold` y `NavigationBar` adaptativos a modo oscuro. | **Bajo** |
| 29 | `lib/screens/client/create_entrepreneur_request_screen.dart` | Modificado | Campos, tarjetas de cédula y botones adaptativos a modo oscuro. | **Bajo** |
| 30 | `lib/screens/client/enter_code_screen.dart` | Modificado | Colores y escáner adaptativos a modo oscuro (conserva bloqueo de desasociación). | **Bajo** |
| 31 | `lib/screens/client/mis_comprobantes_screen.dart` | Modificado | Tarjetas y filtros adaptativos a modo oscuro. | **Bajo** |
| 32 | `lib/screens/client/solicitud_empleo_screen.dart` | Modificado | Tarjetas de tiendas y diálogo adaptativos a modo oscuro. | **Bajo** |
| 33 | `lib/screens/client/widgets/client_chatbot_sheet.dart` | Modificado | Modal de burbuja IA + Chat adaptado a modo oscuro. | **Bajo** |
| 34 | `lib/screens/client/widgets/client_store_chat_panel.dart` | Modificado | Panel de chat del cliente adaptado a modo oscuro. | **Bajo** |
| 35 | `lib/screens/secretary/clothing_prices_screen.dart` | Modificado | Colores adaptativos a modo oscuro (conserva `adminId` y «Productos»). | **Bajo** |
| 36 | `lib/screens/secretary/jornadas_screen.dart` | Modificado | Tarjetas y botones de jornadas adaptados a modo oscuro. | **Bajo** |
| 37 | `lib/screens/secretary/more_screen.dart` | Modificado | Modo oscuro + `ThemeModeCardTile` en menú Más del Secretario. | **Bajo** |
| 38 | `lib/screens/secretary/quick_sales_screen.dart` | Modificado | Colores adaptativos a modo oscuro (conserva filtro `productos` por `adminId`). | **Bajo** |
| 39 | `lib/screens/splash/splash_screen.dart` | Modificado | Fondo adaptable `AppTheme.bg(context)` en lugar de `Colors.white`. | **Bajo** |
| 40 | `lib/screens/support/support_dashboard_screen.dart` | Modificado | Modo oscuro + `ThemeModeIconButton` en encabezado del panel Administrador (conserva filtro `Bloqueados`). | **Bajo** |
| 41 | `lib/widgets/store_location_map.dart` | Modificado | Colores de diálogo y controles de mapa adaptados a modo oscuro. | **Bajo** |
| 42 | `lib/widgets/comprobantes/adjuntar_comprobante_sheet.dart` | Modificado | Modal inferior de comprobante adaptado a modo oscuro. | **Bajo** |
| 43 | `lib/widgets/qr/store_qr_dialog.dart` | Modificado | Diálogo de QR adaptado a modo oscuro (mantiene fondo blanco del QR para escaneo). | **Bajo** |
| 44 | `lib/widgets/reports/export_report_dialog.dart` | Modificado | Modal de generación Excel/PDF adaptado a modo oscuro. | **Bajo** |
| 45 | `lib/widgets/reports/send_weekly_report_dialog.dart` | Modificado | Modal de reporte semanal adaptado a modo oscuro. | **Bajo** |
| 46 | `lib/widgets/sales/product_selector_modal.dart` | Modificado | Selector múltiple de productos adaptado a modo oscuro. | **Bajo** |

---

## 3. Detalle de Cambios Gráficos / Modo Oscuro Implementados

1. **Arquitectura de Tema (`theme_controller.dart` + `app_theme.dart` + `main.dart`):**
   - Controlador reactivo sin dependencias nuevas (`ValueNotifier<ThemeMode>` + archivo local `vendix_theme_mode.txt` vía `path_provider`, con fallback seguro en Web).
   - Paleta oscura índigo-carbón (`#12101A` fondo, `#1C1829` superficie, `#322B47` bordes, `#9B7BF0` acento violeta claro) y helpers `AppTheme.bg(context)`, `surface(context)`, `textPrimary(context)`, `textMuted(context)`, `borderOf(context)`, `cardDecoration(context)`.
2. **Controles de cambio de tema (`theme_toggle_widget.dart`):**
   - `ThemeModeCardTile`: tarjeta con switch en pantallas de Perfil y Configuración (`admin_profile_screen.dart`, `client_profile_screen.dart`, `secretary/more_screen.dart`).
   - `ThemeModeIconButton`: botón de sol/luna en encabezados (`login_screen.dart`, `client_welcome_hub_screen.dart`, `support_dashboard_screen.dart`).
3. **Adaptación masiva de pantallas y modales:** Sustitución de colores fijos (`Colors.white`, `AppTheme.dark`, `AppTheme.background`) por helpers adaptativos de `AppTheme` en las pantallas de los 4 roles y los 6 modales/widgets compartidos.

---

## 4. Conflictos Críticos y Advertencias Detectadas

### A. Símbolos inexistentes en tu `lib/services/` (Rompen compilación)
1. **`ClientService.registroPerteneceATienda`** — Referenciado en 5 archivos (`admin_home_screen.dart`, `clients_screen.dart`, `home_screen.dart`, `payments_screen.dart`, `statistics_screen.dart`). No existe en tu `lib/services/client_service.dart`.
2. **`ClientService.streamSaldoClientePorTienda`** — Referenciado en `client_welcome_hub_screen.dart`. No existe en tu `lib/services/client_service.dart`.
3. **`SupportService.verificarBloqueoEmprendimiento`** — Referenciado en `client_welcome_hub_screen.dart`. No existe en tu `lib/services/support_service.dart`.
4. **`SupportService.cancelarEsperaEmprendimiento`** — Referenciado en `entrepreneur_status_screen.dart`. En tu `lib/services/support_service.dart` se llama `cancelarSolicitudEmprendimiento`.
5. **`SupportService.motivosRapidosBloqueo`** y firmas `bloquearEmprendimiento(dataEmprendimiento:, motivoBloqueo:)` / `desbloquearEmprendimiento(dataEmprendimiento:)` — Referenciados en `support_request_detail_screen.dart` y `support_tracking_detail_screen.dart`. En tu raíz `motivosRapidosBloqueo` no existe y los parámetros se llaman `dataSolicitud` y `motivo`.

### B. Regresión arquitectónica
- `admin_home_screen.dart` y `secretary_shell.dart` del paquete eliminan el import y uso de `lib/widgets/emprendimiento_bloqueado_view.dart` (`EmprendimientoBloqueadoGuard`), duplicando la lógica de bloqueo dentro de cada pantalla.

### C. Verificación de archivos protegidos y estado frente a `main`
- **No tocados por el paquete:** `lib/secrets.dart`, `lib/services/*`, `pubspec.yaml`, `firestore.rules`, `functions/`.
- **Estado del repositorio local:** `main` está en `9e60991` (`v1.6.0`), sin modificaciones en archivos rastreados (solo sin seguimiento `artefacts/MANUAL_TECNICO_VENDIX_100.md`, `artifacts/`, `lib/data/datos_prueba.dart`, `run_brave.bat`, `run_web.bat`).
- **Archivos antiguos en `backups/`:** `backups/admin_more_screen.dart` y `backups/clients_screen_fixed.dart` (fechados `17/11/2026`) son copias viejas ignoradas por `.gitignore` y no referenciadas por el proyecto; **pueden borrarse sin riesgo**.

---

## 5. Recomendación Exacta de Fusión

1. **Sí pueden copiarse directamente (36 archivos — Riesgo Bajo):**
   - Los **2 archivos nuevos:** `lib/theme/theme_controller.dart` y `lib/widgets/theme_toggle_widget.dart`.
   - Los **34 archivos de Riesgo Bajo** listados en la tabla (`lib/main.dart`, `lib/theme/app_theme.dart`, pantallas de Auth, Chat, Comprobantes, Perfil, Splash, `support_dashboard_screen.dart`, `clothing_prices_screen.dart`, `quick_sales_screen.dart`, `jornadas_screen.dart`, `more_screen.dart`, `client_home_screen.dart`, `client_balance_screen.dart`, `client_purchases_screen.dart`, `client_shell.dart`, `enter_code_screen.dart`, `create_entrepreneur_request_screen.dart`, `solicitud_empleo_screen.dart` y los 6 widgets).
2. **NO copiar directo — fusionar manualmente conservando la lógica de tu raíz (10 archivos — Riesgo Alto):**
   - `admin_home_screen.dart`, `secretary_shell.dart`, `client_welcome_hub_screen.dart`, `entrepreneur_status_screen.dart`, `clients_screen.dart`, `secretary/home_screen.dart`, `payments_screen.dart`, `statistics_screen.dart`, `support_request_detail_screen.dart` y `support_tracking_detail_screen.dart`.
   - En esos 10 archivos se debe tomar **solo la capa visual (`AppTheme.*` y `ThemeModeIconButton`)** conservando intactos tus métodos reales (`EmprendimientoBloqueadoGuard`, `_SaldoTiendaBadge`, `SupportService.cancelarSolicitudEmprendimiento`, `bloquearEmprendimiento(dataSolicitud:, motivo:)` y tus consultas actuales de `ClientService`).
3. **Verificación obligatoria tras fusionar:** Ejecutar `flutter analyze --no-pub lib/` antes de compilar el APK.
