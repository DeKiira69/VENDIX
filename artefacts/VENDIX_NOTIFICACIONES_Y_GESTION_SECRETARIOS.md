# VENDIX — NOTIFICACIONES PUSH Y GESTIÓN DE SECRETARIOS ACTIVOS

## 1. Revisión previa de OneSignal + Supabase y Secretarios

- **Infraestructura existente (`lib/config/notification_config.dart`, `lib/services/onesignal_service.dart`, `lib/services/sale_notification_service.dart`):**
  - `OneSignalService` asocia el `External ID` de OneSignal con el `uid` de Firebase Authentication al iniciar sesión.
  - `SaleNotificationService` invoca la Supabase Edge Function `notificar-venta` (`$supabaseUrl/functions/v1/$supabaseNotificarVentaFunction`) enviando `Authorization: Bearer <firebaseIdToken>`, `apikey: <supabaseAnonKey>` y el payload `{ clienteId, clienteUid, ventaIds }`.
  - La Edge Function `notificar-venta` está diseñada específicamente para validar ventas en Firestore y llamar a la API REST de OneSignal desde Supabase Secrets (sin exponer la REST API Key en Flutter). No existe código de Edge Functions versionado en el repositorio actual.
- **Gestión de secretarios (`lib/screens/admin/admin_more_screen.dart`):**
  - `_SecretariosSection` tenía pestañas **Activos** y **En pendiente**, con acciones de **Aprobar** y **Rechazar** únicamente para pendientes, pero **no existía** ninguna acción para finalizar la vinculación de un secretario activo.
  - Además, el filtro de `En pendiente` evaluaba `(d['estado'] == false && aprobado != true)` sin excluir estados terminales como `'finalizado'` o `'rechazado'`.

## 2. Bloques implementados

### 2.1 Bloque 1: Ampliación de Notificaciones Push (`lib/services/push_notification_service.dart`)
Se creó `PushNotificationService` sin alterar `SaleNotificationService`. Envía peticiones POST no bloqueantes (`try/catch`, timeout de 10 s) hacia `$supabaseUrl/functions/v1/notificar-evento` con `{ tipo: 'evento_generico', tipoEvento, destinatarioUids, externalUserIds, titulo, mensaje, data }`:

1. **Nuevo comprobante de pago subido (`ComprobanteService.subirComprobante`):** notifica al Administrador y a los secretarios activos (`estado == true && aprobado == true`) del `adminId`.
2. **Nueva solicitud de empleo (`SolicitudEmpleoScreen._enviarSolicitud`):** notifica al Administrador del emprendimiento.
3. **Solicitud de secretario aprobada (`AdminMoreScreen._aprobarSecretario`):** notifica al `uid` del secretario aprobado.
4. **Finalización de vinculación (`AdminMoreScreen._finalizarVinculacionSecretario`):** notifica al `uid` del ex-secretario.

*(Nota operativa: para que estas push lleguen al dispositivo físico en producción, debe desplegarse la Edge Function `notificar-evento` en Supabase que valide el token de Firebase y reenvíe el `titulo`/`mensaje` a OneSignal usando `include_aliases.external_id = destinatarioUids`. Mientras tanto, el cliente nunca se bloquea ni falla si la función aún no existe.)*

### 2.2 Bloque 2: Finalizar vinculación de Secretarios Activos (`lib/screens/admin/admin_more_screen.dart`)
- En cada tarjeta de la pestaña **Activos**, se agregó la acción **«Finalizar vinculación»**.
- Al tocarla, abre el diálogo **«Finalizar vinculación laboral»** informando que el secretario perderá acceso operativo inmediato conservando su historial comercial, con campo opcional de motivo y botones **«Cancelar»** y **«Finalizar vinculación»**.
- Al confirmar:
  - Actualiza `secretarios/{docId}` sin borrarlo (`estado: false`, `aprobado: false`, `estado_solicitud: 'finalizado'`, `motivo_baja`, `fecha_baja`).
  - Actualiza `usuarios/{secreUid}/mis_empleos/{adminId}` (`estado: false`, `aprobado: false`, `estado_solicitud: 'finalizado'`).
  - Si el ex-secretario no tiene otros empleos activos y su `usuarios/{secreUid}.adminId` correspondía a esa tienda, restablece `rol: 'cliente'`, `adminId: ''`, `secretarioId: ''`.
  - Envía notificación interna (`tipo: 'vinculacion_finalizada'`) y push de OneSignal.
- Se actualizó el filtro de `_SecretariosSection` para excluir `finalizado`, `rechazado` y `renunciado` de las pestañas `Activos` y `En pendiente`.

## 3. Archivos creados y modificados

- **Nuevo:** `lib/services/push_notification_service.dart`
- **Modificados:** `lib/services/comprobante_service.dart`, `lib/screens/client/solicitud_empleo_screen.dart`, `lib/screens/admin/admin_more_screen.dart`

## 4. Verificación

- `flutter analyze --no-pub lib/`: `No issues found! (ran in 9.7s)` (código de salida `0`).
