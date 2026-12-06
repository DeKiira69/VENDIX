# VENDIX — IMPLEMENTACIÓN DEL MÓDULO DE COMPROBANTES DE PAGO

## 1. Resumen de la arquitectura (Doble Flujo)

El módulo de **Comprobantes de Pago** implementa un sistema de respaldo documental y verificación antifraude entre clientes y emprendimientos bajo una arquitectura de **doble flujo**, diseñada para integrarse en una fase posterior con el chat de Susan referenciando únicamente `comprobanteId` sin duplicar imágenes en Cloudinary:

- **Flujo A (Pago ya registrado por el negocio):** Cuando el Administrador o Secretario registra un abono en `pagos`, el sistema envía de forma no bloqueante (`try/catch`) una notificación interna en `usuarios/{clienteUid}/notificaciones` invitando al cliente a adjuntar su respaldo. Desde `ClientBalanceScreen` o `ClientPurchasesScreen`, el cliente pulsa **«Adjuntar comprobante»** precargando `pagoId` y `monto`. Al revisar, el negocio solo confirma o rechaza el comprobante sin duplicar el abono ni descontar el saldo dos veces.
- **Flujo B (Pago informado por el cliente):** Desde **Mis comprobantes** (`+ Adjuntar comprobante`), el cliente informa un abono aún no registrado (`pagoId == ''`), sube la fotografía a Cloudinary y el comprobante queda en estado `'pendiente'` sin descontar el `saldoPendiente` todavía. Al revisar en **Comprobantes de pago**, el negocio puede **«Confirmar y registrar pago»** (genera `PagoNNN` mediante `IdService.generarIdPago()`, actualiza `totalPagado` y `saldoPendiente` en `clientes` y confirma el comprobante), **«Vincular a un pago existente»** (si el abono ya había sido registrado manualmente) o **«Rechazar comprobante»** con motivo obligatorio.

## 2. Estructura en Cloud Firestore y Cloudinary

- **Almacenamiento de imágenes (Cloudinary):** `vendix/comprobantes/$adminId/$clienteId` con compresión (`imageQuality: 75`, `maxWidth: 1400`, `maxHeight: 1400`).
- **Colección `comprobantes_pago/{COMP-NNN}`:**
  - `id`: generado consecutivamente mediante `IdService.obtenerSiguienteNumero('comprobantes_pago')` (formato `COMP-001`) sin modificar `lib/services/id_service.dart` ni sus contadores existentes.
  - `adminId`, `nombreEmprendimiento`
  - `clienteId`, `clienteUid`, `clienteNombre`
  - `pagoId` (`''` en Flujo B; ID `PagoNNN` en Flujo A o tras confirmación/vinculación)
  - `monto` (`double`), `metodoPago` (`'Transferencia bancaria'`, `'Depósito bancario'`, `'Otro método'`), `observacion` (`String`)
  - `comprobanteUrl` (`String`)
  - `estado` (`'pendiente'`, `'confirmado'`, `'rechazado'`), `motivoRechazo` (`String`)
  - `creadoEn`, `revisadoEn`, `revisadoPorUid`, `revisadoPorNombre`, `revisadoPorRol`
- **Campos enlazados en `pagos/{pagoId}`:** `tieneComprobante`, `comprobanteId`, `comprobanteUrl`, `comprobanteConfirmado`, `comprobanteRechazado`.
- **Notificaciones internas no bloqueantes (`usuarios/{uid}/notificaciones`):**
  - `comprobante_pendiente` (al administrador cuando el cliente sube un comprobante)
  - `pago_registrado_solicitar_comprobante` (al cliente en Flujo A al registrar un abono)
  - `comprobante_confirmado` y `comprobante_rechazado` (al cliente tras revisión)

## 3. Archivos creados y modificados

### Archivos nuevos
1. `lib/services/comprobante_service.dart`: Servicio central `ComprobanteService` con `subirComprobante`, `confirmarComprobanteDePagoExistente`, `confirmarYRegistrarPago`, `vincularAPagoExistente`, `rechazarComprobante`, `obtenerPagosSinComprobanteCliente`, `notificarPagoRegistradoFlujoA` y streams en tiempo real.
2. `lib/widgets/comprobantes/adjuntar_comprobante_sheet.dart`: Modal inferior `AdjuntarComprobanteSheet` con selector cámara/galería, monto, radio buttons de método de pago, observación opcional y banner informativo.
3. `lib/screens/client/mis_comprobantes_screen.dart`: Pantalla `MisComprobantesScreen` con encabezado morado, saldo pendiente real, monto pendiente por verificar, filtros (`Todos`, `Pendientes`, `Confirmados`), estado `Rechazado` con motivo y visor fullscreen con zoom (`InteractiveViewer`).
4. `lib/screens/admin/revisar_comprobantes_screen.dart`: Bandeja `RevisarComprobantesScreen` (`Pendientes`, `Confirmados`, `Rechazados`) y vista de detalle `RevisarComprobanteDetalleScreen` con zoom y acciones diferenciadas para Flujo A y Flujo B.

### Archivos modificados
1. `lib/screens/secretary/payments_screen.dart`: Actualiza `saldoPendiente` en `clientes` y dispara `ComprobanteService.notificarPagoRegistradoFlujoA(...)` de forma no bloqueante tras registrar el pago.
2. `lib/services/client_service.dart`: Dispara `ComprobanteService.notificarPagoRegistradoFlujoA(...)` de forma no bloqueante dentro de `registrarPago(...)`.
3. `lib/screens/client/client_balance_screen.dart`: Botón **«Mis comprobantes»** y acciones **«Adjuntar comprobante»** / **«Ver comprobante»** en cada pago de **Pagos recientes**.
4. `lib/screens/client/client_purchases_screen.dart`: Sección **«Pagos y respaldos»** con acceso a **«Mis comprobantes»** y acciones por pago.
5. `lib/screens/admin/admin_more_screen.dart`: Acceso **«Comprobantes de pago»** con contador en tiempo real de pendientes.
6. `lib/screens/secretary/more_screen.dart`: Acceso **«Comprobantes de pago»** con contador en tiempo real de pendientes.

### Archivos protegidos (no tocados)
- `lib/services/id_service.dart`, `lib/services/support_service.dart`, `lib/services/google_auth_service.dart`, `lib/services/gemini_service.dart`, `lib/screens/client/widgets/client_chatbot_sheet.dart` y `lib/screens/support/*`.

## 4. Verificación

- `flutter analyze --no-pub lib/`: `No issues found! (ran in 85.6s)` (código de salida `0`).
