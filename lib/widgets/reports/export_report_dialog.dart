import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../models/reports/report_models.dart';
import '../../services/reports/drive_authorization_service.dart';
import '../../services/reports/excel_report_service.dart';
import '../../services/reports/google_drive_service.dart';
import '../../services/reports/pdf_report_service.dart';
import '../../services/reports/report_data_service.dart';
import '../../services/reports/report_permission_service.dart';
import '../../theme/app_theme.dart';

enum _FormatoReporte { excel, pdf }

enum _DestinoReporte {
  guardarDispositivo,
  googleDrive,
  compartirOImprimir,
}

/// Diálogo modal unificado para generar y exportar reportes comerciales en
/// Excel (.xlsx), Google Drive (Sheets) y Documento PDF.
class ExportReportDialog {
  ExportReportDialog._();

  static Future<void> mostrar(
    BuildContext context, {
    String? adminIdManual,
  }) async {
    final permiso = await ReportPermissionService.validarPermiso(
      adminIdManual: adminIdManual,
    );

    if (!context.mounted) return;

    if (!permiso.autorizado) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(permiso.mensajeError),
          backgroundColor: Colors.redAccent,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _ExportReportSheet(permiso: permiso),
    );
  }
}

class _ExportReportSheet extends StatefulWidget {
  final ReportPermissionResult permiso;

  const _ExportReportSheet({required this.permiso});

  @override
  State<_ExportReportSheet> createState() => _ExportReportSheetState();
}

class _ExportReportSheetState extends State<_ExportReportSheet> {
  _FormatoReporte _formato = _FormatoReporte.excel;
  _DestinoReporte _destino = _DestinoReporte.guardarDispositivo;

  bool _procesando = false;
  String _mensajeProgreso = '';

