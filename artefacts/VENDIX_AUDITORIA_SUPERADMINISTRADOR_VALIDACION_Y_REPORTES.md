# VENDIX — AUDITORÍA TÉCNICA INTEGRAL DEL SUPERADMINISTRADOR, VALIDACIÓN DE EMPRENDIMIENTOS Y SISTEMA DE REPORTES

## 1. Contexto del proyecto y alcance de la auditoría

VendiX es una aplicación móvil desarrollada en Flutter y Firebase como proyecto académico de la asignatura de Computación Móvil de sexto semestre de la carrera de Tecnologías de la Información de la Escuela Superior Politécnica de Chimborazo (ESPOCH), bajo la metodología Mobile-D.

Esta auditoría técnica se realizó de forma **estrictamente de solo lectura** sobre el repositorio local en `c:\Users\crist\Desktop\VENDIX\flutter_application_1`, inmediatamente después de sincronizar `origin/main` en el commit `fb2110a5da6daee2e86adc35bd2e04b417d430e5` (`feat: soporte tecnico, verificacion de emprendedores, reportes semanales, PDF y notificaciones push`, fecha `Fri Dec 4 10:20:54 2026 -0500`). No se modificó código fuente, interfaces, dependencias, reglas de seguridad, datos en Cloud Firestore ni cuentas en Firebase Authentication.

Para garantizar rigor técnico, toda afirmación de este documento distingue entre:

- **Información comprobada mediante código fuente:** extraída directamente de los archivos `.dart`, `pubspec.yaml` y salida de comandos ejecutados en esta sesión.
- **Información histórica documentada:** proveniente de artefactos técnicos previos generados en la carpeta `artefacts/`.
- **Información no verificable localmente:** configuraciones alojadas fuera del repositorio (reglas de seguridad desplegadas en Firebase Console, secretos de Supabase Edge Functions, configuración de OneSignal o presets de Cloudinary).

## 2. Investigación de cambios recientes (comparativa con versión previa)

El commit `fb2110a` modificó **49 archivos** (`11,816` inserciones y `1,652` eliminaciones). Respecto al estado documentado en artefactos anteriores (donde existía únicamente un cliente, secretario y administrador con creación directa de tienda mediante un modal simple de un solo campo), esta actualización introdujo cuatro grandes bloques funcionales:

1. **Módulo de Soporte Técnico / Superadministrador:**
   - `lib/services/support_service.dart` (646 líneas): gestión de 4 cuentas autorizadas, aprovisionamiento automático, normalización de estados de validación, aprobación, solicitud de actualización, rechazo, auditoría y notificaciones internas.
   - `lib/screens/support/support_dashboard_screen.dart` (1026 líneas): panel principal con pestañas **Solicitudes** y **Seguimiento**.
   - `lib/screens/support/support_request_detail_screen.dart` (1157 líneas): vista de revisión documental de solicitudes con zoom de cédula y checklist obligatorio.
   - `lib/screens/support/support_tracking_detail_screen.dart` (718 líneas): vista de seguimiento semanal de ventas por emprendimiento aprobado.
2. **Registro y seguimiento del Emprendedor:**
   - `lib/screens/client/create_entrepreneur_request_screen.dart` (930 líneas): reemplaza el modal simple anterior (`_mostrarModalEmprendedor`) por un formulario completo de verificación con 5 entradas obligatorias (incluyendo fotos frontal y reverso de cédula).
   - `lib/screens/client/entrepreneur_status_screen.dart` (548 líneas): pantalla de seguimiento en tiempo real del estado de validación y bandeja de notificaciones de Soporte.
3. **Sistema de Reportes Semanales de Supervisión:**
   - `lib/services/weekly_report_service.dart` (406 líneas): ciclo de 7 días, cálculo de estado (`alDia`, `porVencer`, `atrasado`), envío de reportes semanales, recordatorios y descarga Excel desde Soporte.
   - `lib/widgets/reports/send_weekly_report_dialog.dart` (438 líneas): modal para que el emprendedor previsualice y envíe su reporte semanal a Soporte Técnico.
4. **Cambios transversales e integraciones complementarias en `fb2110a`:**
   - `lib/services/reports/pdf_report_service.dart` y actualización de `lib/widgets/reports/export_report_dialog.dart` para exportación comercial en PDF además de Excel/Google Drive.
   - `lib/services/onesignal_service.dart`, `lib/services/sale_notification_service.dart` y `lib/config/notification_config.dart` para notificaciones push de ventas.
   - Actualización de `lib/screens/splash/splash_screen.dart`, `lib/screens/auth/login_screen.dart`, `lib/screens/client/client_welcome_hub_screen.dart`, `lib/screens/admin/admin_more_screen.dart`, `lib/screens/admin/admin_home_screen.dart` y `lib/screens/secretary/secretary_shell.dart`.

## 3. Identificación del nuevo rol (`soporte_tecnico` / Superadministrador)

### 3.1 Nomenclatura técnica y visual

- **Nombre técnico del rol en código y Firestore:** `soporte_tecnico` (constante `SupportService.rolSoporte = 'soporte_tecnico'` en `lib/services/support_service.dart`).
- **Nombre mostrado en interfaces:** `SOPORTE TÉCNICO VENDIX` / `Soporte Técnico`, acompañado del nombre del agente (por ejemplo, `Susan · Soporte Técnico`). En el código no se utiliza la palabra `superadministrador` como identificador técnico ni en la interfaz; funcionalmente cumple ese papel de supervisión global.
- **Identificador utilizado:** el `uid` generado por Firebase Authentication, almacenado tanto como ID de documento en `usuarios/{uid}` y `soporte_tecnico/{uid}` como en los campos `uid` y `firebaseUid`. En las acciones de auditoría se registran además `revisado_por` (correo en minúsculas), `revisado_por_uid` (`uid`) y `revisado_por_nombre`.

