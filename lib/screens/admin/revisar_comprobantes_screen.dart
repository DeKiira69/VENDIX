import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../services/client_service.dart';
import '../../services/comprobante_service.dart';
import '../../theme/app_theme.dart';

/// Pantalla de bandeja «Comprobantes de pago» para el Administrador o Secretario.
/// Permite filtrar por Pendientes, Confirmados y Rechazados y abrir el detalle
/// para confirmar, registrar pago, vincular a pago existente o rechazar.
class RevisarComprobantesScreen extends StatefulWidget {
  final String adminId;

  const RevisarComprobantesScreen({super.key, required this.adminId});

  @override
  State<RevisarComprobantesScreen> createState() =>
      _RevisarComprobantesScreenState();
}

class _RevisarComprobantesScreenState extends State<RevisarComprobantesScreen> {
  String _filtro = 'pendiente'; // 'pendiente', 'confirmado', 'rechazado'

  String _fmtFecha(dynamic valor) {
    final dt = valor is Timestamp
        ? valor.toDate()
        : (valor is DateTime ? valor : DateTime.now());
    const meses = [
      'ene',
      'feb',
      'mar',
      'abr',
      'may',
      'jun',
      'jul',
      'ago',
      'sep',
      'oct',
      'nov',
      'dic',
    ];
    return '${dt.day} ${meses[dt.month - 1]}. ${dt.year}';
  }

