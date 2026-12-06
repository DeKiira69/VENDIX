# VENDIX — DESASOCIACIÓN DE CLIENTES DEL EMPRENDIMIENTO

## 1. Hallazgos de la revisión previa

- **Gestión de clientes (`lib/screens/secretary/clients_screen.dart`):** Existía creación, visualización de detalle, historial de prendas/pagos, registro de prendas y registro de abonos, pero **no existía** ninguna opción para eliminar ni desasociar un cliente desde el Administrador o Secretario.
- **Filtrado compartido (`lib/services/client_service.dart`):** Tanto `ClientsScreen`, `QuickSalesScreen`, `PaymentsScreen` como `ClientService.todosLosClientes()` utilizan `ClientService.clientePerteneceATienda(...)` para filtrar clientes de la tienda activa. `ReportDataService` también usa ese método para generar reportes históricos.
- **Asociación por código/QR (`lib/screens/client/enter_code_screen.dart`):** Resolvía `adminId` desde `secretarios`, `Administradores` o `usuarios` e invocaba directamente `ClientService.vincularUsuarioActualATienda(...)` sin validar si el cliente había sido desasociado previamente por el negocio.

## 2. Implementación realizada

### 2.1 Preservación de integridad comercial y estado lógico
- No se elimina físicamente `clientes/{clienteId}`, `compras`, `pagos` ni `comprobantes_pago`.
- En `ClientService.desasociarClienteDelEmprendimiento(...)` (`lib/services/client_service.dart`), se actualiza `clientes/{clienteId}` con:
  - `activo: false`
  - `estadoAsociacion: 'desasociado'`
  - `motivoDesasociacion`, `desasociadoPorUid`, `desasociadoPorNombre`, `desasociadoPorRol` (`'administrador'` o `'secretaria'`), `desasociadoEn: FieldValue.serverTimestamp()`.
- Si el cliente tiene cuenta vinculada (`uid` / `firebaseUid`), también actualiza `usuarios/{clienteUid}/mis_tiendas/{adminId}` (`activo: false`, `estadoAsociacion: 'desasociado'`, `motivoDesasociacion`, `desasociadoEn`), limpia `adminId` en `usuarios/{clienteUid}` si correspondía a esa tienda, y envía una notificación interna no bloqueante (`try/catch`) en `usuarios/{clienteUid}/notificaciones` (`tipo: 'cliente_desasociado'`).

### 2.2 Bloqueo de reingreso por código/QR y filtrado operativo
- `ClientService.clienteEstaActivo(data)` trata como activos los documentos antiguos que no posean `activo` ni `estadoAsociacion` (retrocompatibilidad), y oculta aquellos con `activo == false` o `estadoAsociacion == 'desasociado'`.
- `ClientService.clientePerteneceATienda(..., {bool incluirDesasociados = false})` excluye clientes desasociados en `ClientsScreen`, `QuickSalesScreen`, `PaymentsScreen` y `ClientService.todosLosClientes()`.
- `ReportDataService.recopilarDatos(...)` (`lib/services/reports/report_data_service.dart`) pasa `incluirDesasociados: true` para mantener intactos los reportes y saldos históricos.
- `ClientWelcomeHubScreen` y `ClientProfileScreen` filtran `mis_tiendas` usando `ClientService.clienteEstaActivo(data)`.
- `EnterCodeScreen._vincularCodigo()` llama a `ClientService.verificarBloqueoDesasociacion(uid, adminId)` antes de vincular y bloquea el reingreso mostrando un mensaje claro con el motivo si aplica.

### 2.3 Interfaz de usuario (Administrador y Secretario)
- En `ClientsScreen` (`lib/screens/secretary/clients_screen.dart`), dentro del modal de detalle de cada cliente, se agregó el botón **«Desasociar del emprendimiento»** y el modal `_mostrarDialogoDesasociar(...)` con:
  - Alerta amarilla si `cliente.deuda > 0` advirtiendo que el saldo pendiente permanecerá en el historial.
  - Chips rápidos de motivo + campo obligatorio `Motivo de desasociación *` (mínimo 5 caracteres) y confirmación explícita.

## 3. Archivos modificados

- `lib/services/client_service.dart`
- `lib/services/reports/report_data_service.dart`
- `lib/screens/secretary/clients_screen.dart`
- `lib/screens/client/enter_code_screen.dart`
- `lib/screens/client/client_welcome_hub_screen.dart`
- `lib/screens/client/client_profile_screen.dart`

## 4. Verificación

- `flutter analyze --no-pub lib/`: `No issues found! (ran in 9.7s)` (código de salida `0`).