### 3.2 Cuentas autorizadas y privilegios

En `SupportService.cuentasSoporteAutorizadas` (`lib/services/support_service.dart`, líneas 22-27) existe una **lista cerrada (whitelist) de 4 cuentas individuales**, correspondientes a los cuatro integrantes del equipo:

| Correo autorizado | Nombre visible en el sistema | Privilegios |
| :--- | :--- | :--- |
| `susan@vendix.com` | `Susan · Soporte Técnico` | Idénticos (acceso total al panel de Soporte) |
| `henry@vendix.com` | `Henry · Soporte Técnico` | Idénticos (acceso total al panel de Soporte) |
| `cristian@vendix.com` | `Cristian · Soporte Técnico` | Idénticos (acceso total al panel de Soporte) |
| `ximena@vendix.com` | `Ximena · Soporte Técnico` | Idénticos (acceso total al panel de Soporte) |

Todas las cuentas poseen **exactamente los mismos privilegios**. No existen subroles ni jerarquías dentro de `soporte_tecnico`.

### 3.3 Autenticación, aprovisionamiento automático y acceso al panel

1. **Forma de creación de cuentas:** No existe pantalla de registro para `soporte_tecnico`. Cuando uno de los 4 correos autorizados intenta iniciar sesión en `LoginScreen._iniciarSesion()` (`lib/screens/auth/login_screen.dart`, líneas 651-655), la app detecta `SupportService.esCorreoSoporte(correoIngresado)` y llama a `SupportService.intentarAutenticarOAprovisionarSoporte()`.
2. **Aprovisionamiento automático (`lib/services/support_service.dart`, líneas 99-145):**
   - Primero intenta `FirebaseAuth.instance.signInWithEmailAndPassword(...)`.
   - Si falla con `user-not-found` o `invalid-credential` **y** la contraseña ingresada coincide con la constante interna `_claveInicialSoporte` (valor omitido por seguridad en este informe), el método crea automáticamente el usuario en Firebase Authentication mediante `createUserWithEmailAndPassword(...)`.
   - Tras autenticar o crear la cuenta, ejecuta `asegurarPerfilSoporte(user)` (líneas 58-94), que escribe con `SetOptions(merge: true)` el perfil en `usuarios/{uid}` (`rol: 'soporte_tecnico'`, `estado: true`, `aprobado: true`) y en `soporte_tecnico/{uid}` (`activo: true`, `ultimoAcceso: FieldValue.serverTimestamp()`). La escritura en `soporte_tecnico` está envuelta en `try/catch` para no bloquear el login si las reglas de Firestore aún no habilitan esa colección.
3. **Validación de credenciales y acceso:**
   - `SupportService.tieneAccesoSoporte()` (líneas 43-54) verifica si `rol == 'soporte_tecnico'` y el correo está en la whitelist, o directamente si `esCorreoSoporte(correoAuth)` es verdadero.
   - Tanto `SplashScreen` (`lib/screens/splash/splash_screen.dart`, líneas 96-98 y 171-176) como `LoginScreen` (líneas 80-85 y 131-136) redirigen directamente a `SupportDashboardScreen()`.
4. **Gestión y cierre de sesión:**
   - La sesión persiste mediante el SDK estándar de `FirebaseAuth` (`SplashScreen` comprueba `FirebaseAuth.instance.currentUser`).
   - En `SupportDashboardScreen._cerrarSesion()` (líneas 33-69), el botón `Salir` muestra un `AlertDialog` de confirmación, limpia la caché en memoria (`ClientService.limpiarCache()`), ejecuta `FirebaseAuth.instance.signOut()` y navega a `LoginScreen` limpiando el stack (`pushAndRemoveUntil`).
   - El botón físico atrás está interceptado con `PopScope(canPop: false)` exigiendo doble toque en 2 segundos para salir con `SystemNavigator.pop()`.
5. **Restricciones de acceso y diferencias frente a Administrador / Emprendedor:**
   - Cada método de escritura privilegiado (`aprobarSolicitud`, `solicitarActualizacion`, `rechazarSolicitud`, `marcarReporteRevisado`, `enviarRecordatorioReporte`) valida en cliente `agente != null && SupportService.esCorreoSoporte(agente.email)`.
   - Un `soporte_tecnico` no tiene tienda (`adminId`), no gestiona clientes/prendas/ventas propias y no accede a `AdminHomeScreen` ni a `ClientShell`; por su parte, un `administrador` o `cliente` no puede acceder a `SupportDashboardScreen` ni aprobar/rechazar solicitudes.

## 4. Formulario de registro de emprendimientos

### 4.1 Pantallas, clases y flujo

- **Origen:** Desde `ClientWelcomeHubScreen` (`lib/screens/client/client_welcome_hub_screen.dart`), al pulsar la opción de emprender (`_mostrarModalEmprendedor()`), o desde `EntrepreneurStatusScreen` / banner de `ClientWelcomeHubScreen` al pulsar `Actualizar información` cuando el estado es `requiere_actualizacion`.
- **Pantalla y clase:** `CreateEntrepreneurRequestScreen` (`lib/screens/client/create_entrepreneur_request_screen.dart`). Soporta dos modos mediante el getter `esCorreccion`: creación nueva o edición precargada cuando `adminDocIdExistente` no es nulo.
- **Identificador del emprendimiento:** Si es nueva solicitud, genera `idAdmin` mediante `IdService.generarIdAdministrador('$nombre $apellido')`; si es corrección, reutiliza `widget.adminDocIdExistente`.

### 4.2 Tabla de campos reales del formulario

