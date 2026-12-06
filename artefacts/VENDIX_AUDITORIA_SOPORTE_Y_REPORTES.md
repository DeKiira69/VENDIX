# VENDIX — AUDITORÍA TÉCNICA DE SOPORTE TÉCNICO Y SISTEMA DE REPORTES

**Alcance:** Auditoría técnica estrictamente de solo lectura sobre el repositorio actual de VendiX en el commit `fb2110a5da6daee2e86adc35bd2e04b417d430e5`. No se realizaron modificaciones en código fuente, configuraciones, dependencias ni Cloud Firestore, ni se exponen credenciales o contraseñas.

## 1. Formulario de Registro de Emprendimientos

### 1.1 Archivos, pantallas y servicios involucrados

- **Origen de navegación:**
  - `lib/screens/client/client_welcome_hub_screen.dart` (`ClientWelcomeHubScreen`): al seleccionar la opción de emprender (`_mostrarModalEmprendedor()`, línea 106), navega a la pantalla dedicada de registro documental.
  - `lib/screens/client/entrepreneur_status_screen.dart` (`EntrepreneurStatusScreen`): cuando una solicitud está en estado `'requiere_actualizacion'`, permite abrir el formulario precargado en modo corrección (`adminDocIdExistente` y `dataExistente`).
- **Pantalla principal del formulario:**
  - `lib/screens/client/create_entrepreneur_request_screen.dart` (`CreateEntrepreneurRequestScreen`).
- **Servicios consumidos:**
  - `lib/services/cloudinary_service.dart` (`CloudinaryService.subirImagen`): sube las fotografías comprimidas de la cédula.
  - `lib/services/id_service.dart` (`IdService.generarIdAdministrador`): genera el identificador consecutivo legible `idAdmin` cuando se trata de una solicitud nueva (`!widget.esCorreccion`).

### 1.2 Campos del formulario, validaciones y documentos

La clase `_CreateEntrepreneurRequestScreenState` define 5 entradas visibles obligatorias (4 campos/selectores de negocio e identidad + 2 fotografías del documento de identidad) y un botón de envío habilitado visualmente cuando `_formularioListo` es `true`:

| Campo visible | Controlador / Estado | Tipo de dato | Obligatoriedad | Validaciones aplicadas | Almacenamiento / Campo Firestore |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `Nombre del emprendimiento *` | `_nombreNegocioCtrl` | `String` | Obligatorio | No vacío y `length >= 2` caracteres. | `nombreEmprendimiento` |
| `Número de cédula *` | `_cedulaCtrl` | `String` | Obligatorio | Solo dígitos (`FilteringTextInputFormatter.digitsOnly`), máximo 10, regex exacta `^\d{10}$` (validación sintáctica, sin dígito verificador). | `cedula` |
| `Razón o giro de la tienda *` | `_giroSeleccionado` | `String` (`ChoiceChip`) | Obligatorio | Selección obligatoria entre 6 opciones (`_categoriasGiro`: `Venta de ropa`, `Venta de comida`, `Venta de zapatos`, `Accesorios`, `Tecnología`, `Otros`). | `giroNegocio` |
| `Descripción breve del negocio *` | `_descripcionCtrl` | `String` | Obligatorio | No vacío, mínimo `10` caracteres, `maxLength: 240`. | `descripcionNegocio` |
| `Cédula · Lado frontal *` | `_bytesFrontal` / `_urlFrontalExistente` | `Uint8List?` / `String` | Obligatorio | Imagen requerida (nueva o URL existente en corrección). `ImagePicker` con `imageQuality: 75`, `maxWidth: 1400`, `maxHeight: 1400`. | Sube a Cloudinary (`vendix/cedulas/$uid`, archivo `cedula_frontal_${uid}_$tsMs.jpg`); guarda URL en `cedulaFrontalUrl`. |
| `Cédula · Lado reverso *` | `_bytesReverso` / `_urlReversoExistente` | `Uint8List?` / `String` | Obligatorio | Imagen requerida (nueva o URL existente en corrección). `ImagePicker` con `imageQuality: 75`, `maxWidth: 1400`, `maxHeight: 1400`. | Sube a Cloudinary (`vendix/cedulas/$uid`, archivo `cedula_reverso_${uid}_$tsMs.jpg`); guarda URL en `cedulaReversoUrl`. |

