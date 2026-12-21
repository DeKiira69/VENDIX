# MANUAL TÉCNICO (ANEXOS) — SISTEMA VENDIX (100 %)
**Institución:** Escuela Superior Politécnica de Chimborazo (ESPOCH) — Carrera de Tecnologías de la Información
**Asignatura:** Computación Móvil (Sexto Semestre)
**Metodología:** Mobile-D
**Versión documentada:** `v1.6.0+8` (evolución consolidada desde el avance del 50 % hasta el cierre `v1.5.x` / `v1.6.0` en repositorio local)
**Propósito:** Anexo técnico consolidado de respaldo directo para la redacción del **Capítulo 4 (Resultados)** del informe final.

## Tabla de Referencias Cruzadas hacia el Capítulo 4 (Resultados)
| Anexo y Subsección | Contenido Técnico Respaldado | Apartado Destino en Capítulo 4 (Resultados) |
| :--- | :--- | :--- |
| **Anexo A (A.1 – A.3)** | Cierre de fases Mobile-D (Producción, Estabilización, Pruebas), hitos de versiones y cumplimiento RF/RNF | 4.1 Resultados de la ejecución metodológica Mobile-D y cumplimiento de requisitos |
| **Anexo B (B.1 – B.3)** | Stack tecnológico real, 11 APIs/servicios externos, Firebase Functions y estructura modular `lib/` | 4.2 Resultados de la arquitectura técnica e integración de servicios y APIs |
| **Anexo C (C.1 – C.3)** | Diccionario de colecciones vigentes en Cloud Firestore, subcolecciones, `IdService` y aislamiento por `adminId` | 4.3 Resultados del modelo de datos, migración de colecciones y aislamiento multi-tienda |
| **Anexo D (D.1)** | Panel de Administrador (`soporte_tecnico`), validación documental, bloqueo/desbloqueo y seguimiento semanal | 4.4.1 Resultados del módulo de Administración, validación y supervisión comercial |
| **Anexo D (D.2 – D.3)** | Operación de Emprendedor y Secretario: cancelar espera, catálogo «Productos», ventas, desasociación y baja de secretarios | 4.4.2 Resultados de los módulos de Emprendedor y Secretario |
| **Anexo D (D.4)** | Operación de Cliente: multi-tienda, saldos aislados, privacidad ("ojito"), comprobantes doble flujo y chat unificado | 4.4.3 Resultados del módulo Cliente, Comprobantes de Pago y Chat en tiempo real |
| **Anexo D (D.5)** | Reportes comerciales (Excel, PDF, Google Drive), QR corporativo y reportes semanales a Administración | 4.4.4 Resultados del sistema de reportes, exportación y trazabilidad |
| **Anexo E (E.1 – E.3)** | Análisis estático (`flutter analyze`), matriz de pruebas funcionales ISO/IEC 25010 y compilación APK release | 4.5 Resultados de verificación técnica, calidad (ISO/IEC 25010) y despliegue |

## Anexo A. Actualización de la Metodología Mobile-D y Cumplimiento de Requisitos
*Referencia Capítulo 4: 4.1 Resultados de la ejecución metodológica Mobile-D y cumplimiento de requisitos.*

### A.1 Cierre de fases Mobile-D (del 50 % al 100 %)
*Referencia Capítulo 4: 4.1.1 Evolución de las 5 fases de Mobile-D hasta el cierre del proyecto.*
En el informe del 50 % (16 de noviembre de 2026) el proyecto se ubicaba en **Fase 3: Producción** con 3 roles iniciales y las 2 APIs base de Firebase. Al cierre del 100 % se completaron las 5 fases:
- **Fase 1 (Exploración) — Completada:** Levantamiento de problemática de ventas en vivo (TikTok/Facebook/Instagram Live), definición inicial de roles y prototipos en Figma.
- **Fase 2 (Inicialización) — Completada:** Entorno Flutter/Dart, proyecto Firebase (`vendix-53bd7`), pruebas en emulador MuMuPlayer vía ADB, dispositivo físico Android USB y scripts locales (`run_vendix.bat`, `python/generar_apk.py`).
- **Fase 3 (Producción) — Completada:** Incorporación del 4.º rol (**Administrador / Soporte Técnico**, `soporte_tecnico`), formulario de validación documental de emprendimientos, módulo de **Comprobantes de Pago** (doble flujo), **Desasociación de clientes**, **Finalización de vinculación de secretarios**, **Chat interno en tiempo real**, **Reportes Excel/PDF/Google Drive**, **Seguimiento semanal (7 días)**, **QR corporativo QuickChart** y **Notificaciones Push** (OneSignal + Supabase).
- **Fase 4 (Estabilización) — Completada:** Aislamiento estricto del catálogo por `adminId`, corrección definitiva de mezcla de saldos multi-tienda por `(clienteId + adminId)`, modo privacidad de importes ("ojito") en los inicios de Administrador/Emprendedor, Secretario y Cliente, bloqueo/desbloqueo de emprendimientos en tiempo real (`EmprendimientoBloqueadoGuard`), cancelación voluntaria de espera (`cancelarSolicitudEmprendimiento`), y renombrado de colecciones (`Administradores` a `emprendedores`, `prendas` a `productos`) y etiquetas de roles en UI.
- **Fase 5 (Prueba del Sistema) — Completada:** Análisis estático limpio (`flutter analyze --no-pub lib/` con `0` errores), pruebas unitarias de chat (`test/chat_model_service_test.dart`), validación funcional en dispositivos físicos Android (`RMX3760`, `Infinix X6855`), actualización de `firestore.rules` y generación del APK release `VENDIX_release.apk` (`v1.6.0+8`).

