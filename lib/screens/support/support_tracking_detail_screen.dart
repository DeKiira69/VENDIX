import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../services/support_service.dart';
import '../../services/weekly_report_service.dart';
import '../../theme/app_theme.dart';

/// Vista de seguimiento semanal de un emprendimiento aprobado en Soporte Técnico:
/// muestra el estado del ciclo de 7 días, botón de recordatorio, historial de
/// reportes semanales, descarga Excel (.xlsx) y marca de "Revisado".
class SupportTrackingDetailScreen extends StatefulWidget {
  final String adminId;
  final Map<String, dynamic> adminDataInicial;

  const SupportTrackingDetailScreen({
    super.key,
    required this.adminId,
    required this.adminDataInicial,
  });

  @override
  State<SupportTrackingDetailScreen> createState() =>
      _SupportTrackingDetailScreenState();
}

class _SupportTrackingDetailScreenState
    extends State<SupportTrackingDetailScreen> {
  bool _enviandoRecordatorio = false;
  bool _descargandoExcel = false;
  bool _procesandoBloqueo = false;
  String? _revisandoReporteId;

  Future<void> _confirmarBloquearCuenta(
    Map<String, dynamic> adminData,
    String nombreNegocio,
  ) async {
    if (_procesandoBloqueo) return;
    final motivoCtrl = TextEditingController();
    final seleccionados = <String>{};

    final confirmado = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Row(
            children: [
              Icon(Icons.block_rounded, color: Color(0xFFC62828), size: 24),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Bloquear cuenta',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Color(0xFFC62828),
                    fontSize: 17,
                  ),
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'El emprendimiento "$nombreNegocio" quedará suspendido de inmediato. Ni el emprendedor ni sus secretarios podrán operar hasta que sea desbloqueado.',
                  style: TextStyle(
                    fontSize: 13,
                    color: AppTheme.textPrimary(dialogCtx),
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Motivo rápido (opcional):',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textMuted(dialogCtx),
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: const [
                    'Incumplimiento de políticas',
                    'Falta de reportes semanales',
                    'Actividad sospechosa',
                    'Solicitud temporal del dueño',
                  ].map((m) {
                    final sel = seleccionados.contains(m);
                    return FilterChip(
                      label: Text(
                        m,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: sel ? Colors.white : AppTheme.textPrimary(dialogCtx),
                        ),
                      ),
                      selected: sel,
                      selectedColor: const Color(0xFFC62828),
                      checkmarkColor: Colors.white,
                      onSelected: (v) {
                        setDialogState(() {
                          if (v) {
                            seleccionados.add(m);
                          } else {
                            seleccionados.remove(m);
                          }
                        });
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: motivoCtrl,
                  maxLines: 3,
                  minLines: 2,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    labelText: 'Motivo del bloqueo (opcional)',
                    hintText: 'Escribe una nota o razón de la suspensión...',
                    filled: true,
                    fillColor: AppTheme.surfaceAlt(dialogCtx),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx, false),
              child: const Text('Cancelar'),
            ),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFC62828),
              ),
              onPressed: () => Navigator.pop(dialogCtx, true),
              icon: const Icon(Icons.block_rounded, size: 17),
              label: const Text('Bloquear cuenta'),
            ),
          ],
        ),
      ),
    );

    if (confirmado != true || !mounted) {
      motivoCtrl.dispose();
      return;
    }

    final partes = [
      ...seleccionados,
      if (motivoCtrl.text.trim().isNotEmpty) motivoCtrl.text.trim(),
    ];
    final motivoFinal = partes.join(' · ');
    motivoCtrl.dispose();

    setState(() => _procesandoBloqueo = true);
    try {
      await SupportService.bloquearEmprendimiento(
        adminDocId: widget.adminId,
        dataSolicitud: adminData,
        motivo: motivoFinal,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Cuenta bloqueada correctamente.'),
          backgroundColor: Color(0xFFC62828),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('No se pudo bloquear la cuenta: $e'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _procesandoBloqueo = false);
    }
  }

  Future<void> _confirmarDesbloquearCuenta(
    Map<String, dynamic> adminData,
    String nombreNegocio,
  ) async {
    if (_procesandoBloqueo) return;
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.lock_open_rounded, color: AppTheme.green, size: 24),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Desbloquear cuenta',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
              ),
            ),
          ],
        ),
        content: Text(
          '¿Deseas reactivar el emprendimiento "$nombreNegocio"? El emprendedor y sus secretarios volverán a operar con normalidad.',
          style: const TextStyle(fontSize: 13, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.green),
            onPressed: () => Navigator.pop(dialogCtx, true),
            icon: const Icon(Icons.lock_open_rounded, size: 17),
            label: const Text('Desbloquear cuenta'),
          ),
        ],
      ),
    );

    if (confirmado != true || !mounted) return;
    setState(() => _procesandoBloqueo = true);
    try {
      await SupportService.desbloquearEmprendimiento(
        adminDocId: widget.adminId,
        dataSolicitud: adminData,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Cuenta desbloqueada y reactivada correctamente.'),
          backgroundColor: AppTheme.green,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('No se pudo desbloquear la cuenta: $e'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _procesandoBloqueo = false);
    }
  }

  String _fmtFecha(dynamic valor, {bool conHora = false}) {
    if (valor is Timestamp) {
      final dt = valor.toDate();
      final d = dt.day.toString().padLeft(2, '0');
      final m = dt.month.toString().padLeft(2, '0');
      if (!conHora) return '$d/$m/${dt.year}';
      final hh = dt.hour.toString().padLeft(2, '0');
      final mm = dt.minute.toString().padLeft(2, '0');
      return '$d/$m/${dt.year} · $hh:$mm';
    }
    return 'Sin fecha';
  }

  DateTime _ordenFecha(Map<String, dynamic> data) {
    final ts = data['enviado_en'] ?? data['fecha_fin'];
    if (ts is Timestamp) return ts.toDate();
    return DateTime.fromMillisecondsSinceEpoch(0);
  }

  Future<void> _enviarRecordatorio(Map<String, dynamic> adminData) async {
    if (_enviandoRecordatorio) return;
    setState(() => _enviandoRecordatorio = true);
    try {
      await WeeklyReportService.enviarRecordatorioReporte(
        adminId: widget.adminId,
        adminData: adminData,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Recordatorio enviado al emprendedor correctamente.'),
          backgroundColor: AppTheme.violet,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al enviar recordatorio: $e'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _enviandoRecordatorio = false);
    }
  }

  Future<void> _descargarExcel(String nombreNegocio) async {
    if (_descargandoExcel) return;
    setState(() => _descargandoExcel = true);
    try {
      final correo = FirebaseAuth.instance.currentUser?.email ?? '';
      await WeeklyReportService.descargarExcelEmprendimiento(
        adminId: widget.adminId,
        nombreEmprendimiento: nombreNegocio,
        nombreAgente: SupportService.nombreAgentePorCorreo(correo),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error generando Excel: $e'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _descargandoExcel = false);
    }
  }

  Future<void> _marcarRevisado(String reporteId) async {
    if (_revisandoReporteId != null) return;
    setState(() => _revisandoReporteId = reporteId);
    try {
      await WeeklyReportService.marcarReporteRevisado(
        adminId: widget.adminId,
        reporteId: reporteId,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Reporte marcado como revisado.'),
          backgroundColor: AppTheme.green,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('No se pudo marcar como revisado: $e'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _revisandoReporteId = null);
    }
  }

  void _verDetalleReporte(
    Map<String, dynamic> reporte,
    String reporteId,
    String nombreNegocio,
  ) {
    final ventas = (reporte['ventas_resumen'] is List)
        ? (reporte['ventas_resumen'] as List)
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList()
        : <Map<String, dynamic>>[];
    final revisado = reporte['revisado'] == true;
    final notas = reporte['notas']?.toString().trim() ?? '';
    final totalVendido = (reporte['total_vendido'] as num?)?.toDouble() ?? 0.0;
    final totalCobrado = (reporte['total_cobrado'] as num?)?.toDouble() ?? 0.0;
    final totalPendiente =
        (reporte['total_pendiente'] as num?)?.toDouble() ?? 0.0;
    final cantVentas = (reporte['cantidad_ventas'] as num?)?.toInt() ?? 0;
    final revisadoPor = reporte['revisado_por']?.toString().trim() ?? '';

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(ctx).size.height * 0.86,
        ),
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
        decoration: BoxDecoration(
          color: AppTheme.surface(ctx),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppTheme.borderOf(ctx),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Detalle del Reporte Semanal',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.textPrimary(ctx),
                ),
              ),
              const SizedBox(height: 3),
              Text(
                'Periodo: ${_fmtFecha(reporte['fecha_inicio'])} → ${_fmtFecha(reporte['fecha_fin'])}',
                style: TextStyle(fontSize: 12, color: AppTheme.textMuted(ctx)),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: _miniMetrica(
                      'Total vendido',
                      '\$${totalVendido.toStringAsFixed(2)}',
                      AppTheme.violet,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _miniMetrica(
                      'Transacciones',
                      '$cantVentas',
                      const Color(0xFF1565C0),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _miniMetrica(
                      'Cobrado',
                      '\$${totalCobrado.toStringAsFixed(2)}',
                      AppTheme.green,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _miniMetrica(
                      'Pendiente',
                      '\$${totalPendiente.toStringAsFixed(2)}',
                      const Color(0xFFE65100),
                    ),
                  ),
                ],
              ),
              if (notas.isNotEmpty) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceAlt(ctx),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppTheme.borderOf(ctx)),
                  ),
                  child: Text(
                    'Notas del emprendedor: $notas',
                    style: TextStyle(fontSize: 12.5, color: AppTheme.textPrimary(ctx)),
                  ),
                ),
              ],
              if (revisado && revisadoPor.isNotEmpty) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppTheme.greenSoft(ctx),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'Revisado por $revisadoPor (${_fmtFecha(reporte['fecha_revision'], conHora: true)})',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.greenOf(ctx),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Text(
                'Ventas registradas (${ventas.length})',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.textPrimary(ctx),
                ),
              ),
              const SizedBox(height: 8),
              if (ventas.isEmpty)
                Text(
                  'Sin ventas registradas en este periodo.',
                  style: TextStyle(fontSize: 12.5, color: AppTheme.textMuted(ctx)),
                )
              else
                Container(
                  constraints: const BoxConstraints(maxHeight: 200),
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceAlt(ctx),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppTheme.borderOf(ctx)),
                  ),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: ventas.length,
                    separatorBuilder: (_, _) =>
                        Divider(height: 1, color: AppTheme.borderOf(ctx)),
                    itemBuilder: (_, i) {
                      final v = ventas[i];
                      return ListTile(
                        dense: true,
                        title: Text(
                          '${v['prendaNombre']} × ${v['cantidad']}',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          '${v['clienteNombre']} · ${_fmtFecha(v['fecha'])}',
                          style: const TextStyle(fontSize: 11),
                        ),
                        trailing: Text(
                          '\$${((v['subtotal'] as num?)?.toDouble() ?? 0.0).toStringAsFixed(2)}',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: AppTheme.violet,
                            fontSize: 12.5,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _descargandoExcel
                          ? null
                          : () {
                              Navigator.pop(ctx);
                              _descargarExcel(nombreNegocio);
                            },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTheme.violet,
                        side: const BorderSide(color: AppTheme.violet),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      icon: const Icon(Icons.table_chart_outlined, size: 18),
                      label: const Text('Excel (.xlsx)'),
                    ),
                  ),
                  if (!revisado) ...[
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () {
                          Navigator.pop(ctx);
                          _marcarRevisado(reporteId);
                        },
                        style: FilledButton.styleFrom(
                          backgroundColor: AppTheme.green,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        icon: const Icon(Icons.check_rounded, size: 18),
                        label: const Text('Marcar revisado'),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _miniMetrica(String titulo, String valor, Color color) {
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            titulo,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            valor,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: AppTheme.textPrimary(context),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.bg(context),
      appBar: AppBar(
        title: const Text('Seguimiento Semanal'),
        backgroundColor: AppTheme.bg(context),
        foregroundColor: AppTheme.textPrimary(context),
        elevation: 0,
      ),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection('emprendedores')
            .doc(widget.adminId)
            .snapshots(),
        builder: (context, snapAdmin) {
          final adminData = snapAdmin.data?.data() ?? widget.adminDataInicial;
          final estadoValidacion =
              SupportService.obtenerEstadoValidacion(adminData);
          final estaBloqueado = estadoValidacion == 'bloqueado';
          final motivoBloqueo =
              adminData['motivo_bloqueo']?.toString().trim() ?? '';
          final nombreNegocio = (adminData['nombreEmprendimiento'] ??
                  adminData['emprendimiento'] ??
                  'Emprendimiento')
              .toString()
              .trim();
          final nom = adminData['nombre']?.toString().trim() ?? '';
          final ape = adminData['apellido']?.toString().trim() ?? '';
          final dueno = [nom, ape].where((s) => s.isNotEmpty).join(' ');
          final giro = adminData['giroNegocio']?.toString().trim() ?? '';
          final estadoSemanal =
              WeeklyReportService.calcularEstadoSemanal(adminData);

          final respaldoLocal = (adminData['reportes_semanales_respaldo'] is List)
              ? (adminData['reportes_semanales_respaldo'] as List)
                  .whereType<Map>()
                  .map((e) => Map<String, dynamic>.from(e))
                  .toList()
              : <Map<String, dynamic>>[];

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Tarjeta resumen del emprendimiento y ciclo de 7 días
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 10),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: AppTheme.cardDecoration(context, radius: 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        nombreNegocio,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.textPrimary(context),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        [
                          if (dueno.isNotEmpty) 'Dueño: $dueno',
                          if (giro.isNotEmpty) 'Giro: $giro',
                        ].join(' · '),
                        style: TextStyle(
                          fontSize: 12.5,
                          color: AppTheme.textMuted(context),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        estadoSemanal.subtituloDinamico,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: estadoSemanal.estado ==
                                  EstadoCicloReporte.atrasado
                              ? const Color(0xFFC62828)
                              : (estadoSemanal.estado ==
                                      EstadoCicloReporte.porVencer
                                  ? const Color(0xFFE65100)
                                  : const Color(0xFF2E7D32)),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          if (estadoSemanal.estado !=
                              EstadoCicloReporte.alDia) ...[
                            Expanded(
                              child: FilledButton.icon(
                                onPressed: _enviandoRecordatorio
                                    ? null
                                    : () => _enviarRecordatorio(adminData),
                                style: FilledButton.styleFrom(
                                  backgroundColor: const Color(0xFFE65100),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                icon: const Icon(
                                  Icons.notifications_active_outlined,
                                  size: 17,
                                ),
                                label: Text(
                                  _enviandoRecordatorio
                                      ? 'Enviando...'
                                      : 'Enviar recordatorio',
                                  style: const TextStyle(fontSize: 12.5),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                          ],
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _descargandoExcel
                                  ? null
                                  : () => _descargarExcel(nombreNegocio),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppTheme.violet,
                                side: const BorderSide(color: AppTheme.violet),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              icon: const Icon(
                                Icons.download_rounded,
                                size: 17,
                              ),
                              label: Text(
                                _descargandoExcel
                                    ? 'Generando...'
                                    : 'Exportar Excel',
                                style: const TextStyle(fontSize: 12.5),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      if (estaBloqueado) ...[
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(11),
                          margin: const EdgeInsets.only(bottom: 8),
                          decoration: BoxDecoration(
                            color: AppTheme.redSoft(context),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: AppTheme.redOf(context).withValues(alpha: 0.35),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    Icons.block_rounded,
                                    color: AppTheme.redOf(context),
                                    size: 16,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    'CUENTA BLOQUEADA',
                                    style: TextStyle(
                                      color: AppTheme.redOf(context),
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                              if (motivoBloqueo.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(
                                  'Motivo: $motivoBloqueo',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AppTheme.textPrimary(context),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            onPressed: _procesandoBloqueo
                                ? null
                                : () => _confirmarDesbloquearCuenta(
                                      adminData,
                                      nombreNegocio,
                                    ),
                            style: FilledButton.styleFrom(
                              backgroundColor: AppTheme.green,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            icon: const Icon(Icons.lock_open_rounded, size: 17),
                            label: Text(
                              _procesandoBloqueo
                                  ? 'Procesando...'
                                  : 'Desbloquear cuenta',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      ] else
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: _procesandoBloqueo
                                ? null
                                : () => _confirmarBloquearCuenta(
                                      adminData,
                                      nombreNegocio,
                                    ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFFC62828),
                              side: const BorderSide(
                                color: Color(0xFFC62828),
                                width: 1.3,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            icon: const Icon(Icons.block_rounded, size: 17),
                            label: Text(
                              _procesandoBloqueo
                                  ? 'Procesando...'
                                  : 'Bloquear cuenta',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),

              Padding(
                padding: const EdgeInsets.fromLTRB(18, 6, 18, 8),
                child: Text(
                  'Historial de reportes semanales',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textPrimary(context),
                  ),
                ),
              ),

              Expanded(
                child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  stream:
                      WeeklyReportService.streamReportesDeTienda(widget.adminId),
                  builder: (context, snapReportes) {
                    final reportes = <Map<String, dynamic>>[];
                    final idsVistos = <String>{};

                    for (final doc in snapReportes.data?.docs ?? const []) {
                      idsVistos.add(doc.id);
                      reportes.add({'id': doc.id, ...doc.data()});
                    }
                    for (final r in respaldoLocal) {
                      final rId = r['id']?.toString() ?? '';
                      if (rId.isNotEmpty && !idsVistos.contains(rId)) {
                        reportes.add(r);
                      }
                    }

                    reportes.sort(
                      (a, b) => _ordenFecha(b).compareTo(_ordenFecha(a)),
                    );

                    if (reportes.isEmpty) {
                      return const Center(
                        child: Padding(
                          padding: EdgeInsets.all(24),
                          child: Text(
                            'Este emprendimiento aún no ha enviado reportes semanales.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: AppTheme.muted,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      );
                    }

                    return ListView.separated(
                      padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
                      itemCount: reportes.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (_, i) {
                        final rep = reportes[i];
                        final repId = rep['id']?.toString() ?? '';
                        final revisado = rep['revisado'] == true;
                        final total =
                            (rep['total_vendido'] as num?)?.toDouble() ?? 0.0;
                        final cant =
                            (rep['cantidad_ventas'] as num?)?.toInt() ?? 0;

                        return Material(
                          color: AppTheme.surface(context),
                          borderRadius: BorderRadius.circular(16),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: () => _verDetalleReporte(
                              rep,
                              repId,
                              nombreNegocio,
                            ),
                            child: Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: AppTheme.borderOf(context)),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 42,
                                    height: 42,
                                    decoration: BoxDecoration(
                                      color: revisado
                                          ? AppTheme.greenSoft(context)
                                          : AppTheme.accentSoft(context),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Icon(
                                      revisado
                                          ? Icons.verified_rounded
                                          : Icons.description_outlined,
                                      color: revisado
                                          ? AppTheme.greenOf(context)
                                          : AppTheme.accent(context),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '${_fmtFecha(rep['fecha_inicio'])} → ${_fmtFecha(rep['fecha_fin'])}',
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 13.5,
                                            color: AppTheme.textPrimary(context),
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          'Total: \$${total.toStringAsFixed(2)} · $cant ventas',
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            color: AppTheme.textPrimary(context),
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          revisado
                                              ? 'Revisado por ${rep['revisado_por'] ?? 'Administrador'}'
                                              : 'Pendiente de revisión',
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w600,
                                            color: revisado
                                                ? AppTheme.green
                                                : const Color(0xFFE65100),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const Icon(
                                    Icons.chevron_right_rounded,
                                    color: AppTheme.muted,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