### 1.3 Escritura en Cloud Firestore y flujo de corrección / reenvío

Al ejecutar `_enviarSolicitud()` (`create_entrepreneur_request_screen.dart`, líneas 219-399):

1. **Lectura previa:** lee `usuarios/{uid}` para recuperar `nombre`, `apellido`, `correo`, `telefono`, `fotoUrl` y `metodo_registro`.
2. **Batch principal (`lote.commit()`):**
   - **`Administradores/{idAdmin}`** (`SetOptions(merge: true)`): escribe `id`, `codigo`, `uid`, `firebaseUid`, `nombre`, `apellido`, `nombreEmprendimiento`, `cedula`, `giroNegocio`, `descripcionNegocio`, `cedulaFrontalUrl`, `cedulaReversoUrl`, `correo`, `telefono`, `fotoUrl`, `estado: false`, `aprobado: false`, `estado_validacion: 'pendiente'`, `validacion_politicas: false`, `validacion_legal: false`, `motivo_rechazo: ''`, `fecha_solicitud`, `creadoEn` (solo si `!widget.esCorreccion`), `actualizadoEn` y `metodo_registro`.
   - **`usuarios/{uid}`** (`SetOptions(merge: true)`): actualiza `adminId: idAdmin`, `estado_validacion: 'pendiente'`, `motivo_rechazo: ''`, `nombreEmprendimiento`, `cedula`, `giroNegocio` y `actualizadoEn`.
3. **Batch secundario de auditoría (dentro de `try/catch (_) {}`):**
   - **`validaciones_emprendimientos/{idAdmin}`**: replica los datos del emprendimiento/emprendedor y coloca `estado_validacion: 'pendiente'`, `aprobado: false`, `validacion_politicas: false`, `validacion_legal: false`, `motivo_rechazo: ''`, `fecha_solicitud`.
   - **`validaciones_emprendimientos/{idAdmin}/historial/{autoId}`**: registra un evento con `accion: widget.esCorreccion ? 'reenviado_corregido' : 'creado'`, `adminId`, `emprendedorUid`, `cedula`, `giroNegocio` y `fecha_revision`.
4. **Corrección y reenvío (`esCorreccion == true`):**
   - Precarga `nombreEmprendimiento`, `cedula`, `giroNegocio`, `descripcionNegocio`, `cedulaFrontalUrl` y `cedulaReversoUrl`, además de mostrar un banner con `motivo_rechazo`.
   - Si el emprendedor no cambia alguna de las fotos, conserva la URL existente sin volver a subirla; reutiliza el mismo `idAdmin` y devuelve la solicitud al estado `'pendiente'`.

## 2. Panel de Soporte Técnico (Superadministrador)

### 2.1 Autenticación, validación de permisos y acceso de los 4 integrantes

Toda la lógica de identidad y autorización reside en `lib/services/support_service.dart` (`SupportService`):

- **Rol técnico:** `SupportService.rolSoporte = 'soporte_tecnico'`.
- **Lista cerrada de 4 cuentas autorizadas (`cuentasSoporteAutorizadas`, líneas 22-27):**
  - `susan@vendix.com` (`Susan · Soporte Técnico`)
  - `henry@vendix.com` (`Henry · Soporte Técnico`)
  - `cristian@vendix.com` (`Cristian · Soporte Técnico`)
  - `ximena@vendix.com` (`Ximena · Soporte Técnico`)
