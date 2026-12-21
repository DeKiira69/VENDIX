import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../services/client_service.dart';
import '../../services/comprobante_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/comprobantes/adjuntar_comprobante_sheet.dart';
import 'mis_comprobantes_screen.dart';

class ClientBalanceScreen extends StatelessWidget {
  const ClientBalanceScreen({super.key});

  static const Color violeta = Color(0xFF7950C2);
  static const Color naranja = Color(0xFFD65C3B);
  static const Color verde = Color(0xFF15956B);

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ValueListenableBuilder<int>(
        valueListenable: ClientService.sessionVersion,
        builder: (context, _, _) => StreamBuilder<Map<String, dynamic>?>(
          stream: ClientService.clienteActual(),
          builder: (context, clienteSnapshot) {
            if (clienteSnapshot.hasError) {
              return const Center(child: Text('Error al cargar tu perfil.'));
            }

            if (!clienteSnapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }

            final cliente = clienteSnapshot.data;
            if (cliente == null) {
              return const Center(
                child: Text('Tu cuenta todavía no está vinculada a un cliente.'),
              );
            }

            final id = cliente['id'] as String;
            final adminId = cliente['adminId']?.toString().trim() ?? '';

            return StreamBuilder<List<Map<String, dynamic>>>(
              stream: ClientService.compras(id, adminId: adminId),
              initialData: const [],
              builder: (context, comprasSnapshot) {
                return StreamBuilder<List<Map<String, dynamic>>>(
                  stream: ClientService.pagos(id, adminId: adminId),
                initialData: const [],
                builder: (context, pagosSnapshot) {
                  if (comprasSnapshot.hasError || pagosSnapshot.hasError) {
                    return const Center(
                      child: Text('No se pudo cargar tu estado de cuenta.'),
                    );
                  }

                  final cargando =
                      (comprasSnapshot.connectionState == ConnectionState.waiting &&
                          !comprasSnapshot.hasData) ||
                      (pagosSnapshot.connectionState == ConnectionState.waiting &&
                          !pagosSnapshot.hasData);

                  if (cargando) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  final compras = comprasSnapshot.data ?? [];
                  final pagos = pagosSnapshot.data ?? [];

                  final totalComprado = compras.fold<double>(0, (
                    total,
                    compra,
                  ) {
                    final subtotal = compra['subtotal'] is num
                        ? ClientService.numero(compra['subtotal'])
                        : ClientService.numero(compra['precioUnitario']) *
                              ClientService.numero(compra['cantidad']);
                    return total + subtotal;
                  });

                  final totalPagado = pagos.fold<double>(
                    0,
                    (total, pago) =>
                        total + ClientService.numero(pago['monto']),
                  );

                  final saldo = (totalComprado - totalPagado)
                      .clamp(0.0, double.infinity)
                      .toDouble();

                  return ListView(
                    padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
                    children: [
                      const Text(
                        'ESTADO DE CUENTA',
                        style: TextStyle(
                          color: violeta,
                          fontSize: 10,
                          letterSpacing: 1.2,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Mi saldo',
                        style: TextStyle(
                          fontSize: 23,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 20),

                      Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: AppTheme.orangeSoft(context),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: AppTheme.orangeOf(context)
                                .withValues(alpha: 0.22),
                          ),
                        ),
                        child: Column(
                          children: [
                            Text(
                              'Saldo pendiente',
                              style: TextStyle(
                                color: AppTheme.orangeOf(context),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              ClientService.dinero(saldo),
                              style: TextStyle(
                                color: AppTheme.orangeOf(context),
                                fontSize: 32,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              saldo == 0
                                  ? 'Tu cuenta está al día'
                                  : 'Consulta con la tienda si tienes dudas',
                              style: TextStyle(
                                color: AppTheme.orangeOf(context),
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),

                      Container(
                        padding: const EdgeInsets.all(18),
                        decoration: AppTheme.cardDecoration(context, radius: 18),
                        child: Column(
                          children: [
                            _fila(context, 'Total de compras', totalComprado),
                            const Divider(height: 25),
                            _fila(
                              context,
                              'Total pagado',
                              totalPagado,
                              color: AppTheme.greenOf(context),
                            ),
                            const Divider(height: 25),
                            _fila(
                              context,
                              'Saldo pendiente',
                              saldo,
                              color: AppTheme.orangeOf(context),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),

                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppTheme.accentSoft(context),
                          borderRadius: BorderRadius.circular(15),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.check_circle_outline,
                              color: AppTheme.accent(context),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Tus pagos se reflejarán aquí cuando la tienda los registre.',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppTheme.textPrimary(context),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),

                      SizedBox(
                        width: double.infinity,
                        height: 46,
                        child: FilledButton.icon(
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const MisComprobantesScreen(),
                              ),
                            );
                          },
                          style: FilledButton.styleFrom(
                            backgroundColor: violeta,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          icon: const Icon(Icons.receipt_long_rounded, size: 19),
                          label: const Text(
                            'Mis comprobantes',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),

                      const Text(
                        'Pagos recientes',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),

                      if (pagos.isEmpty)
                        const Padding(
                          padding: EdgeInsets.all(20),
                          child: Text(
                            'Todavía no tienes pagos registrados.',
                            textAlign: TextAlign.center,
                          ),
                        )
                      else
                        ...pagos.map((pago) {
                          final fecha = ClientService.fecha(pago['fecha']);
                          final pagoId = pago['id']?.toString() ?? '';
                          final montoPago = ClientService.numero(pago['monto']);
                          final tieneComprobante =
                              pago['tieneComprobante'] == true ||
                              (pago['comprobanteUrl'] ?? '')
                                  .toString()
                                  .trim()
                                  .isNotEmpty;
                          final compUrl =
                              pago['comprobanteUrl']?.toString().trim() ?? '';
                          final adminIdCliente =
                              (pago['adminId'] ?? cliente['adminId'] ?? '')
                                  .toString()
                                  .trim();
                          final clienteUid =
                              (cliente['uid'] ??
                                      FirebaseAuth.instance.currentUser?.uid ??
                                      '')
                                  .toString();
                          final clienteNombre =
                              cliente['nombre']?.toString() ?? 'Cliente';

                          return Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.all(14),
                            decoration: AppTheme.cardDecoration(context, radius: 17),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  children: [
                                    CircleAvatar(
                                      backgroundColor:
                                          AppTheme.greenSoft(context),
                                      child: Icon(
                                        Icons.check,
                                        color: AppTheme.greenOf(context),
                                        size: 19,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          const Text(
                                            'Pago registrado',
                                            style: TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 12,
                                            ),
                                          ),
                                          Text(
                                            '${fecha.day}/${fecha.month}/${fecha.year}',
                                            style: const TextStyle(
                                              color: Colors.grey,
                                              fontSize: 10,
                                            ),
                                          ),
                                          if ((pago['observacion'] ?? '')
                                              .toString()
                                              .isNotEmpty)
                                            Text(
                                              pago['observacion'].toString(),
                                              style: const TextStyle(
                                                fontSize: 11,
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                    Text(
                                      '+${ClientService.dinero(pago['monto'])}',
                                      style: const TextStyle(
                                        color: verde,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: tieneComprobante
                                      ? OutlinedButton.icon(
                                          onPressed: () {
                                            if (compUrl.isNotEmpty) {
                                              _mostrarComprobanteZoom(
                                                context,
                                                url: compUrl,
                                                titulo:
                                                    'Comprobante · $pagoId',
                                              );
                                            } else {
                                              Navigator.of(context).push(
                                                MaterialPageRoute(
                                                  builder: (_) =>
                                                      const MisComprobantesScreen(),
                                                ),
                                              );
                                            }
                                          },
                                          style: OutlinedButton.styleFrom(
                                            foregroundColor: verde,
                                            side: const BorderSide(color: verde),
                                            visualDensity: VisualDensity.compact,
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                            ),
                                          ),
                                          icon: const Icon(
                                            Icons.visibility_outlined,
                                            size: 15,
                                          ),
                                          label: const Text(
                                            'Ver comprobante',
                                            style: TextStyle(fontSize: 11.5),
                                          ),
                                        )
                                      : TextButton.icon(
                                          onPressed: () async {
                                            final nombreEmp =
                                                await ComprobanteService
                                                    .resolverNombreEmprendimiento(
                                              adminIdCliente,
                                            );
                                            if (!context.mounted) return;
                                            AdjuntarComprobanteSheet.mostrar(
                                              context,
                                              adminId: adminIdCliente,
                                              nombreEmprendimiento: nombreEmp,
                                              clienteId: id,
                                              clienteUid: clienteUid,
                                              clienteNombre: clienteNombre,
                                              pagoIdPreseleccionado: pagoId,
                                              montoPreseleccionado: montoPago,
                                            );
                                          },
                                          style: TextButton.styleFrom(
                                            foregroundColor: violeta,
                                            visualDensity: VisualDensity.compact,
                                          ),
                                          icon: const Icon(
                                            Icons.attach_file_rounded,
                                            size: 15,
                                          ),
                                          label: const Text(
                                            'Adjuntar comprobante',
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                ),
                              ],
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
        ),
      ),
    );
  }

  static Widget _fila(
    BuildContext context,
    String titulo,
    double monto, {
    Color? color,
  }) {
    return Row(
      children: [
        Expanded(
          child: Text(
            titulo,
            style: TextStyle(
              fontSize: 12.5,
              color: AppTheme.textMuted(context),
            ),
          ),
        ),
        Text(
          ClientService.dinero(monto),
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: color ?? AppTheme.textPrimary(context),
          ),
        ),
      ],
    );
  }

  static void _mostrarComprobanteZoom(
    BuildContext context, {
    required String url,
    required String titulo,
  }) {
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
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        titulo,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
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
}