### A.2 Línea de versiones consolidadas
*Referencia Capítulo 4: 4.1.2 Hitos de liberación incremental.*
| Versión | Enfoque Principal Documentado en Artefactos |
| :--- | :--- |
| `v1.0.0` – `v1.3.1` | Roles iniciales, Auth/Google, Firestore multi-tienda, Cloudinary, Gemini AI, Mapbox, reportes XLSX + Google Drive API v3. |
| `v1.4.0` – `v1.4.2` | Código QR corporativo QuickChart + exportación PNG, reportes PDF A4 (`PdfReportService`), registro unificado y OneSignal + Supabase (`notificar-venta`). |
| `v1.5.0` | Comprobantes de pago (doble flujo), desasociación lógica de clientes, finalización de vinculación de secretarios y `PushNotificationService` (`notificar-evento`). |
| `v1.5.1` | Modo privacidad de importes ("ojito") en `admin_home_screen.dart` y `secretary/home_screen.dart`. |
| `v1.5.2` | Aislamiento estricto del catálogo por `adminId`, terminología «Productos» en UI/reportes y modo privacidad ("ojito") en `client_home_screen.dart`. |
| `v1.5.3` | Integración del módulo de Chat en tiempo real (`chats` / `mensajes`), burbuja unificada IA + Chat, `ChatNotificationRouter`, `firestore.rules` y `functions/`. |
| `v1.6.0` | Bloqueo/desbloqueo de cuentas de emprendedor, «Cancelar espera», aislamiento estricto de saldos multi-tienda `(clienteId + adminId)` y renombrado a `emprendedores`/`productos` y roles visibles. |

### A.3 Cumplimiento de Requisitos Funcionales (RF) y No Funcionales (RNF)
*Referencia Capítulo 4: 4.1.3 Matriz de cierre de requisitos del 50 % al 100 %.*
- **RF cumplidos:** Autenticación dual (correo y Google Sign-In con teléfono obligatorio), gestión multi-rol sin cerrar sesión, validación documental de emprendimientos con cédula frontal/reverso, catálogo aislado por emprendimiento, venta rápida con `ProductSelectorModal`, control de pagos y comprobantes doble flujo, desasociación con bloqueo de reingreso por código/QR, chat compartido tienda-cliente, geolocalización comercial, asistente IA contextual y reportes Excel/PDF/Drive/semanales.
- **RNF cumplidos:** Sincronización en tiempo real vía streams de Cloud Firestore, trazabilidad de IDs consecutivos (`IdService`), privacidad visual de montos ("ojito"), aislamiento multi-tenant por `adminId`, notificaciones no bloqueantes (`try/catch`), seguridad de llaves privadas fuera del cliente (Supabase Secrets) y estabilidad sin errores estáticos en Dart.

## Anexo B. Arquitectura Técnica, Stack Real y Organización Modular
*Referencia Capítulo 4: 4.2 Resultados de la arquitectura técnica e integración de servicios y APIs.*