- **Autenticación y aprovisionamiento automático (`LoginScreen._iniciarSesion()` -> `SupportService.intentarAutenticarOAprovisionarSoporte()`, líneas 99-145):**
  - Si el correo pertenece a `cuentasSoporteAutorizadas`, primero intenta `signInWithEmailAndPassword`.
  - Si Firebase Auth responde `user-not-found` o `invalid-credential` **y** la contraseña ingresada coincide con la constante interna `_claveInicialSoporte`, crea automáticamente la cuenta con `createUserWithEmailAndPassword`.
  - Luego ejecuta `asegurarPerfilSoporte(user)`, que registra/actualiza `usuarios/{uid}` (`rol: 'soporte_tecnico'`, `estado: true`, `aprobado: true`) y `soporte_tecnico/{uid}` (`activo: true`, `ultimoAcceso`).
- **Validación de acceso y enrutamiento:**
  - `SplashScreen` (`lib/screens/splash/splash_screen.dart`, líneas 96-98 y 171-176) y `LoginScreen` (`lib/screens/auth/login_screen.dart`, líneas 80-85 y 131-136) verifican `esCorreoSoporte(email)` y `tieneAccesoSoporte(datosUsuario, usuario)` para redirigir directamente a `SupportDashboardScreen`.
  - Cada método de escritura privilegiado en `SupportService` y `WeeklyReportService` valida en tiempo de ejecución `agente != null && SupportService.esCorreoSoporte(agente.email)`.
  - Los 4 integrantes tienen exactamente los mismos privilegios; no hay bloqueo de concurrencia si dos agentes abren la misma solicitud al mismo tiempo (política *last-write-wins*).

### 2.2 Pantallas, pestañas, filtros y acciones del panel

1. **`SupportDashboardScreen` (`lib/screens/support/support_dashboard_screen.dart`):**
   - **Encabezado:** Muestra `SOPORTE TÉCNICO VENDIX`, nombre y correo del agente autenticado, y botón `Salir` (cierra sesión con confirmación `AlertDialog`, limpia `ClientService.limpiarCache()`, ejecuta `FirebaseAuth.instance.signOut()` y vuelve a `LoginScreen`).
   - **Selector de sección principal (`_seccionActiva`):**
     - **Sección `0` — `Solicitudes`:** Escucha `Administradores` vía `SupportService.streamSolicitudes()`, filtra por 4 pestañas con contadores en tiempo real (`Pendientes`, `Corregir`, `Aprobados`, `Rechazados`), ordena por `fecha_solicitud ?? creadoEn` descendente y abre `SupportRequestDetailScreen`.
     - **Sección `1` — `Seguimiento`:** Filtra los documentos en estado `'aprobado'`, calcula el estado semanal (`WeeklyReportService.calcularEstadoSemanal`) y permite filtrar por `Todos`, `Atrasados`, `Por vencer` y `Al día`. Desde las tarjetas no `alDia` ofrece el botón rápido `Recordar`, y al tocar cualquier tarjeta abre `SupportTrackingDetailScreen`.
   - *Ausencias observadas:* No posee barra de búsqueda de texto ni filtros por fecha/categoría.
2. **`SupportRequestDetailScreen` (`lib/screens/support/support_request_detail_screen.dart`):**
   - Muestra tarjeta con datos del negocio y emprendedor (con botón para copiar número de cédula al portapapeles).
   - Muestra miniaturas de `cedulaFrontalUrl` y `cedulaReversoUrl` con visor fullscreen `InteractiveViewer` (zoom `0.8x` a `5.0x`).
   - Muestra bloque condicional `Última revisión de soporte` (agente, fecha y motivo previo).
   - Incluye checklist obligatorio con 2 casillas (`Cumplimiento de políticas de la empresa` y `Verificación de negocio legal`) y 3 botones de decisión: `Aprobar emprendimiento` (habilitado solo si ambas casillas están marcadas), `Solicitar actualización (Corrección)` y `Rechazar solicitud`.
3. **`SupportTrackingDetailScreen` (`lib/screens/support/support_tracking_detail_screen.dart`):**
   - Muestra resumen del emprendimiento, subtítulo dinámico del ciclo de 7 días, botón `Enviar recordatorio` (si no está `alDia`), botón `Exportar Excel` y lista en tiempo real de `Administradores/{adminId}/reportes_semanales` (combinando además con `reportes_semanales_respaldo`).
   - Al tocar un reporte abre `_verDetalleReporte(...)` (modal inferior con KPIs, notas, hasta 100 ventas resumidas, botón `Excel (.xlsx)` y botón `Marcar revisado`).

