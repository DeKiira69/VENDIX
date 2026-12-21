# VendiX v1.6.1 — Integración de Modo Oscuro, Actualización de README y Release

## 1. Resumen Ejecutivo

Se integró de forma quirúrgica el **Modo Oscuro** y las mejoras visuales enviadas por el equipo (`VendiX_Cambios_UI_ModoOscuro`) sobre la base funcional de `v1.6.0+8` (`9e60991`), elevando la versión del proyecto a **`1.6.1+9`**. Además, se confirmó la eliminación de la carpeta temporal `backups/` para evitar duplicidades al compilar en Flutter, se actualizó el logo y el botón de descarga en `README.md` hacia `v1.6.1`, y se verificó el análisis estático limpio (`No issues found!`).

## 2. Integración de Modo Oscuro y UI (`lib/`)

### 2.1. Archivos de Riesgo Bajo (36 archivos integrados)
- **Nuevos archivos:**
  - `lib/theme/theme_controller.dart`
  - `lib/widgets/theme_toggle_widget.dart`
- **Core y tema:**
  - `lib/main.dart`
  - `lib/theme/app_theme.dart`
- **Pantallas (26 archivos):** `admin_more_screen.dart`, `admin_profile_screen.dart`, `revisar_comprobantes_screen.dart`, `login_screen.dart`, `register_admin_screen.dart`, `register_client_screen.dart`, `register_entrepreneur_screen.dart`, `store_chats_list_screen.dart`, `store_chat_detail_screen.dart`, `client_balance_screen.dart`, `client_home_screen.dart`, `client_profile_screen.dart`, `client_purchases_screen.dart`, `client_shell.dart`, `create_entrepreneur_request_screen.dart`, `enter_code_screen.dart`, `mis_comprobantes_screen.dart`, `solicitud_empleo_screen.dart`, `client_chatbot_sheet.dart`, `client_store_chat_panel.dart`, `clothing_prices_screen.dart`, `jornadas_screen.dart`, `more_screen.dart`, `quick_sales_screen.dart`, `splash_screen.dart`, `support_dashboard_screen.dart`.
- **Widgets compartidos (6 archivos):** `store_location_map.dart`, `adjuntar_comprobante_sheet.dart`, `store_qr_dialog.dart`, `export_report_dialog.dart`, `send_weekly_report_dialog.dart`, `product_selector_modal.dart`.

### 2.2. Archivos de Riesgo Alto (10 archivos + guard adaptados manualmente)
Se aplicaron únicamente los estilos adaptativos `AppTheme.*` y `ThemeModeIconButton`, conservando intacta la lógica de `v1.6.0`:
- `lib/widgets/emprendimiento_bloqueado_view.dart`: adaptado a `AppTheme.bg`, `cardDecoration`, `redOf`, `redSoft`, `textPrimary`.
- `lib/screens/admin/admin_home_screen.dart` y `lib/screens/secretary/secretary_shell.dart`: conservan `EmprendimientoBloqueadoGuard` y el filtrado por `ClientService.activeStoreIds`.
- `lib/screens/client/client_welcome_hub_screen.dart`: agrega `ThemeModeIconButton`, conserva la consulta directa a `emprendedores/{adminId}` en `_entrarComoSecretario`, la cancelación de espera y `_SaldoTiendaBadge` usando `ClientService.compras` y `ClientService.pagos` por `adminId`.
- `lib/screens/client/entrepreneur_status_screen.dart`: conserva `SupportService.cancelarSolicitudEmprendimiento(motivo: ...)`.
- `lib/screens/secretary/clients_screen.dart`, `home_screen.dart`, `payments_screen.dart` y `statistics_screen.dart`: conservan el aislamiento actual de clientes y ventas por tienda.
- `lib/screens/support/support_request_detail_screen.dart` y `support_tracking_detail_screen.dart`: conservan `dataSolicitud`, `motivo` y la lista local de motivos de bloqueo.

### 2.3. Archivos protegidos sin modificaciones
- `lib/secrets.dart`
- `lib/services/*`
- `firestore.rules`
- `functions/`

## 3. Actualización de Versión y `README.md`

- `pubspec.yaml`: actualizado de `1.6.0+8` a **`1.6.1+9`**.
- `README.md`:
  - Logo principal actualizado a `https://i.ibb.co/pBgKGgPY/Gemini-Generated-Image-4f5d69e7788ed0a5.png`.
  - Botón/badge de descarga actualizado a **`v1.6.1`** (`https://github.com/DeKiira69/VENDIX/releases/download/v1.6.1/VENDIX_release.apk`).
  - Sección de novedades actualizada con los cambios de `v1.6.1`.

## 4. Verificación Técnica

- `flutter pub get`: ejecutado sin errores.
- `flutter analyze --no-pub lib/`: **`No issues found!`** (`0` errores y `0` advertencias).
- `flutter build apk --release`: compilación de `VENDIX_release.apk` (`v1.6.1+9`).
