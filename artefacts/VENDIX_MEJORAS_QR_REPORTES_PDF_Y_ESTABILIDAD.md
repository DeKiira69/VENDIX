# VENDIX — PERSONALIZACIÓN Y EXPORTACIÓN DE CÓDIGOS QR, REPORTES PDF Y ESTABILIDAD

**Fecha:** 2 de diciembre de 2026  
**Versión del proyecto analizada:** `1.4.0+4` (`pubspec.yaml`, rama `main` + modificaciones locales verificadas)  
**Ubicación oficial:** `artefacts/VENDIX_MEJORAS_QR_REPORTES_PDF_Y_ESTABILIDAD.md`

## 1. Contexto General y Estado Inicial de Compilación

VendiX contaba previamente con generación de códigos QR vía QuickChart API, escaneo mediante `mobile_scanner`, reportes comerciales en `.xlsx` (`ExcelReportService`) y exportación a Google Sheets mediante Google Drive API v3 (`GoogleDriveService`). Además, se había mejorado el selector de productos del registro de ventas (`ProductSelectorModal` en `QuickSalesScreen`).

**Estado inicial de compilación antes de esta intervención:**
- Tras ejecutar `flutter clean` y `flutter pub get` (para limpiar cachés residuales de otra máquina) y desactivar temporalmente en `SplashScreen` la referencia a un archivo faltante (`support_dashboard_screen.dart`), el análisis estático sobre `lib/` reportó **`No issues found!`** (`0` errores y `0` advertencias).

## 2. Inventario de Modificaciones Realizadas

| Componente | Archivo | Tipo | Descripción |
|---|---|---|---|
| URL QuickChart QR | `lib/services/invitation_code_service.dart` | Modificado | Color corporativo morado profundo (`dark=5936A8`) y zona de silencio ampliada (`margin=4`) |
| Modal QR + Exportación PNG | `lib/widgets/qr/store_qr_dialog.dart` | Modificado | Captura `RepaintBoundary` (`pixelRatio: 3.0`), menú contextual al pulsar el QR, botones Descargar y Compartir |
| Dependencias PDF | `pubspec.yaml`, `pubspec.lock` | Modificado | Incorporación de `pdf: ^3.12.0` y `printing: ^5.14.3` |
| Generador PDF | `lib/services/reports/pdf_report_service.dart` | **Creado** | Generación local A4 paginada, encabezado, KPIs, tablas por sección, guardado, compartición e impresión |
| Modal Unificado Reportes | `lib/widgets/reports/export_report_dialog.dart` | Modificado | Interfaz unificada «Generar reporte» con tarjetas Excel/PDF, destinos dinámicos y botón único |

## 3. Personalización Visual y Exportación del Código QR

### 3.1. Diseño anterior vs. Nueva personalización
- **Antes:** `InvitationCodeService.construirUrlQrQuickChart` enviaba `dark=241B35` (casi negro) y `margin=2`. `StoreQrDialog` únicamente mostraba el QR con el logo superpuesto y permitía copiar el código alfanumérico.
- **Ahora:**
  - **Color corporativo seleccionado:** `#5936A8` (morado profundo) sobre fondo `#FFFFFF` (blanco sólido). En `AppTheme`, el morado principal es `#6C4AB6`; se seleccionó `#5936A8` por ofrecer mayor contraste óptico frente al blanco manteniendo total armonía con el logotipo y el tema de VendiX.
  - **Parámetros actualizados de QuickChart API:**
    ```http
    GET https://quickchart.io/qr?text=CODIGO&size=500&ecLevel=H&margin=4&dark=5936A8&light=FFFFFF&format=png
    ```
  - **Preservación de escaneo:** Se mantiene `ecLevel=H` (~30% tolerancia a oclusión), `margin=4` (zona de silencio ampliada), fondo blanco sólido sin transparencias ni degradados, y `VendixLogo(size: 38)` centrado dentro de un contenedor blanco redondeado. El contenido codificado (`codigo` `XXX-999`) y la lógica de `InvitationCodeService` no fueron alterados.

### 3.2. Composición de la imagen final con el logotipo (`RepaintBoundary`)
Dado que `VendixLogo` es un widget `CustomPainter` superpuesto en Flutter sobre el PNG de QuickChart, descargar la URL directamente omitiría el logotipo. Por ello, `StoreQrDialog` envuelve exclusivamente la tarjeta blanca del QR + logotipo en un `RepaintBoundary(key: _qrBoundaryKey)`:
1. `frameBuilder` en `Image.network` confirma cuando la imagen está renderizada (`_qrImagenCargada = true`).
2. `_capturarQrPngBytes()` espera `WidgetsBinding.instance.endOfFrame`, valida `boundaryContext.mounted`, captura a `pixelRatio: 3.0` y codifica a `ui.ImageByteFormat.png` (excluyendo botones, cierre, marcas de agua externas y código copiable).