### 2.3 Ciclo de vida del emprendimiento, auditoría y notificaciones

- **Estados reales en `SupportService.obtenerEstadoValidacion()`:** `'pendiente'`, `'requiere_actualizacion'`, `'aprobado'` y `'rechazado'`. (Si un documento antiguo carece de `estado_validacion`, retorna `'aprobado'` por retrocompatibilidad. No existe un estado `'suspendido'`.)
- **Bloqueo de acceso comercial:** Tanto `SplashScreen` como `LoginScreen` verifican `obtenerEstadoValidacion` antes de permitir el ingreso a `AdminHomeScreen`; si es distinto de `'aprobado'`, envían al usuario a `ClientWelcomeHubScreen`, donde ve su estado y puede navegar a `EntrepreneurStatusScreen`.
- **Transiciones y registros generados por Soporte Técnico:**
  - **`aprobarSolicitud(...)`:** Exige `cumplePoliticas == true && esNegocioLegal == true` y confirmación por `AlertDialog`. En `Administradores/{adminDocId}` y `usuarios/{emprendedorUid}` fija `estado_validacion: 'aprobado'`, `estado: true`, `aprobado: true`, `rol: 'administrador'`, `adminId`, `revisado_por`, `revisado_por_uid`, `revisado_por_nombre`, `fecha_revision`. Registra auditoría en `validaciones_emprendimientos/{adminDocId}` + `historial` (`accion: 'aprobado'`) y crea notificación interna en `usuarios/{uid}/notificaciones` (`tipo: 'emprendimiento_aprobado'`).
  - **`solicitarActualizacion(...)`:** Exige motivo no vacío (mediante `FilterChip` de `motivosRapidos` y/o comentario en `showModalBottomSheet`). Fija `estado_validacion: 'requiere_actualizacion'`, `estado: false`, `aprobado: false`, `motivo_rechazo`. Registra auditoría en `validaciones_emprendimientos` + `historial` (`accion: 'requiere_actualizacion'`) y crea notificación (`tipo: 'emprendimiento_actualizacion'`).
  - **`rechazarSolicitud(...)`:** Exige motivo obligatorio. Fija `estado_validacion: 'rechazado'`, `estado: false`, `aprobado: false`, `motivo_rechazo`. Registra auditoría en `validaciones_emprendimientos` + `historial` (`accion: 'rechazado'`) y crea notificación (`tipo: 'emprendimiento_rechazado'`). Desde `ClientWelcomeHubScreen` el usuario puede iniciar una nueva solicitud (nuevo `idAdmin`), y desde `EntrepreneurStatusScreen` puede copiar `susan@vendix.com`.

## 3. Reportes Existentes en Soporte Técnico vs. Reportes Comerciales

### 3.1 Reportes existentes en Soporte Técnico (Seguimiento Semanal)

El módulo de Soporte Técnico opera sobre `lib/services/weekly_report_service.dart` (`WeeklyReportService`), `lib/widgets/reports/send_weekly_report_dialog.dart` (`SendWeeklyReportDialog`) y `lib/screens/support/support_tracking_detail_screen.dart` (`SupportTrackingDetailScreen`):