| Nombre visible | Identificador técnico (controlador/estado) | Tipo de dato | Obligatoriedad | Validaciones implementadas | Campo en Firestore (`Administradores` / `validaciones_emprendimientos`) | Finalidad dentro del proceso de aprobación |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| `Nombre del emprendimiento *` | `_nombreNegocioCtrl` (`TextEditingController`) | `String` | Obligatorio | No vacío y longitud mínima `>= 2` caracteres (`validator` y `_formularioListo`). | `nombreEmprendimiento` (también en `usuarios`) | Identificar comercialmente la tienda ante Soporte y clientes. |
| `Número de cédula *` | `_cedulaCtrl` (`TextEditingController`) | `String` | Obligatorio | Solo dígitos (`FilteringTextInputFormatter.digitsOnly`), máximo 10, regex exacta `^\d{10}$`. | `cedula` (también en `usuarios`) | Verificar identidad del solicitante comparándola contra la foto de la cédula. |
| `Razón o giro de la tienda *` | `_giroSeleccionado` (`String`) | `String` (selección única via `ChoiceChip`) | Obligatorio | No vacío (`_giroSeleccionado.isEmpty`). | `giroNegocio` (también en `usuarios`) | Clasificar la actividad comercial para evaluar licitud y políticas. |
| `Descripción breve del negocio *` | `_descripcionCtrl` (`TextEditingController`) | `String` | Obligatorio | No vacío, mínimo `10` caracteres, `maxLength: 240`. | `descripcionNegocio` | Explicar qué productos o servicios comercializará el emprendedor. |
| `Cédula · Lado frontal *` | `_bytesFrontal` / `_urlFrontalExistente` | `Uint8List?` / `String` URL | Obligatorio | Debe existir imagen nueva o URL previa (`_tieneFrontal`). Compresión `imageQuality: 75`, `maxWidth: 1400`, `maxHeight: 1400`. | `cedulaFrontalUrl` (alojada en Cloudinary `vendix/cedulas/$uid`) | Validar fotografía y número de cédula en la cara frontal del documento. |
| `Cédula · Lado reverso *` | `_bytesReverso` / `_urlReversoExistente` | `Uint8List?` / `String` URL | Obligatorio | Debe existir imagen nueva o URL previa (`_tieneReverso`). Compresión `75%`, `1400x1400`. | `cedulaReversoUrl` (alojada en Cloudinary `vendix/cedulas/$uid`) | Validar cara posterior completa y legible del documento de identidad. |

### 4.3 Categorías comerciales, términos y metadatos enviados

- **Categorías comerciales disponibles (`_categoriasGiro`):** `Venta de ropa`, `Venta de comida`, `Venta de zapatos`, `Accesorios`, `Tecnología`, `Otros`.
- **Declaraciones o términos de aceptación:** **No existen** casillas de aceptación de términos y condiciones ni declaración jurada en el formulario del emprendedor. Únicamente se muestra una nota informativa: *"Solo tú y Soporte Técnico podrán ver estos documentos para verificar tu identidad"*.
- **Campos adicionales tomados del perfil (`usuarios/{uid}`) y enviados automáticamente a `Administradores/{idAdmin}`:** `id`, `codigo`, `uid`, `firebaseUid`, `nombre`, `apellido`, `correo`, `telefono`, `fotoUrl`, `metodo_registro`, además de las banderas iniciales `estado: false`, `aprobado: false`, `estado_validacion: 'pendiente'`, `validacion_politicas: false`, `validacion_legal: false`, `motivo_rechazo: ''`, `fecha_solicitud`, `creadoEn` (solo en creación) y `actualizadoEn`.
- **Confirmación al usuario:** Al completar el envío, se muestra un `SnackBar` con el texto *"Solicitud enviada a Soporte Técnico para revisión."* (o *"Información actualizada y reenviada a Soporte Técnico."*) y se cierra la pantalla (`Navigator.of(context).pop(true)`), regresando a `ClientWelcomeHubScreen` donde aparece la tarjeta de estado `pendiente`.

### 4.4 Comparación con el mecanismo anterior

Antes de `fb2110a`, `_mostrarModalEmprendedor()` en `ClientWelcomeHubScreen` abría un `ModalBottomSheet` que pedía **únicamente el nombre del emprendimiento** y creaba el documento en `Administradores` con acceso inmediato al panel `AdminHomeScreen` sin validación ni documentos de identidad. Ahora la experiencia introduce una pantalla dedicada de registro documental, bloquea el acceso a `AdminHomeScreen` mientras `estado_validacion != 'aprobado'`, y brinda seguimiento de estado en tiempo real en `ClientWelcomeHubScreen` y `EntrepreneurStatusScreen`.

## 5. Ciclo de vida de un emprendimiento

### 5.1 Estados reales implementados y retrocompatibilidad

En `SupportService.obtenerEstadoValidacion(Map<String, dynamic> data)` (`lib/services/support_service.dart`, líneas 161-170) existen exactamente **4 estados reales**:

1. `'pendiente'`: estado inicial al enviar o reenviar una solicitud.
2. `'requiere_actualizacion'`: estado asignado cuando Soporte solicita correcciones sin rechazar definitivamente; habilita el botón `Actualizar información` precargando el formulario existente.
3. `'aprobado'`: estado que habilita el acceso a `AdminHomeScreen`, asigna `rol: 'administrador'` y `adminId` en `usuarios/{uid}`, y coloca `estado: true`, `aprobado: true`.
4. `'rechazado'`: estado cuando Soporte rechaza la solicitud con motivo obligatorio; bloquea el acceso comercial. Desde `ClientWelcomeHubScreen`, el usuario puede pulsar `Enviar nueva solicitud` para iniciar una solicitud nueva desde cero (nuevo `idAdmin`), y desde `EntrepreneurStatusScreen` puede copiar el correo de contacto `susan@vendix.com`.

