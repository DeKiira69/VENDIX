# VendiX `v1.5.3` — Integración de Chat en Tiempo Real, Reglas Firestore y Complicaciones Resueltas

**Fecha:** 10 de diciembre de 2026  
**Versión (`pubspec.yaml`):** `1.5.3+7`  
**Verificación estática (`flutter analyze --no-pub lib/`):** `No issues found! (ran in 152.3s)`

---

## 1. Nuevos cambios integrados en `v1.5.3`

### A. Módulo de Chat en Tiempo Real (`chats/{adminId}_{clienteUid}`)
- **Arquitectura compartida (`lib/models/chat_model.dart`, `lib/services/chat_service.dart`):**
  - Conversación determinística por par `(adminId, clienteUid)` con subcolección `mensajes`, compartida entre la clienta (`cliente`), el emprendedor (`admin`) y los secretarios activos autorizados (`secretario`), con contadores de mensajes no leídos (`noLeidosPor`) y lectura (`leidoPor`).
- **Interfaz del Cliente (`lib/screens/client/widgets/client_chatbot_sheet.dart`, `client_store_chat_panel.dart`):**
  - Burbuja unificada con pestañas segmentadas para alternar entre **Asistente Vendix (IA Gemini)** y **Chat** directo con el emprendimiento, mostrando badge de mensajes sin leer.
- **Interfaz de Emprendedor y Secretario (`lib/screens/chat/store_chats_list_screen.dart`, `store_chat_detail_screen.dart`):**
  - Accesos rápidos **«Mensajes de Clientas»** y botón superior con badge en `lib/screens/admin/admin_home_screen.dart`, `lib/screens/secretary/home_screen.dart` y `lib/screens/secretary/secretary_shell.dart`.
- **Notificaciones Push y Enrutamiento:**
  - `PushNotificationService.notificarMensajeChat` en `lib/services/push_notification_service.dart` (excluye al emisor actual para evitar auto-notificaciones).
  - `ChatNotificationRouter.iniciar()` + `navigatorKey` en `lib/main.dart`.
- **Pruebas unitarias:** `test/chat_model_service_test.dart`.

### B. Firebase Cloud Functions y Reglas de Seguridad
- `firestore.rules` (reglas de seguridad actualizadas para la colección `chats` y colecciones comerciales).
- `firebase.json`, `functions/index.js` y `functions/package.json`.

### C. Continuidad de `v1.5.2`
- Se conservan intactos el aislamiento estricto del catálogo por `adminId`, la terminología unificada «Productos» y el modo privacidad ("ojito") en Administrador, Secretario y Cliente.

---

## 2. Complicaciones encontradas y cómo se resolvieron

1. **Respaldo de Susan basado en `v1.5.1` (riesgo de regresión sobre `v1.5.2`):**
   - *Problema:* La carpeta de respaldo del chat contenía copias anteriores de `prenda_service.dart`, `prenda_model.dart`, `client_home_screen.dart`, `client_purchases_screen.dart`, `gemini_service.dart` y `excel_report_service.dart`.
   - *Solución:* Se realizó una fusión selectiva archivo por archivo en lugar de sobrescribir toda la carpeta `lib/`, preservando el aislamiento por `adminId` y la terminología «Productos» de `v1.5.2`.
2. **Fusión de `CAMBIOS_HOY` con archivos temporales y cachés duplicados:**
   - *Problema:* La carpeta `CAMBIOS_HOY` incluía directorios temporales (`.cxx`, `ephemeral`, `.git`) y duplicaba el árbol completo de `lib/`, lo cual habría generado errores de compilación en Flutter si permanecía dentro del proyecto.
   - *Solución:* Se resguardaron intactos `lib/secrets.dart`, `lib/firebase_options.dart` y `android/app/google-services.json`, se fusionaron los cambios con `robocopy` excluyendo cachés/`.git`, y se eliminó `CAMBIOS_HOY` tras verificar `flutter pub get` y `flutter analyze`.
3. **Conflicto de firmas Android al instalar en dispositivo físico (`Infinix X6855`):**
   - *Problema:* `INSTALL_FAILED_UPDATE_INCOMPATIBLE` al instalar `app-debug.apk` sobre una versión previa firmada como Release.
   - *Solución:* Desinstalación limpia de la versión previa e instalación correcta de la compilación nueva, verificando arranque de Flutter + OneSignal sin excepciones.
4. **Aviso inofensivo de `assets/templates/`:**
   - *Detalle:* `pubspec.yaml` declara `assets/templates/` para plantillas opcionales de Excel; cuando la carpeta no existe, `ExcelReportService` genera el libro `.xlsx` desde cero sin afectar la compilación ni el funcionamiento.
