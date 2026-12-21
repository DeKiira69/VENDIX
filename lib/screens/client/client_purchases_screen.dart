import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../services/client_service.dart';
import '../../services/comprobante_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/comprobantes/adjuntar_comprobante_sheet.dart';
import 'mis_comprobantes_screen.dart';

class ClientPurchasesScreen extends StatelessWidget {
  const ClientPurchasesScreen({super.key});

  static const Color violeta = Color(0xFF7950C2);

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ValueListenableBuilder<int>(
        valueListenable: ClientService.sessionVersion,
        builder: (context, _, _) => StreamBuilder<Map<String, dynamic>?>(
          stream: ClientService.clienteActual(),
          builder: (context, clienteSnapshot) {
            if (clienteSnapshot.hasError) {
              return const Center(child: Text('Error al consultar el perfil.'));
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

            final adminId = cliente['adminId']?.toString().trim() ?? '';

            return StreamBuilder<List<Map<String, dynamic>>>(
              stream: ClientService.compras(
                cliente['id'] as String,
                adminId: adminId,
              ),
            initialData: const [],
            builder: (context, comprasSnapshot) {
              if (comprasSnapshot.hasError) {
                return const Center(
                  child: Text('No se pudieron cargar las compras.'),
                );
              }

              if (comprasSnapshot.connectionState == ConnectionState.waiting &&
                  !comprasSnapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }

              final compras = comprasSnapshot.data ?? [];
              final prendas = compras.fold<int>(
                0,
                (total, compra) =>
                    total + ClientService.numero(compra['cantidad']).toInt(),
              );

              final cantidades = <String, int>{};
              for (final compra in compras) {
                final nombre =
                    (compra['prendaNombre'] ??
                            compra['nombrePrenda'] ??
                            compra['descripcion'] ??
                            'Producto')
                        .toString();
                cantidades[nombre] =
                    (cantidades[nombre] ?? 0) +
                    ClientService.numero(compra['cantidad']).toInt();
              }

              return ListView(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
                children: [
                  const Text(
                    'TU HISTORIAL',
                    style: TextStyle(
                      color: violeta,
                      fontSize: 10,
                      letterSpacing: 1.2,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Mis compras',
                    style: TextStyle(fontSize: 23, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 20),

                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: violeta,
                      borderRadius: BorderRadius.circular(17),
                    ),
                    child: Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Lo que has comprado',
                            style: TextStyle(color: Colors.white, fontSize: 12),
                          ),
                        ),
                        Text(
                          '$prendas productos',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  if (cantidades.isNotEmpty)
                    GridView.count(
                      crossAxisCount: 2,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 10,
                      childAspectRatio: 1.38,
                      children: cantidades.entries.map((entrada) {
                        return Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: AppTheme.cardDecoration(context, radius: 16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
                                Icons.checkroom_outlined,
                                color: violeta,
                              ),
                              const SizedBox(height: 6),
                              Text(
                                '${entrada.value} ${entrada.value == 1 ? 'unidad' : 'unidades'}',
                                style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                entrada.key,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.grey,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),

                  const SizedBox(height: 24),
                  const Text(
                    'Historial',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                  const SizedBox(height: 12),

                  if (compras.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'Todavía no tienes compras registradas.',
                        textAlign: TextAlign.center,
                      ),
                    )
                  else
                    ...compras.map((compra) {
                      final fecha = ClientService.fecha(compra['fecha']);
                      final cantidad = ClientService.numero(compra['cantidad'])
                          .toInt();
                      final precio = ClientService.numero(
                        compra['precioUnitario'],
                      );
                      final subtotal = compra['subtotal'] is num
                          ? ClientService.numero(compra['subtotal'])
                          : precio * cantidad;
                      final nombre =
                          (compra['prendaNombre'] ??
                                  compra['nombrePrenda'] ??
                                  compra['descripcion'] ??
                                  'Compra registrada')
                              .toString();

                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(14),
                        decoration: AppTheme.cardDecoration(context, radius: 16),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: AppTheme.pinkSoft(context),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                Icons.receipt_long_outlined,
                                color: AppTheme.accent(context),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    nombre,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '$cantidad productos · '
                                    '${fecha.day.toString().padLeft(2, '0')}/'
                                    '${fecha.month.toString().padLeft(2, '0')}/'
                                    '${fecha.year}',
                                    style: const TextStyle(
                                      color: Colors.grey,
                                      fontSize: 10,
                                    ),
                                  ),
                                  Text(
                                    'Precio unitario: ${ClientService.dinero(precio)}',
                                    style: const TextStyle(
                                      color: Colors.grey,
                                      fontSize: 10,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              ClientService.dinero(subtotal),
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      );
                    }),

                  const SizedBox(height: 22),
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Pagos y respaldos',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const MisComprobantesScreen(),
                            ),
                          );
                        },
                        child: const Text(
                          'Mis comprobantes',
                          style: TextStyle(
                            color: violeta,
                            fontWeight: FontWeight.bold,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  StreamBuilder<List<Map<String, dynamic>>>(
                    stream: ClientService.pagos(
                      cliente['id'] as String,
                      adminId: adminId,
                    ),
                    initialData: const [],
                    builder: (context, pagosSnap) {
                      final pagos = pagosSnap.data ?? [];
                      if (pagos.isEmpty) {
                        return const Padding(
                          padding: EdgeInsets.symmetric(vertical: 12),
                          child: Text(
                            'Todavía no tienes pagos registrados.',
                            style: TextStyle(color: Colors.grey, fontSize: 12),
                          ),
                        );
                      }
                      final clienteId = cliente['id']?.toString() ?? '';
                      final clienteUid =
                          (cliente['uid'] ??
                                  FirebaseAuth.instance.currentUser?.uid ??
                                  '')
                              .toString();
                      final clienteNombre =
                          cliente['nombre']?.toString() ?? 'Cliente';

                      return Column(
                        children: pagos.map((pago) {
                          final fecha = ClientService.fecha(pago['fecha']);
                          final pagoId = pago['id']?.toString() ?? '';
                          final montoPago = ClientService.numero(pago['monto']);
                          final compUrl =
                              pago['comprobanteUrl']?.toString().trim() ?? '';
                          final tieneComprobante =
                              pago['tieneComprobante'] == true ||
                              compUrl.isNotEmpty;
                          final adminIdCliente =
                              (pago['adminId'] ?? cliente['adminId'] ?? '')
                                  .toString()
                                  .trim();

                          return Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.all(12),
                            decoration: AppTheme.cardDecoration(context, radius: 16),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Abono ${ClientService.dinero(montoPago)}',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12.5,
                                        ),
                                      ),
                                      Text(
                                        '${fecha.day}/${fecha.month}/${fecha.year} · $pagoId',
                                        style: const TextStyle(
                                          color: Colors.grey,
                                          fontSize: 10.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (tieneComprobante)
                                  OutlinedButton.icon(
                                    onPressed: () {
                                      Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (_) =>
                                              const MisComprobantesScreen(),
                                        ),
                                      );
                                    },
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: const Color(0xFF15956B),
                                      side: const BorderSide(
                                        color: Color(0xFF15956B),
                                      ),
                                      visualDensity: VisualDensity.compact,
                                    ),
                                    icon: const Icon(
                                      Icons.visibility_outlined,
                                      size: 14,
                                    ),
                                    label: const Text(
                                      'Ver comprobante',
                                      style: TextStyle(fontSize: 11),
                                    ),
                                  )
                                else
                                  TextButton.icon(
                                    onPressed: () async {
                                      final nombreEmp = await ComprobanteService
                                          .resolverNombreEmprendimiento(
                                        adminIdCliente,
                                      );
                                      if (!context.mounted) return;
                                      AdjuntarComprobanteSheet.mostrar(
                                        context,
                                        adminId: adminIdCliente,
                                        nombreEmprendimiento: nombreEmp,
                                        clienteId: clienteId,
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
                                      size: 14,
                                    ),
                                    label: const Text(
                                      'Adjuntar comprobante',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          );
                        }).toList(),
                      );
                    },
                  ),
                ],
              );
            },
          );
        },
        ),
      ),
    );
  }
}
