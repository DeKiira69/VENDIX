import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../models/administrador_model.dart';
import '../../services/weekly_report_service.dart';
import '../../theme/app_theme.dart';

/// Modal de resumen y confirmación para enviar el Reporte Semanal de ventas
/// a Soporte Técnico desde la pantalla Secretarios del emprendedor.
class SendWeeklyReportDialog extends StatefulWidget {
  final AdministradorModel admin;
  final Map<String, dynamic> adminData;

  const SendWeeklyReportDialog({
    super.key,
    required this.admin,
    required this.adminData,
  });

  static Future<void> mostrar(
    BuildContext context, {
    required AdministradorModel admin,
    required Map<String, dynamic> adminData,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => SendWeeklyReportDialog(
        admin: admin,
        adminData: adminData,
      ),
    );
  }

  @override
  State<SendWeeklyReportDialog> createState() => _SendWeeklyReportDialogState();
}

class _SendWeeklyReportDialogState extends State<SendWeeklyReportDialog> {
  final _notasCtrl = TextEditingController();
  late Future<ResumenReporteSemanal> _resumenFuture;
  bool _enviando = false;

  @override
  void initState() {
    super.initState();
    final estado = WeeklyReportService.calcularEstadoSemanal(widget.adminData);
    final nombreTienda = widget.admin.nombreEmprendimiento.trim().isNotEmpty
        ? widget.admin.nombreEmprendimiento.trim()
        : (widget.adminData['nombreEmprendimiento']?.toString().trim() ??
            'Mi Emprendimiento');

    _resumenFuture = WeeklyReportService.construirResumenPeriodo(
      adminId: widget.admin.id,
      nombreEmprendimiento: nombreTienda,
      nombreUsuario: widget.admin.nombreCompleto,
      ultimoReporte: estado.ultimoReporte,
    );
  }

  @override
  void dispose() {
    _notasCtrl.dispose();
    super.dispose();
  }

  String _fmtFecha(DateTime dt) {
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    return '$d/$m/${dt.year}';
  }

  Future<void> _confirmarEnvio(ResumenReporteSemanal resumen) async {
    if (_enviando) return;
    setState(() => _enviando = true);

    try {
      final nombreTienda = widget.admin.nombreEmprendimiento.trim().isNotEmpty
          ? widget.admin.nombreEmprendimiento.trim()
          : (widget.adminData['nombreEmprendimiento']?.toString().trim() ??
              'Mi Emprendimiento');

      await WeeklyReportService.enviarReporteSemanal(
        adminId: widget.admin.id,
        nombreEmprendimiento: nombreTienda,
        nombreEmprendedor: widget.admin.nombreCompleto,
        resumen: resumen,
        notas: _notasCtrl.text.trim(),
      );

      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Reporte enviado correctamente a Soporte Técnico'),
          backgroundColor: AppTheme.green,
          behavior: SnackBarBehavior.floating,
          duration: Duration(seconds: 4),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al enviar reporte: $e'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  Widget _kpiBox(String titulo, String valor, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withValues(alpha: 0.2)),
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
            const SizedBox(height: 4),
            Text(
              valor,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: AppTheme.dark,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.88,
      ),
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 14,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      child: FutureBuilder<ResumenReporteSemanal>(
        future: _resumenFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const SizedBox(
              height: 240,
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(color: AppTheme.violet),
                    SizedBox(height: 12),
                    Text(
                      'Recopilando ventas del periodo semanal...',
                      style: TextStyle(color: AppTheme.muted, fontSize: 13),
                    ),
                  ],
                ),
              ),
            );
          }

          if (snapshot.hasError || !snapshot.hasData) {
            return SizedBox(
              height: 220,
              child: Center(
                child: Text(
                  'No se pudo generar el resumen: ${snapshot.error}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.red),
                ),
              ),
            );
          }

          final resumen = snapshot.data!;

          return SingleChildScrollView(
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
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF0E9FC),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.assignment_turned_in_outlined,
                        color: AppTheme.violet,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Reporte Semanal a Soporte',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.dark,
                            ),
                          ),
                          Text(
                            'Periodo: ${_fmtFecha(resumen.fechaInicio)} → ${_fmtFecha(resumen.fechaFin)}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppTheme.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close_rounded),
                      color: AppTheme.muted,
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // KPIs del periodo
                Row(
                  children: [
                    _kpiBox(
                      'Total vendido',
                      '\$${resumen.totalVendido.toStringAsFixed(2)}',
                      AppTheme.violet,
                    ),
                    const SizedBox(width: 10),
                    _kpiBox(
                      'Ventas / Pedidos',
                      '${resumen.cantidadVentas} (${resumen.prendasVendidas} u.)',
                      const Color(0xFF1565C0),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    _kpiBox(
                      'Total cobrado',
                      '\$${resumen.totalCobrado.toStringAsFixed(2)}',
                      AppTheme.green,
                    ),
                    const SizedBox(width: 10),
                    _kpiBox(
                      'Pendiente',
                      '\$${resumen.totalPendiente.toStringAsFixed(2)}',
                      const Color(0xFFE65100),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Listado resumido de ventas
                Text(
                  'Ventas del periodo (${resumen.ventasResumen.length})',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.dark,
                  ),
                ),
                const SizedBox(height: 8),
                if (resumen.ventasResumen.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFAF8FC),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppTheme.border),
                    ),
                    child: const Text(
                      'No se registraron ventas en este periodo. Igual puedes enviar el reporte para mantener al día tu seguimiento semanal.',
                      style: TextStyle(fontSize: 12, color: AppTheme.muted),
                    ),
                  )
                else
                  Container(
                    constraints: const BoxConstraints(maxHeight: 160),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFAF8FC),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppTheme.border),
                    ),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: resumen.ventasResumen.length,
                      separatorBuilder: (_, _) =>
                          const Divider(height: 1, color: AppTheme.border),
                      itemBuilder: (_, i) {
                        final v = resumen.ventasResumen[i];
                        final ts = v['fecha'];
                        final fechaStr = ts is Timestamp
                            ? _fmtFecha(ts.toDate())
                            : '';
                        return ListTile(
                          dense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 2,
                          ),
                          title: Text(
                            '${v['prendaNombre']} × ${v['cantidad']}',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          subtitle: Text(
                            '${v['clienteNombre']} · $fechaStr',
                            style: const TextStyle(fontSize: 11),
                          ),
                          trailing: Text(
                            '\$${(v['subtotal'] as num).toDouble().toStringAsFixed(2)}',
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

                const SizedBox(height: 14),
                const Text(
                  'Notas o comentarios para Soporte (opcional)',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.dark,
                  ),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _notasCtrl,
                  maxLines: 2,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    hintText: 'Ej. Semana con 2 transmisiones en vivo...',
                    filled: true,
                    fillColor: const Color(0xFFFAF8FC),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: AppTheme.border),
                    ),
                  ),
                ),
                const SizedBox(height: 18),

                SizedBox(
                  height: 52,
                  child: FilledButton.icon(
                    onPressed: _enviando ? null : () => _confirmarEnvio(resumen),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.violet,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: _enviando
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.send_rounded, size: 18),
                    label: Text(
                      _enviando
                          ? 'Enviando reporte...'
                          : 'Confirmar y enviar reporte a soporte',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14.5,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