### B.1 Stack tecnológico y APIs externas integradas
*Referencia Capítulo 4: 4.2.1 Ecosistema tecnológico y APIs verificadas en código.*
| Componente / API | Propósito Real en VendiX | Archivos Principales |
| :--- | :--- | :--- |
| **Flutter / Dart** | Framework móvil multiplataforma (`sdk >= 3.13.0`, Material 3 `AppTheme`) | `lib/main.dart`, `lib/theme/app_theme.dart`, `pubspec.yaml` |
| **Firebase Authentication** | Inicio de sesión/registro por correo-contraseña y federación OAuth | `lib/services/google_auth_service.dart`, `lib/services/support_service.dart` |
| **Cloud Firestore** | Base de datos NoSQL en tiempo real y contadores atómicos `_contadores` | `lib/services/client_service.dart`, `lib/services/id_service.dart`, `lib/data/prenda_service.dart` |
| **Google Sign-In / OAuth 2.0** | Acceso con cuenta Google y autorización de scopes para Drive | `lib/services/google_auth_service.dart`, `lib/services/reports/drive_authorization_service.dart` |
| **Cloudinary Upload API** | Almacenamiento CDN HTTPS de fotos de perfil (`vendix_perfiles`), cédulas (`vendix/cedulas/$uid`) y comprobantes (`vendix/comprobantes/$adminId/$clienteId`) | `lib/services/cloudinary_service.dart`, `lib/services/perfil_foto_service.dart`, `lib/services/comprobante_service.dart` |
| **Google Gemini API** | Asistente Vendix (`gemini-1.5-flash`) con inyección de contexto RAG desde Firestore y fallback local | `lib/services/gemini_service.dart`, `lib/screens/client/widgets/client_chatbot_sheet.dart` |
| **Mapbox SDK + Geocoding v6/v5** | Mapa interactivo (`mapbox_maps_flutter`) y búsqueda de direcciones en Ecuador (`country=EC`) | `lib/widgets/store_location_map.dart`, `lib/main.dart` |
| **OpenStreetMap Nominatim** | Respaldo automático de geocodificación inversa (`nominatim.openstreetmap.org/reverse`) | `lib/widgets/store_location_map.dart` |
| **QuickChart QR API** | Generación de PNG QR morado corporativo (`#5936A8`, `ecLevel=H`, `margin=4`) con logo central vía `RepaintBoundary` | `lib/services/invitation_code_service.dart`, `lib/widgets/qr/store_qr_dialog.dart` |
| **Google Drive API v3** | Subida de reportes `.xlsx` y conversión nativa a Google Sheets en el Drive del usuario | `lib/services/reports/google_drive_service.dart`, `lib/widgets/reports/export_report_dialog.dart` |
| **OneSignal + Supabase Edge Functions** | Push notifications seguras sin exponer `ONESIGNAL_REST_API_KEY`: `notificar-venta` (cálculo server-side e idempotencia) y `notificar-evento` (comprobantes, equipo y chat) | `lib/config/notification_config.dart`, `lib/services/onesignal_service.dart`, `lib/services/sale_notification_service.dart`, `lib/services/push_notification_service.dart` |
| **Firebase Cloud Functions** | Trigger `notificarNuevoMensajeChat` sobre `chats/{chatId}/mensajes/{mensajeId}` con limpieza de tokens FCM inválidos | `functions/index.js`, `functions/package.json` |

### B.2 Organización modular del proyecto (`lib/`, `functions/`, `test/`)
*Referencia Capítulo 4: 4.2.2 Estructura de capas y módulos del código fuente.*
- **`lib/config/`:** Configuración de endpoints y parámetros de notificación (`notification_config.dart`).
- **`lib/data/`:** Acceso al catálogo de productos (`prenda_service.dart`).
- **`lib/models/`:** Modelos tipados (`administrador_model.dart`, `prenda_model.dart`, `chat_model.dart`, `reports/report_models.dart`).
- **`lib/screens/auth/` y `splash/`:** Enrutamiento inicial y autenticación (`splash_screen.dart`, `login_screen.dart`, `register_admin_screen.dart`, `register_client_screen.dart`, `register_entrepreneur_screen.dart`).
- **`lib/screens/support/`:** Panel de Administrador (`support_dashboard_screen.dart`, `support_request_detail_screen.dart`, `support_tracking_detail_screen.dart`).
- **`lib/screens/admin/`:** Panel de Emprendedor (`admin_home_screen.dart`, `admin_more_screen.dart`, `admin_profile_screen.dart`, `revisar_comprobantes_screen.dart`).
- **`lib/screens/secretary/`:** Operación comercial (`secretary_shell.dart`, `home_screen.dart`, `quick_sales_screen.dart`, `clients_screen.dart`, `clothing_prices_screen.dart`, `payments_screen.dart`, `jornadas_screen.dart`, `statistics_screen.dart`, `more_screen.dart`).
- **`lib/screens/client/`:** Experiencia del comprador (`client_welcome_hub_screen.dart`, `client_shell.dart`, `client_home_screen.dart`, `client_purchases_screen.dart`, `client_balance_screen.dart`, `client_profile_screen.dart`, `mis_comprobantes_screen.dart`, `enter_code_screen.dart`, `solicitud_empleo_screen.dart`, `create_entrepreneur_request_screen.dart`, `entrepreneur_status_screen.dart`, `widgets/client_chatbot_sheet.dart`, `widgets/client_store_chat_panel.dart`).
- **`lib/screens/chat/`:** Bandeja y sala de chat para Emprendedor y Secretario (`store_chats_list_screen.dart`, `store_chat_detail_screen.dart`).
- **`lib/services/`:** Servicios de dominio (`client_service.dart`, `support_service.dart`, `comprobante_service.dart`, `chat_service.dart`, `chat_notification_router.dart`, `weekly_report_service.dart`, `id_service.dart`, `cloudinary_service.dart`, `gemini_service.dart`, `onesignal_service.dart`, `sale_notification_service.dart`, `push_notification_service.dart`, `invitation_code_service.dart`, `reports/*`).
- **`lib/widgets/`:** Componentes reutilizables (`emprendimiento_bloqueado_view.dart`, `store_location_map.dart`, `sales/product_selector_modal.dart`, `comprobantes/adjuntar_comprobante_sheet.dart`, `qr/store_qr_dialog.dart`, `reports/export_report_dialog.dart`, `reports/send_weekly_report_dialog.dart`).
- **`firestore.rules` y `functions/`:** Reglas de seguridad Firestore vigentes y Cloud Functions Node.js (`functions/index.js`).

