# VENDIX — TRANSFERENCIA DE CONTEXTO TÉCNICO Y CONTINUIDAD PARA GEMINI

## Mensaje de bienvenida e instrucción inicial

Bienvenido, **Gemini**. A partir de este momento asumes el rol de **asistente técnico principal y arquitecto acompañante** del proyecto **VendiX**, relevando a ChatGPT en la metodología de trabajo colaborativo junto a **Cristhian** y **Antigravity IDE**.

> **INSTRUCCIÓN OBLIGATORIA ANTES DE ACTUAR:** Lee este documento completo de principio a fin antes de emitir diagnósticos, diseñar soluciones o proponer modificaciones de código. Toda la información aquí consignada diferencia explícitamente entre hechos verificados en el código fuente actual (commit `fb2110a`), antecedentes históricos documentados y configuraciones externas no verificables localmente.

## A. Identificación del proyecto

- **Nombre:** VendiX (`vendix` en `pubspec.yaml`, versión `1.4.0+4`).
- **Contexto académico:** Proyecto académico de la asignatura de **Computación Móvil** (sexto semestre) de la carrera de **Tecnologías de la Información** en la **Escuela Superior Politécnica de Chimborazo (ESPOCH)**, desarrollado bajo la metodología **Mobile-D** por un equipo de cuatro integrantes (`Susan`, `Henry`, `Cristian` y `Ximena`).
- **Tecnologías principales:**
  - **Frontend móvil:** Flutter (Dart SDK `>=3.13.0 <4.0.0`, Material Design, tema personalizado `AppTheme` en `lib/theme/app_theme.dart`).
  - **Backend y persistencia:** Firebase (`firebase_core`, `firebase_auth`, `cloud_firestore`).
  - **Servicios complementarios:** Cloudinary (almacenamiento de imágenes), Google Sign-In y Google Drive API (OAuth + exportación a Google Sheets), Mapbox Maps + Geolocator (ubicación de tiendas), Google Generative AI / Gemini (asistente/chatbot para clientes), QuickChart API + `mobile_scanner` (códigos QR de invitación), OneSignal + Supabase Edge Functions (notificaciones push de ventas), generación local de `.xlsx` (`excel`) y `.pdf` (`pdf` + `printing`).
- **Objetivo funcional:** Digitalizar y controlar la operación comercial de emprendimientos que venden principalmente mediante **transmisiones en vivo (Live)** y pedidos directos: registro ágil de ventas por secretarios/administradores, control de clientes y saldos pendientes, verificación de pagos, seguimiento multitienda para clientes, generación de reportes comerciales (Excel, Google Sheets, PDF), chatbot de consulta para compradores y un módulo de **Soporte Técnico (Superadministrador)** encargado de validar la legitimidad documental de nuevos emprendimientos y supervisar sus reportes semanales.

## B. Arquitectura técnica

### B.1 Organización del proyecto (`lib/`)

La aplicación sigue una arquitectura modular por capas dentro de `lib/` (sin gestor de estado externo como Bloc o Riverpod; se apoya en `StatefulWidget`, `StreamBuilder` de Firestore, `ValueNotifier` y singletons de servicio):

- `lib/main.dart`: Inicializa `WidgetsFlutterBinding`, configura el token de `MapboxOptions`, fija orientación vertical (`portraitUp`/`portraitDown`), inicializa Firebase (`DefaultFirebaseOptions.currentPlatform`), inicializa `OneSignalService.inicializar()` y lanza `VendixApp` con `SplashScreen`.
- `lib/config/notification_config.dart`: Parámetros de configuración para OneSignal y el endpoint de notificaciones en Supabase (valores sensibles omitidos).
- `lib/secrets.dart`: Archivo local excluido de control de versiones (`.gitignore`) donde residen claves locales (Mapbox, Gemini, etc.). **No versionado en Git.**
- `lib/theme/app_theme.dart`: Paleta visual violeta/verde/blanco y estilos globales (`AppTheme`).
- `lib/models/`:
  - `administrador_model.dart` (`AdministradorModel`)
  - `prenda_model.dart` (`PrendaModel`)
  - `reports/report_models.dart` (`ReportRole`, `ReportPermissionResult`, `ReportData`, etc.)
