# VENDIX — RESUMEN DE CAMBIOS REALIZADOS (2 DE DICIEMBRE DE 2026)

**Fecha de los cambios:** 2 de diciembre de 2026  
**Versión:** `1.4.0+4`  
**Propósito:** Explicar de forma clara y entendible todas las mejoras de modales, código QR, reportes PDF y estabilidad aplicadas en la jornada anterior.

## 1. Nuevo Modal para Seleccionar Productos en Ventas (Admin y Secretario)

### ¿Cómo era antes?
En la pantalla de registro rápido de ventas ([`quick_sales_screen.dart`](file:///c:/Users/crist/Desktop/VENDIX/flutter_application_1/lib/screens/secretary/quick_sales_screen.dart)), compartida tanto por el **Administrador** como por el **Secretario**, las prendas aparecían en una fila horizontal pequeñita (`height: 58`). Cuando había muchos productos, tocaba deslizar hacia los lados uno por uno y no había buscador de prendas.

### ¿Qué se cambió?
Se reemplazó esa fila horizontal por un flujo mucho más cómodo:
1. **Botón «Seleccionar productos»:** Abre un modal inferior moderno (`showModalBottomSheet`) implementado en [`product_selector_modal.dart`](file:///c:/Users/crist/Desktop/VENDIX/flutter_application_1/lib/widgets/sales/product_selector_modal.dart).
2. **Dentro del modal encuentras:**
   - **Buscador por nombre:** Puedes escribir parte del nombre de la prenda y filtrar al instante.
   - **Lista vertical cómoda:** Muestra imagen del producto (o un ícono elegante si no tiene foto), nombre completo, precio unitario, stock disponible y una casilla de selección (`Checkbox`).
   - **Selección múltiple sin perder nada:** Puedes marcar varios productos, hacer otra búsqueda, marcar más, desmarcar alguno y ver arriba el contador (`N selec.`).
   - **Confirmar o cancelar seguro:** Si cierras el modal sin confirmar, no se pierde lo que ya tenías elegido. Al pulsar **«Confirmar selección»**, regresas a la pantalla de ventas.
3. **Controles de cantidad en la pantalla principal:** Debajo del botón aparecen los productos elegidos para la clienta activa con botones **`-` / cantidad / `+`** y el **subtotal** de cada producto, manteniendo intacto el registro de ventas en Firebase y las notificaciones push.

## 2. Personalización Morada, Descarga y Compartición del Código QR

### ¿Cómo era antes?
El modal del QR del emprendimiento ([`store_qr_dialog.dart`](file:///c:/Users/crist/Desktop/VENDIX/flutter_application_1/lib/widgets/qr/store_qr_dialog.dart)) mostraba el QR casi negro (`#241B35`) y solo dejaba copiar el código de texto (`XXX-999`). No había botón para guardar ni compartir la imagen del QR.

### ¿Qué se cambió?
1. **Color morado corporativo en QuickChart ([`invitation_code_service.dart`](file:///c:/Users/crist/Desktop/VENDIX/flutter_application_1/lib/services/invitation_code_service.dart)):**
   - Se actualizó el parámetro `dark=5936A8` (morado profundo elegante de VendiX) sobre fondo blanco `#FFFFFF`, con `margin=4` y `ecLevel=H` para que cualquier cámara lo lea rápido y sin fallos aunque tenga el logo de VendiX en el centro.
2. **Imagen compuesta con el logotipo (`RepaintBoundary`):**
   - Como el logo de VendiX está dibujado encima del QR en Flutter, se envolvió únicamente la tarjeta blanca del QR + logo en un `RepaintBoundary`. Así, al descargar o compartir, se exporta una imagen PNG nítida (`pixelRatio: 3.0`) **con el logo incluido** y sin botones ni bordes del diálogo.
3. **Nuevas acciones en [`store_qr_dialog.dart`](file:///c:/Users/crist/Desktop/VENDIX/flutter_application_1/lib/widgets/qr/store_qr_dialog.dart):**
   - **Botón «Descargar»:** Guarda el archivo como `VendiX_QR_<NombreEmprendimiento>.png` en Descargas (o almacenamiento seguro de la app).
   - **Botón «Compartir»:** Abre el menú nativo del teléfono (`share_plus`) para enviarlo por WhatsApp, Telegram, correo o redes sociales.
   - **Toque directo sobre el QR:** Al tocar la imagen del QR también aparece un menú rápido con las opciones de descargar o compartir.

## 3. Nuevo Formato PDF y Modal Unificado de Reportes

### ¿Cómo era antes?
El modal de reportes ([`export_report_dialog.dart`](file:///c:/Users/crist/Desktop/VENDIX/flutter_application_1/lib/widgets/reports/export_report_dialog.dart)) solo ofrecía dos opciones de Excel: descargar `.xlsx` o exportarlo a Google Sheets vía Google Drive API v3. No existía exportación en PDF.

### ¿Qué se cambió?
1. **Nuevas librerías locales (`pubspec.yaml`):** Se agregaron `pdf: ^3.12.0` y `printing: ^5.14.3` para generar los PDFs directamente dentro del teléfono sin enviar datos financieros a servidores externos.
2. **Nuevo servicio de PDF profesional ([`pdf_report_service.dart`](file:///c:/Users/crist/Desktop/VENDIX/flutter_application_1/lib/services/reports/pdf_report_service.dart)):**
   - Genera un documento **A4** limpio con el sello de VendiX, nombre de la tienda, responsable, fecha/hora y numeración de páginas (`Página X de Y`).
   - Reutiliza los mismos datos y permisos ya existentes (`ReportDataService` y `ReportPermissionService`):
     - **Administrador:** Incluye resumen financiero completo (Total vendido, Total cobrado, Saldo pendiente), historial de ventas, pagos/abonos, clientes, jornadas Live, catálogo y **Ranking de responsables de ventas**.
     - **Secretario:** Incluye solo su resumen operativo y **únicamente sus cobros registrados**, sin mostrar el ranking ni datos restringidos.
   - Incluye paginación automática, repetición de encabezados en tablas largas y soporte para tildes, letra `ñ` y símbolo `$`.
3. **Modal unificado «Generar reporte» ([`export_report_dialog.dart`](file:///c:/Users/crist/Desktop/VENDIX/flutter_application_1/lib/widgets/reports/export_report_dialog.dart)):**
   - **Tarjetas de formato:** Permite elegir entre **Excel (.xlsx)** o **Documento PDF**.
   - **Destinos que cambian solos según el formato:**
     - Si eliges **Excel (.xlsx)**: *Guardar en el dispositivo* o *Exportar a Google Drive* (la integración con Google Drive API v3 quedó intacta).
     - Si eliges **Documento PDF**: *Guardar en el dispositivo* o *Compartir o imprimir documento* (también ofrece botón rápido de *Imprimir* en el aviso de confirmación).
   - **Botón principal único:** Cambia su texto automáticamente (*«Generar Excel»*, *«Exportar a Google Drive»*, *«Generar PDF»* o *«Generar y compartir PDF»*) y muestra indicador de carga bloqueando toques repetidos mientras se genera el archivo.

## 4. Correcciones de Compilación y Estabilidad

1. **Limpieza de caché de otra computadora (`C:\Users\Henry`):** Al intentar compilar en tu PC, Gradle fallaba buscando rutas de la computadora de Henry dentro de `build/` y `.dart_tool/`. Se ejecutó `flutter clean` y `flutter pub get` para regenerar todo con tus rutas locales.
2. **Import faltante en `SplashScreen` ([`splash_screen.dart`](file:///c:/Users/crist/Desktop/VENDIX/flutter_application_1/lib/screens/splash/splash_screen.dart)):** Se desactivó temporalmente la referencia a `support_dashboard_screen.dart` (archivo que no venía en esta copia del proyecto) para que la app pudiera compilar sin errores.
3. **Protección de contexto en modales:** Se corrigió la verificación `boundaryContext.mounted` tras operaciones asíncronas en `StoreQrDialog` para evitar errores o pantallas rojas.

## 5. Resultados de Pruebas y Compilación

- **Análisis estático (`flutter analyze --no-pub`):** `No issues found!` sobre los archivos modificados.
- **Pruebas (`flutter test`):** `All tests passed!` (`test/widget_test.dart`).
- **Compilación Android (`flutter build apk --debug`):** Exitosa (`√ Built build\app\outputs\flutter-apk\app-debug.apk`).