## Anexo C. Diccionario de Datos y Modelo en Cloud Firestore
*Referencia Capítulo 4: 4.3 Resultados del modelo de datos, migración de colecciones y aislamiento multi-tienda.*

### C.1 Colecciones principales y subcolecciones vigentes
*Referencia Capítulo 4: 4.3.1 Estructura de colecciones actualizadas y retrocompatibilidad.*
| Colección / Subcolección | Formato de ID | Campos Clave | Aislamiento / Relación |
| :--- | :--- | :--- | :--- |
| **`usuarios`** | `uid` (Firebase Auth) | `uid`, `nombre`, `apellido`, `correo`, `telefono`, `direccion`, `rol`, `adminId`, `clienteDocId`, `estado_validacion`, `activo`, `fotoUrl` | Entidad central de identidad |
| `usuarios/{uid}/mis_tiendas` | `adminId` | `adminId`, `clienteDocId`, `nombreEmprendimiento`, `adminNombre`, `codigoLive`, `activo`, `estadoAsociacion`, `motivoDesasociacion` | Relación multi-tienda del cliente |
| `usuarios/{uid}/mis_empleos` | `adminId` | `adminId`, `nombreEmprendimiento`, `estado`, `aprobado`, `estado_solicitud` | Relación multi-empleo del secretario |
| `usuarios/{uid}/notificaciones` | `autoId` | `tipo`, `estado`, `adminId`, `titulo`, `mensaje`, `motivo`, `leida`, `creadoEn` | Bandeja interna no bloqueante |
| `usuarios/{uid}/dispositivos` y `fcmTokens` | `token` | `token`, metadatos de dispositivo | Exclusivo `request.auth.uid == uid` |
| **`emprendedores`** *(antes `Administradores`)* | `AdminNNN_Nombre` | `id`, `uid`, `nombreEmprendimiento`, `cedula`, `giroNegocio`, `descripcionNegocio`, `cedulaFrontalUrl`, `cedulaReversoUrl`, `estado_validacion`, `activo`, `aprobado`, `motivo_rechazo`, `motivo_bloqueo`, `motivo_cancelacion`, `ultimo_reporte_enviado`, `latitudTienda`, `longitudTienda` | Titular de tienda (`adminId`); reglas conservan retrocompatibilidad con `Administradores` |
| `emprendedores/{adminId}/reportes_semanales` | `autoId` | `fecha_inicio`, `fecha_fin`, `total_vendido`, `total_cobrado`, `total_pendiente`, `cantidad_ventas`, `prendas_vendidas`, `revisado`, `revisado_por`, `enviado_en` | Historial de seguimiento cada 7 días |
| **`productos`** *(antes `prendas`)* | `PrendNNN_Nombre` | `id`, `codigo`, `adminId`, `nombre`, `precio`, `activa`, `stock`, `fecha_creacion` | Aislado estrictamente por `adminId`; reglas conservan retrocompatibilidad con `prendas` |
| **`secretarios`** | `${uid}_${adminId}` o `SecreNNN` | `uid`, `adminId`, `nombre`, `correo`, `codigoLive`, `estado`, `aprobado`, `estado_solicitud`, `motivo_baja`, `fecha_baja` | Vinculado a `emprendedores/{adminId}` |
| **`clientes`** | `cliNNN_Nombre` | `id`, `uid`, `adminId`, `adminIds`, `nombre`, `telefono`, `saldoPendiente`, `totalCompras`, `totalPagado`, `activo`, `estadoAsociacion`, `motivoDesasociacion` | Una ficha independiente por cada `(uid, adminId)` |
| **`compras`** | `VentNNN` | `id`, `adminId`, `clienteId`, `prendaId`, `prendaNombre`, `precioUnitario`, `cantidad`, `subtotal`, `jornadaId`, `fecha` | Filtrado por `clienteId` y `adminId` |
| **`pagos`** | `PagoNNN` | `id`, `adminId`, `clienteId`, `monto`, `formaPago`, `recibidoPorId`, `tieneComprobante`, `comprobanteId`, `comprobanteUrl`, `comprobanteConfirmado`, `fecha` | Filtrado por `clienteId` y `adminId` (y `recibidoPorId` para Secretario) |
| **`comprobantes_pago`** | `COMP-NNN` | `id`, `adminId`, `clienteId`, `clienteUid`, `pagoId`, `monto`, `metodoPago`, `observacion`, `comprobanteUrl`, `estado` (`pendiente`/`confirmado`/`rechazado`), `motivoRechazo`, `revisadoPorUid`, `revisadoPorRol` | Imagen única en Cloudinary referenciable desde Chat sin duplicación |
| **`chats`** y `chats/{chatId}/mensajes` | `${adminId}_${clienteUid}` | `clienteUid`, `adminId`, `administradorUid`, `participantes`, `ultimoMensaje`, `noLeidosPor`; subcolección: `emisorId`, `emisorNombre`, `emisorRol`, `contenido`, `tipo`, `fecha`, `leidoPor` | Sala única compartida por tienda y clienta; validada en `firestore.rules` |
| **`soporte_tecnico`** | `uid` | `uid`, `nombre`, `correo`, `rol` (`soporte_tecnico`), `activo`, `ultimoAcceso` | Colección protegida del 4.º rol |
| **`validaciones_emprendimientos`** y `historial` | `adminId` / `autoId` | `adminId`, `emprendedorUid`, `estado_validacion`, `validacion_politicas`, `validacion_legal`, `revisado_por`, `revisado_por_uid`, `revisado_por_nombre`, `accion` | Auditoría de decisiones de validación y bloqueo |
| **`_contadores`**, **`jornadas`**, **`ventas_finalizadas`**, **`fotos_perfil`** | `entidad`, `JornNNN`, `loteId`, `uid` | Secuencias atómicas (`IdService`), sesiones en vivo, eventos de notificación de lote y URLs de avatar | Soporte operativo transversal |