- `lib/data/prenda_service.dart`: Gestión de catálogo de prendas.
- `lib/screens/`:
  - `splash/splash_screen.dart`: Enrutamiento inicial según sesión y rol.
  - `auth/`: `login_screen.dart`, `register_client_screen.dart`, `register_admin_screen.dart`, `register_entrepreneur_screen.dart`.
  - `client/`: `client_welcome_hub_screen.dart`, `client_shell.dart`, `client_home_screen.dart`, `client_purchases_screen.dart`, `client_balance_screen.dart`, `client_profile_screen.dart`, `enter_code_screen.dart`, `solicitud_empleo_screen.dart`, `create_entrepreneur_request_screen.dart`, `entrepreneur_status_screen.dart`, `widgets/client_chatbot_sheet.dart`.
  - `secretary/`: `secretary_shell.dart`, `home_screen.dart`, `quick_sales_screen.dart`, `clients_screen.dart`, `payments_screen.dart`, `clothing_prices_screen.dart`, `jornadas_screen.dart`, `statistics_screen.dart`, `more_screen.dart`.
  - `admin/`: `admin_home_screen.dart`, `admin_more_screen.dart`, `admin_profile_screen.dart`.
  - `support/`: `support_dashboard_screen.dart`, `support_request_detail_screen.dart`, `support_tracking_detail_screen.dart`.
- `lib/services/`:
  - `support_service.dart`: Autenticación/aprovisionamiento de Soporte Técnico y flujo de validación de emprendimientos.
  - `weekly_report_service.dart`: Ciclo de 7 días de reportes semanales entre emprendedores y Soporte Técnico.
  - `client_service.dart`: Resolución multitienda de sesiones activas para clientes, secretarios y administradores (`ValueNotifier<int> sessionVersion`).
  - `id_service.dart`: Generación atómica de IDs legibles consecutivos usando la colección técnica `_contadores` y `runTransaction`.
  - `invitation_code_service.dart`: Códigos de tienda y generación de QR vía QuickChart.
  - `google_auth_service.dart`, `cloudinary_service.dart`, `perfil_foto_service.dart`, `gemini_service.dart`.
  - `onesignal_service.dart`, `sale_notification_service.dart`.
  - `reports/`: `report_permission_service.dart`, `report_data_service.dart`, `excel_report_service.dart`, `pdf_report_service.dart`, `google_drive_service.dart`, `drive_authorization_service.dart`.
- `lib/widgets/`:
  - `qr/store_qr_dialog.dart`, `reports/export_report_dialog.dart`, `reports/send_weekly_report_dialog.dart`, `sales/product_selector_modal.dart`, `store_location_map.dart`, `vendix_logo.dart`.
- `test/widget_test.dart`: Prueba básica de arranque de la aplicación.

### B.2 Firebase, autenticación y base de datos (Cloud Firestore)

- **Autenticación (`firebase_auth` + `google_sign_in`):**
  - Soporta correo/contraseña y Google Sign-In.
  - Para **Soporte Técnico (`soporte_tecnico`)**, `LoginScreen` delega en `SupportService.intentarAutenticarOAprovisionarSoporte()`, que verifica una lista cerrada de 4 correos autorizados (`susan@vendix.com`, `henry@vendix.com`, `cristian@vendix.com`, `ximena@vendix.com`). Si la cuenta aún no existe en Firebase Auth y se ingresa la contraseña inicial configurada en código, la aprovisiona automáticamente y crea su perfil en Firestore.