**Regla de retrocompatibilidad:** Si un documento en `Administradores` o `usuarios` **no posee** el campo `estado_validacion` (o contiene un valor distinto a los 4 anteriores), `obtenerEstadoValidacion()` retorna `'aprobado'` por defecto para no bloquear tiendas antiguas creadas antes de `fb2110a`.

**Estado ausente:** No existe un estado `'suspendido'` en el código fuente. Sin embargo, dado que `SupportRequestDetailScreen` muestra los 3 botones de decisión (`Aprobar`, `Solicitar actualización`, `Rechazar`) independientemente del estado actual del documento, un agente de Soporte Técnico *podría* abrir un emprendimiento ya `aprobado` y pasarlo manualmente a `rechazado` o `requiere_actualizacion`, lo cual bloquearía su acceso en el próximo inicio de sesión o `SplashScreen` (aunque no cierra su sesión activa en caliente).

### 5.2 Flujo paso a paso y diagrama de estados

1. El cliente autenticado completa `CreateEntrepreneurRequestScreen` y sube fotos frontal/reverso de cédula a Cloudinary.
2. Se escribe `Administradores/{idAdmin}` con `estado_validacion: 'pendiente'`, se actualiza `usuarios/{uid}` y se crea registro de auditoría en `validaciones_emprendimientos/{idAdmin}` + subcolección `historial` (`accion: 'creado'` o `'reenviado_corregido'`).
3. El panel `SupportDashboardScreen` escucha en tiempo real `Administradores` mediante `SupportService.streamSolicitudes()` (no envía notificación push al Superadministrador; aparece en la pestaña **Pendientes**).
4. El Superadministrador abre `SupportRequestDetailScreen`, revisa datos, hace zoom en las fotos de cédula, marca el checklist obligatorio (`cumplePoliticas` y `esNegocioLegal` para aprobar) o selecciona motivos rápidos / comentario para solicitar actualización o rechazar.
5. La decisión actualiza `Administradores/{idAdmin}`, `usuarios/{uid}`, `validaciones_emprendimientos/{idAdmin}`, agrega una entrada en `historial` y escribe una notificación interna en `usuarios/{uid}/notificaciones`.
6. El emprendedor ve el cambio en tiempo real en `ClientWelcomeHubScreen` y `EntrepreneurStatusScreen`. Si es `aprobado`, el botón `Ir a mi panel de Emprendedor` (y futuros ingresos en `SplashScreen`/`LoginScreen`) abre `AdminHomeScreen`.

```mermaid
stateDiagram-v2
    [*] --> pendiente: Envio de CreateEntrepreneurRequestScreen
    pendiente --> aprobado: Soporte aprueba (checklist 2/2)
    pendiente --> requiere_actualizacion: Soporte solicita correccion (motivo obligatorio)
    pendiente --> rechazado: Soporte rechaza (motivo obligatorio)
    requiere_actualizacion --> pendiente: Emprendedor reenvia formulario corregido
    rechazado --> pendiente: Emprendedor crea nueva solicitud (nuevo idAdmin)
    aprobado --> rechazado: Re-evaluacion manual en SupportRequestDetailScreen (sin boton dedicado de suspension)
    aprobado --> requiere_actualizacion: Re-evaluacion manual en SupportRequestDetailScreen
```

## 6. Panel del Superadministrador — Inventario completo de interfaces

### 6.1 `SupportDashboardScreen` (`lib/screens/support/support_dashboard_screen.dart`)

- **Finalidad:** Panel principal del agente de Soporte Técnico con dos modos (`_seccionActiva`: `0 = Solicitudes`, `1 = Seguimiento`).
- **Componentes gráficos:** Encabezado degradado violeta con nombre, correo del agente y botón `Salir`; selector superior de 2 botones (`Solicitudes` y `Seguimiento`); barra de 4 pestañas con contadores en Solicitudes (`Pendientes`, `Corregir`, `Aprobados`, `Rechazados`) y 4 filtros en Seguimiento (`Todos`, `Atrasados`, `Por vencer`, `Al día`); tarjetas en `ListView.separated`.
- **Consultas a Firestore:** Un único `StreamBuilder` raíz con `SupportService.streamSolicitudes()` (`FirebaseFirestore.instance.collection('Administradores').snapshots()`), filtrando localmente documentos que tengan nombre y ordenando por `fecha_solicitud ?? creadoEn` descendente.
- **Acciones disponibles:** Navegar a `SupportRequestDetailScreen`, navegar a `SupportTrackingDetailScreen`, enviar recordatorio semanal directo desde tarjetas atrasadas o por vencer (`WeeklyReportService.enviarRecordatorioReporte`), y cerrar sesión.
- **Ausencias en esta pantalla:** **No posee buscador de texto**, **no tiene filtros por fecha ni por giro de negocio**, **no tiene exportación global** ni **panel de estadísticas generales** (solo contadores por pestaña).

### 6.2 `SupportRequestDetailScreen` (`lib/screens/support/support_request_detail_screen.dart`)

- **Finalidad:** Revisar una solicitud individual de emprendimiento y emitir una decisión.
- **Componentes gráficos:** Tarjeta de datos del negocio y emprendedor (con botón para copiar número de cédula al portapapeles); visor de miniaturas de cédula frontal/reverso con visor fullscreen `InteractiveViewer` (zoom `0.8x` a `5.0x`); tarjeta condicional `Última revisión de soporte`; tarjeta de checklist obligatorio (`Cumplimiento de políticas de la empresa` y `Verificación de negocio legal`); 3 botones de acción (`Aprobar emprendimiento`, `Solicitar actualización (Corrección)`, `Rechazar solicitud`).
- **Consultas a Firestore:** `StreamBuilder` sobre `Administradores/{adminDocId}`.
- **Modales y confirmaciones:**
  - `AlertDialog` de confirmación antes de aprobar (solo habilitado si ambas casillas del checklist están marcadas).
  - `showModalBottomSheet` (`_mostrarDialogoMotivo`) con `FilterChip` de `SupportService.motivosRapidos` (6 motivos predefinidos) y `TextField` opcional si se eligió chip, exigiendo al menos un motivo o texto para confirmar.