### C.2 Reglas de aislamiento estricto por `adminId` y `(clienteId + adminId)`
*Referencia Capítulo 4: 4.3.2 Garantía de aislamiento multi-tenant de catálogo y saldos.*
- **Aislamiento de catálogo (`productos`):** `PrendaService.getPrendasStream`, `agregarPrenda` y `actualizarPrenda` exigen `ClientService.activeAdminId` no vacío (lanzando `ArgumentError` si falta); todas las consultas (`clothing_prices_screen.dart`, `quick_sales_screen.dart`, `clients_screen.dart`, `report_data_service.dart`, `gemini_service.dart`) filtran estrictamente con `.where('adminId', isEqualTo: adminIdActivo)`.
- **Aislamiento de saldos multi-tienda:** `ClientService.vincularUsuarioActualATienda` valida `fichaPerteneceATiendaActual` para crear o seleccionar una ficha `clientes/{cliNNN}` exclusiva por emprendimiento y registrar `clienteDocId` en `mis_tiendas/{adminId}`. `ClientService.clienteActual()` usa `usuarios/{uid}.snapshots().asyncExpand(...)` para emitir la ficha de la tienda activa, y `ClientService.compras(clienteId, adminId: ...)` / `pagos(clienteId, adminId: ...)` filtran estrictamente por `adminId`.

## Anexo D. Módulos Implementados y Manual de Operación por Rol
*Referencia Capítulo 4: 4.4 Resultados funcionales por rol y módulos transversales.*