- **Colecciones principales en Cloud Firestore (verificadas en código):**
  - `usuarios/{uid}`: Perfil base del usuario (`rol`, `adminId`, `secretarioId`, `estado`, `aprobado`, `estado_validacion`, `motivo_rechazo`, etc.) y subcolección `usuarios/{uid}/notificaciones` (bandeja interna de validación y recordatorios semanales).
  - `Administradores/{adminDocId}`: Entidad central de cada tienda/emprendimiento. Almacena datos del negocio y dueño, ubicación, datos de validación (`cedula`, `giroNegocio`, `descripcionNegocio`, `cedulaFrontalUrl`, `cedulaReversoUrl`, `estado_validacion`, `validacion_politicas`, `validacion_legal`, `motivo_rechazo`, `revisado_por*`, `fecha_revision`), seguimiento semanal (`ultimo_reporte_enviado`, `proximo_reporte_vence`, `reportes_semanales_respaldo`) y subcolección `Administradores/{adminDocId}/reportes_semanales/{reporteId}`.
  - `soporte_tecnico/{uid}`: Perfil operativo de los agentes de soporte.
  - `validaciones_emprendimientos/{adminDocId}` y subcolección `historial/{autoId}`: Registro de auditoría de creación, reenvío, aprobación, solicitud de actualización y rechazo.
  - `secretarios`: Empleados/secretarios vinculados a una tienda (`adminId`, `uid`, `clienteId`, `estado`, `aprobado`, `estado_solicitud`).
  - `clientes`, `prendas`, `compras`, `pagos`, `jornadas`: Colecciones operativas de negocio filtradas por `adminId` / tienda activa.
  - `_contadores`: Colección técnica usada por `IdService` (`runTransaction`) para generar identificadores legibles consecutivos.
- **Nota sobre reglas de seguridad:** El archivo `firestore.rules` **no está versionado en este repositorio**; las reglas desplegadas en Firebase Console no son verificables localmente.

### B.3 Servicios externos, APIs y dependencias relevantes (`pubspec.yaml` v1.4.0+4)

- **Cloudinary:** Subida de fotos de perfil, comprobantes y cédulas (`vendix/cedulas/$uid`) desde cliente mediante HTTP (`CloudinaryService`).
- **Mapbox (`mapbox_maps_flutter`) + `geolocator`:** Ubicación geográfica de tiendas y mapa interactivo (`StoreLocationMap`).
- **Google Gemini (`google_generative_ai`):** Chatbot asistente para clientes (`GeminiService` + `ClientChatbotSheet`), alimentado con contexto real de compras, pagos y catálogo de la tienda activa.
- **QuickChart + `mobile_scanner`:** Generación de imagen QR de tienda desde URL de QuickChart (`StoreQrDialog`) y escaneo por cámara (`EnterCodeScreen`) para vincular clientes a tiendas mediante código de invitación.
- **Google Drive API / Google Sheets (`googleapis`, `extension_google_sign_in_as_googleapis_auth`):** Exportación de reportes comerciales a Google Drive/Sheets (`GoogleDriveService`, `DriveAuthorizationService`).
- **Excel y PDF locales (`excel`, `pdf`, `printing`, `share_plus`, `path_provider`):** Generación de archivos `.xlsx` y `.pdf` descargables/imprimibles.
- **OneSignal (`onesignal_flutter`) + Supabase Edge Function (`notificar-venta`):** Envío de notificaciones push cuando se registran ventas (`SaleNotificationService`, `OneSignalService`). *Nota:* No está conectado al módulo de Soporte Técnico.

## C. Funcionamiento de la aplicación: roles, permisos y flujos

### C.1 Roles existentes

1. **`cliente`:**
   - **Acceso:** `ClientWelcomeHubScreen` (hub de bienvenida) y `ClientShell` (`client_home_screen`, `client_purchases_screen`, `client_balance_screen`, `client_profile_screen`).
   - **Funciones:** Vincularse a una o varias tiendas mediante código o QR (`EnterCodeScreen`), consultar sus compras/abonos/saldos por tienda, usar el chatbot de Gemini, postular como secretario (`SolicitudEmpleoScreen`) o solicitar convertirse en emprendedor (`CreateEntrepreneurRequestScreen`).
2. **`secretaria`:**
   - **Acceso:** `SecretaryShell` (pestañas de inicio, ventas rápidas, clientes, precios de prendas, estadísticas, jornadas, pagos, más opciones).
   - **Funciones:** Operar ventas en vivo (`QuickSalesScreen` + `ProductSelectorModal`), gestionar clientes y pagos de la tienda (`adminId`) que lo aprobó, y generar reportes comerciales si tiene permisos (`ReportPermissionService`). Puede cambiar de empleo/tienda si trabaja para más de un emprendedor.