- **Frecuencia / Ciclo:** Ciclo fijo de **7 días** (`WeeklyReportService.diasCiclo = 7`). La fecha base toma `ultimo_reporte_enviado`, o en su defecto `fecha_revision`, `creadoEn` o la fecha actual. Clasifica en `EstadoCicloReporte.alDia` (> 1 día restante), `porVencer` (0 o 1 día restante) y `atrasado` (< 0 días restantes).
- **Origen y generación del reporte:** El emprendedor aprobado abre `AdminMoreScreen` -> `Enviar reporte a soporte` (`SendWeeklyReportDialog`), que llama a `WeeklyReportService.construirResumenPeriodo()`. Este método invoca a `ReportDataService.recopilarDatos(...)` con un `ReportPermissionResult` sintético de rol `ReportRole.administrador` y filtra localmente las `ventas` y `pagos` entre `ultimoReporte` (o `ahora - 7 días`) y `ahora`.
- **Almacenamiento en Firestore:**
  - Actualiza `Administradores/{adminId}` con `ultimo_reporte_enviado`, `proximo_reporte_vence`, `ultimo_reporte_id`, `ultimo_reporte_total`, `ultimo_reporte_ventas`, `ultimo_reporte_cobrado`, `ultimo_reporte_pendiente`, `ultimo_reporte_revisado: false`.
  - Guarda el documento completo en la subcolección `Administradores/{adminId}/reportes_semanales/{reporteId}` (incluyendo `ventas_resumen` con un máximo de 100 ventas y `notas`). Si las reglas de Firestore impiden escribir en la subcolección, guarda una copia en el arreglo `reportes_semanales_respaldo` dentro de `Administradores/{adminId}`.
- **Visualización y exportación en Soporte:** En `SupportTrackingDetailScreen`, Soporte puede ver el detalle del reporte semanal en un modal, marcarlo como revisado (`marcarReporteRevisado`), enviar recordatorios internos (`enviarRecordatorioReporte`, que escribe en `Administradores/{adminId}` y `usuarios/{uid}/notificaciones`) y descargar un Excel mediante `WeeklyReportService.descargarExcelEmprendimiento()`.
  - *Hallazgo importante:* `descargarExcelEmprendimiento()` llama directamente a `ReportDataService.recopilarDatos` + `ExcelReportService.generarArchivoExcel(data)` **sin filtrar por las fechas de la semana ni incluir los metadatos de auditoría/notas de Soporte**; es decir, descarga el libro Excel comercial completo histórico de la tienda con el nombre `VendiX_Semanal_<slug>_<timestamp>.xlsx`. Además, Soporte Técnico **no** tiene botón de exportación PDF ni exportación consolidada multi-tienda.

### 3.2 Comparación con los Reportes Comerciales (Administrador / Secretario)

Los reportes comerciales operan mediante `ExportReportDialog` (`lib/widgets/reports/export_report_dialog.dart`), `ReportPermissionService`, `ReportDataService`, `ExcelReportService`, `PdfReportService` y `GoogleDriveService`:

| Dimensión | Reportes Comerciales (`ExportReportDialog`) | Reportes de Supervisión (`WeeklyReportService`) |
| :--- | :--- | :--- |
| **Roles autorizados** | `ReportRole.administrador` y `ReportRole.secretario` (validado en `ReportPermissionService.validarPermiso()` leyendo `usuarios/{uid}`). | Envío: Emprendedor desde `AdminMoreScreen`. Supervisión/Excel/Revisión: `soporte_tecnico` (validado por `SupportService.esCorreoSoporte`). |
| **Alcance de datos** | Histórico completo de la tienda (`clientes`, `compras`, `pagos`, `prendas`, `jornadas`). Para `secretario`, `ReportDataService` filtra `pagos` donde `recibidoPorId == currentUid` y omite `ranking`. | Snapshot semanal (desde `ultimoReporte` o últimos 7 días) con métricas agregadas + hasta 100 ventas en `ventas_resumen`. La descarga Excel desde Soporte reutiliza el histórico completo de `ReportDataService`. |
| **Persistencia en Firestore** | No se guardan snapshots en Firestore; se generan bajo demanda en memoria/dispositivo o se suben a Google Drive. | Se persisten en `Administradores/{adminId}/reportes_semanales/{reporteId}` (con fallback en `reportes_semanales_respaldo`) y resumen en `Administradores/{adminId}`. |
| **Formatos y destinos** | **Excel (`.xlsx`)** local/compartir, **Google Sheets** vía `GoogleDriveService`, y **PDF A4** vía `PdfReportService` (guardar/compartir o imprimir con `printing`). | **Vista en app** (modal en `SupportTrackingDetailScreen`) y **Excel (`.xlsx`)** local/compartir. No tiene PDF ni Google Drive. |