### D.1 Rol Administrador (antes Superadministrador / Soporte Técnico, rol interno `soporte_tecnico`)
*Referencia Capítulo 4: 4.4.1 Resultados del módulo de Administración, validación y supervisión comercial.*
- **Acceso y cuentas autorizadas (`SupportService.cuentasSoporteAutorizadas`):** Lista cerrada de 4 cuentas (`susan@vendix.com`, `henry@vendix.com`, `cristian@vendix.com`, `ximena@vendix.com`) con nombres visibles `Nombre · Administrador`, doble validación (`rol == 'soporte_tecnico'` + lista cerrada) y enrutamiento directo a `SupportDashboardScreen`.
- **Sección 1 — Solicitudes (`SupportRequestDetailScreen`):** Bandeja con 5 filtros en tiempo real (`Pendientes`, `Corregir`, `Aprobados`, `Bloqueados`, `Rechazados`), excluyendo `'cancelado'`. Permite revisar datos del emprendedor, copiar cédula, ampliar fotos frontal/reverso con `InteractiveViewer` (`0.8x`–`5.0x`), completar checklist obligatorio (`validacion_politicas` y `validacion_legal`) y ejecutar: **Aprobar**, **Solicitar actualización (Corrección)** o **Rechazar** con chips de motivos rápidos.
- **Bloqueo y desbloqueo de cuentas:** En cuentas aprobadas muestra el botón rojo **«Bloquear cuenta»** (con `AlertDialog`, motivo opcional y chips rápidos), pasando el emprendimiento a `estado_validacion: 'bloqueado'`, `activo: false`, registrando auditoría en `validaciones_emprendimientos/historial` y notificando interna y vía push. En cuentas bloqueadas muestra el motivo y el botón verde **«Desbloquear cuenta»**. El guardia `EmprendimientoBloqueadoGuard` (`lib/widgets/emprendimiento_bloqueado_view.dart`) bloquea en tiempo real `AdminHomeScreen`, `SecretaryShell` y `_entrarComoSecretario` ofreciendo retorno seguro a la vista Cliente.
- **Sección 2 — Seguimiento semanal (`SupportTrackingDetailScreen`):** Monitoreo del ciclo de **7 días** (`WeeklyReportService.calcularEstadoSemanal`) con filtros `Todos`, `Atrasados`, `Por vencer` y `Al día`, botón **Enviar recordatorio**, vista previa de reportes semanales, exportación **Excel (`.xlsx`)** y marca **Revisado**.

### D.2 Rol Emprendedor (antes Administrador de tienda, `rol: 'administrador'`)
*Referencia Capítulo 4: 4.4.2 Resultados de los módulos de Emprendedor y Secretario.*
- **Registro documental y «Cancelar espera»:** Desde `CreateEntrepreneurRequestScreen` envía nombre del negocio, cédula de 10 dígitos, giro comercial (6 categorías), descripción y fotos frontal/reverso de cédula a Cloudinary. Mientras el estado sea `'pendiente'` o `'requiere_actualizacion'`, en `EntrepreneurStatusScreen` y `ClientWelcomeHubScreen` dispone del botón **«Cancelar espera»** (`SupportService.cancelarSolicitudEmprendimiento`), pasando a `'cancelado'` y conservando su rol Cliente para postularse nuevamente cuando desee.
- **Operación comercial (`AdminHomeScreen`, `AdminMoreScreen`, `AdminProfileScreen`):** Dashboard con KPIs en tiempo real y modo privacidad ("ojito" `_mostrarImportes`), catálogo de **Productos** aislado por `adminId`, ventas rápidas con `ProductSelectorModal`, generación y descarga/compartición de **QR corporativo** (`StoreQrDialog`), ubicación física en **Mapbox + Nominatim**, gestión de **Comprobantes de pago** (`RevisarComprobantesScreen`), **Desasociación de clientes** con motivo obligatorio y preservación histórica, **Chat con clientas** (`StoreChatsListScreen`) y **Finalización de vinculación** de secretarios activos (`_finalizarVinculacionSecretario`), que revierte al ex-secretario a rol `cliente` si no posee otros empleos activos.

### D.3 Rol Secretario (`rol: 'secretario'`)
*Referencia Capítulo 4: 4.4.2 Resultados de los módulos de Emprendedor y Secretario.*
- **Postulación y operación (`SolicitudEmpleoScreen`, `SecretaryShell`, `HomeScreen`):** Se postula a tiendas registradas (notificando por push al Emprendedor), opera con su código Live asignado, modo privacidad ("ojito"), ventas rápidas (`QuickSalesScreen`), cobros (`PaymentsScreen`, disparando aviso Flujo A de comprobante), gestión y desasociación de clientes (`ClientsScreen`), revisión de comprobantes (`RevisarComprobantesScreen`), chat compartido con el equipo (`StoreChatsListScreen`) y reportes acotados exclusivamente a sus propios cobros (`recibidoPorId == currentUid`).