3. **`administrador` (Emprendedor):**
   - **Acceso:** `AdminHomeScreen` (solo si `SupportService.obtenerEstadoValidacion(datos) == 'aprobado'`). Si está en `pendiente`, `requiere_actualizacion` o `rechazado`, `SplashScreen` y `LoginScreen` lo redirigen a `ClientWelcomeHubScreen`, donde ve el estado y notificaciones en `EntrepreneurStatusScreen`.
   - **Funciones:** KPIs en tiempo real, gestión total de su tienda, aprobación/gestión de secretarios (`AdminMoreScreen`), catálogo de prendas, pagos, QR de tienda, ubicación en mapa, exportación de reportes comerciales (Excel/Google Sheets/PDF) y envío del **Reporte Semanal a Soporte Técnico** (`SendWeeklyReportDialog`).
4. **`soporte_tecnico` (Superadministrador / Soporte Técnico):**
   - **Acceso:** `SupportDashboardScreen` (restringido a los 4 correos oficiales).
   - **Funciones:** Dos secciones principales:
     - **Solicitudes (`Pendientes`, `Corregir`, `Aprobados`, `Rechazados`):** Abre `SupportRequestDetailScreen`, revisa datos del negocio, cédula (copiable y fotos frontal/reverso con zoom `InteractiveViewer`), marca checklist obligatorio (`Cumplimiento de políticas` y `Verificación de negocio legal`) y decide entre **Aprobar**, **Solicitar actualización** (motivos rápidos + comentario) o **Rechazar**.
     - **Seguimiento (`Todos`, `Atrasados`, `Por vencer`, `Al día`):** Supervisa el ciclo semanal de 7 días de tiendas aprobadas (`SupportTrackingDetailScreen`), envía recordatorios internos, revisa reportes semanales (`Marcar revisado`) y descarga Excel de la tienda.

### C.2 Flujos e interacción entre módulos

- **Validación de emprendimiento:** Cliente -> `CreateEntrepreneurRequestScreen` (sube cédula frontal/reverso a Cloudinary, guarda `Administradores/{id}` en estado `'pendiente'` + `validaciones_emprendimientos`) -> Soporte Técnico revisa en `SupportRequestDetailScreen` -> escribe decisión en `Administradores`, `usuarios`, `validaciones_emprendimientos/historial` y `usuarios/{uid}/notificaciones` -> Emprendedor ve el resultado en `ClientWelcomeHubScreen` / `EntrepreneurStatusScreen` y, si fue aprobado, accede a `AdminHomeScreen`.
- **Ciclo de reporte semanal:** Emprendedor aprobado abre `AdminMoreScreen` -> `Enviar reporte a soporte` (`SendWeeklyReportDialog`) -> `WeeklyReportService.construirResumenPeriodo()` reutiliza `ReportDataService` para resumir ventas/cobros del periodo -> guarda en `Administradores/{id}/reportes_semanales` y reinicia el ciclo de 7 días -> Soporte Técnico audita en `SupportTrackingDetailScreen`.

## D. Estado actual del desarrollo

### D.1 Funcionalidades terminadas (verificadas en código)

- Autenticación con correo/contraseña y Google Sign-In, más auto-aprovisionamiento de las 4 cuentas `soporte_tecnico`.
- Flujo completo de cliente multitienda (código/QR QuickChart + escáner), consultas de compras/pagos/saldos y chatbot Gemini.
- Flujo operativo de ventas rápidas, selector de prendas, clientes, pagos y gestión de secretarios.
- Formulario completo de solicitud de emprendimiento con subida de cédula (frontal y reverso) a Cloudinary y flujo de corrección precargada (`requiere_actualizacion`).
- Panel de Soporte Técnico (`SupportDashboardScreen`, `SupportRequestDetailScreen`, `SupportTrackingDetailScreen`) con 4 estados de validación (`pendiente`, `requiere_actualizacion`, `aprobado`, `rechazado`) y retrocompatibilidad (documentos antiguos sin `estado_validacion` se tratan como `aprobado`).
- Reportes comerciales unificados (`ExportReportDialog`: Excel local, Google Sheets/Drive y PDF local/impresión) y Reportes Semanales de Supervisión (`WeeklyReportService`, ciclo 7 días).
- Integración de notificaciones push de ventas (`OneSignalService` + `SaleNotificationService`).

### D.2 Funcionalidades parcialmente implementadas