- **Manejo de errores:** Captura excepciones con `try/catch` mostrando `SnackBar` rojo; bloquea doble envío mediante `_procesando`.

### 6.3 `SupportTrackingDetailScreen` (`lib/screens/support/support_tracking_detail_screen.dart`)

- **Finalidad:** Supervisar el cumplimiento semanal de reportes de ventas de un emprendimiento aprobado.
- **Componentes gráficos:** Tarjeta resumen con nombre del negocio, dueño, giro, subtítulo dinámico del ciclo de 7 días (`WeeklyReportService.calcularEstadoSemanal`), botón `Enviar recordatorio` (visible si no está `alDia`), botón `Exportar Excel`, y listado del historial de reportes semanales.
- **Consultas a Firestore:** `StreamBuilder` de `Administradores/{adminId}` + `StreamBuilder` de `Administradores/{adminId}/reportes_semanales` (combinando además con el arreglo de respaldo `reportes_semanales_respaldo` si existiera).
- **Modal de detalle (`_verDetalleReporte`):** Muestra KPIs (`Total vendido`, `Transacciones`, `Cobrado`, `Pendiente`), notas del emprendedor, estado de revisión, lista de hasta 100 ventas (`ventas_resumen`), botón `Excel (.xlsx)` y botón `Marcar revisado`.

### 6.4 Matriz de disponibilidad de funcionalidades en el Panel

| Funcionalidad consultada | Estado | Evidencia en código |
| :--- | :--- | :--- |
| Solicitudes pendientes | **Implementada** | Pestaña `Pendientes` en `SupportDashboardScreen`. |
| Emprendimientos aprobados | **Implementada** | Pestaña `Aprobados` en `SupportDashboardScreen`. |
| Emprendimientos rechazados | **Implementada** | Pestaña `Rechazados` en `SupportDashboardScreen`. |
| Información de administradores | **Implementada** | Visible en `SupportRequestDetailScreen` y tarjetas del dashboard. |
| Seguimiento de emprendimientos | **Implementada** | Sección `Seguimiento` + `SupportTrackingDetailScreen` (ciclo de 7 días). |
| Historial de decisiones | **Parcialmente implementada** | Se guarda en `validaciones_emprendimientos/{id}/historial` y se muestra solo la **última** revisión en `SupportRequestDetailScreen`; no existe pantalla en UI que liste el historial completo de decisiones. |
| Exportación de información | **Parcialmente implementada** | Permite exportar Excel individual por emprendimiento desde `SupportTrackingDetailScreen`, pero no existe exportación global consolidada de todas las tiendas. |
| Estadísticas generales | **Parcialmente implementada** | Solo conteos simples por pestaña (`Pendientes`, `Corregir`, `Aprobados`, `Rechazados`, `Atrasados`, `Por vencer`, `Al día`); no hay gráficos ni métricas globales de plataforma. |
| Emprendimientos suspendidos | **No existe** | No existe estado `'suspendido'` ni flujo de suspensión/reactivación dedicado. |
| Denuncias | **No existe** | No hay módulo ni colección de denuncias de usuarios. |
| Reportes de actividades sospechosas | **No existe** | No existen alertas ni reportes de actividades sospechosas. |
| Gestión de usuarios | **No existe** | El Superadministrador no puede listar, editar ni deshabilitar clientes o secretarios globales. |
| Buscador de texto / filtros avanzados | **No existe** | No hay barra de búsqueda en `SupportDashboardScreen`. |

## 7. Supervisión de actividades comerciales y prevención de uso indebido

- **Mecanismos preventivos:**
  - Captura obligatoria de cédula de 10 dígitos (`^\d{10}$`), fotos frontal y reverso de cédula, giro del negocio (6 categorías) y descripción mínima de 10 caracteres antes de habilitar el panel comercial.
  - Bloqueo de acceso a `AdminHomeScreen` en `SplashScreen` y `LoginScreen` mientras `estado_validacion != 'aprobado'`.
  - Checklist humano obligatorio en `SupportRequestDetailScreen` (`cumplePoliticas` y `esNegocioLegal`) previo a cualquier aprobación.
- **Mecanismos de supervisión:**
  - Ciclo semanal obligatorio de 7 días (`WeeklyReportService.diasCiclo = 7`) sobre emprendimientos aprobados, con semáforo (`Al día`, `Por vencer`, `Atrasado`), visualización de ventas resumidas y exportación a Excel.
- **Mecanismos de respuesta:**
  - En solicitud inicial o reenvío: solicitar actualización con motivos rápidos/observación o rechazar definitivamente.
  - En seguimiento semanal: envío de recordatorio interno al emprendedor y marca de reporte revisado.
- **Capacidades NO implementadas:** El sistema **no** posee detección automática de palabras prohibidas, verificación biométrica/OCR de cédulas, validación algorítmica del dígito verificador ecuatoriano, monitoreo automático de productos publicados por Soporte, denuncias de compradores ni flujo formal de suspensión/reactivación post-aprobación. Toda verificación de licitud es **100% manual** por parte del agente de Soporte Técnico.

## 8. Trazabilidad de actuaciones y análisis de concurrencia

### 8.1 Registro de auditoría por acción

