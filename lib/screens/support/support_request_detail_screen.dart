import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../services/support_service.dart';
import '../../theme/app_theme.dart';

/// Vista de detalle completa para Soporte Técnico:
/// - Datos del emprendimiento y del emprendedor
/// - Número de cédula con copiado rápido
/// - Giro / razón del negocio y descripción
/// - Visor de fotos de la cédula (Frontal y Reverso) con zoom en pantalla completa
/// - Checklist obligatorio (Políticas + Negocio legal)
/// - Acciones: Aprobar, Solicitar actualización (Corrección) y Rechazar con motivos rápidos
class SupportRequestDetailScreen extends StatefulWidget {
  final String adminDocId;
  final Map<String, dynamic> dataInicial;

  const SupportRequestDetailScreen({
    super.key,
    required this.adminDocId,
    required this.dataInicial,
  });

  @override
  State<SupportRequestDetailScreen> createState() =>
      _SupportRequestDetailScreenState();
}

class _SupportRequestDetailScreenState
    extends State<SupportRequestDetailScreen> {
  late bool _cumplePoliticas;
  late bool _esNegocioLegal;
  final TextEditingController _motivoController = TextEditingController();
  bool _procesando = false;

  @override
  void initState() {
    super.initState();
    _cumplePoliticas = widget.dataInicial['validacion_politicas'] == true;
    _esNegocioLegal = widget.dataInicial['validacion_legal'] == true;
    final motivoPrevio =
        widget.dataInicial['motivo_rechazo']?.toString().trim() ?? '';
    if (motivoPrevio.isNotEmpty) {
      _motivoController.text = motivoPrevio;
    }
  }

  @override
  void dispose() {
    _motivoController.dispose();
    super.dispose();
  }

  String _formatearFecha(dynamic valor) {
    if (valor is Timestamp) {
      final dt = valor.toDate();
      final d = dt.day.toString().padLeft(2, '0');
      final m = dt.month.toString().padLeft(2, '0');
      final y = dt.year;
      final hh = dt.hour.toString().padLeft(2, '0');
      final mm = dt.minute.toString().padLeft(2, '0');
      return '$d/$m/$y · $hh:$mm';
    }
    return 'Sin fecha registrada';
  }

  void _abrirVisorZoom({required String titulo, required String url}) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.92),
      builder: (ctx) => Dialog.fullscreen(
        backgroundColor: Colors.black,
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.pop(ctx),
                      icon: const Icon(Icons.close_rounded, color: Colors.white),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            titulo,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                          const Text(
                            'Pellizca para hacer zoom y revisar legibilidad',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: InteractiveViewer(
                  minScale: 0.8,
                  maxScale: 5.0,
                  child: Center(
                    child: Image.network(
                      url,
                      fit: BoxFit.contain,
                      loadingBuilder: (_, child, progress) {
                        if (progress == null) return child;
                        return const CircularProgressIndicator(
                          color: Colors.white,
                        );
                      },
                      errorBuilder: (_, _, _) => const Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.broken_image_outlined,
                            color: Colors.white70,
                            size: 48,
                          ),
                          SizedBox(height: 8),
                          Text(
                            'No se pudo cargar la imagen.',
                            style: TextStyle(color: Colors.white70),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _aprobar(Map<String, dynamic> dataActual) async {
    if (!_cumplePoliticas || !_esNegocioLegal || _procesando) return;

    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Aprobar emprendimiento',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        content: const Text(
          'Confirmas que este emprendimiento cumple las políticas internas de VendiX y es un negocio legal. Al aprobar, el emprendedor recibirá una notificación y acceso inmediato a su panel.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.green),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Confirmar aprobación'),
          ),
        ],
      ),
    );

    if (confirmar != true || !mounted) return;

    setState(() => _procesando = true);
    try {
      await SupportService.aprobarSolicitud(
        adminDocId: widget.adminDocId,
        dataSolicitud: dataActual,
        cumplePoliticas: _cumplePoliticas,
        esNegocioLegal: _esNegocioLegal,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Emprendimiento aprobado y notificado correctamente.'),
          backgroundColor: AppTheme.green,
          behavior: SnackBarBehavior.floating,
        ),
      );
      Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('No se pudo aprobar: $e'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _procesando = false);
    }
  }

  /// Diálogo reutilizable con motivos rápidos seleccionables + comentario
  /// personalizado para Solicitar actualización o Rechazar solicitud.
  Future<void> _mostrarDialogoMotivo({
    required Map<String, dynamic> dataActual,
    required bool esRechazoDefinitivo,
  }) async {
    if (_procesando) return;

    final seleccionados = <String>{};
    final comentarioCtrl = TextEditingController();
    String? errorLocal;

    final motivoFinal = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (sheetCtx, setModalState) {
          final colorAccion =
              esRechazoDefinitivo ? Colors.red : const Color(0xFFE65100);
          return Container(
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 16,
              bottom: MediaQuery.of(sheetCtx).viewInsets.bottom + 22,
            ),
            decoration: BoxDecoration(
              color: AppTheme.surface(sheetCtx),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            ),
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
                        color: AppTheme.borderOf(sheetCtx),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    esRechazoDefinitivo
                        ? 'Rechazar solicitud'
                        : 'Solicitar actualización de datos',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: colorAccion,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    esRechazoDefinitivo
                        ? 'Selecciona uno o más motivos rápidos y/o escribe una observación obligatoria:'
                        : 'El emprendedor recibirá una notificación con el motivo exacto para corregir y reenviar:',
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppTheme.muted,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: SupportService.motivosRapidos.map((motivo) {
                      final activo = seleccionados.contains(motivo);
                      return FilterChip(
                        label: Text(
                          motivo,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: activo ? Colors.white : AppTheme.textPrimary(sheetCtx),
                          ),
                        ),
                        selected: activo,
                        selectedColor: colorAccion,
                        checkmarkColor: Colors.white,
                        backgroundColor: AppTheme.surfaceAlt(sheetCtx),
                        side: BorderSide(
                          color: activo ? colorAccion : AppTheme.borderOf(sheetCtx),
                        ),
                        onSelected: (val) {
                          setModalState(() {
                            if (val) {
                              seleccionados.add(motivo);
                            } else {
                              seleccionados.remove(motivo);
                            }
                            errorLocal = null;
                          });
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Comentario adicional (opcional si elegiste un motivo rápido)',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textPrimary(sheetCtx),
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: comentarioCtrl,
                    maxLines: 3,
                    minLines: 2,
                    textCapitalization: TextCapitalization.sentences,
                    onChanged: (_) {
                      if (errorLocal != null) {
                        setModalState(() => errorLocal = null);
                      }
                    },
                    decoration: InputDecoration(
                      hintText: 'Detalles adicionales para el emprendedor...',
                      filled: true,
                      fillColor: AppTheme.surfaceAlt(sheetCtx),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: AppTheme.borderOf(sheetCtx)),
                      ),
                    ),
                  ),
                  if (errorLocal != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      errorLocal!,
                      style: const TextStyle(
                        color: Colors.red,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  SizedBox(
                    height: 50,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: colorAccion,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: () {
                        final partes = <String>[
                          ...seleccionados,
                          if (comentarioCtrl.text.trim().isNotEmpty)
                            comentarioCtrl.text.trim(),
                        ];
                        if (partes.isEmpty) {
                          setModalState(() {
                            errorLocal =
                                'Selecciona al menos un motivo rápido o escribe una observación.';
                          });
                          return;
                        }
                        Navigator.pop(sheetCtx, partes.join('. '));
                      },
                      child: Text(
                        esRechazoDefinitivo
                            ? 'Confirmar rechazo'
                            : 'Enviar solicitud de corrección',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );

    Future.delayed(const Duration(milliseconds: 300), comentarioCtrl.dispose);

    if (motivoFinal == null || motivoFinal.trim().isEmpty || !mounted) return;

    setState(() => _procesando = true);
    try {
      if (esRechazoDefinitivo) {
        await SupportService.rechazarSolicitud(
          adminDocId: widget.adminDocId,
          dataSolicitud: dataActual,
          motivoRechazo: motivoFinal,
          cumplePoliticas: _cumplePoliticas,
          esNegocioLegal: _esNegocioLegal,
        );
      } else {
        await SupportService.solicitarActualizacion(
          adminDocId: widget.adminDocId,
          dataSolicitud: dataActual,
          motivoObservacion: motivoFinal,
          cumplePoliticas: _cumplePoliticas,
          esNegocioLegal: _esNegocioLegal,
        );
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            esRechazoDefinitivo
                ? 'Solicitud rechazada y notificación enviada al emprendedor.'
                : 'Se notificó al emprendedor para actualizar sus datos.',
          ),
          backgroundColor:
              esRechazoDefinitivo ? Colors.red : const Color(0xFFE65100),
          behavior: SnackBarBehavior.floating,
        ),
      );
      Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al procesar la acción: $e'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _procesando = false);
    }
  }

  Widget _badgeEstado(String estado) {
    Color bg;
    Color fg;
    String texto;
    IconData icono;

    switch (estado) {
      case 'aprobado':
        bg = AppTheme.greenSoft(context);
        fg = AppTheme.greenOf(context);
        texto = 'Aprobado';
        icono = Icons.verified_rounded;
        break;
      case 'requiere_actualizacion':
        bg = AppTheme.orangeSoft(context);
        fg = AppTheme.orangeOf(context);
        texto = 'Requiere actualización';
        icono = Icons.edit_document;
        break;
      case 'rechazado':
        bg = AppTheme.redSoft(context);
        fg = AppTheme.redOf(context);
        texto = 'Rechazado';
        icono = Icons.cancel_rounded;
        break;
      case 'bloqueado':
        bg = AppTheme.redSoft(context);
        fg = AppTheme.redOf(context);
        texto = 'Bloqueado';
        icono = Icons.block_rounded;
        break;
      case 'cancelado':
        bg = AppTheme.surfaceAlt(context);
        fg = AppTheme.textMuted(context);
        texto = 'Cancelado';
        icono = Icons.cancel_schedule_send_rounded;
        break;
      default:
        bg = AppTheme.accentSoft(context);
        fg = AppTheme.accent(context);
        texto = 'Pendiente';
        icono = Icons.hourglass_top_rounded;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icono, size: 15, color: fg),
          const SizedBox(width: 6),
          Text(
            texto,
            style: TextStyle(
              color: fg,
              fontWeight: FontWeight.bold,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _filaDato(
    IconData icono,
    String etiqueta,
    String valor, {
    Widget? trailing,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icono, size: 18, color: AppTheme.violet),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  etiqueta,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textMuted(context),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  valor.isNotEmpty ? valor : 'No registrado',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textPrimary(context),
                  ),
                ),
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }

  Widget _buildMiniaturaCedula({
    required String titulo,
    required String url,
  }) {
    return Expanded(
      child: InkWell(
        onTap: url.isNotEmpty
            ? () => _abrirVisorZoom(titulo: titulo, url: url)
            : null,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: AppTheme.surfaceAlt(context),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppTheme.borderOf(context)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                titulo,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.textPrimary(context),
                ),
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: AspectRatio(
                  aspectRatio: 16 / 10,
                  child: url.isNotEmpty
                      ? Stack(
                          fit: StackFit.expand,
                          children: [
                            Image.network(
                              url,
                              fit: BoxFit.cover,
                              loadingBuilder: (_, child, progress) {
                                if (progress == null) return child;
                                return const Center(
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: AppTheme.violet,
                                  ),
                                );
                              },
                              errorBuilder: (_, _, _) => const Center(
                                child: Icon(
                                  Icons.broken_image_outlined,
                                  color: AppTheme.muted,
                                ),
                              ),
                            ),
                            Positioned(
                              right: 6,
                              bottom: 6,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.65),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.zoom_in_rounded,
                                      size: 13,
                                      color: Colors.white,
                                    ),
                                    SizedBox(width: 3),
                                    Text(
                                      'Zoom',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        )
                      : Container(
                          color: const Color(0xFFEDE8F5),
                          child: const Center(
                            child: Text(
                              'Sin foto',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: AppTheme.muted,
                              ),
                            ),
                          ),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _confirmarBloquearCuenta(
    Map<String, dynamic> dataActual,
    String nombreNegocio,
  ) async {
    if (_procesando) return;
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

    setState(() => _procesando = true);
    try {
      await SupportService.bloquearEmprendimiento(
        adminDocId: widget.adminDocId,
        dataSolicitud: dataActual,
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
            content: Text('No se pudo bloquear: $e'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _procesando = false);
    }
  }

  Future<void> _confirmarDesbloquearCuenta(
    Map<String, dynamic> dataActual,
    String nombreNegocio,
  ) async {
    if (_procesando) return;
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
          '¿Deseas desbloquear el emprendimiento "$nombreNegocio"? El emprendedor y sus secretarios podrán operar nuevamente.',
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
    setState(() => _procesando = true);
    try {
      await SupportService.desbloquearEmprendimiento(
        adminDocId: widget.adminDocId,
        dataSolicitud: dataActual,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Cuenta desbloqueada correctamente.'),
          backgroundColor: AppTheme.green,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('No se pudo desbloquear: $e'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _procesando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final puedeAprobar = _cumplePoliticas && _esNegocioLegal && !_procesando;

    return Scaffold(
      backgroundColor: AppTheme.bg(context),
      appBar: AppBar(
        title: const Text('Revisión de Solicitud'),
        backgroundColor: AppTheme.bg(context),
        foregroundColor: AppTheme.textPrimary(context),
        elevation: 0,
      ),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection('emprendedores')
            .doc(widget.adminDocId)
            .snapshots(),
        builder: (context, snapshot) {
          final data = snapshot.data?.data() ?? widget.dataInicial;
          final estado = SupportService.obtenerEstadoValidacion(data);
          final nombreNegocio = (data['nombreEmprendimiento'] ??
                  data['emprendimiento'] ??
                  'Sin nombre de negocio')
              .toString()
              .trim();
          final nombre = data['nombre']?.toString().trim() ?? '';
          final apellido = data['apellido']?.toString().trim() ?? '';
          final nombreEmprendedor =
              [nombre, apellido].where((s) => s.isNotEmpty).join(' ');
          final correo = data['correo']?.toString().trim() ?? '';
          final telefono = data['telefono']?.toString().trim() ?? '';
          final cedula = data['cedula']?.toString().trim() ?? '';
          final giroNegocio = data['giroNegocio']?.toString().trim() ?? '';
          final descripcionNegocio =
              data['descripcionNegocio']?.toString().trim() ?? '';
          final cedulaFrontalUrl =
              data['cedulaFrontalUrl']?.toString().trim() ?? '';
          final cedulaReversoUrl =
              data['cedulaReversoUrl']?.toString().trim() ?? '';
          final fechaSolicitud = _formatearFecha(
            data['fecha_solicitud'] ?? data['creadoEn'],
          );
          final revisadoPor = data['revisado_por']?.toString().trim() ?? '';
          final revisadoPorNombre =
              data['revisado_por_nombre']?.toString().trim() ?? '';
          final fechaRevision = _formatearFecha(data['fecha_revision']);
          final motivoRechazo = data['motivo_rechazo']?.toString().trim() ?? '';
          final motivoBloqueo = data['motivo_bloqueo']?.toString().trim() ?? '';
          final bloqueadoPor =
              data['bloqueado_por_nombre']?.toString().trim() ?? '';
          final fechaBloqueo = _formatearFecha(data['fecha_bloqueo']);

          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 1. Datos del emprendimiento y emprendedor
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: AppTheme.cardDecoration(context, radius: 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: AppTheme.accentSoft(context),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Icon(
                              Icons.storefront_rounded,
                              color: AppTheme.accent(context),
                              size: 26,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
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
                                const SizedBox(height: 2),
                                Text(
                                  'ID: ${widget.adminDocId}',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: AppTheme.textMuted(context),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      _badgeEstado(estado),
                      Divider(height: 24, color: AppTheme.borderOf(context)),
                      _filaDato(
                        Icons.person_outline,
                        'Emprendedor',
                        nombreEmprendedor,
                      ),
                      _filaDato(
                        Icons.badge_outlined,
                        'Número de cédula',
                        cedula,
                        trailing: cedula.isNotEmpty
                            ? IconButton(
                                tooltip: 'Copiar cédula',
                                onPressed: () {
                                  Clipboard.setData(
                                    ClipboardData(text: cedula),
                                  );
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('Número de cédula copiado'),
                                      behavior: SnackBarBehavior.floating,
                                      duration: Duration(seconds: 2),
                                    ),
                                  );
                                },
                                icon: const Icon(
                                  Icons.copy_rounded,
                                  size: 18,
                                  color: AppTheme.violet,
                                ),
                              )
                            : null,
                      ),
                      _filaDato(
                        Icons.category_outlined,
                        'Razón / giro de la tienda',
                        giroNegocio,
                      ),
                      if (descripcionNegocio.isNotEmpty)
                        _filaDato(
                          Icons.description_outlined,
                          'Descripción del negocio',
                          descripcionNegocio,
                        ),
                      _filaDato(
                        Icons.email_outlined,
                        'Correo electrónico',
                        correo,
                      ),
                      _filaDato(
                        Icons.phone_outlined,
                        'Teléfono de contacto',
                        telefono,
                      ),
                      _filaDato(
                        Icons.calendar_today_outlined,
                        'Fecha de solicitud',
                        fechaSolicitud,
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                // 2. Visor de fotos de la cédula (Frontal y Reverso con zoom)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: AppTheme.cardDecoration(context, radius: 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.credit_card_rounded,
                            color: AppTheme.accent(context),
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Fotos de la cédula de identidad',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.textPrimary(context),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Toca cualquier foto para abrirla en pantalla completa y hacer zoom.',
                        style: TextStyle(fontSize: 12, color: AppTheme.textMuted(context)),
                      ),
                      const SizedBox(height: 12),
                      if (cedulaFrontalUrl.isEmpty && cedulaReversoUrl.isEmpty)
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: AppTheme.surfaceAlt(context),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppTheme.borderOf(context)),
                          ),
                          child: Text(
                            'Este registro fue creado antes del requisito de fotos de cédula (sin fotos adjuntas).',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: AppTheme.textMuted(context),
                            ),
                          ),
                        )
                      else
                        Row(
                          children: [
                            _buildMiniaturaCedula(
                              titulo: 'Cédula · Frontal',
                              url: cedulaFrontalUrl,
                            ),
                            const SizedBox(width: 10),
                            _buildMiniaturaCedula(
                              titulo: 'Cédula · Reverso',
                              url: cedulaReversoUrl,
                            ),
                          ],
                        ),
                    ],
                  ),
                ),

                // 3. Historial de última revisión si ya fue evaluada
                if (revisadoPor.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: estado == 'rechazado'
                          ? AppTheme.redSoft(context)
                          : (estado == 'requiere_actualizacion'
                              ? AppTheme.amberSoft(context)
                              : AppTheme.greenSoft(context)),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: estado == 'rechazado'
                            ? AppTheme.redOf(context).withValues(alpha: 0.35)
                            : (estado == 'requiere_actualizacion'
                                ? AppTheme.amberBorder(context)
                                : AppTheme.greenOf(context).withValues(alpha: 0.35)),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Última revisión del administrador',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.textPrimary(context),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Agente: ${revisadoPorNombre.isNotEmpty ? revisadoPorNombre : revisadoPor} ($revisadoPor)',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: AppTheme.textPrimary(context),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Fecha: $fechaRevision',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppTheme.textMuted(context),
                          ),
                        ),
                        if (motivoRechazo.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(
                            'Motivo / observación: $motivoRechazo',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: estado == 'rechazado'
                                  ? const Color(0xFFC62828)
                                  : const Color(0xFFE65100),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: 16),

                // 4. Checklist obligatorio de validación
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: AppTheme.cardDecoration(context, radius: 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.fact_check_outlined,
                            color: AppTheme.accent(context),
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Criterios obligatorios de validación',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.textPrimary(context),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Marca ambas casillas para habilitar el botón de aprobación.',
                        style: TextStyle(fontSize: 12, color: AppTheme.textMuted(context)),
                      ),
                      const SizedBox(height: 10),
                      CheckboxListTile(
                        value: _cumplePoliticas,
                        onChanged: _procesando
                            ? null
                            : (val) =>
                                setState(() => _cumplePoliticas = val ?? false),
                        activeColor: AppTheme.violet,
                        contentPadding: EdgeInsets.zero,
                        controlAffinity: ListTileControlAffinity.leading,
                        title: Text(
                          'Cumplimiento de políticas de la empresa',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13.5,
                            color: AppTheme.textPrimary(context),
                          ),
                        ),
                        subtitle: Text(
                          'Confirmo que el emprendimiento respeta las políticas internas de VendiX.',
                          style: TextStyle(fontSize: 12, color: AppTheme.textMuted(context)),
                        ),
                      ),
                      Divider(height: 12, color: AppTheme.borderOf(context)),
                      CheckboxListTile(
                        value: _esNegocioLegal,
                        onChanged: _procesando
                            ? null
                            : (val) =>
                                setState(() => _esNegocioLegal = val ?? false),
                        activeColor: AppTheme.violet,
                        contentPadding: EdgeInsets.zero,
                        controlAffinity: ListTileControlAffinity.leading,
                        title: Text(
                          'Verificación de negocio legal',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13.5,
                            color: AppTheme.textPrimary(context),
                          ),
                        ),
                        subtitle: Text(
                          'Confirmo que se trata de un negocio legal y lícito.',
                          style: TextStyle(fontSize: 12, color: AppTheme.textMuted(context)),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                // 5. Bloqueo / Desbloqueo para emprendimientos aprobados o bloqueados
                if (estado == 'bloqueado') ...[
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppTheme.redSoft(context),
                      borderRadius: BorderRadius.circular(18),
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
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Emprendimiento bloqueado',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.redOf(context),
                              ),
                            ),
                          ],
                        ),
                        if (bloqueadoPor.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(
                            'Bloqueado por: $bloqueadoPor',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: AppTheme.textPrimary(context),
                            ),
                          ),
                        ],
                        if (fechaBloqueo != 'Sin fecha registrada') ...[
                          const SizedBox(height: 2),
                          Text(
                            'Fecha: $fechaBloqueo',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppTheme.textMuted(context),
                            ),
                          ),
                        ],
                        const SizedBox(height: 6),
                        Text(
                          motivoBloqueo.isNotEmpty
                              ? 'Motivo: $motivoBloqueo'
                              : 'Sin motivo especificado.',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.redOf(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 52,
                    child: FilledButton.icon(
                      onPressed: _procesando
                          ? null
                          : () => _confirmarDesbloquearCuenta(
                                data,
                                nombreNegocio,
                              ),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppTheme.green,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: const Icon(Icons.lock_open_rounded),
                      label: const Text(
                        'Desbloquear cuenta',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                ] else if (estado == 'aprobado') ...[
                  SizedBox(
                    height: 52,
                    child: FilledButton.icon(
                      onPressed: _procesando
                          ? null
                          : () => _confirmarBloquearCuenta(data, nombreNegocio),
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFFC62828),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: const Icon(Icons.block_rounded),
                      label: const Text(
                        'Bloquear cuenta',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                ],

                // 6. Botones de decisión: Aprobar, Solicitar actualización, Rechazar
                SizedBox(
                  height: 52,
                  child: FilledButton.icon(
                    onPressed: puedeAprobar ? () => _aprobar(data) : null,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.green,
                      disabledBackgroundColor: const Color(0xFFDCD6E6),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: _procesando
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.check_circle_outline),
                    label: const Text(
                      'Aprobar emprendimiento',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 50,
                  child: OutlinedButton.icon(
                    onPressed: _procesando
                        ? null
                        : () => _mostrarDialogoMotivo(
                              dataActual: data,
                              esRechazoDefinitivo: false,
                            ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFE65100),
                      side: const BorderSide(
                        color: Color(0xFFE65100),
                        width: 1.4,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: const Icon(Icons.edit_note_rounded),
                    label: const Text(
                      'Solicitar actualización (Corrección)',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 50,
                  child: OutlinedButton.icon(
                    onPressed: _procesando
                        ? null
                        : () => _mostrarDialogoMotivo(
                              dataActual: data,
                              esRechazoDefinitivo: true,
                            ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red,
                      side: const BorderSide(color: Colors.red, width: 1.4),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: const Icon(Icons.cancel_outlined),
                    label: const Text(
                      'Rechazar solicitud',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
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