- **Auditoría histórica en UI:** `validaciones_emprendimientos/{id}/historial` se escribe en Firestore, pero `SupportRequestDetailScreen` solo muestra la *última* revisión almacenada en `Administradores/{id}`; no hay pantalla para consultar la línea de tiempo completa.
- **Exportación en Soporte Técnico:** Existe exportación Excel por tienda individual (`SupportTrackingDetailScreen`), pero no exportación global consolidada de toda la plataforma.
- **Estadísticas de Soporte Técnico:** Solo hay contadores por estado en las pestañas del dashboard; no existen gráficos globales ni métricas agregadas de plataforma.
- **Notificaciones de validación:** Se guardan en `usuarios/{uid}/notificaciones` (solo visibles dentro de la app); no disparan push notifications por OneSignal.

### D.3 Funcionalidades pendientes / no implementadas

- Estado formal `'suspendido'` y flujo de suspensión/reactivación posterior a la aprobación.
- Módulo de denuncias de clientes o reportes de actividades sospechosas.
- Detección automática de contenido ilícito, OCR o validación algorítmica del dígito verificador ecuatoriano de cédula.
- Buscador de texto y filtros avanzados por fecha/giro en `SupportDashboardScreen`.
- Control de concurrencia (transacciones o bloqueo de revisión) cuando dos agentes de Soporte abren la misma solicitud.

### D.4 Errores conocidos, limitaciones técnicas y estado de pruebas