### 3.3. Descarga y compartición del QR
- **Descarga (`_descargarQr`):** Sanitiza el nombre del emprendimiento generando `VendiX_QR_<NombreSanitizado>.png`. En Android intenta guardar en `/storage/emulated/0/Download` y, ante restricciones de Scoped Storage, realiza fallback transparente a `getApplicationDocumentsDirectory()`, sin solicitar permisos invasivos.
- **Compartición (`_compartirQr`):** Escribe el PNG en `getTemporaryDirectory()` y abre el selector nativo mediante `SharePlus.instance.share(ShareParams(files: [XFile(file.path, mimeType: 'image/png')], ...))`.
- **Interacción:** Se agregaron dos botones compactos inferiores (**Descargar** y **Compartir**) y un menú contextual inferior al tocar directamente sobre la imagen del QR. Se protege contra pulsaciones repetidas (`_exportando`), fallos de red y cierre anticipado del modal (`mounted`).

## 4. Arquitectura de Reportes y Soporte PDF

### 4.1. Arquitectura anterior vs. Nueva arquitectura
- **Antes:** `ExportReportDialog` ofrecía dos tarjetas de acción directa para Excel (Descarga local o Google Sheets vía Drive API v3).
- **Ahora:** Se mantiene intacta la capa de permisos (`ReportPermissionService`), recuperación de datos (`ReportDataService`), generación Excel (`ExcelReportService`) y exportación Drive (`DriveAuthorizationService`, `GoogleDriveService`), y se añade `PdfReportService` compartiendo exactamente el mismo modelo `ReportData`.

```mermaid
flowchart TD
    A[AdminMoreScreen / MoreScreen] -->|ExportReportDialog.mostrar| B[ReportPermissionService.validarPermiso]
    B --> C[Modal Unificado: Generar reporte]
    C -->|Formato: Excel .xlsx| D{Destino Excel}
    C -->|Formato: Documento PDF| E{Destino PDF}
    D -->|Guardar en dispositivo| F[ExcelReportService]
    D -->|Exportar a Google Drive| G[DriveAuthorizationService + GoogleDriveService]
    E -->|Guardar en dispositivo| H[PdfReportService.guardarEnDispositivo]
    E -->|Compartir o imprimir| I[PdfReportService.guardarYCompartir / imprimirDocumento]
    F --> J[ReportDataService.recopilarDatos]
    G --> J
    H --> J
    I --> J
```

### 4.2. Dependencias incorporadas y justificación
- `pdf: ^3.12.0`: Construcción local de documentos PDF A4 multipágina con tablas, estilos y paginación automática sin enviar datos financieros a servidores externos.
- `printing: ^5.14.3`: Soporte de fuentes `PdfGoogleFonts` (con fallback offline automático a `pw.Font.helvetica`) e impresión nativa del sistema (`Printing.layoutPdf`).

### 4.3. Modal unificado de reportes (`ExportReportDialog`)
- **Encabezado:** Título **«Generar reporte»**, subtítulo **«Selecciona el formato de exportación»** y botón de cierre (`Icons.close_rounded`).
- **Tarjetas seleccionables (exclusivas):**
  1. **Excel (.xlsx)** — ícono verde `Icons.table_chart_rounded`, descripción *«Tablas editables y filtros»*.
  2. **Documento PDF** — ícono rojo `Icons.picture_as_pdf_rounded`, descripción *«Informe listo para compartir o imprimir»*.
- **Destinos dinámicos:**
  - Con Excel: *Guardar en el dispositivo* / *Exportar a Google Drive*.
  - Con PDF: *Guardar en el dispositivo* / *Compartir o imprimir documento*.
  - Al cambiar de formato, `_seleccionarFormato` restablece `_destino` a `guardarDispositivo` para impedir combinaciones inválidas.
- **Botón principal único (color `AppTheme.violet`):** Cambia dinámicamente entre *«Generar Excel»*, *«Exportar a Google Drive»*, *«Generar PDF»* y *«Generar y compartir PDF»*. Incluye nota discreta *«Incluye el historial completo»* sin filtros de fecha.
- **Protección de ejecución:** `PopScope(canPop: !_procesando)` e indicador de carga durante la operación.

### 4.4. Estructura del PDF y diferenciación por rol (`PdfReportService`)
- **Formato:** A4, fondo blanco, encabezado superior en páginas >= 2, pie de página con fecha y numeración `Página X de Y`.
- **Encabezado inicial:** Badge vectorial `VX`, título según rol, nombre del emprendimiento, responsable, rol y fecha.
- **Resumen y secciones (paginadas automáticamente con `pw.MultiPage` y `pw.TableHelper.fromTextArray`):**
  - **Administrador:** KPIs completos (Total vendido facturado, Total cobrado recaudado, Saldo pendiente, Ventas, Prendas, Clientes), Historial de ventas, Registro de pagos y abonos, Clientes y saldos pendientes, Jornadas Live, Catálogo de productos y **Ranking de responsables de ventas** (exclusivo).
  - **Secretario:** KPIs operativos (Ventas registradas, Prendas asignadas, Cobros registrados por mí), Historial de ventas, **Mis cobros registrados** (filtrados en `ReportDataService` por `recibidoPorId == currentUid`), Clientes, Jornadas y Catálogo. **No incluye** ranking ni métricas globales restringidas.