  String _generarNombreArchivo(String extension) {
    final now = DateTime.now();
    final fechaStr =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final empLimpio = widget.permiso.nombreEmprendimiento
        .replaceAll(RegExp(r'[^a-zA-Z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    final empFinal = empLimpio.isEmpty ? 'Tienda' : empLimpio;
    final rolStr =
        widget.permiso.rol == ReportRole.administrador ? 'Admin' : 'Secretario';
    return 'VendiX_${empFinal}_${rolStr}_$fechaStr.$extension';
  }

  void _seleccionarFormato(_FormatoReporte nuevoFormato) {
    if (_procesando || _formato == nuevoFormato) return;
    setState(() {
      _formato = nuevoFormato;
      // Restablecer el destino a una opción válida para evitar estados incompatibles
      _destino = _DestinoReporte.guardarDispositivo;
    });
  }

  String get _textoBotonPrincipal {
    if (_formato == _FormatoReporte.excel) {
      return _destino == _DestinoReporte.googleDrive
          ? 'Exportar a Google Drive'
          : 'Generar Excel';
    }
    return _destino == _DestinoReporte.compartirOImprimir
        ? 'Generar y compartir PDF'
        : 'Generar PDF';
  }

  Future<void> _ejecutarExportacion() async {
    if (_procesando) return;

    if (_formato == _FormatoReporte.excel) {
      if (_destino == _DestinoReporte.googleDrive) {
        await _exportarAGoogleDrive();
      } else {
        await _generarYGuardarExcelLocal();
      }
      return;
    }

    if (_destino == _DestinoReporte.compartirOImprimir) {
      await _generarYCompartirPdf();
    } else {
      await _generarYGuardarPdfLocal();
    }
  }

  Future<void> _generarYGuardarExcelLocal() async {
    setState(() {
      _procesando = true;
      _mensajeProgreso = 'Consultando base de datos Firestore...';
    });

    try {
      final reportData = await ReportDataService.recopilarDatos(
        permiso: widget.permiso,
      );

      if (!mounted) return;
      setState(() => _mensajeProgreso = 'Generando archivo Excel (.xlsx)...');

      final bytes = await ExcelReportService.generarArchivoExcel(reportData);
      final nombreArchivo = _generarNombreArchivo('xlsx');

      if (!mounted) return;
      setState(() => _mensajeProgreso = 'Guardando archivo en el dispositivo...');

      await ExcelReportService.guardarYCompartirLocalmente(
        bytes: bytes,
        nombreArchivo: nombreArchivo,
      );

      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Reporte Excel generado con éxito: $nombreArchivo'),
          backgroundColor: const Color(0xFF2E7D32),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (mounted) {
        setState(() => _procesando = false);
        _mostrarError('Error al generar Excel: $e');
      }
    }
  }

  Future<void> _exportarAGoogleDrive() async {
    setState(() {
      _procesando = true;
      _mensajeProgreso = 'Solicitando autorización de Google Drive...';
    });

    try {
      final token = await DriveAuthorizationService.obtenerAccessToken();

      if (token == null || token.isEmpty) {
        if (mounted) {
          setState(() => _procesando = false);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Autorización cancelada. Puedes guardar el archivo Excel en tu dispositivo.',
              ),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
        return;
      }

      if (!mounted) return;
      setState(() => _mensajeProgreso = 'Consultando datos comerciales...');

      final reportData = await ReportDataService.recopilarDatos(
        permiso: widget.permiso,
      );

      if (!mounted) return;
      setState(() => _mensajeProgreso = 'Generando archivo Excel...');

      final Uint8List bytes = await ExcelReportService.generarArchivoExcel(
        reportData,
      );
      final nombreArchivo = _generarNombreArchivo('xlsx');

      if (!mounted) return;
      setState(
        () => _mensajeProgreso =
            'Subiendo a Google Drive y convirtiendo a Google Sheets...',
      );

      final resultado = await GoogleDriveService.subirYConvertirAGoogleSheets(
        accessToken: token,
        archivoBytes: bytes,
        nombreDocumento: nombreArchivo,
      );

      if (!mounted) return;
      Navigator.pop(context);
      _mostrarDialogoExitoDrive(resultado);
    } catch (e) {
      if (mounted) {
        setState(() => _procesando = false);
        _mostrarError('Error en Google Drive: $e');
      }
    }
  }

  Future<void> _generarYGuardarPdfLocal() async {
    setState(() {
      _procesando = true;
      _mensajeProgreso = 'Consultando datos comerciales...';
    });

    try {
      final reportData = await ReportDataService.recopilarDatos(
        permiso: widget.permiso,
      );

      if (!mounted) return;
      setState(() => _mensajeProgreso = 'Generando documento PDF...');

      final bytes = await PdfReportService.generarArchivoPdf(reportData);
      final nombreArchivo = _generarNombreArchivo('pdf');

      if (!mounted) return;
      setState(() => _mensajeProgreso = 'Guardando PDF en el dispositivo...');

      final file = await PdfReportService.guardarEnDispositivo(
        bytes: bytes,
        nombreArchivo: nombreArchivo,
      );

      if (!mounted) return;
      Navigator.pop(context);
      final enDescargas = file.path.contains('/Download/');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            enDescargas
                ? 'PDF guardado en Descargas: $nombreArchivo'
                : 'PDF guardado en el dispositivo: $nombreArchivo',
          ),
          backgroundColor: AppTheme.green,
          behavior: SnackBarBehavior.floating,
          action: SnackBarAction(
            label: 'Imprimir',
            textColor: Colors.white,
            onPressed: () {
              PdfReportService.imprimirDocumento(
                bytes: bytes,
                nombreArchivo: nombreArchivo,
              );
            },
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        setState(() => _procesando = false);
        _mostrarError('Error al generar PDF: $e');
      }
    }
  }

  Future<void> _generarYCompartirPdf() async {
    setState(() {
      _procesando = true;
      _mensajeProgreso = 'Consultando datos comerciales...';
    });

    try {
      final reportData = await ReportDataService.recopilarDatos(
        permiso: widget.permiso,
      );

      if (!mounted) return;
      setState(() => _mensajeProgreso = 'Generando documento PDF...');

      final bytes = await PdfReportService.generarArchivoPdf(reportData);
      final nombreArchivo = _generarNombreArchivo('pdf');

      if (!mounted) return;
      setState(() => _mensajeProgreso = 'Preparando documento PDF...');

      await PdfReportService.guardarYCompartir(
        bytes: bytes,
        nombreArchivo: nombreArchivo,
      );

      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('PDF listo: $nombreArchivo'),
          backgroundColor: AppTheme.green,
          behavior: SnackBarBehavior.floating,
          action: SnackBarAction(
            label: 'Imprimir',
            textColor: Colors.white,
            onPressed: () {
              PdfReportService.imprimirDocumento(
                bytes: bytes,
                nombreArchivo: nombreArchivo,
              );
            },
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        setState(() => _procesando = false);
        _mostrarError('Error al generar o compartir PDF: $e');
      }
    }
  }

  void _mostrarError(String mensaje) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.error_outline, color: Colors.redAccent),
            SizedBox(width: 8),
            Text('Error de exportación'),
          ],
        ),
        content: Text(mensaje, style: const TextStyle(fontSize: 13, height: 1.4)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Entendido'),
          ),
        ],
      ),
    );
  }

  void _mostrarDialogoExitoDrive(GoogleDriveUploadResult resultado) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: const Row(
          children: [
            Icon(Icons.check_circle_rounded, color: Color(0xFF2E7D32), size: 28),
            SizedBox(width: 10),
            Flexible(child: Text('¡Reporte en Google Drive!')),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Se creó exitosamente el documento nativo en tu cuenta de Google Drive:',
              style: TextStyle(
                fontSize: 13,
                color: Colors.grey.shade700,
                height: 1.3,
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F8E9),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFC8E6C9)),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.table_chart_rounded,
                    color: Color(0xFF2E7D32),
                    size: 22,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      resultado.name,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'El archivo se convirtió a Google Sheets y permanece 100% privado en tu almacenamiento.',
              style: TextStyle(
                fontSize: 11,
                color: Colors.grey.shade600,
                fontStyle: FontStyle.italic,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cerrar'),
          ),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF2E7D32),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: () {
              Navigator.pop(ctx);
              GoogleDriveService.abrirDocumento(resultado.webViewLink);
            },
            icon: const Icon(Icons.open_in_new, size: 16),
            label: const Text('Abrir Hoja de Cálculo'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final esExcel = _formato == _FormatoReporte.excel;

    return PopScope(
      canPop: !_procesando,
      child: Container(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 14,
          bottom: MediaQuery.viewInsetsOf(context).bottom + 20,
        ),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 14),

                // Encabezado
                Row(
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Generar reporte',
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.dark,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Selecciona el formato de exportación',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppTheme.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed:
                          _procesando ? null : () => Navigator.pop(context),
                      icon: const Icon(Icons.close_rounded, color: AppTheme.muted),
                      tooltip: 'Cerrar',
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                if (_procesando) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 34,
                      horizontal: 16,
                    ),
                    child: Column(
                      children: [
                        const CircularProgressIndicator(color: AppTheme.violet),
                        const SizedBox(height: 16),
                        Text(
                          _mensajeProgreso,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppTheme.dark,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ] else ...[
                  // Tarjeta 1: Excel (.xlsx)
                  _buildFormatoCard(
                    seleccionada: esExcel,
                    icono: Icons.table_chart_rounded,
                    colorIcono: const Color(0xFF1E7E34),
                    colorFondoIcono: const Color(0xFFE8F5E9),
                    titulo: 'Excel (.xlsx)',
                    descripcion: 'Tablas editables y filtros',
                    onTap: () => _seleccionarFormato(_FormatoReporte.excel),
                  ),
                  const SizedBox(height: 10),

                  // Tarjeta 2: Documento PDF
                  _buildFormatoCard(
                    seleccionada: !esExcel,
                    icono: Icons.picture_as_pdf_rounded,
                    colorIcono: const Color(0xFFD32F2F),
                    colorFondoIcono: const Color(0xFFFFEBEE),
                    titulo: 'Documento PDF',
                    descripcion: 'Informe listo para compartir o imprimir',
                    onTap: () => _seleccionarFormato(_FormatoReporte.pdf),
                  ),
                  const SizedBox(height: 18),

                  // Selección de destino dinámica
                  const Text(
                    'Destino del reporte',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.dark,
                    ),
                  ),
                  const SizedBox(height: 8),

                  _buildDestinoOption(
                    valor: _DestinoReporte.guardarDispositivo,
                    titulo: 'Guardar en el dispositivo',
                    icono: Icons.save_alt_rounded,
                  ),
                  const SizedBox(height: 6),

                  if (esExcel)
                    _buildDestinoOption(
                      valor: _DestinoReporte.googleDrive,
                      titulo: 'Exportar a Google Drive',
                      icono: Icons.cloud_upload_outlined,
                    )
                  else
                    _buildDestinoOption(
                      valor: _DestinoReporte.compartirOImprimir,
                      titulo: 'Compartir o imprimir documento',
                      icono: Icons.share_outlined,
                    ),

                  const SizedBox(height: 14),
                  const Text(
                    'Incluye el historial completo',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11,
                      color: AppTheme.muted,
                    ),
                  ),
                  const SizedBox(height: 12),

                  SizedBox(
                    height: 48,
                    child: FilledButton(
                      onPressed: _ejecutarExportacion,
                      style: FilledButton.styleFrom(
                        backgroundColor: AppTheme.violet,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: Text(
                        _textoBotonPrincipal,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFormatoCard({
    required bool seleccionada,
    required IconData icono,
    required Color colorIcono,
    required Color colorFondoIcono,
    required String titulo,
    required String descripcion,
    required VoidCallback onTap,
  }) {
    return Material(
      color: seleccionada ? const Color(0xFFF7F2FE) : Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: seleccionada ? AppTheme.violet : AppTheme.border,
              width: seleccionada ? 1.6 : 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: colorFondoIcono,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icono, color: colorIcono, size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      titulo,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.dark,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      descripcion,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.muted,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                seleccionada
                    ? Icons.radio_button_checked
                    : Icons.radio_button_unchecked,
                color: seleccionada ? AppTheme.violet : AppTheme.muted,
                size: 22,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDestinoOption({
    required _DestinoReporte valor,
    required String titulo,
    required IconData icono,
  }) {
    final seleccionado = _destino == valor;
    return Material(
      color: seleccionado ? const Color(0xFFF7F2FE) : AppTheme.background,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: () => setState(() => _destino = valor),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: seleccionado ? AppTheme.violet : AppTheme.border,
            ),
          ),
          child: Row(
            children: [
              Icon(
                seleccionado
                    ? Icons.radio_button_checked
                    : Icons.radio_button_unchecked,
                size: 19,
                color: seleccionado ? AppTheme.violet : AppTheme.muted,
              ),
              const SizedBox(width: 10),
              Icon(
                icono,
                size: 18,
                color: seleccionado ? AppTheme.violet : AppTheme.muted,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  titulo,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight:
                        seleccionado ? FontWeight.bold : FontWeight.w500,
                    color: AppTheme.dark,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
