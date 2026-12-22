# VendiX — Corrección del Chat Multi-Tienda, Reglas Firestore y Selector de Emprendimiento Activo

## 1. Resumen Ejecutivo

Se resolvieron dos incidencias reportadas durante pruebas multi-tienda en dispositivo físico:
1. **Chat multi-tienda:** Los mensajes no se enviaban en ninguno de los dos sentidos y las conversaciones se mezclaban al cambiar entre emprendimientos.
2. **Selector de tienda activa en Cliente:** No se distinguía visualmente cuál emprendimiento estaba activo al tener múltiples tiendas vinculadas.

El análisis estático (`flutter analyze --no-pub lib/`) finalizó limpio (`No issues found!`) y se compiló el binario `VENDIX_release.apk`.

## 2. Diagnóstico y Solución del Chat Multi-Tienda

### 2.1. Causas raíz identificadas
- **Mezcla de conversaciones entre emprendimientos:** `ChatService.resolverContextoChatCliente()` consultaba `clientes` por `uid` y tomaba siempre `activos.first`, ignorando `usuarios/{uid}.adminId` y `clienteDocId`. Además, `ClientChatbotFAB` no refrescaba el contexto al cambiar de tienda y `ClientStoreChatPanel` no tenía `Key` asociada al `chatId`.
- **Fallo en el envío de mensajes:**
  - En `ChatService.enviarMensaje()`, cuando el documento padre ya existía, se ejecutaban `batch.set(chatRef, ...)` y `batch.update(chatRef, ...)` sobre el mismo documento en un único `WriteBatch`, provocando rechazo en Firestore.
  - En `firestore.rules`, `isSecretarioAutorizadoDeTienda(adminId)` validaba únicamente `estado == true` booleano en `secretarios/${uid}_${adminId}` (excluyendo estados en texto `'activo'`/`'aprobado'` o secretarios con otro ID de documento) y `puedeAccederAChatData` no usaba `.get(...)` seguro para todos los campos.

### 2.2. Cambios implementados
- `lib/services/chat_service.dart`:
  - `resolverContextoChatCliente()` lee primero `usuarios/{uid}` (`adminId` y `clienteDocId`) y selecciona la ficha activa coincidente en `clientes`, aislando estrictamente `chatId = "${canonicalAdminId}_${clienteUid}"`.
  - `enviarMensaje()` unifica metadatos y contadores `noLeidosPor` en un único `batch.update(chatRef, ...)` y evita ocultar errores distintos de `not-found` en `chatRef.get()`.
- `lib/screens/client/widgets/client_chatbot_sheet.dart`:
  - `ClientChatbotFAB` escucha `ClientService.sessionVersion` para actualizar el badge de no leídos al cambiar de tienda.
  - `ClientStoreChatPanel` recibe `key: ValueKey(_contextoChat?.chatId ?? 'sin-chat')` para reiniciar stream y estado al cambiar de tienda.
- `lib/screens/client/widgets/client_store_chat_panel.dart`:
  - `didUpdateWidget` reinicia `_ultimoTotalMensajes = 0` y marca como leído cuando cambia `chatId`.
- `firestore.rules`:
  - `isSecretarioAutorizadoDeTienda` acepta `estado == true` o `estado in ['activo', 'aprobado']` y respalda también con `usuarios/{uid}/mis_empleos/{adminId}`.
  - `allow list` en `/chats/{chatId}` usa campos directos (`request.auth.uid in resource.data.participantes || resource.data.clienteUid == request.auth.uid || resource.data.get('administradorUid', '') == request.auth.uid`) para validación estática de consultas sin `PERMISSION_DENIED`.
  - `puedeAccederAChatData` usa `.get(...)` seguro sin duplicar evaluaciones sobre `emprendimientoId`.
  - **Nota operativa:** Es necesario publicar el archivo `firestore.rules` actualizado en Firebase Console.
- `lib/screens/chat/store_chats_list_screen.dart` y terminología global:
  - Barra de búsqueda funcional en tiempo real (filtra conversaciones por nombre, teléfono o último mensaje y muestra clientes vinculados sin chat previo).
  - Reemplazo global de `"clienta / clientas"` por `"cliente / clientes"` en `models`, `screens` y `services`.

## 3. Mejora UX/UI del Selector de Tienda Activa (Modo Claro y Modo Oscuro)

- `lib/screens/client/client_profile_screen.dart`:
  - En *Mis emprendimientos*, cada tienda se muestra en tarjeta con borde resaltado, fondo `AppTheme.accentSoft`, badge **"Activa"** (`AppTheme.greenSoft` / `AppTheme.greenOf`) e ícono `Icons.check_circle`.
  - La tarjeta del perfil muestra también el badge **"Activa"** y al cambiar muestra el `SnackBar` `"Cambiaste a <Nombre de tienda>"`.
- `lib/screens/client/client_home_screen.dart`:
  - Se agregó un chip en el encabezado mostrando en tiempo real `Tienda activa: <Nombre>`.
- `lib/screens/client/client_welcome_hub_screen.dart`:
  - En *Mis Tiendas*, la tienda activa se resalta con borde y fondo `AppTheme.accentSoft`, badge **"Activa"** y confirmación `SnackBar` al entrar.

## 4. Verificación

- `flutter analyze --no-pub lib/`: **`No issues found!`** (`0` errores, `0` advertencias).
- `flutter build apk --release`: binario `VENDIX_release.apk` compilado localmente.