  Widget _buildTab(String valor, String titulo, int conteo) {
    final activo = _filtro == valor;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _filtro = valor),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
          decoration: BoxDecoration(
            color: activo ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            boxShadow: activo
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.05),
                      blurRadius: 5,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                titulo,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: activo ? AppTheme.violet : AppTheme.muted,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '$conteo',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: activo ? AppTheme.dark : AppTheme.muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: const Text('Comprobantes de pago'),
        backgroundColor: AppTheme.background,
        foregroundColor: AppTheme.dark,
        elevation: 0,
      ),
      body: StreamBuilder<List<Map<String, dynamic>>>(
        stream: ComprobanteService.streamComprobantesTienda(widget.adminId),
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting && !snap.hasData) {
            return const Center(
              child: CircularProgressIndicator(color: AppTheme.violet),
            );
          }

          final todos = snap.data ?? [];
          final cPend = todos.where((c) => c['estado'] == 'pendiente').length;
          final cConf = todos.where((c) => c['estado'] == 'confirmado').length;
          final cRech = todos.where((c) => c['estado'] == 'rechazado').length;

          final filtrados =
              todos.where((c) => c['estado'] == _filtro).toList();

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF0EBF8),
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Row(
                    children: [
                      _buildTab('pendiente', 'Pendientes', cPend),
                      _buildTab('confirmado', 'Confirmados', cConf),
                      _buildTab('rechazado', 'Rechazados', cRech),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: filtrados.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            _filtro == 'pendiente'
                                ? 'No hay comprobantes pendientes de revisión.'
                                : _filtro == 'confirmado'
                                    ? 'Aún no hay comprobantes confirmados.'
                                    : 'No hay comprobantes rechazados.',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: AppTheme.muted,
                              fontSize: 13.5,
                            ),
                          ),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                        itemCount: filtrados.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (_, i) {
                          final comp = filtrados[i];
                          final id = comp['id']?.toString() ?? '';
                          final clienteNombre =
                              comp['clienteNombre']?.toString() ?? 'Cliente';
                          final metodo =
                              comp['metodoPago']?.toString() ?? 'Transferencia';
                          final monto = ClientService.numero(comp['monto']);
                          final pagoId =
                              comp['pagoId']?.toString().trim() ?? '';
                          final fecha = _fmtFecha(comp['creadoEn']);

                          return Material(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(16),
                              onTap: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        RevisarComprobanteDetalleScreen(
                                      comprobanteId: id,
                                      dataInicial: comp,
                                    ),
                                  ),
                                );
                              },
                              child: Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(color: AppTheme.border),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 42,
                                      height: 42,
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFF0E9FC),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: const Icon(
                                        Icons.receipt_long_outlined,
                                        color: AppTheme.violet,
                                        size: 21,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            clienteNombre,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 14,
                                              color: AppTheme.dark,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            '$metodo · $fecha · $id',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 11.5,
                                              color: AppTheme.muted,
                                            ),
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            pagoId.isNotEmpty
                                                ? 'Vinculado a pago $pagoId'
                                                : 'Pendiente de registrar pago',
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                              color: pagoId.isNotEmpty
                                                  ? AppTheme.green
                                                  : const Color(0xFFD98200),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.end,
                                      children: [
                                        Text(
                                          '\$${monto.toStringAsFixed(2)}',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 14.5,
                                            color: AppTheme.violet,
                                          ),
                                        ),
                                        const Icon(
                                          Icons.chevron_right_rounded,
                                          color: AppTheme.muted,
                                          size: 18,
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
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

/// Vista de detalle «Revisar comprobante» para verificar la imagen y ejecutar
/// acciones según Flujo A (con `pagoId`) o Flujo B (sin `pagoId`).
class RevisarComprobanteDetalleScreen extends StatefulWidget {
  final String comprobanteId;
  final Map<String, dynamic> dataInicial;

  const RevisarComprobanteDetalleScreen({
    super.key,
    required this.comprobanteId,
    required this.dataInicial,
  });

  @override
  State<RevisarComprobanteDetalleScreen> createState() =>
      _RevisarComprobanteDetalleScreenState();
}

class _RevisarComprobanteDetalleScreenState
    extends State<RevisarComprobanteDetalleScreen> {
  bool _procesando = false;

  String _fmtFecha(dynamic valor) {
    final dt = valor is Timestamp
        ? valor.toDate()
        : (valor is DateTime ? valor : DateTime.now());
    const meses = [
      'ene',
      'feb',
      'mar',
      'abr',
      'may',
      'jun',
      'jul',
      'ago',
      'sep',
      'oct',
      'nov',
      'dic',
    ];
    return '${dt.day} ${meses[dt.month - 1]}. ${dt.year}';
  }

  void _abrirZoom(String url) {
    if (url.isEmpty) return;
    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.92),
      builder: (ctx) => Dialog.fullscreen(
        backgroundColor: Colors.black,
        child: SafeArea(
          child: Column(
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: IconButton(
                  onPressed: () => Navigator.pop(ctx),
                  icon: const Icon(Icons.close_rounded, color: Colors.white),
                ),
              ),
              Expanded(
                child: InteractiveViewer(
                  minScale: 0.8,
                  maxScale: 5.0,
                  child: Center(
                    child: Image.network(url, fit: BoxFit.contain),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _confirmarFlujoA(Map<String, dynamic> data) async {
    if (_procesando) return;
    setState(() => _procesando = true);
    try {
      await ComprobanteService.confirmarComprobanteDePagoExistente(
        comprobanteId: widget.comprobanteId,
        comprobanteData: data,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Comprobante confirmado para el pago existente.'),
          backgroundColor: AppTheme.green,
          behavior: SnackBarBehavior.floating,
        ),
      );
      Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _procesando = false);
    }
  }

  Future<void> _confirmarYRegistrarFlujoB(Map<String, dynamic> data) async {
    if (_procesando) return;
    setState(() => _procesando = true);
    try {
      final pagoId = await ComprobanteService.confirmarYRegistrarPago(
        comprobanteId: widget.comprobanteId,
        comprobanteData: data,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Pago $pagoId registrado y saldo actualizado.'),
          backgroundColor: AppTheme.green,
          behavior: SnackBarBehavior.floating,
        ),
      );
      Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _procesando = false);
    }
  }

  Future<void> _vincularAPagoExistente(Map<String, dynamic> data) async {
    if (_procesando) return;
    final clienteId = data['clienteId']?.toString() ?? '';
    final adminId = data['adminId']?.toString() ?? '';

    final pagos = await ComprobanteService.obtenerPagosSinComprobanteCliente(
      clienteId: clienteId,
      adminId: adminId,
    );

    if (!mounted) return;
    if (pagos.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Este cliente no tiene pagos recientes sin comprobante confirmado.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final pagoIdElegido = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Seleccionar pago existente',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.dark,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Se vinculará el comprobante sin duplicar el abono ni descontar el saldo dos veces.',
                style: TextStyle(fontSize: 12, color: AppTheme.muted),
              ),
              const SizedBox(height: 12),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: pagos.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (_, i) {
                    final p = pagos[i];
                    final pId = p['id']?.toString() ?? '';
                    final pMonto = ClientService.numero(p['monto']);
                    final pFecha = _fmtFecha(p['fecha']);
                    return ListTile(
                      title: Text(
                        '$pId · \$${pMonto.toStringAsFixed(2)}',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Text('$pFecha · ${p['formaPago'] ?? ''}'),
                      trailing: const Icon(
                        Icons.link_rounded,
                        color: AppTheme.violet,
                      ),
                      onTap: () => Navigator.pop(ctx, pId),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );

    if (pagoIdElegido == null || pagoIdElegido.isEmpty || !mounted) return;

    setState(() => _procesando = true);
    try {
      await ComprobanteService.vincularAPagoExistente(
        comprobanteId: widget.comprobanteId,
        comprobanteData: data,
        pagoId: pagoIdElegido,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Comprobante vinculado al pago $pagoIdElegido.'),
          backgroundColor: AppTheme.green,
          behavior: SnackBarBehavior.floating,
        ),
      );
      Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _procesando = false);
    }
  }

  Future<void> _rechazar(Map<String, dynamic> data) async {
    if (_procesando) return;
    final ctrl = TextEditingController();
    String? errorLocal;

    final motivo = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text(
            'Rechazar comprobante',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Indica el motivo del rechazo para notificar al cliente:',
                style: TextStyle(fontSize: 13, color: AppTheme.muted),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: ctrl,
                maxLines: 3,
                minLines: 2,
                textCapitalization: TextCapitalization.sentences,
                onChanged: (_) {
                  if (errorLocal != null) setModal(() => errorLocal = null);
                },
                decoration: InputDecoration(
                  hintText: 'Ej. La imagen está borrosa o el monto no coincide.',
                  errorText: errorLocal,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.red),
              onPressed: () {
                if (ctrl.text.trim().isEmpty) {
                  setModal(() => errorLocal = 'Ingresa un motivo.');
                  return;
                }
                Navigator.pop(ctx, ctrl.text.trim());
              },
              child: const Text('Confirmar rechazo'),
            ),
          ],
        ),
      ),
    );

    Future.delayed(const Duration(milliseconds: 300), ctrl.dispose);

    if (motivo == null || motivo.trim().isEmpty || !mounted) return;

    setState(() => _procesando = true);
    try {
      await ComprobanteService.rechazarComprobante(
        comprobanteId: widget.comprobanteId,
        comprobanteData: data,
        motivo: motivo,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Comprobante rechazado y cliente notificado.'),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
        ),
      );
      Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _procesando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: const Text('Revisar comprobante'),
        backgroundColor: AppTheme.background,
        foregroundColor: AppTheme.dark,
        elevation: 0,
      ),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection(ComprobanteService.coleccion)
            .doc(widget.comprobanteId)
            .snapshots(),
        builder: (context, snap) {
          final data = snap.data?.data() ?? widget.dataInicial;
          final clienteNombre =
              data['clienteNombre']?.toString().trim() ?? 'Cliente';
          final monto = ClientService.numero(data['monto']);
          final metodo =
              data['metodoPago']?.toString() ?? 'Transferencia bancaria';
          final fecha = _fmtFecha(data['creadoEn']);
          final estado = data['estado']?.toString() ?? 'pendiente';
          final url = data['comprobanteUrl']?.toString().trim() ?? '';
          final obs = data['observacion']?.toString().trim() ?? '';
          final pagoId = data['pagoId']?.toString().trim() ?? '';
          final motivoRechazo = data['motivoRechazo']?.toString().trim() ?? '';
          final revisadoPorNombre =
              data['revisadoPorNombre']?.toString().trim() ?? '';
          final revisadoPorRol =
              data['revisadoPorRol']?.toString().trim() ?? '';

          Color estadoColor = const Color(0xFFD98200);
          String estadoLabel = 'Pendiente de revisión';
          if (estado == 'confirmado') {
            estadoColor = AppTheme.green;
            estadoLabel = 'Pago confirmado';
          } else if (estado == 'rechazado') {
            estadoColor = Colors.red;
            estadoLabel = 'Rechazado';
          }

          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 30),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Card 1: Datos principales
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppTheme.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Cliente',
                        style: TextStyle(fontSize: 12, color: AppTheme.muted),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        clienteNombre,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.dark,
                        ),
                      ),
                      const Divider(height: 22, color: AppTheme.border),
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Monto informado',
                              style: TextStyle(
                                fontSize: 13,
                                color: AppTheme.muted,
                              ),
                            ),
                          ),
                          Text(
                            '\$${monto.toStringAsFixed(2)}',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.violet,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '$metodo · $fecha',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.muted,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        estadoLabel,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.bold,
                          color: estadoColor,
                        ),
                      ),
                      if (pagoId.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          'Pago vinculado: $pagoId',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.dark,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // Card 2: Imagen adjuntada con zoom
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppTheme.border),
                  ),
                  child: Column(
                    children: [
                      if (url.isNotEmpty)
                        InkWell(
                          onTap: () => _abrirZoom(url),
                          borderRadius: BorderRadius.circular(14),
                          child: Stack(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(14),
                                child: Image.network(
                                  url,
                                  height: 230,
                                  width: double.infinity,
                                  fit: BoxFit.cover,
                                  loadingBuilder: (_, child, progress) {
                                    if (progress == null) return child;
                                    return const SizedBox(
                                      height: 230,
                                      child: Center(
                                        child: CircularProgressIndicator(
                                          color: AppTheme.violet,
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                              Positioned(
                                right: 10,
                                bottom: 10,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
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
                                        color: Colors.white,
                                        size: 14,
                                      ),
                                      SizedBox(width: 4),
                                      Text(
                                        'Ampliar',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        )
                      else
                        const SizedBox(
                          height: 120,
                          child: Center(
                            child: Text(
                              'Sin imagen adjunta',
                              style: TextStyle(color: AppTheme.muted),
                            ),
                          ),
                        ),
                      const SizedBox(height: 8),
                      const Text(
                        'Imagen adjuntada por el cliente',
                        style: TextStyle(fontSize: 12, color: AppTheme.muted),
                      ),
                    ],
                  ),
                ),

                if (obs.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppTheme.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Observación del cliente',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.dark,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          obs,
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppTheme.dark,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                if (estado == 'rechazado' && motivoRechazo.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF5F5),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFFFCDD2)),
                    ),
                    child: Text(
                      'Motivo de rechazo: $motivoRechazo',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFFC62828),
                      ),
                    ),
                  ),
                ],

                if (revisadoPorNombre.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    'Revisado por: $revisadoPorNombre (${revisadoPorRol.isNotEmpty ? revisadoPorRol : "negocio"})',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 12, color: AppTheme.muted),
                  ),
                ],

                if (estado == 'pendiente') ...[
                  const SizedBox(height: 20),
                  if (pagoId.isNotEmpty) ...[
                    SizedBox(
                      height: 50,
                      child: FilledButton.icon(
                        onPressed:
                            _procesando ? null : () => _confirmarFlujoA(data),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppTheme.violet,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        icon: const Icon(Icons.check_rounded, size: 19),
                        label: const Text(
                          'Confirmar comprobante del pago',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14.5,
                          ),
                        ),
                      ),
                    ),
                  ] else ...[
                    SizedBox(
                      height: 50,
                      child: FilledButton.icon(
                        onPressed: _procesando
                            ? null
                            : () => _confirmarYRegistrarFlujoB(data),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppTheme.violet,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        icon: const Icon(Icons.check_rounded, size: 19),
                        label: const Text(
                          'Confirmar y registrar pago',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14.5,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 48,
                      child: OutlinedButton(
                        onPressed: _procesando
                            ? null
                            : () => _vincularAPagoExistente(data),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppTheme.violet,
                          side: const BorderSide(color: AppTheme.border),
                          backgroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: const Text(
                          'Vincular a un pago existente',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  TextButton(
                    onPressed: _procesando ? null : () => _rechazar(data),
                    child: const Text(
                      'Rechazar comprobante',
                      style: TextStyle(
                        color: Colors.red,
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}
