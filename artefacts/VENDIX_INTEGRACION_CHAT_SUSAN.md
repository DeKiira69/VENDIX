# VendiX — Análisis e Integración del Módulo de Chat (Respaldo de Susan)

**Origen analizado:** `cambios_susan/VENDIX_proyecto_chat (1)`  
**Proyecto destino:** Raíz del repositorio (`v1.5.2`, commit base `b4d2d59`)  
**Verificación estática:** `flutter analyze --no-pub lib/` → `No issues found! (ran in 37.1s)`

---

## 1. Análisis del respaldo de Susan

Al comparar `cambios_susan/VENDIX_proyecto_chat (1)` contra el proyecto raíz se determinó que Susan desarrolló el módulo de chat sobre una copia previa (`v1.5.1`). Por ello, **no se sobrescribieron** los archivos actualizados en `v1.5.2` (`prenda_model.dart`, `prenda_service.dart`, `client_home_screen.dart`, `client_purchases_screen.dart`, `gemini_service.dart`, `excel_report_service.dart`), sino que se **fusionaron únicamente** los archivos nuevos y las integraciones específicas del chat.

- **Dependencias (`pubspec.yaml`):** Sin cambios ni paquetes nuevos requeridos.

---

## 2. Arquitectura del Chat implementado

### A. Modelo y Servicio en Cloud Firestore
- **Conversación compartida (`chats/{adminId}_{clienteUid}`):**
  - Identificador determinístico generado por `ChatService.generarChatId(adminId, clienteUid)` en `lib/services/chat_service.dart`.
  - Una sola conversación por pareja `(emprendimiento, clienta)` donde participan simultáneamente la clienta, el emprendedor y los secretarios activos autorizados (`ChatService.esSecretarioAutorizado`).
  - Lleva control de participantes, último mensaje, emisor, rol y mapa de contadores `noLeidosPor` por UID.
- **Mensajes (`chats/{chatId}/mensajes`):**
  - Modelados con `ChatMensaje` y `ChatRol` (`cliente`, `admin`, `secretario`) en `lib/models/chat_model.dart`, con soporte de estado de lectura (`leidoPor`).

### B. Interfaz de Usuario (Cliente y Negocio)
- **Cliente (`lib/screens/client/widgets/client_chatbot_sheet.dart` y `client_store_chat_panel.dart`):**
  - La burbuja de chat del cliente ahora ofrece dos pestañas segmentadas: **Asistente Vendix** (IA Gemini) y **Chat** (conversación directa en tiempo real con el emprendimiento, con badge de no leídos).
- **Emprendedor y Secretario (`lib/screens/chat/store_chats_list_screen.dart` y `store_chat_detail_screen.dart`):**
  - **Botón en barra superior y tarjeta de acceso rápido «Mensajes de Clientas»** con contador en tiempo real de mensajes sin leer en `lib/screens/admin/admin_home_screen.dart` y `lib/screens/secretary/home_screen.dart` (conservando intacto el modo privacidad "ojito" y la terminología de «Productos»).
  - Permite diferenciar claramente si responde el **Emprendedor** o un **Secretario**.

### C. Notificaciones Push del Chat
- **`lib/services/push_notification_service.dart`:** Se integró el método `notificarMensajeChat` (`tipoEvento: 'chat_mensaje'`), excluyendo explícitamente al emisor actual para evitar auto-notificaciones.
- **`lib/services/chat_notification_router.dart` y `lib/main.dart`:** Se registró `ChatNotificationRouter.iniciar()` y `navigatorKey` en `MaterialApp` para enrutar al usuario directamente al chat al tocar una notificación push de mensaje.

---

## 3. Resumen de archivos integrados en el proyecto raíz

| Tipo | Archivo | Propósito |
| :--- | :--- | :--- |
| Nuevo | `lib/models/chat_model.dart` | Modelos `ChatRol`, `ChatConversacion`, `ChatMensaje`, `ContextoChatCliente` |
| Nuevo | `lib/services/chat_service.dart` | Lógica compartida Firestore (`chats` / `mensajes`), no leídos y equipo autorizado |
| Nuevo | `lib/services/chat_notification_router.dart` | Enrutamiento al tocar notificaciones push de chat |
| Nuevo | `lib/screens/client/widgets/client_store_chat_panel.dart` | Panel de chat humano dentro de la burbuja del cliente |
| Nuevo | `lib/screens/chat/store_chats_list_screen.dart` | Bandeja de conversaciones de clientas para Admin y Secretario |
| Nuevo | `lib/screens/chat/store_chat_detail_screen.dart` | Sala de chat individual para Admin y Secretario |
| Nuevo | `test/chat_model_service_test.dart` | Pruebas unitarias de modelos y generación de `chatId` |
| Fusionado | `lib/screens/client/widgets/client_chatbot_sheet.dart` | Pestañas *Asistente Vendix* y *Chat* |
| Fusionado | `lib/main.dart` | Inicialización de `ChatNotificationRouter` y `navigatorKey` |
| Fusionado | `lib/services/push_notification_service.dart` | Evento 5 `notificarMensajeChat` |
| Fusionado | `lib/screens/admin/admin_home_screen.dart` | Ícono y tarjeta *Mensajes de Clientas* con badge |
| Fusionado | `lib/screens/secretary/home_screen.dart` | Ícono y acceso *Mensajes de Clientas* con badge |