Al ejecutar `aprobarSolicitud`, `solicitarActualizacion` o `rechazarSolicitud` en `SupportService`, el sistema registra:

- **UID del Superadministrador:** `revisado_por_uid` (`agente.uid`).
- **Correo y nombre del responsable:** `revisado_por` (`correoAgente`) y `revisado_por_nombre` (`nombreAgente`, ej. `Susan · Soporte Técnico`).
- **Emprendimiento revisado:** `adminId` y `emprendedorUid` (en `validaciones_emprendimientos`).
- **Acción realizada / estado posterior:** `estado_validacion` (`'aprobado'`, `'requiere_actualizacion'`, `'rechazado'`) y en `historial` el campo `accion`.
- **Fecha y hora:** `fecha_revision: FieldValue.serverTimestamp()`.
- **Motivo y checklist:** `motivo_rechazo`, `validacion_politicas`, `validacion_legal`.

**Datos NO registrados:** No se registra `estado_anterior` en la transición ni observaciones separadas del motivo de rechazo/corrección, y la subcolección `historial` no se visualiza en ninguna pantalla del panel (solo se muestra la última revisión leída desde `Administradores/{adminDocId}`).

### 8.2 Concurrencia entre los 4 superadministradores

- **Comportamiento actual:** **Dos superadministradores sí pueden abrir y revisar simultáneamente la misma solicitud.** No existe bloqueo optimista/pesimista, campo `en_revision_por` ni `FirebaseFirestore.instance.runTransaction(...)`.
- **Efecto en Firestore:** Todas las escrituras usan `WriteBatch` con `SetOptions(merge: true)` (política *last-write-wins*). Aunque `SupportRequestDetailScreen` escucha `Administradores/{adminDocId}` en tiempo real mediante `StreamBuilder`, si dos agentes presionan aprobar/rechazar casi al mismo tiempo, el segundo sobrescribe el estado final en `Administradores`, `usuarios` y `validaciones_emprendimientos`, quedando dos registros consecutivos en `validaciones_emprendimientos/{id}/historial` y enviando dos notificaciones al usuario.

## 9. Integración con Cloud Firestore y almacenamiento de documentos

### 9.1 Colecciones y documentos involucrados

1. **`usuarios/{uid}`:** Almacena el perfil del usuario. Para Soporte usa `rol: 'soporte_tecnico'`, `estado: true`, `aprobado: true`. Para emprendedores guarda `adminId`, `estado_validacion`, `motivo_rechazo`, `nombreEmprendimiento`, `cedula`, `giroNegocio`, `revisado_por`, `revisado_por_uid`, `fecha_revision`.
2. **`soporte_tecnico/{uid}`:** Colección dedicada con `uid`, `nombre`, `correo`, `rol: 'soporte_tecnico'`, `activo: true`, `ultimoAcceso`.
3. **`Administradores/{adminDocId}`:** Documento maestro de la tienda/solicitud. Además de los campos históricos (`id`, `codigo`, `nombre`, `apellido`, `nombreEmprendimiento`, `correo`, `telefono`, `fotoUrl`), incorpora los campos de validación (`cedula`, `giroNegocio`, `descripcionNegocio`, `cedulaFrontalUrl`, `cedulaReversoUrl`, `estado_validacion`, `validacion_politicas`, `validacion_legal`, `motivo_rechazo`, `revisado_por*`, `fecha_revision`, `fecha_solicitud`) y los campos de seguimiento semanal (`ultimo_reporte_enviado`, `proximo_reporte_vence`, `ultimo_reporte_id`, `ultimo_reporte_total`, `ultimo_reporte_ventas`, `ultimo_reporte_cobrado`, `ultimo_reporte_pendiente`, `ultimo_reporte_revisado`, `ultimo_recordatorio_reporte`, `reportes_semanales_respaldo`).
4. **`validaciones_emprendimientos/{adminDocId}` y subcolección `historial/{autoId}`:** Registro dedicado de auditoría de decisiones y reenvíos. Se escribe en un `WriteBatch` separado dentro de `try/catch (_) {}` para evitar que reglas restrictivas bloqueen el flujo principal.
5. **`usuarios/{uid}/notificaciones/{autoId}`:** Bandeja de notificaciones internas de validación y recordatorios semanales (`tipo`, `estado`, `adminId`, `titulo`, `mensaje`, `motivo`, `revisado_por`, `leida`, `creadoEn`).
6. **`Administradores/{adminDocId}/reportes_semanales/{reporteId}`:** Subcolección con cada reporte semanal enviado (`id: 'rep_<ms>'`, totales, `ventas_resumen` hasta 100 ventas, `notas`, `revisado`, `revisado_por*`, `enviado_en`). Si las reglas bloquean esta subcolección, `WeeklyReportService` guarda una copia en el arreglo `reportes_semanales_respaldo` dentro de `Administradores/{adminDocId}`.
7. **Imágenes de cédula (Cloudinary, no Firebase Storage):** Las fotos se suben con `CloudinaryService.subirImagen(...)` a la carpeta lógica `vendix/cedulas/$uid` con nombres `cedula_frontal_${uid}_$tsMs.jpg` y `cedula_reverso_${uid}_$tsMs.jpg`, almacenando las URLs seguras resultantes en Firestore.

### 9.2 Ejemplos JSON ficticios de estructura real

Ejemplo ficticio de `Administradores/{adminDocId}` tras aprobación y un reporte semanal:

```json
{
  "id": "ADM-EJEMPLO-01",
  "codigo": "ADM-EJEMPLO-01",
  "uid": "uid_emprendedor_ejemplo",
  "nombre": "María",
  "apellido": "Pérez",
  "nombreEmprendimiento": "Moda Riobamba",
  "cedula": "0601234567",
  "giroNegocio": "Venta de ropa",
  "descripcionNegocio": "Venta de ropa casual femenina en transmisiones en vivo.",
  "cedulaFrontalUrl": "https://res.cloudinary.com/demo/image/upload/vendix/cedulas/uid/frontal.jpg",
  "cedulaReversoUrl": "https://res.cloudinary.com/demo/image/upload/vendix/cedulas/uid/reverso.jpg",
  "estado": true,
  "aprobado": true,
  "estado_validacion": "aprobado",
  "validacion_politicas": true,
  "validacion_legal": true,
  "motivo_rechazo": "",
  "revisado_por": "susan@vendix.com",
  "revisado_por_uid": "uid_soporte_ejemplo",
  "revisado_por_nombre": "Susan · Soporte Técnico",
  "ultimo_reporte_id": "rep_1764860000000",
  "ultimo_reporte_total": 245.5,
  "ultimo_reporte_ventas": 8,
  "ultimo_reporte_revisado": false
}
```

Ejemplo ficticio de `usuarios/{uid}/notificaciones/{autoId}`:

```json
{
  "tipo": "emprendimiento_actualizacion",
  "estado": "requiere_actualizacion",
  "adminId": "ADM-EJEMPLO-01",
  "titulo": "Actualiza tus datos para aprobar tu cuenta",
  "mensaje": "Motivo: La foto de la cédula está borrosa o ilegible. Corrige tu información para continuar.",
  "motivo": "La foto de la cédula está borrosa o ilegible",
  "revisado_por": "henry@vendix.com",
  "leida": false
}
```

**Nota sobre reglas de seguridad:** Las reglas de Firestore (`firestore.rules`) no están versionadas dentro del repositorio; por tanto, su configuración exacta desplegada en Firebase Console **no es verificable localmente**.

## 10. Sistema de notificaciones

En VendiX coexisten actualmente **dos mecanismos de notificación completamente separados**:

1. **Notificaciones internas en Firestore (`usuarios/{uid}/notificaciones`):**
   - Utilizadas exclusivamente por `SupportService` (aprobación, solicitud de actualización, rechazo) y `WeeklyReportService` (recordatorio de reporte semanal).
   - No disparan notificaciones push externas ni correos electrónicos; el emprendedor las visualiza en tiempo real dentro de `EntrepreneurStatusScreen` (y como tarjeta de estado en `ClientWelcomeHubScreen`), pudiendo marcarlas como leídas (`marcarNotificacionLeida`).
   - Tampoco existe notificación push dirigida a los 4 agentes de `soporte_tecnico` cuando llega una nueva solicitud; su bandeja se actualiza por `StreamBuilder` mientras la pantalla esté abierta.
2. **Notificaciones Push con OneSignal + Supabase Edge Function (`SaleNotificationService` + `OneSignalService`):**
   - Introducidas en `fb2110a` para notificar ventas registradas al dueño/equipo de la tienda mediante `OneSignal` y la función `notificar-venta` de Supabase. No están conectadas al módulo de Soporte Técnico ni a validaciones de emprendimientos.

## 11. Sistema de reportes (los dos sistemas coexistentes)

En la versión actual `fb2110a` existen **dos sistemas de reportes distintos** que comparten la capa de recopilación y exportación Excel (`ReportDataService` y `ExcelReportService`):

1. **Reportes Comerciales del Emprendedor (`ExportReportDialog`, `ExcelReportService`, `PdfReportService`, `GoogleDriveService`):**
   - Accesibles desde `AdminMoreScreen` -> `Exportar reportes comerciales` (y también para Secretarios autorizados vía `ReportPermissionService`).
   - Permiten generar libros `.xlsx` (descarga/compartir local o subida/conversión a Google Sheets mediante `GoogleDriveService`) y documentos `.pdf` (`PdfReportService`, con guardado/compartir o impresión directa mediante `printing`).
2. **Reportes Semanales de Supervisión (`WeeklyReportService`, `SendWeeklyReportDialog`, `SupportTrackingDetailScreen`):**
   - Accesibles para el emprendedor en `AdminMoreScreen` -> `Enviar reporte a soporte` (con indicador de ciclo de 7 días: `Al día`, `Falta 1 día` / `Vence hoy`, `Atrasado Xd`).
   - Reutilizan `ReportDataService.recopilarDatos(...)` filtrando ventas y pagos desde `ultimoReporte` (o últimos 7 días) hasta la fecha actual.
   - Guardan un snapshot en `Administradores/{adminId}/reportes_semanales/{reporteId}` (con hasta 100 ventas resumidas en `ventas_resumen`, totales vendidos/cobrados/pendientes y notas opcionales) y reinician el contador de 7 días en `Administradores/{adminId}`.
   - Desde `SupportTrackingDetailScreen`, Soporte Técnico puede inspeccionar cada reporte, marcarlo como `revisado` y descargar un Excel completo de la tienda usando `WeeklyReportService.descargarExcelEmprendimiento()`.

## 12. Impacto transversal en los roles existentes

- **Cliente (`ClientWelcomeHubScreen`):** Al elegir emprender ya no se crea una tienda activa de inmediato; se redirige a `CreateEntrepreneurRequestScreen`. El hub muestra un banner dinámico según `estado_validacion` con acceso a `EntrepreneurStatusScreen` o a corregir datos.
- **Administrador / Emprendedor (`SplashScreen`, `LoginScreen`, `AdminMoreScreen`):** `SplashScreen` y `LoginScreen` impiden entrar a `AdminHomeScreen` si `estado_validacion != 'aprobado'`, redirigiendo a `ClientWelcomeHubScreen`. Dentro de `AdminMoreScreen` se añadió la tarjeta en tiempo real de `Enviar reporte a soporte` conectada al ciclo de 7 días.
- **Secretario (`SecretaryShell`, `secretary/more_screen.dart`):** No interviene en la validación ni en Soporte Técnico; en `fb2110a` recibió mejoras de resolución de empleo (`Filter.or` entre `clienteId` y `uid`, y respaldo por correo/`usuarios`).