### D.4 Rol Cliente (`rol: 'cliente'`)
*Referencia Capítulo 4: 4.4.3 Resultados del módulo Cliente, Comprobantes de Pago y Chat en tiempo real.*
- **Hub multi-tienda (`ClientWelcomeHubScreen`):** Muestra las tiendas activas vinculadas con su saldo exclusivo (`_SaldoTiendaBadge`), excluyendo tiendas donde fue desasociado (`ClientService.clienteEstaActivo`). Al ingresar un código o escanear QR (`EnterCodeScreen`), `verificarBloqueoDesasociacion` impide el reingreso si fue restringido por el negocio.
- **Estado de cuenta y privacidad (`ClientHomeScreen`, `ClientBalanceScreen`, `ClientPurchasesScreen`):** Muestra saldo pendiente, total comprado y abonado de la tienda activa con modo privacidad ("ojito" en `ClientHomeScreen`) y geolocalización de la tienda en Mapbox.
- **Módulo de Comprobantes de Pago (`MisComprobantesScreen`, `AdjuntarComprobanteSheet`, `ComprobanteService`):**
  - **Flujo A (pago ya registrado):** El cliente adjunta foto vinculada al `pagoId` (`PagoNNN`) sin duplicar el abono ni descontar doble.
  - **Flujo B (pago informado por cliente):** El cliente sube el comprobante (`comprobantes_pago/{COMP-NNN}`, estado `'pendiente'`) sin alterar el saldo hasta que el Emprendedor o Secretario revise la imagen con zoom y ejecute **Confirmar y registrar pago**, **Vincular a un pago existente** o **Rechazar comprobante** (motivo obligatorio).
- **Burbuja unificada de atención (`ClientChatbotSheet` + `ClientStoreChatPanel`):** Permite alternar entre **Asistente Vendix (Gemini AI)** y **Chat** directo en tiempo real con el emprendimiento (con badge de no leídos y enrutamiento por push vía `ChatNotificationRouter`).

### D.5 Sistema de Reportes Comerciales y de Supervisión
*Referencia Capítulo 4: 4.4.4 Resultados del sistema de reportes, exportación y trazabilidad.*
- **Núcleo compartido:** `ReportPermissionService.validarPermiso` y `ReportDataService.recopilarDatos` garantizan aislamiento por `adminId` y alcance por rol (Emprendedor: cobros globales y ranking; Secretario: cobros propios sin ranking; clientes desasociados incluidos con `incluirDesasociados: true` para integridad contable).
- **Exportación comercial (`ExportReportDialog`):** Modal unificado para **Excel (`.xlsx`)** vía `ExcelReportService` (hojas *Resumen*, *Ventas*, *Cobros*, *Clientes*, *Inventario Productos*, *Jornadas*, *Ranking*), **PDF A4** vía `PdfReportService` (guardar, compartir o imprimir) y **Google Drive / Sheets** vía `GoogleDriveService`.
- **Reporte semanal a Administración (`WeeklyReportService`, `SendWeeklyReportDialog`):** Reutiliza `ReportDataService` para resumir el periodo de 7 días, persiste en `emprendedores/{adminId}/reportes_semanales` y actualiza `ultimo_reporte_enviado` para seguimiento en `SupportTrackingDetailScreen`.

## Anexo E. Verificación Técnica, Calidad (ISO/IEC 25010) y Empaquetado Release
*Referencia Capítulo 4: 4.5 Resultados de verificación técnica, calidad (ISO/IEC 25010) y despliegue.*

### E.1 Análisis estático y pruebas automatizadas
*Referencia Capítulo 4: 4.5.1 Evidencia de análisis estático y pruebas unitarias.*
| Verificación | Comando / Archivo | Resultado Verificado |
| :--- | :--- | :--- |
| Análisis estático `v1.5.0` (Comprobantes) | `flutter analyze --no-pub lib/` | `No issues found! (ran in 85.6s)`, exit code `0` |
| Análisis estático `v1.5.0` (Desasociación y Secretarios) | `flutter analyze --no-pub lib/` | `No issues found! (ran in 9.7s)`, exit code `0` |
| Análisis estático `v1.5.2` (Aislamiento y Productos) | `flutter analyze --no-pub lib/` | `No issues found! (ran in 8.6s)`, exit code `0` |
| Análisis estático `v1.5.3` (Chat en tiempo real) | `flutter analyze --no-pub lib/` | `No issues found! (ran in 37.1s)`, exit code `0` |
| Análisis estático `v1.6.0` (Bloqueo, Cancelación, Saldos, Colecciones) | `flutter analyze --no-pub lib/` | `No issues found! (ran in 9.8s)`, exit code `0` |
| Pruebas unitarias de Chat | `test/chat_model_service_test.dart` | Validación de `ChatConversacion`, `ChatMensaje` y `ChatService.generarChatId` |