- **Preservación de Google Drive API v3:** No se modificaron `DriveAuthorizationService`, `GoogleDriveService`, scopes OAuth ni la conversión a Google Sheets para `.xlsx`. Google Sheets API continúa sin usarse.

## 5. Auditoría Retrospectiva del Selector de Productos

### 5.1. Evolución y funcionamiento
- **Antes:** `QuickSalesScreen` (compartida por Admin en `AdminHomeScreen` y Secretario en `SecretaryShell`) mostraba un `ListView` horizontal de altura `58` con tarjetas pequeñas de prendas.
- **Ahora:** Un botón **«Seleccionar productos»** abre [`ProductSelectorModal`](file:///c:/Users/crist/Desktop/VENDIX/flutter_application_1/lib/widgets/sales/product_selector_modal.dart) (`showModalBottomSheet`), con buscador por nombre en tiempo real, lista vertical con imagen/placeholder, precio, stock, `Checkbox`, persistencia de selección por `prenda.id` entre búsquedas, preservación al cancelar y controles `-` / `+` con subtotales en la pantalla principal.

### 5.2. Errores históricos y soluciones verificables
1. **Error de compilación previo en otra máquina (`C:\Users\Henry`):** Al importar la copia del proyecto desde la PC de otro integrante, `build/` y `.dart_tool/package_config.json` conservaban rutas absolutas de `C:\Users\Henry\...`, causando fallo en `:app:compileFlutterBuildDebug`. **Solución aplicada:** `flutter clean` + `flutter pub get`.
2. **Import faltante en `SplashScreen`:** `splash_screen.dart` importaba `../support/support_dashboard_screen.dart`, archivo ausente en la copia local. **Solución aplicada:** Desactivación temporal comentada en `splash_screen.dart` para restablecer compilación sin alterar el resto de módulos.
3. **Errores previos en modales (`_dependents.isEmpty`, ya corregidos antes de esta intervención):** Se resolvieron aislando los modales en `StatefulWidget` propios (`_NuevoClienteDialog`, `_RegistrarPagoSheet`, `_AgregarPrendaDialog` en `clients_screen.dart`, y `ProductSelectorModal` con su propio `dispose()`).

## 6. Resultados Reales de Validación, Compilación y Pruebas

1. **Análisis estático (`flutter analyze --no-pub lib/`):**
   - Línea base inicial: `No issues found!`.
   - Primera ejecución tras editar `StoreQrDialog`: `1 issue found` (`info - use_build_context_synchronously` en `store_qr_dialog.dart:107`).
   - Corrección aplicada (`boundaryContext == null || !boundaryContext.mounted`) y re-análisis sobre los 4 archivos modificados: **`No issues found! (ran in 20.2s)`**.
2. **Pruebas automatizadas (`flutter test`):**
   - Ejecutado sobre `test/widget_test.dart`: **`00:01 +1: All tests passed!`** (exit code `0`).
3. **Compilación Android (`flutter build apk --debug`):**
   - Ejecutado con éxito: **`Running Gradle task 'assembleDebug'... 455,4s`** -> **`√ Built build\app\outputs\flutter-apk\app-debug.apk`** (exit code `0`).

### Validaciones manuales pendientes (requieren dispositivo físico / cuentas externas)
- Escaneo óptico en dispositivo físico del QR morado (`#5936A8`) tanto en pantalla como desde la imagen PNG descargada y compartida por WhatsApp.
- Verificación visual en teléfono del diseño del PDF A4 con tildes, letra `ñ`, nombres largos y múltiples páginas, así como prueba de impresión física/PDF Spooler.
- Prueba manual de extremo a extremo de descarga y compartición de `.xlsx` / `.pdf` y subida a Google Drive en el dispositivo.

## 7. Contexto Técnico Consolidado para Futuras Intervenciones

- **QR:** `InvitationCodeService.construirUrlQrQuickChart` genera la URL morada (`5936A8`) con `ecLevel=H` y `margin=4`. `StoreQrDialog` usa `RepaintBoundary` para exportar PNG con el logo incluido.
- **Reportes:** `ExportReportDialog` centraliza Excel (local + Google Drive v3) y PDF (`PdfReportService` local con `pdf` y `printing`), compartiendo `ReportDataService` y `ReportPermissionService`.
- **Estabilidad:** Todos los modales nuevos (`ProductSelectorModal`, `StoreQrDialog`, `_ExportReportSheet`) administran sus propios `TextEditingController` y verifican `mounted` antes de usar `BuildContext` tras operaciones asíncronas.