## 13. Hallazgos técnicos, riesgos, inconsistencias y errores detectados

1. **Credencial inicial de Soporte embebida en código fuente (`lib/services/support_service.dart`, línea 20):** `_claveInicialSoporte` está definida como literal en el cliente Dart y permite auto-aprovisionar cuentas de `soporte_tecnico` desde la app móvil si la cuenta aún no existe en Firebase Auth. Cualquier persona con acceso al código o binario descompilado conoce la contraseña inicial si alguna de las 4 cuentas no ha sido creada o no cambió su clave.
2. **Validación de cédula puramente sintáctica (`create_entrepreneur_request_screen.dart`, línea 737):** Solo valida 10 dígitos numéricos (`^\d{10}$`), sin validar provincia ni dígito verificador módulo 10 ecuatoriano.
3. **Ausencia de control de concurrencia entre superadministradores (`support_service.dart`):** Sin transacciones ni bloqueo de documento en revisión; dos agentes pueden resolver la misma solicitud simultáneamente con sobreescritura silenciosa.
4. **Silenciamiento de errores en auditoría, notificaciones y perfil de soporte (`try/catch (_) {}`):** Si las reglas de Firestore deniegan escritura en `soporte_tecnico`, `validaciones_emprendimientos`, `notificaciones` o `reportes_semanales`, la app ignora el error silenciosamente. En `reportes_semanales`, el fallback `reportes_semanales_respaldo` crece indefinidamente dentro del documento `Administradores/{adminId}` (riesgo de acercarse al límite de 1 MB de Firestore si se acumulan muchos reportes con 100 ventas cada uno).
5. **Ausencia de estado `suspendido` y de historial visible en UI:** No hay un flujo dedicado para suspender/reactivar tiendas aprobadas ni una vista en el panel para consultar el historial completo de `validaciones_emprendimientos/{id}/historial`.
6. **Inconsistencia menor en `pubspec.yaml`:** Al ejecutar `flutter test`, Flutter reportó el aviso `Error: unable to find directory entry in pubspec.yaml: C:\Users\crist\Desktop\VENDIX\flutter_application_1\assets\templates\`, aunque no impidió la ejecución de la prueba.
7. **Subcolecciones de notificaciones sin Push:** El emprendedor solo se entera de la aprobación/rechazo/recordatorio si abre la app (`ClientWelcomeHubScreen` o `EntrepreneurStatusScreen`).

## 14. Estado de compilación, análisis estático y pruebas

Resultados ejecutados directamente sobre el commit `fb2110a` (sin modificar archivos):

- **`flutter test --no-pub`:** Finalizó con código de salida `0` (`+1: All tests passed!` en `test/widget_test.dart`: `La aplicación Vendix inicia`). Emitió la advertencia previa: `Error: unable to find directory entry in pubspec.yaml: C:\Users\crist\Desktop\VENDIX\flutter_application_1\assets\templates\`.
- **`flutter analyze --no-pub lib/`:** Finalizó con código de salida `0`: `No issues found! (ran in 109.8s)`.

## 15. Contexto técnico consolidado para ChatGPT

VendiX (Flutter + Firebase Auth + Cloud Firestore + Cloudinary + OneSignal) incorporó en el commit `fb2110a` un módulo de **Soporte Técnico / Superadministrador** (`rol: 'soporte_tecnico'`) restringido por lista cerrada de 4 correos oficiales (`susan@vendix.com`, `henry@vendix.com`, `cristian@vendix.com`, `ximena@vendix.com`) en `SupportService` (`lib/services/support_service.dart`). El acceso realiza aprovisionamiento automático en Firebase Auth si la cuenta no existe y coincide con la clave inicial configurada, creando perfiles en `usuarios/{uid}` y `soporte_tecnico/{uid}`.

El registro de emprendedores cambió de un modal de 1 campo a la pantalla `CreateEntrepreneurRequestScreen`, que exige nombre del negocio, cédula (10 dígitos), giro (6 categorías), descripción y fotos frontal/reverso de cédula subidas a Cloudinary (`vendix/cedulas/{uid}`). Todas las solicitudes inician en `Administradores/{adminId}` con `estado_validacion: 'pendiente'`, bloqueando el acceso a `AdminHomeScreen` en `SplashScreen` y `LoginScreen`. Los estados reales son `pendiente`, `requiere_actualizacion`, `aprobado` y `rechazado` (documentos antiguos sin `estado_validacion` se tratan como `aprobado` por retrocompatibilidad). No existe estado `suspendido`, módulo de denuncias ni detección automática de ilicitud.

El panel `SupportDashboardScreen` ofrece dos pestañas: **Solicitudes** (filtros por los 4 estados, detalle en `SupportRequestDetailScreen` con zoom de cédulas, checklist obligatorio de políticas y legalidad, y motivos rápidos) y **Seguimiento** (`WeeklyReportService` + `SupportTrackingDetailScreen` con ciclo semanal de 7 días: `alDia`, `porVencer`, `atrasado`, recordatorios internos en `usuarios/{uid}/notificaciones`, revisión de reportes en `Administradores/{adminId}/reportes_semanales` y descarga `.xlsx`). Las decisiones se registran en `Administradores`, `usuarios`, `validaciones_emprendimientos/{id}` + `historial` y `usuarios/{uid}/notificaciones`, sin bloqueo de concurrencia entre los 4 agentes ni notificaciones push para validaciones.