- **Seguridad:** `SupportService._claveInicialSoporte` está hardcodeada en el cliente Dart para aprovisionamiento inicial; debe evitarse en producción y rotar claves.
- **Manejo silencioso de errores:** Varias escrituras secundarias (`soporte_tecnico`, `validaciones_emprendimientos`, `notificaciones`, `reportes_semanales`) usan `try/catch (_) {}`. Además, si falla la subcolección `reportes_semanales`, `WeeklyReportService` guarda copias en el arreglo `reportes_semanales_respaldo` dentro del documento `Administradores/{id}`, lo cual puede crecer hacia el límite de 1 MB de Firestore.
- **Advertencia de assets en `pubspec.yaml`:** Al ejecutar pruebas se reporta `Error: unable to find directory entry in pubspec.yaml: C:\Users\crist\Desktop\VENDIX\flutter_application_1\assets\templates\`.
- **Verificación ejecutada en el commit `fb2110a`:**
  - `flutter analyze --no-pub lib/`: `No issues found!` (código de salida `0`).
  - `flutter test --no-pub`: `+1: All tests passed!` (`test/widget_test.dart`, cobertura mínima únicamente de arranque; faltan pruebas unitarias e integración para servicios críticos).

## E. Decisiones y antecedentes verificados

- **Retrocompatibilidad de tiendas antiguas:** Se decidió explícitamente que documentos en `Administradores` sin el campo `estado_validacion` retornen `'aprobado'` en `SupportService.obtenerEstadoValidacion()` para no bloquear emprendimientos creados antes de `fb2110a`.
- **Respaldo de subcolecciones por incertidumbre de `firestore.rules`:** Tanto `SupportService` como `WeeklyReportService` separan las escrituras en colecciones nuevas (`validaciones_emprendimientos`, `soporte_tecnico`, `notificaciones`, `reportes_semanales`) respecto al batch principal en `Administradores`/`usuarios`, para evitar que un `PERMISSION_DENIED` bloquee la operación principal si las reglas en Firebase Console aún no estaban actualizadas.
- **Generación de QR vía QuickChart (artefacto histórico verificado en código):** Se mantuvo `StoreQrDialog` usando QuickChart API + `mobile_scanner` en lugar de paquetes locales de renderizado QR.
- **IDs legibles con `IdService`:** Se mantiene la colección `_contadores` con transacciones para evitar IDs aleatorios en entidades principales.
- **Reutilización en reportes semanales:** `WeeklyReportService` reutiliza `ReportDataService` y `ExcelReportService` sin duplicar lógica de recopilación ni generación `.xlsx`.
- **Aclaración importante:** Artefactos previos pueden contener propuestas de diseño o guías de configuración (por ejemplo, plantillas `.xlsx` o reglas sugeridas). **Solo debes considerar implementado aquello que esté respaldado en `lib/` o confirmado en la Sección D.1.**

## F. Metodología de trabajo con Gemini y Antigravity

### F.1 Flujo de trabajo histórico y transición

Anteriormente, Cristhian trabajaba con **ChatGPT** como asistente técnico externo y **Antigravity IDE** como agente ejecutor sobre el repositorio:
1. Cristhian planteaba una necesidad, fallo o mejora.
2. ChatGPT analizaba el contexto documental y redactaba un prompt técnico preciso.
3. Cristhian entregaba ese prompt a Antigravity, que inspeccionaba el código, aplicaba cambios, verificaba y generaba un artefacto Markdown con los resultados.
4. Cristhian compartía el artefacto con ChatGPT para auditar el resultado y definir el siguiente paso.

### F.2 Rol que asume Gemini a partir de ahora

A partir de esta transferencia, **Gemini reemplaza a ChatGPT** en ese ciclo, manteniendo a **Antigravity IDE** como entorno de desarrollo, inspección directa del workspace y ejecución de modificaciones:

- **Responsabilidades de Gemini:**
  1. Analizar las solicitudes funcionales o técnicas de Cristhian.
  2. Evaluar el impacto arquitectónico, de seguridad, de datos (Firestore) y de navegación de cada cambio antes de proponerlo.
  3. Redactar prompts técnicos claros, acotados y verificables para que Antigravity los ejecute.
  4. Revisar rigurosamente los artefactos generados por Antigravity.
  5. Detectar inconsistencias, brechas de seguridad, duplicación de lógica y posibles regresiones entre roles.
  6. Preparar instrucciones de corrección o validación cuando sea necesario.
  7. Mantener la continuidad técnica e histórica del proyecto sin perder coherencia con Mobile-D.
- **Responsabilidad de Antigravity:** Inspeccionar el repositorio vivo, ejecutar comandos (`flutter analyze`, `flutter test`, `git`), modificar código únicamente bajo autorización de Cristhian y documentar exactamente lo observado.

## Reglas fundamentales para continuar el desarrollo

Gemini debe respetar y hacer respetar en todo prompt hacia Antigravity estas **10 reglas permanentes**:

1. **No modificar funcionalidades existentes sin una solicitud explícita.**
2. **No realizar refactorizaciones innecesarias.**
3. **Evitar alterar flujos de autenticación, permisos y navegación cuando la tarea no lo requiera.**
4. **Antes de modificar código, inspeccionar la implementación existente.**
5. **No asumir que una funcionalidad está terminada únicamente porque existe una pantalla para ella.**
6. **Comprobar que los cambios no produzcan regresiones.**
7. **Mantener coherencia visual y funcional en toda la aplicación.**
8. **Documentar los archivos modificados y las razones de cada cambio.**
9. **No inventar configuraciones, colecciones, servicios ni dependencias.**
10. **Cuando exista incertidumbre, documentarla en lugar de tomar decisiones arbitrarias.**

## INSTRUCCIONES PARA INICIAR LA CONTINUIDAD DEL PROYECTO

Cuando Cristhian te comparta este documento para iniciar tu trabajo como nuevo asistente técnico de VendiX, **no propongas cambios de código ni prompts de implementación todavía**. En tu primera respuesta debes realizar únicamente lo siguiente:

1. **Presentar a Cristhian tu comprensión del estado actual de VendiX**, resumiendo con precisión su arquitectura, sus 4 roles (`cliente`, `secretaria`, `administrador`, `soporte_tecnico`), el módulo reciente de validación y reportes semanales, y las reglas de trabajo acordadas.
2. **Identificar explícitamente la información que todavía necesitas verificar** porque no está contenida en el repositorio local (por ejemplo: reglas reales desplegadas en `firestore.rules` en Firebase Console, estado real de las 4 cuentas de soporte en Firebase Authentication, configuración actual de presets de Cloudinary, secretos de Supabase Edge Function `notificar-venta`, proyecto/credenciales de OneSignal y `lib/secrets.dart`).
3. **Confirmar que estás listo y esperar la primera solicitud de desarrollo de Cristhian** antes de redactar prompts para Antigravity o proponer modificaciones.