### E.2 Matriz ampliada de validación funcional (ISO/IEC 25010 — Adecuación funcional y Seguridad)
*Referencia Capítulo 4: 4.5.2 Matriz de pruebas funcionales del sistema completo (continuidad P-01 a P-11 del 50 %).*
| ID | Caso de Prueba | Característica ISO/IEC 25010 | Resultado Obtenido | Estado |
| :--- | :--- | :--- | :--- | :--- |
| **P-01 a P-11** | Auth correo/Google, roles, Cloudinary, Gemini AI, Mapbox y persistencia (informe 50 %) | Adecuación funcional / Fiabilidad | Todos los casos validados con evidencias `EVI-AUTH-01`, `EVI-MEDIA-01`, `EVI-AI-01`, `EVI-MAP-01` | **Realizado** |
| **P-12** | Registro documental de Emprendedor en `emprendedores` con cédula frontal/reverso | Adecuación funcional / Seguridad | Solicitud enviada tras publicar `firestore.rules` actualizada (`emprendedores`, `productos`) | **Realizado** |
| **P-13** | Validación por Administrador (`soporte_tecnico`) con checklist obligatorio | Seguridad / Integridad | Aprobación, corrección o rechazo persistidos con auditoría en `validaciones_emprendimientos` | **Realizado** |
| **P-14** | Bloqueo y desbloqueo de cuenta de Emprendedor | Seguridad / Control de acceso | `EmprendimientoBloqueadoGuard` impide operar a emprendedor y secretarios y permite volver a Cliente | **Realizado** |
| **P-15** | Cancelar espera de solicitud (`pendiente` / `requiere_actualizacion`) | Usabilidad / Adecuación funcional | Estado pasa a `'cancelado'`, usuario conserva rol Cliente y sale de bandeja pendiente | **Realizado** |
| **P-16** | Comprobantes de pago (Flujo A y Flujo B) | Adecuación funcional / Integridad | Respaldo único en Cloudinary; Flujo B no descuenta saldo hasta confirmación del negocio | **Realizado** |
| **P-17** | Desasociación lógica de cliente y bloqueo de reingreso QR/código | Seguridad / Integridad | Historial contable conservado; reingreso bloqueado en `EnterCodeScreen` con motivo | **Realizado** |
| **P-18** | Finalización de vinculación de secretario activo | Seguridad / Adecuación funcional | Pierde acceso operativo, conserva historial y revierte a rol Cliente sin empleos activos | **Realizado** |
| **P-19** | Aislamiento de saldos de un mismo Cliente en 2+ emprendimientos | Integridad / Aislamiento | Ficha `clientes` independiente por `(uid, adminId)` y compras/pagos filtrados por tienda | **Realizado** |
| **P-20** | Aislamiento de catálogo `productos` por `adminId` | Integridad / Aislamiento | Cero mezcla de productos entre tiendas en catálogo, ventas rápidas, reportes y Gemini | **Realizado** |
| **P-21** | Chat interno en tiempo real y burbuja unificada IA + Chat | Adecuación funcional / Usabilidad | Conversación única `chats/{adminId}_{clienteUid}` con badges y diferenciación de roles | **Realizado** |
| **P-22** | Exportación de reportes Excel, PDF, Google Drive y QR corporativo PNG | Adecuación funcional / Portabilidad | Generación local A4/XLSX, subida Drive v3 y captura PNG con logo vía `RepaintBoundary` | **Realizado** |

### E.3 Empaquetado Release, Distribución y Notas Operativas
*Referencia Capítulo 4: 4.5.3 Resultados de compilación del binario release y consideraciones de despliegue.*
- **Compilación Release (`flutter build apk --release`):**
  - `v1.5.0+5`: `VENDIX_release.apk` (`153.27 MB` / `160,712,036 bytes`).
  - `v1.5.2+6`: `VENDIX_release.apk` (`153.28 MB` / `160,728,416 bytes`).
  - `v1.5.3+7`: `VENDIX_release.apk` (`153.67 MB` / `161,138,856 bytes`).
  - `v1.6.0+8`: `VENDIX_release.apk` (`153.86 MB` / `161,335,796 bytes`, compilado en `295.4 s`, tree-shaking de íconos Material del `98.4 %`).
- **Instalación verificada en hardware físico:** Validación de arranque en Android (`RMX3760` e `Infinix X6855`) con motor Impeller Vulkan e inicialización correcta de OneSignal.
- **Requisitos operativos en la nube:**
  - `firestore.rules` publicadas en Firebase (`vendix-53bd7`) incluyendo `emprendedores`, `productos` y retrocompatibilidad con `Administradores` y `prendas`.
  - Edge Function `notificar-venta` operativa en Supabase; Edge Function genérica `notificar-evento` lista del lado cliente en `PushNotificationService` (no bloqueante mientras se despliega con `--no-verify-jwt` en Supabase).
