import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../services/client_service.dart';
import '../../services/comprobante_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/comprobantes/adjuntar_comprobante_sheet.dart';

/// Pantalla «Mis comprobantes» del cliente:
/// - Muestra el emprendimiento activo, saldo pendiente real y monto por verificar.
/// - Permite adjuntar comprobantes (Flujo B) y filtrar por Todos, Pendientes y Confirmados.
/// - Permite ampliar la imagen del comprobante con `InteractiveViewer`.
class MisComprobantesScreen extends StatefulWidget {
  const MisComprobantesScreen({super.key});

  @override
  State<MisComprobantesScreen> createState() => _MisComprobantesScreenState();
}

class _MisComprobantesScreenState extends State<MisComprobantesScreen> {
  String _filtro = 'todos'; // 'todos', 'pendiente', 'confirmado'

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

  void _abrirVisorZoom(Map<String, dynamic> comp) {
    final url = comp['comprobanteUrl']?.toString().trim() ?? '';
    final id = comp['id']?.toString() ?? '';
    final estado = comp['estado']?.toString() ?? 'pendiente';
    final motivo = comp['motivoRechazo']?.toString().trim() ?? '';
    final obs = comp['observacion']?.toString().trim() ?? '';
    final monto = ClientService.numero(comp['monto']);

    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.92),
      builder: (ctx) => Dialog.fullscreen(
        backgroundColor: Colors.black,
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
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
                            '$id · \$${monto.toStringAsFixed(2)}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                          Text(
                            comp['metodoPago']?.toString() ?? '',
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: url.isNotEmpty
                    ? InteractiveViewer(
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
                            errorBuilder: (_, _, _) => const Text(
                              'No se pudo cargar la imagen.',
                              style: TextStyle(color: Colors.white70),
                            ),
                          ),
                        ),
                      )
                    : const Center(
                        child: Text(
                          'Sin imagen adjunta',
                          style: TextStyle(color: Colors.white70),
                        ),
                      ),
              ),
              if (obs.isNotEmpty || (estado == 'rechazado' && motivo.isNotEmpty))
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  color: Colors.white10,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (obs.isNotEmpty)
                        Text(
                          'Observación: $obs',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12.5,
                          ),
                        ),
                      if (estado == 'rechazado' && motivo.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Motivo de rechazo: $motivo',
                          style: const TextStyle(
                            color: Color(0xFFFF8A80),
                            fontSize: 12.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTab(String valor, String etiqueta) {
    final activo = _filtro == valor;
    return GestureDetector(
      onTap: () => setState(() => _filtro = valor),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: activo ? const Color(0xFFF0E9FC) : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          etiqueta,
          style: TextStyle(
            fontSize: 13,
            fontWeight: activo ? FontWeight.bold : FontWeight.w500,
            color: activo ? AppTheme.dark : AppTheme.muted,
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
        title: const Text('Mis comprobantes'),
        backgroundColor: AppTheme.background,
        foregroundColor: AppTheme.dark,
        elevation: 0,
      ),
      body: StreamBuilder<Map<String, dynamic>?>(
        stream: ClientService.clienteActual(),
        builder: (context, clienteSnap) {
          if (!clienteSnap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final cliente = clienteSnap.data;
          if (cliente == null) {
            return const Center(
              child: Text('Tu cuenta todavía no está vinculada a un cliente.'),
            );
          }

          final clienteId = cliente['id']?.toString() ?? '';
          final clienteNombre = cliente['nombre']?.toString() ?? 'Cliente';
          final clienteUid =
              (cliente['uid'] ?? FirebaseAuth.instance.currentUser?.uid ?? '')
                  .toString();
          final adminId = cliente['adminId']?.toString().trim() ?? '';

          return StreamBuilder<List<Map<String, dynamic>>>(
            stream: ClientService.compras(clienteId),
            initialData: const [],
            builder: (context, comprasSnap) {
              return StreamBuilder<List<Map<String, dynamic>>>(
                stream: ClientService.pagos(clienteId),
                initialData: const [],
                builder: (context, pagosSnap) {
                  final compras = comprasSnap.data ?? [];
                  final pagos = pagosSnap.data ?? [];

                  final totalComprado = compras.fold<double>(0, (t, c) {
                    final sub = c['subtotal'] is num
                        ? ClientService.numero(c['subtotal'])
                        : ClientService.numero(c['precioUnitario']) *
                            ClientService.numero(c['cantidad']);
                    return t + sub;
                  });
                  final totalPagado = pagos.fold<double>(
                    0,
                    (t, p) => t + ClientService.numero(p['monto']),
                  );
                  final saldoPendiente = (totalComprado - totalPagado)
                      .clamp(0.0, double.infinity)
                      .toDouble();

                  return FutureBuilder<String>(
                    future: ComprobanteService.resolverNombreEmprendimiento(
                      adminId,
                    ),
                    initialData: 'Emprendimiento',
                    builder: (context, nombreEmpSnap) {
                      final nombreEmprendimiento =
                          nombreEmpSnap.data ?? 'Emprendimiento';

                      return StreamBuilder<List<Map<String, dynamic>>>(
                        stream: ComprobanteService.streamComprobantesCliente(
                          clienteId: clienteId,
                          adminId: adminId,
                        ),
                        builder: (context, compSnap) {
                          final todos = compSnap.data ?? [];
                          final montoPendienteVerificar = todos
                              .where((c) => c['estado'] == 'pendiente')
                              .fold<double>(
                                0,
                                (t, c) => t + ClientService.numero(c['monto']),
                              );

                          final filtrados = todos.where((c) {
                            if (_filtro == 'todos') return true;
                            return c['estado'] == _filtro;
                          }).toList();

                          return ListView(
                            padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
                            children: [
                              // Encabezado morado
                              Container(
                                padding: const EdgeInsets.all(20),
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [
                                      Color(0xFF5D3AA8),
                                      Color(0xFF7B56C4),
                                    ],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  ),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      nombreEmprendimiento,
                                      style: const TextStyle(
                                        color: Color(0xFFE6DCFA),
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    const Text(
                                      'Saldo pendiente',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 13,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '\$${saldoPendiente.toStringAsFixed(2)}',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 32,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    if (montoPendienteVerificar > 0) ...[
                                      const SizedBox(height: 6),
                                      Text(
                                        'Tienes \$${montoPendienteVerificar.toStringAsFixed(2).replaceAll('.', ',')} informados por verificar.',
                                        style: const TextStyle(
                                          color: Color(0xFFE6DCFA),
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              const SizedBox(height: 14),

                              // Botón principal "+ Adjuntar comprobante"
                              SizedBox(
                                height: 48,
                                child: FilledButton.icon(
                                  onPressed: () {
                                    AdjuntarComprobanteSheet.mostrar(
                                      context,
                                      adminId: adminId,
                                      nombreEmprendimiento:
                                          nombreEmprendimiento,
                                      clienteId: clienteId,
                                      clienteUid: clienteUid,
                                      clienteNombre: clienteNombre,
                                    );
                                  },
                                  style: FilledButton.styleFrom(
                                    backgroundColor: AppTheme.dark,
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(24),
                                    ),
                                  ),
                                  icon: const Icon(Icons.add_rounded, size: 20),
                                  label: const Text(
                                    'Adjuntar comprobante',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 16),

                              // Pestañas de filtro
                              Row(
                                children: [
                                  _buildTab('todos', 'Todos'),
                                  const SizedBox(width: 6),
                                  _buildTab('pendiente', 'Pendientes'),
                                  const SizedBox(width: 6),
                                  _buildTab('confirmado', 'Confirmados'),
                                ],
                              ),
                              const SizedBox(height: 12),

                              if (filtrados.isEmpty)
                                Container(
                                  padding: const EdgeInsets.all(24),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(color: AppTheme.border),
                                  ),
                                  child: const Text(
                                    'No hay comprobantes registrados en esta categoría.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: AppTheme.muted,
                                      fontSize: 13,
                                    ),
                                  ),
                                )
                              else
                                ...filtrados.map((comp) {
                                  final estado =
                                      comp['estado']?.toString() ?? 'pendiente';
                                  final monto =
                                      ClientService.numero(comp['monto']);
                                  final metodo =
                                      comp['metodoPago']?.toString() ??
                                          'Transferencia bancaria';
                                  final id = comp['id']?.toString() ?? '';
                                  final fecha = _fmtFecha(comp['creadoEn']);
                                  final motivo =
                                      comp['motivoRechazo']?.toString().trim() ??
                                          '';

                                  String estadoTexto;
                                  Color estadoColor;
                                  if (estado == 'confirmado') {
                                    estadoTexto = 'Pago confirmado';
                                    estadoColor = AppTheme.green;
                                  } else if (estado == 'rechazado') {
                                    estadoTexto = 'Rechazado';
                                    estadoColor = Colors.red;
                                  } else {
                                    estadoTexto = 'Pendiente de revisión';
                                    estadoColor = const Color(0xFFD98200);
                                  }

                                  return Container(
                                    margin: const EdgeInsets.only(bottom: 10),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(color: AppTheme.border),
                                    ),
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(16),
                                      onTap: () => _abrirVisorZoom(comp),
                                      child: Padding(
                                        padding: const EdgeInsets.all(14),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                Container(
                                                  width: 40,
                                                  height: 40,
                                                  decoration: BoxDecoration(
                                                    color:
                                                        const Color(0xFFF0E9FC),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            12),
                                                  ),
                                                  child: const Icon(
                                                    Icons.receipt_long_outlined,
                                                    color: AppTheme.violet,
                                                    size: 20,
                                                  ),
                                                ),
                                                const SizedBox(width: 12),
                                                Expanded(
                                                  child: Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      Text(
                                                        metodo,
                                                        style: const TextStyle(
                                                          fontWeight:
                                                              FontWeight.bold,
                                                          fontSize: 13.5,
                                                          color: AppTheme.dark,
                                                        ),
                                                      ),
                                                      const SizedBox(height: 2),
                                                      Text(
                                                        '$fecha · $id',
                                                        style: const TextStyle(
                                                          fontSize: 11.5,
                                                          color: AppTheme.muted,
                                                        ),
                                                      ),
                                                      const SizedBox(height: 3),
                                                      Text(
                                                        estadoTexto,
                                                        style: TextStyle(
                                                          fontSize: 11.5,
                                                          fontWeight:
                                                              FontWeight.w600,
                                                          color: estadoColor,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                                Text(
                                                  '\$${monto.toStringAsFixed(2)}',
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 14.5,
                                                    color: AppTheme.dark,
                                                  ),
                                                ),
                                              ],
                                            ),
                                            if (estado == 'rechazado' &&
                                                motivo.isNotEmpty) ...[
                                              const SizedBox(height: 8),
                                              Container(
                                                width: double.infinity,
                                                padding:
                                                    const EdgeInsets.all(10),
                                                decoration: BoxDecoration(
                                                  color:
                                                      const Color(0xFFFFF5F5),
                                                  borderRadius:
                                                      BorderRadius.circular(10),
                                                ),
                                                child: Text(
                                                  'Motivo: $motivo',
                                                  style: const TextStyle(
                                                    fontSize: 12,
                                                    color: Color(0xFFC62828),
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                    ),
                                  );
                                }),
                            ],
                          );
                        },
                      );
                    },
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}
