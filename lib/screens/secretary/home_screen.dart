import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../models/chat_model.dart';
import '../../services/chat_service.dart';
import '../../services/client_service.dart';
import '../../services/perfil_foto_service.dart';
import '../../theme/app_theme.dart';
import '../chat/store_chats_list_screen.dart';

class HomeScreen extends StatefulWidget {
  final VoidCallback alAbrirVentas;
  final VoidCallback alAbrirClientes;
  final VoidCallback alAbrirEstadisticas;
  final VoidCallback alAbrirMas;

  const HomeScreen({
    super.key,
    required this.alAbrirVentas,
    required this.alAbrirClientes,
    required this.alAbrirEstadisticas,
    required this.alAbrirMas,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _mostrarImportes = true;

  String _mascaraImporte(double monto) =>
      monto.toStringAsFixed(2).replaceAll(RegExp(r'\d'), '*');

  String _saludo() {
    final hora = DateTime.now().hour;
    if (hora < 12) return 'Buenos días';
    if (hora < 19) return 'Buenas tardes';
    return 'Buenas noches';
  }

  @override
  Widget build(BuildContext context) {
    final db = FirebaseFirestore.instance;
    final hoy = DateTime.now();
    final inicioHoy = DateTime(hoy.year, hoy.month, hoy.day);
    final finHoy = inicioHoy.add(const Duration(days: 1));

    final usuario = FirebaseAuth.instance.currentUser;
    final usuarioId = usuario?.uid ?? '';

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: db.collection('usuarios').doc(usuarioId).snapshots(),
      builder: (context, snapUsuario) {
        final dataUsuario = snapUsuario.data?.data() ?? {};
        final nombreSecretario = (dataUsuario['nombre'] ??
                usuario?.displayName ??
                'Secretario')
            .toString()
            .trim();
        final inicial = nombreSecretario.isNotEmpty
            ? nombreSecretario[0].toUpperCase()
            : 'S';

        // Escuchar los empleos activos del secretario para identificar el negocio
        return StreamBuilder<QuerySnapshot>(
          stream: db
              .collection('secretarios')
              .where(
                Filter.or(
                  Filter('clienteId', isEqualTo: usuarioId),
                  Filter('uid', isEqualTo: usuarioId),
                ),
              )
              .snapshots(),
          builder: (context, snapEmpleos) {
            final empleosDocs = (snapEmpleos.data?.docs ?? []).where((doc) {
              final d = doc.data() as Map<String, dynamic>;
              final estadoSol = d['estado_solicitud']?.toString().toLowerCase();
              final estStr = d['estado']?.toString().toLowerCase();
              return estadoSol != 'rechazado' &&
                  (d['aprobado'] == true ||
                      d['estado'] == true ||
                      estStr == 'activo' ||
                      estStr == 'aprobado');
            }).toList();

            String nombreEmprendimiento =
                ClientService.activeSecretaryNombreEmprendimiento ?? '';
            String adminNombre =
                ClientService.activeSecretaryAdminNombre ?? '';
            String adminId = ClientService.activeSecretaryAdminId ?? '';

            if (empleosDocs.isNotEmpty) {
              // Buscar el doc que coincida con adminId o usar el primero
              QueryDocumentSnapshot? docActivo;
              if (adminId.isNotEmpty) {
                docActivo = empleosDocs.where((d) {
                  final data = d.data() as Map<String, dynamic>;
                  return data['adminId'] == adminId;
                }).firstOrNull;
              }
              docActivo ??= empleosDocs.first;

              final dataActiva = docActivo.data() as Map<String, dynamic>;
              if (nombreEmprendimiento.isEmpty) {
                nombreEmprendimiento =
                    dataActiva['nombreEmprendimiento']?.toString() ??
                        'Emprendimiento';
              }
              if (adminNombre.isEmpty) {
                adminNombre = dataActiva['adminNombre']?.toString() ??
                    'Emprendedor Propietario';
              }
              if (adminId.isEmpty) {
                adminId = dataActiva['adminId']?.toString() ?? '';
              }

              // Sincronizar en memoria
              ClientService.setActiveSecretarySession(
                adminId: adminId,
                nombreEmprendimiento: nombreEmprendimiento,
                adminNombre: adminNombre,
                codigoLive: dataActiva['codigoLive']?.toString(),
              );
            } else if (adminId.isEmpty) {
              final admUser = dataUsuario['adminId']?.toString().trim() ?? '';
              if (admUser.isNotEmpty) {
                adminId = admUser;
                ClientService.setActiveSecretarySession(
                  adminId: adminId,
                  nombreEmprendimiento: nombreEmprendimiento,
                  adminNombre: adminNombre,
                  codigoLive: dataUsuario['codigoLive']?.toString(),
                );
              }
            }

            return Scaffold(
              backgroundColor: AppTheme.bg(context),
              appBar: AppBar(
                backgroundColor: AppTheme.bg(context),
                elevation: 0,
                toolbarHeight: 68,
                title: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'ROL: SECRETARIO · OPERADOR LIVE',
                      style: TextStyle(
                        color: AppTheme.accent(context),
                        fontSize: 9,
                        letterSpacing: 1.1,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${_saludo()}, $nombreSecretario',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textPrimary(context),
                      ),
                    ),
                    Text(
                      nombreEmprendimiento.isNotEmpty
                          ? 'Tienda: $nombreEmprendimiento'
                          : 'Tu negocio está listo para vender.',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        color: AppTheme.textMuted(context),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
                actions: [
                  if (adminId.isNotEmpty)
                    StreamBuilder<int>(
                      stream: ChatService.streamTotalNoLeidosEmprendimiento(
                        adminId,
                      ),
                      builder: (context, unreadSnap) {
                        final noLeidos = unreadSnap.data ?? 0;
                        return Padding(
                          padding: const EdgeInsets.only(right: 10),
                          child: InkWell(
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => StoreChatsListScreen(
                                    adminId: adminId,
                                    rolUsuario: ChatRol.secretario,
                                    nombreUsuario: nombreSecretario,
                                    nombreEmprendimiento: nombreEmprendimiento,
                                  ),
                                ),
                              );
                            },
                            borderRadius: BorderRadius.circular(14),
                            child: Stack(
                              clipBehavior: Clip.none,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(9),
                                  decoration: BoxDecoration(
                                    color: AppTheme.accentSoft(context),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Icon(
                                    Icons.chat_bubble_outline_rounded,
                                    size: 19,
                                    color: AppTheme.accent(context),
                                  ),
                                ),
                                if (noLeidos > 0)
                                  Positioned(
                                    top: -5,
                                    right: -5,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 5,
                                        vertical: 1.5,
                                      ),
                                      constraints: const BoxConstraints(
                                        minWidth: 18,
                                        minHeight: 18,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFE03E7D),
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(
                                          color: Colors.white,
                                          width: 1.5,
                                        ),
                                      ),
                                      alignment: Alignment.center,
                                      child: Text(
                                        noLeidos > 99 ? '99+' : '$noLeidos',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 9.5,
                                          fontWeight: FontWeight.bold,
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
                  Padding(
                    padding: const EdgeInsets.only(right: 16),
                    child: StreamBuilder<String?>(
                      stream: PerfilFotoService.fotoStream(usuarioId),
                      builder: (context, fotoSnap) {
                        final foto = fotoSnap.data;
                        if (foto != null && foto.isNotEmpty) {
                          return InkWell(
                            onTap: widget.alAbrirMas,
                            borderRadius: BorderRadius.circular(21),
                            child: CircleAvatar(
                              radius: 20,
                              backgroundColor: AppTheme.violet,
                              backgroundImage: NetworkImage(foto),
                            ),
                          );
                        }
                        return InkWell(
                          onTap: widget.alAbrirMas,
                          borderRadius: BorderRadius.circular(21),
                          child: CircleAvatar(
                            radius: 20,
                            backgroundColor: AppTheme.violet,
                            child: Text(
                              inicial,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
              body: SafeArea(
                child: ValueListenableBuilder<int>(
                  valueListenable: ClientService.sessionVersion,
                  builder: (context, _, _) => StreamBuilder<QuerySnapshot>(
                  stream: db.collection('clientes').snapshots(),
                  builder: (context, snapClientes) {
                    final adminIdActivo = ClientService.activeAdminId;
                    final storeIds = ClientService.activeStoreIds;
                    final clientes = (snapClientes.data?.docs ?? []).where((d) {
                      final data = d.data() as Map<String, dynamic>;
                      return ClientService.clientePerteneceATienda(
                        data,
                        adminIdActivo,
                      );
                    }).toList();
                    final misClientesIds = clientes.map((d) => d.id).toSet();
                    final totalClientes = clientes.length;

                    return StreamBuilder<QuerySnapshot>(
                      stream: db.collection('compras').snapshots(),
                      builder: (context, snapCompras) {
                        final compras = (snapCompras.data?.docs ?? []).where((doc) {
                          if (storeIds.isEmpty && adminIdActivo.isEmpty) {
                            return false;
                          }
                          final d = doc.data() as Map<String, dynamic>;
                          final admId = d['adminId']?.toString().trim() ?? '';
                          final cId = d['clienteId']?.toString() ?? '';
                          return (admId.isNotEmpty && storeIds.contains(admId)) ||
                              admId == adminIdActivo ||
                              misClientesIds.contains(cId);
                        }).toList();

                        double totalVentas = 0;
                        double dineroHoy = 0;
                        int prendasVendidas = 0;

                        for (final doc in compras) {
                          final d = doc.data() as Map<String, dynamic>;
                          final monto =
                              (d['total'] ?? d['subtotal'] ?? 0).toDouble();
                          final prendas = (d['cantidad'] ?? 0) as int;
                          totalVentas += monto;
                          prendasVendidas += prendas;

                          final ts = d['fecha'];
                          if (ts is Timestamp) {
                            final fecha = ts.toDate();
                            if (fecha.isAfter(inicioHoy) &&
                                fecha.isBefore(finHoy)) {
                              dineroHoy += monto;
                            }
                          }
                        }

                        return StreamBuilder<QuerySnapshot>(
                          stream: db.collection('pagos').snapshots(),
                          builder: (context, snapPagos) {
                            double totalCobrado = 0;
                            for (final doc in snapPagos.data?.docs ?? []) {
                              if (storeIds.isEmpty && adminIdActivo.isEmpty) {
                                continue;
                              }
                              final d = doc.data() as Map<String, dynamic>;
                              final admId =
                                  d['adminId']?.toString().trim() ?? '';
                              final cId = d['clienteId']?.toString() ?? '';
                              final pertenece =
                                  (admId.isNotEmpty &&
                                      storeIds.contains(admId)) ||
                                  admId == adminIdActivo ||
                                  misClientesIds.contains(cId);
                              if (!pertenece) {
                                continue;
                              }
                              totalCobrado += (d['monto'] ?? 0).toDouble();
                            }
                            final totalPendiente = (totalVentas - totalCobrado)
                                .clamp(0.0, double.infinity);

                            return SingleChildScrollView(
                              padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // Tarjeta destacada con el Emprendimiento y Emprendedor
                                  Container(
                                    width: double.infinity,
                                    margin: const EdgeInsets.only(bottom: 16),
                                    padding: const EdgeInsets.all(16),
                                    decoration: AppTheme.cardDecoration(
                                      context,
                                      radius: 20,
                                      borderColor: AppTheme.accent(context)
                                          .withValues(alpha: 0.25),
                                      elevated: true,
                                    ),
                                    child: Row(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.all(10),
                                          decoration: BoxDecoration(
                                            color: AppTheme.accentSoft(context),
                                            borderRadius:
                                                BorderRadius.circular(12),
                                          ),
                                          child: Icon(
                                            Icons.storefront_rounded,
                                            color: AppTheme.accent(context),
                                            size: 22,
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                'EMPRENDIMIENTO ASIGNADO',
                                                style: TextStyle(
                                                  color: AppTheme.accent(context),
                                                  fontSize: 9,
                                                  fontWeight: FontWeight.bold,
                                                  letterSpacing: 0.8,
                                                ),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                nombreEmprendimiento.isNotEmpty
                                                    ? nombreEmprendimiento
                                                    : 'Emprendimiento en Live',
                                                style: TextStyle(
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.bold,
                                                  color: AppTheme.textPrimary(context),
                                                ),
                                              ),
                                              Text(
                                                adminNombre.isNotEmpty
                                                    ? 'Propietario: $adminNombre'
                                                    : 'Propietario: Administrador',
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  color: AppTheme.textMuted(context),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        if (empleosDocs.length > 1)
                                          InkWell(
                                            onTap: () {
                                              _mostrarSelectorEmprendimientos(
                                                context,
                                                empleosDocs,
                                              );
                                            },
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 8,
                                                vertical: 4,
                                              ),
                                              decoration: BoxDecoration(
                                                color: AppTheme.accentSoft(context),
                                                borderRadius:
                                                    BorderRadius.circular(10),
                                              ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Text(
                                                    'Cambiar',
                                                    style: TextStyle(
                                                      fontSize: 10,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      color: AppTheme.accent(context),
                                                    ),
                                                  ),
                                                  Icon(
                                                    Icons.keyboard_arrow_down,
                                                    size: 14,
                                                    color: AppTheme.accent(context),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                          // Tarjeta live
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(21),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [
                                  Color(0xFF50308F),
                                  Color(0xFF7850B9),
                                  Color(0xFFA568B5),
                                ],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              borderRadius: BorderRadius.circular(23),
                            ),
                            child: Stack(
                              children: [
                                Positioned(
                                  right: -30,
                                  top: -35,
                                  child: Container(
                                    width: 125,
                                    height: 125,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: Colors.white.withValues(alpha: 0.09),
                                        width: 20,
                                      ),
                                    ),
                                  ),
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Container(
                                          width: 9,
                                          height: 9,
                                          decoration: const BoxDecoration(
                                            color: Color(0xFFFF6B9A),
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        const Text(
                                          'LIVE EN CURSO',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 10,
                                            letterSpacing: 1,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 20),
                                    const Text(
                                      'Registra cada venta\nsin perder el ritmo.',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 23,
                                        height: 1.2,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    const SizedBox(height: 24),
                                    FilledButton.icon(
                                      onPressed: widget.alAbrirVentas,
                                      style: FilledButton.styleFrom(
                                        backgroundColor: Colors.white,
                                        foregroundColor: const Color(0xFF50308F),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 16,
                                          vertical: 14,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(13),
                                        ),
                                      ),
                                      icon: const Icon(Icons.add, size: 19),
                                      label: const Text(
                                        'Registrar venta',
                                        style: TextStyle(fontWeight: FontWeight.bold),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 24),

                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Resumen de hoy',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.textPrimary(context),
                                ),
                              ),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    'En tiempo real',
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: AppTheme.textMuted(context),
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: _mostrarImportes
                                        ? 'Ocultar importes'
                                        : 'Mostrar importes',
                                    visualDensity: VisualDensity.compact,
                                    constraints: const BoxConstraints(
                                      minWidth: 40,
                                      minHeight: 40,
                                    ),
                                    padding: EdgeInsets.zero,
                                    color: AppTheme.accent(context),
                                    onPressed: () => setState(
                                      () => _mostrarImportes = !_mostrarImportes,
                                    ),
                                    icon: Icon(
                                      _mostrarImportes
                                          ? Icons.visibility_outlined
                                          : Icons.visibility_off_outlined,
                                      size: 20,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),

                          const SizedBox(height: 14),

                          GridView.count(
                            crossAxisCount: 2,
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            crossAxisSpacing: 10,
                            mainAxisSpacing: 10,
                            childAspectRatio: 1.26,
                            children: [
                              _Indicador(
                                titulo: 'Ventas de hoy',
                                valor: _mostrarImportes
                                    ? '\$${dineroHoy.toStringAsFixed(2)}'
                                    : _mascaraImporte(dineroHoy),
                                icono: Icons.trending_up_rounded,
                                iconBg: AppTheme.accentSoft(context),
                                iconColor: AppTheme.accent(context),
                              ),
                              _Indicador(
                                titulo: 'Clientas',
                                valor: '$totalClientes',
                                icono: Icons.people_outline_rounded,
                                iconBg: AppTheme.pinkSoft(context),
                                iconColor: const Color(0xFFD84A75),
                              ),
                              _Indicador(
                                titulo: 'Productos',
                                valor: '$prendasVendidas',
                                icono: Icons.checkroom_outlined,
                                iconBg: AppTheme.greenSoft(context),
                                iconColor: AppTheme.greenOf(context),
                              ),
                              _Indicador(
                                titulo: 'Por cobrar',
                                valor: _mostrarImportes
                                    ? '\$${totalPendiente.toStringAsFixed(2)}'
                                    : _mascaraImporte(totalPendiente),
                                colorValor: AppTheme.orangeOf(context),
                                icono: Icons.pending_actions_rounded,
                                iconBg: AppTheme.orangeSoft(context),
                                iconColor: AppTheme.orangeOf(context),
                              ),
                            ],
                          ),

                          const SizedBox(height: 24),

                          Text(
                            'Accesos rápidos',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.textPrimary(context),
                            ),
                          ),

                          const SizedBox(height: 12),

                          GridView.count(
                            crossAxisCount: 2,
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            crossAxisSpacing: 12,
                            mainAxisSpacing: 12,
                            childAspectRatio: 1.38,
                            children: [
                              if (adminIdActivo.isNotEmpty)
                                StreamBuilder<int>(
                                  stream: ChatService
                                      .streamTotalNoLeidosEmprendimiento(
                                    adminIdActivo,
                                  ),
                                  builder: (context, unreadSnap) {
                                    final noLeidos = unreadSnap.data ?? 0;
                                    return _Acceso(
                                      icono: Icons.forum_outlined,
                                      titulo: 'Mensajes',
                                      descripcion: noLeidos > 0
                                          ? '$noLeidos sin leer'
                                          : 'Chat con clientas',
                                      badgeCount: noLeidos,
                                      onTap: () {
                                        Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (_) =>
                                                StoreChatsListScreen(
                                              adminId: adminIdActivo,
                                              rolUsuario: ChatRol.secretario,
                                              nombreUsuario: nombreSecretario,
                                              nombreEmprendimiento:
                                                  nombreEmprendimiento,
                                            ),
                                          ),
                                        );
                                      },
                                    );
                                  },
                                ),
                              _Acceso(
                                icono: Icons.people_outline,
                                titulo: 'Clientas',
                                descripcion: 'Compras y saldos',
                                onTap: widget.alAbrirClientes,
                              ),
                              _Acceso(
                                icono: Icons.bar_chart_outlined,
                                titulo: 'Estadísticas',
                                descripcion: 'Rendimiento',
                                onTap: widget.alAbrirEstadisticas,
                              ),
                              _Acceso(
                                icono: Icons.checkroom_outlined,
                                titulo: 'Productos',
                                descripcion: 'Catálogo y precios',
                                onTap: widget.alAbrirMas,
                              ),
                            ],
                          ),

                          const SizedBox(height: 14),

                          Row(
                            children: [
                              Expanded(
                                child: _MiniIndicador(
                                  titulo: 'Total vendido',
                                  valor: _mostrarImportes
                                      ? '\$${totalVentas.toStringAsFixed(2)}'
                                      : _mascaraImporte(totalVentas),
                                  icono: Icons.shopping_bag_outlined,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _MiniIndicador(
                                  titulo: 'Dinero cobrado',
                                  valor: _mostrarImportes
                                      ? '\$${totalCobrado.toStringAsFixed(2)}'
                                      : _mascaraImporte(totalCobrado),
                                  icono: Icons.account_balance_wallet_outlined,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            );
          },
        ),
        ),
      ),
    );
          },
        );
      },
    );
  }

  void _mostrarSelectorEmprendimientos(
    BuildContext context,
    List<QueryDocumentSnapshot> empleos,
  ) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Cambiar Emprendimiento',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
              const SizedBox(height: 6),
              const Text(
                'Selecciona la tienda para la que deseas operar:',
                style: TextStyle(fontSize: 12, color: AppTheme.muted),
              ),
              const SizedBox(height: 14),
              ...empleos.map((d) {
                final data = d.data() as Map<String, dynamic>;
                final emp = data['nombreEmprendimiento']?.toString() ??
                    data['adminNombre']?.toString() ??
                    'Emprendimiento';
                final adminNom = data['adminNombre']?.toString() ?? '';
                final adminId = data['adminId']?.toString() ?? '';
                final esActivo =
                    adminId == ClientService.activeSecretaryAdminId;

                return ListTile(
                  leading: CircleAvatar(
                    backgroundColor: esActivo
                        ? AppTheme.violet
                        : AppTheme.accentSoft(context),
                    child: Icon(
                      Icons.storefront_outlined,
                      color: esActivo ? Colors.white : AppTheme.accent(context),
                    ),
                  ),
                  title: Text(
                    emp,
                    style: TextStyle(
                      fontWeight:
                          esActivo ? FontWeight.bold : FontWeight.normal,
                    ),
                  ),
                  subtitle: Text('Propietario: $adminNom'),
                  trailing: esActivo
                      ? const Icon(Icons.check_circle, color: AppTheme.violet)
                      : null,
                  onTap: () {
                    ClientService.setActiveSecretarySession(
                      adminId: adminId,
                      nombreEmprendimiento: emp,
                      adminNombre: adminNom,
                    );
                    Navigator.pop(sheetCtx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Cambiado a $emp'),
                        backgroundColor: AppTheme.violet,
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                  },
                );
              }),
            ],
          ),
        ),
      ),
    );
  }
}

class _Indicador extends StatelessWidget {
  final String titulo;
  final String valor;
  final Color? colorValor;
  final IconData icono;
  final Color iconBg;
  final Color iconColor;

  const _Indicador({
    required this.titulo,
    required this.valor,
    this.colorValor,
    required this.icono,
    required this.iconBg,
    required this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: AppTheme.cardDecoration(context, radius: 20, elevated: true),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icono, size: 17, color: iconColor),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                titulo,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                  color: AppTheme.textMuted(context),
                ),
              ),
              const SizedBox(height: 3),
              Text(
                valor,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                  color: colorValor ?? AppTheme.textPrimary(context),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Acceso extends StatelessWidget {
  final IconData icono;
  final String titulo;
  final String descripcion;
  final VoidCallback onTap;
  final int badgeCount;

  const _Acceso({
    required this.icono,
    required this.titulo,
    required this.descripcion,
    required this.onTap,
    this.badgeCount = 0,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: AppTheme.cardDecoration(
        context,
        radius: 18,
        borderColor: badgeCount > 0
            ? AppTheme.accent(context).withValues(alpha: 0.45)
            : null,
        borderWidth: badgeCount > 0 ? 1.3 : 1,
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: AppTheme.accentSoft(context),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(icono, color: AppTheme.accent(context), size: 20),
                  ),
                  if (badgeCount > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2.5,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE03E7D),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        badgeCount > 99 ? '99+' : '$badgeCount',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    )
                  else
                    Icon(
                      Icons.chevron_right_rounded,
                      color: AppTheme.textMuted(context),
                      size: 18,
                    ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    titulo,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary(context),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    descripcion,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      color: badgeCount > 0
                          ? AppTheme.accent(context)
                          : AppTheme.textMuted(context),
                      fontWeight:
                          badgeCount > 0 ? FontWeight.w600 : FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniIndicador extends StatelessWidget {
  final String titulo;
  final String valor;
  final IconData icono;

  const _MiniIndicador({required this.titulo, required this.valor, required this.icono});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: AppTheme.cardDecoration(context, radius: 18, elevated: true),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppTheme.accentSoft(context),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icono, color: AppTheme.accent(context), size: 18),
          ),
          const SizedBox(height: 10),
          Text(
            titulo,
            style: TextStyle(fontSize: 11, color: AppTheme.textMuted(context)),
          ),
          const SizedBox(height: 4),
          Text(
            valor,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: AppTheme.textPrimary(context),
            ),
          ),
        ],
      ),
    );
  }
}