## 4. Mapa de Impacto para la Convivencia de Reportes

Si se decide unificar, ampliar o hacer convivir más estrechamente los reportes de supervisión de Soporte Técnico con los reportes comerciales de la plataforma, el mapa de impacto sobre el código actual es el siguiente:

### 4.1 Componentes compartidos actualmente (reutilizados sin duplicación)

- `lib/models/reports/report_models.dart`: `ReportRole`, `ReportPermissionResult`, `ReportData`, `VentaItem`, `PagoItem`, `ClienteItem`, `PrendaItem`, `JornadaItem`, `RendimientoVendedor`.
- `lib/services/reports/report_data_service.dart`: `ReportDataService.recopilarDatos(permiso: ...)` es el motor único de consulta y consolidación desde Firestore tanto para `ExportReportDialog` como para `WeeklyReportService`.
- `lib/services/reports/excel_report_service.dart`: `ExcelReportService.generarArchivoExcel(data)` y `guardarYCompartirLocalmente(...)` son compartidos por ambos flujos.

### 4.2 Archivos que SÍ habría que intervenir según el tipo de ampliación

1. **Para añadir una hoja de auditoría/seguimiento semanal al Excel o filtrar el Excel semanal desde Soporte:**
   - `lib/models/reports/report_models.dart`: agregar opcionalmente un modelo/campo en `ReportData` (por ejemplo, metadatos del periodo semanal, notas y agente revisor) sin romper constructores existentes.
   - `lib/services/reports/excel_report_service.dart`: añadir la nueva hoja condicional (por ejemplo, `Seguimiento Soporte`) cuando `ReportData` incluya contexto semanal, manteniendo intactas las 7 hojas de Administrador y las 6 de Secretario.
   - `lib/services/weekly_report_service.dart`: pasar el rango de fechas o el resumen del periodo en `descargarExcelEmprendimiento(...)`.
2. **Para habilitar exportación PDF de reportes semanales o consolidados en Soporte Técnico:**
   - `lib/services/reports/pdf_report_service.dart`: agregar un método específico o bloque opcional para el resumen semanal auditado.
   - `lib/screens/support/support_tracking_detail_screen.dart`: añadir la opción de descargar/compartir PDF junto al botón `Exportar Excel`.
3. **Para permitir que Soporte Técnico genere reportes comerciales desde `ReportPermissionService` o reportes globales multi-tienda:**
   - `lib/models/reports/report_models.dart` (`ReportRole`): actualmente solo contempla `administrador` y `secretario`.
   - `lib/services/reports/report_permission_service.dart`: actualmente `validarPermiso()` solo contempla `administrador` y `secretario` y denegaría el acceso a `soporte_tecnico` si se invocara `ExportReportDialog` directamente.
   - `lib/screens/support/support_dashboard_screen.dart`: lugar natural para agregar una acción de exportación global consolidada de todos los emprendimientos si se requiriera.

### 4.3 Archivos que NO se deben tocar (para evitar regresiones)

- **Flujos de autenticación y rutas de acceso:** `lib/screens/splash/splash_screen.dart`, `lib/screens/auth/login_screen.dart` y `lib/services/support_service.dart` (métodos de acceso y validación).
- **Modal comercial de tienda:** `lib/widgets/reports/export_report_dialog.dart` y las restricciones de privacidad de `secretario` en `ReportDataService` y `ExcelReportService` (nunca exponer `ranking` ni cobros de otros secretarios).
- **Integración Google Drive / Sheets:** `lib/services/reports/google_drive_service.dart` y `lib/services/reports/drive_authorization_service.dart` (ya operan de forma aislada para `ExportReportDialog`).
- **Módulos operativos no relacionados:** `lib/screens/secretary/*`, `lib/screens/client/enter_code_screen.dart`, `lib/services/onesignal_service.dart` y `lib/services/sale_notification_service.dart`.
