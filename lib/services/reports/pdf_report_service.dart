import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

import '../../models/reports/report_models.dart';

/// Servicio especializado para generar reportes comerciales de VendiX en formato PDF
/// localmente en el dispositivo, respetando estrictamente los permisos de cada rol.
class PdfReportService {
  PdfReportService._();

  static const PdfColor _violet = PdfColor.fromInt(0xFF6C4AB6);
  static const PdfColor _deepViolet = PdfColor.fromInt(0xFF5936A8);
  static const PdfColor _softViolet = PdfColor.fromInt(0xFFF4EFFB);
  static const PdfColor _dark = PdfColor.fromInt(0xFF292333);
  static const PdfColor _muted = PdfColor.fromInt(0xFF6E667A);
  static const PdfColor _border = PdfColor.fromInt(0xFFE5DFEC);
  static const PdfColor _green = PdfColor.fromInt(0xFF15966B);
  static const PdfColor _orange = PdfColor.fromInt(0xFFE76F45);

  /// Genera los bytes del documento PDF A4 con paginación automática.
  static Future<Uint8List> generarArchivoPdf(ReportData data) async {
    final esAdmin = data.generadoPorRol == ReportRole.administrador;

    pw.Font? baseFont;
    pw.Font? boldFont;
    try {
      baseFont = await PdfGoogleFonts.robotoRegular().timeout(
        const Duration(seconds: 3),
      );
      boldFont = await PdfGoogleFonts.robotoBold().timeout(
        const Duration(seconds: 3),
      );
    } catch (_) {
      baseFont = pw.Font.helvetica();
      boldFont = pw.Font.helveticaBold();
    }

    final pdf = pw.Document(
      title: 'Reporte VendiX - ${data.nombreEmprendimiento}',
      author: data.generadoPorNombre,
      theme: pw.ThemeData.withFont(
        base: baseFont,
        bold: boldFont,
      ),
    );

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(28, 28, 28, 34),
        header: (context) => _buildPageHeader(context, data, esAdmin),
        footer: (context) => _buildPageFooter(context, data),
        build: (context) => [
          _buildDocumentBanner(data, esAdmin),
          pw.SizedBox(height: 14),
          _buildResumenComercial(data, esAdmin),
          pw.SizedBox(height: 16),

          // 1. Historial de ventas
          _buildSectionTitle('Historial de ventas (${data.ventas.length})'),
          _buildVentasTable(data.ventas),
          pw.SizedBox(height: 14),

          // 2. Registro de pagos y abonos (filtrado por rol en ReportDataService)
          _buildSectionTitle(
            esAdmin
                ? 'Registro de pagos y abonos (${data.pagos.length})'
                : 'Mis cobros registrados (${data.pagos.length})',
          ),
          _buildPagosTable(data.pagos),
          pw.SizedBox(height: 14),

          // 3. Saldos pendientes e información comercial de clientes
          _buildSectionTitle(
            'Clientes y saldos pendientes (${data.clientes.length})',
          ),
          _buildClientesTable(data.clientes),
          pw.SizedBox(height: 14),

          // 4. Jornadas de ventas Live
          _buildSectionTitle('Jornadas de ventas Live (${data.jornadas.length})'),
          _buildJornadasTable(data.jornadas),
          pw.SizedBox(height: 14),

          // 5. Resumen de productos
          _buildSectionTitle('Catálogo de productos (${data.prendas.length})'),
          _buildPrendasTable(data.prendas),

          // 6. Ranking de responsables (Exclusivo Administrador)
          if (esAdmin && data.ranking != null) ...[
            pw.SizedBox(height: 16),
            _buildSectionTitle(
              'Ranking de responsables de ventas (${data.ranking!.length})',
            ),
            _buildRankingTable(data.ranking!),
          ],
        ],
      ),
    );

    return pdf.save();
  }

  static pw.Widget _buildPageHeader(
    pw.Context context,
    ReportData data,
    bool esAdmin,
  ) {
    if (context.pageNumber == 1) return pw.SizedBox();
    return pw.Container(
      margin: const pw.EdgeInsets.only(bottom: 10),
      padding: const pw.EdgeInsets.only(bottom: 6),
      decoration: const pw.BoxDecoration(
        border: pw.Border(bottom: pw.BorderSide(color: _border, width: 0.8)),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            'VendiX · ${data.nombreEmprendimiento}',
            style: pw.TextStyle(
              fontSize: 9,
              fontWeight: pw.FontWeight.bold,
              color: _deepViolet,
            ),
          ),
          pw.Text(
            esAdmin ? 'Reporte Comercial Consolidado' : 'Reporte Operativo',
            style: const pw.TextStyle(fontSize: 8.5, color: _muted),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildPageFooter(pw.Context context, ReportData data) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(top: 10),
      padding: const pw.EdgeInsets.only(top: 6),
      decoration: const pw.BoxDecoration(
        border: pw.Border(top: pw.BorderSide(color: _border, width: 0.8)),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            'Historial comercial completo · Generado el ${_formatearFecha(data.fechaGeneracion)}',
            style: const pw.TextStyle(fontSize: 8, color: _muted),
          ),
          pw.Text(
            'Página ${context.pageNumber} de ${context.pagesCount}',
            style: pw.TextStyle(
              fontSize: 8,
              fontWeight: pw.FontWeight.bold,
              color: _deepViolet,
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildDocumentBanner(ReportData data, bool esAdmin) {
    final rolTexto = esAdmin ? 'Administrador' : 'Secretario';
    final titulo = esAdmin
        ? 'REPORTE COMERCIAL CONSOLIDADO'
        : 'REPORTE OPERATIVO DE VENTAS';

    return pw.Container(
      padding: const pw.EdgeInsets.all(14),
      decoration: pw.BoxDecoration(
        color: _softViolet,
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(10)),
        border: pw.Border.all(color: _border),
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          // Logotipo vectorial corporativo VendiX
          pw.Container(
            width: 40,
            height: 40,
            decoration: const pw.BoxDecoration(
              color: _violet,
              borderRadius: pw.BorderRadius.all(pw.Radius.circular(10)),
            ),
            alignment: pw.Alignment.center,
            child: pw.Text(
              'VX',
              style: pw.TextStyle(
                color: PdfColors.white,
                fontSize: 16,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
          ),
          pw.SizedBox(width: 12),
          pw.Expanded(
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  titulo,
                  style: pw.TextStyle(
                    fontSize: 9,
                    fontWeight: pw.FontWeight.bold,
                    color: _deepViolet,
                    letterSpacing: 0.8,
                  ),
                ),
                pw.SizedBox(height: 2),
                pw.Text(
                  data.nombreEmprendimiento,
                  style: pw.TextStyle(
                    fontSize: 16,
                    fontWeight: pw.FontWeight.bold,
                    color: _dark,
                  ),
                ),
                pw.SizedBox(height: 4),
                pw.Text(
                  'Responsable: ${data.generadoPorNombre} ($rolTexto)  |  Historial comercial completo',
                  style: const pw.TextStyle(fontSize: 9, color: _muted),
                ),
                pw.Text(
                  'Fecha de generación: ${_formatearFecha(data.fechaGeneracion)}',
                  style: const pw.TextStyle(fontSize: 8.5, color: _muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildResumenComercial(ReportData data, bool esAdmin) {
    final clientesConSaldo =
        data.clientes.where((c) => c.saldoPendiente > 0.001).length;

    if (esAdmin) {
      return pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          _buildSectionTitle('Resumen comercial'),
          pw.Row(
            children: [
              _buildKpiBox(
                'Total vendido (facturado)',
                '\$${data.totalVendido.toStringAsFixed(2)}',
                _deepViolet,
              ),
              pw.SizedBox(width: 8),
              _buildKpiBox(
                'Total cobrado (recaudado)',
                '\$${data.totalCobrado.toStringAsFixed(2)}',
                _green,
              ),
              pw.SizedBox(width: 8),
              _buildKpiBox(
                'Saldo pendiente',
                '\$${data.saldoPendienteGlobal.toStringAsFixed(2)}',
                _orange,
              ),
            ],
          ),
          pw.SizedBox(height: 8),
          pw.Row(
            children: [
              _buildKpiBox(
                'Ventas registradas',
                '${data.ventas.length}',
                _dark,
              ),
              pw.SizedBox(width: 8),
              _buildKpiBox(
                'Productos vendidos',
                '${data.totalPrendasVendidas}',
                _dark,
              ),
              pw.SizedBox(width: 8),
              _buildKpiBox(
                'Clientes ($clientesConSaldo con saldo)',
                '${data.clientes.length}',
                _dark,
              ),
            ],
          ),
        ],
      );
    }

    // Resumen autorizado para Secretario (sin métricas administrativas globales restringidas)
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        _buildSectionTitle('Resumen operativo'),
        pw.Row(
          children: [
            _buildKpiBox(
              'Ventas registradas',
              '${data.ventas.length}',
              _deepViolet,
            ),
            pw.SizedBox(width: 8),
            _buildKpiBox(
              'Productos asignados',
              '${data.totalPrendasVendidas}',
              _dark,
            ),
            pw.SizedBox(width: 8),
            _buildKpiBox(
              'Cobros registrados por mí',
              '\$${data.totalCobrado.toStringAsFixed(2)}',
              _green,
            ),
          ],
        ),
      ],
    );
  }

  static pw.Widget _buildKpiBox(String label, String value, PdfColor accent) {
    return pw.Expanded(
      child: pw.Container(
        padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: pw.BoxDecoration(
          color: PdfColors.white,
          borderRadius: const pw.BorderRadius.all(pw.Radius.circular(8)),
          border: pw.Border.all(color: _border),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              label,
              style: const pw.TextStyle(fontSize: 8, color: _muted),
            ),
            pw.SizedBox(height: 3),
            pw.Text(
              value,
              style: pw.TextStyle(
                fontSize: 13,
                fontWeight: pw.FontWeight.bold,
                color: accent,
              ),
            ),
          ],
        ),
      ),
    );
  }

  static pw.Widget _buildSectionTitle(String title) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(bottom: 6),
      padding: const pw.EdgeInsets.only(left: 6),
      decoration: const pw.BoxDecoration(
        border: pw.Border(left: pw.BorderSide(color: _violet, width: 3)),
      ),
      child: pw.Text(
        title,
        style: pw.TextStyle(
          fontSize: 11,
          fontWeight: pw.FontWeight.bold,
          color: _dark,
        ),
      ),
    );
  }

  static pw.Widget _buildEmptyNotice(String texto) {
    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        color: PdfColors.grey100,
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
      ),
      child: pw.Text(
        texto,
        style: const pw.TextStyle(fontSize: 9, color: _muted),
      ),
    );
  }

  static pw.Widget _buildStyledTable({
    required List<String> headers,
    required List<List<String>> rows,
    Map<int, pw.TableColumnWidth>? columnWidths,
    Map<int, pw.Alignment>? cellAlignments,
  }) {
    return pw.TableHelper.fromTextArray(
      headers: headers,
      data: rows,
      border: pw.TableBorder.all(color: _border, width: 0.5),
      headerStyle: pw.TextStyle(
        color: PdfColors.white,
        fontSize: 8,
        fontWeight: pw.FontWeight.bold,
      ),
      headerDecoration: const pw.BoxDecoration(color: _deepViolet),
      headerAlignment: pw.Alignment.centerLeft,
      cellStyle: const pw.TextStyle(fontSize: 7.8, color: _dark),
      cellPadding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 4),
      oddRowDecoration: const pw.BoxDecoration(color: _softViolet),
      columnWidths: columnWidths,
      cellAlignments: cellAlignments ?? const {},
    );
  }

  static pw.Widget _buildVentasTable(List<VentaItem> ventas) {
    if (ventas.isEmpty) {
      return _buildEmptyNotice('No hay ventas registradas.');
    }
    return _buildStyledTable(
      headers: ['Código', 'Fecha', 'Cliente', 'Producto', 'Cant.', 'Subtotal', 'Responsable'],
      rows: ventas.map((v) {
        return [
          v.codigo,
          _formatearFechaCorta(v.fecha),
          _truncar(v.clienteNombre, 22),
          _truncar(v.prendaNombre, 24),
          '${v.cantidad}',
          '\$${v.subtotal.toStringAsFixed(2)}',
          _truncar(v.registradoPorNombre, 18),
        ];
      }).toList(),
      cellAlignments: {
        4: pw.Alignment.centerRight,
        5: pw.Alignment.centerRight,
      },
    );
  }

  static pw.Widget _buildPagosTable(List<PagoItem> pagos) {
    if (pagos.isEmpty) {
      return _buildEmptyNotice('No hay pagos ni abonos registrados.');
    }
    return _buildStyledTable(
      headers: ['Código', 'Fecha', 'Cliente', 'Método', 'Monto', 'Recibido por'],
      rows: pagos.map((p) {
        return [
          p.codigo,
          _formatearFechaCorta(p.fecha),
          _truncar(p.clienteNombre, 24),
          p.formaPago,
          '\$${p.monto.toStringAsFixed(2)}',
          _truncar(p.recibidoPorNombre, 20),
        ];
      }).toList(),
      cellAlignments: {
        4: pw.Alignment.centerRight,
      },
    );
  }

  static pw.Widget _buildClientesTable(List<ClienteItem> clientes) {
    if (clientes.isEmpty) {
      return _buildEmptyNotice('No hay clientes registrados en la tienda.');
    }
    return _buildStyledTable(
      headers: ['Código', 'Cliente', 'Teléfono', 'Compras', 'Pagado', 'Saldo'],
      rows: clientes.map((c) {
        return [
          c.codigo,
          _truncar(c.nombre, 24),
          c.telefono.isEmpty ? '-' : c.telefono,
          '\$${c.totalCompras.toStringAsFixed(2)}',
          '\$${c.totalPagado.toStringAsFixed(2)}',
          '\$${c.saldoPendiente.toStringAsFixed(2)}',
        ];
      }).toList(),
      cellAlignments: {
        3: pw.Alignment.centerRight,
        4: pw.Alignment.centerRight,
        5: pw.Alignment.centerRight,
      },
    );
  }

  static pw.Widget _buildJornadasTable(List<JornadaItem> jornadas) {
    if (jornadas.isEmpty) {
      return _buildEmptyNotice('No hay jornadas Live registradas.');
    }
    return _buildStyledTable(
      headers: ['Código', 'Jornada', 'Fecha', 'Estado', 'Vendido', 'Cobrado'],
      rows: jornadas.map((j) {
        return [
          j.codigo,
          _truncar(j.nombre, 26),
          _formatearFechaCorta(j.fechaInicio),
          j.activa ? 'Activa' : 'Cerrada',
          '\$${j.totalVendido.toStringAsFixed(2)}',
          '\$${j.totalCobrado.toStringAsFixed(2)}',
        ];
      }).toList(),
      cellAlignments: {
        4: pw.Alignment.centerRight,
        5: pw.Alignment.centerRight,
      },
    );
  }

  static pw.Widget _buildPrendasTable(List<PrendaItem> prendas) {
    if (prendas.isEmpty) {
      return _buildEmptyNotice('No hay productos registrados en el catálogo.');
    }
    return _buildStyledTable(
      headers: ['Código', 'Producto', 'Precio', 'Stock', 'Estado'],
      rows: prendas.map((p) {
        return [
          p.codigo,
          _truncar(p.nombre, 32),
          '\$${p.precio.toStringAsFixed(2)}',
          '${p.stock}',
          p.activa ? 'Activa' : 'Inactiva',
        ];
      }).toList(),
      cellAlignments: {
        2: pw.Alignment.centerRight,
        3: pw.Alignment.centerRight,
      },
    );
  }

  static pw.Widget _buildRankingTable(List<RendimientoVendedor> ranking) {
    if (ranking.isEmpty) {
      return _buildEmptyNotice('Sin datos de rendimiento comercial.');
    }
    return _buildStyledTable(
      headers: ['#', 'Responsable', 'Rol', 'Ventas', 'Unid.', 'Total', '% Part.', 'Cobros'],
      rows: List.generate(ranking.length, (i) {
        final r = ranking[i];
        return [
          '${i + 1}',
          _truncar(r.nombre, 20),
          r.rol.toUpperCase(),
          '${r.numeroVentas}',
          '${r.unidadesVendidas}',
          '\$${r.totalVendido.toStringAsFixed(2)}',
          '${r.porcentajeParticipacion.toStringAsFixed(1)}%',
          '\$${r.cobrosRegistrados.toStringAsFixed(2)}',
        ];
      }),
      cellAlignments: {
        0: pw.Alignment.center,
        3: pw.Alignment.centerRight,
        4: pw.Alignment.centerRight,
        5: pw.Alignment.centerRight,
        6: pw.Alignment.centerRight,
        7: pw.Alignment.centerRight,
      },
    );
  }

  // ─── GUARDADO, COMPARTICIÓN E IMPRESIÓN LOCAL ───

  /// Guarda el PDF en el almacenamiento del dispositivo sin permisos invasivos.
  static Future<File> guardarEnDispositivo({
    required Uint8List bytes,
    required String nombreArchivo,
  }) async {
    if (Platform.isAndroid) {
      try {
        final downloadsDir = Directory('/storage/emulated/0/Download');
        if (await downloadsDir.exists()) {
          final file = File('${downloadsDir.path}/$nombreArchivo');
          await file.writeAsBytes(bytes, flush: true);
          return file;
        }
      } catch (_) {}
    }

    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/$nombreArchivo');
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  /// Guarda el PDF en caché temporal y abre el selector nativo para compartirlo.
  static Future<File> guardarYCompartir({
    required Uint8List bytes,
    required String nombreArchivo,
  }) async {
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/$nombreArchivo');
    await file.writeAsBytes(bytes, flush: true);

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'application/pdf')],
        text: 'Reporte comercial de VendiX: $nombreArchivo',
        subject: 'Reporte PDF VendiX',
      ),
    );

    return file;
  }

  /// Abre la vista previa e impresión nativa del sistema operativo.
  static Future<void> imprimirDocumento({
    required Uint8List bytes,
    required String nombreArchivo,
  }) async {
    await Printing.layoutPdf(
      onLayout: (_) async => bytes,
      name: nombreArchivo,
    );
  }

  static String _truncar(String texto, int max) {
    final limpio = texto.trim();
    if (limpio.length <= max) return limpio;
    return '${limpio.substring(0, max - 1)}…';
  }

  static String _formatearFecha(DateTime dt) {
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final y = dt.year.toString();
    final h = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    return '$d/$m/$y $h:$min';
  }

  static String _formatearFechaCorta(DateTime dt) {
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final y = dt.year.toString();
    return '$d/$m/$y';
  }
}
