import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../theme/app_theme.dart';
import '../../models/administrador_model.dart';
import '../../models/chat_model.dart';
import '../chat/store_chats_list_screen.dart';
import '../secretary/quick_sales_screen.dart';
import '../secretary/clients_screen.dart';
import '../secretary/clothing_prices_screen.dart';
import '../secretary/statistics_screen.dart';
import 'admin_more_screen.dart';
import 'admin_profile_screen.dart';
import '../../services/chat_service.dart';
import '../../services/client_service.dart';
import '../../services/perfil_foto_service.dart';
import '../../widgets/emprendimiento_bloqueado_view.dart';
import '../../widgets/store_location_map.dart';

class AdminHomeScreen extends StatefulWidget {
  final AdministradorModel admin;

  const AdminHomeScreen({super.key, required this.admin});

  @override
  State<AdminHomeScreen> createState() => _AdminHomeScreenState();
}

class _AdminHomeScreenState extends State<AdminHomeScreen> {
  int _footerIndex = 0; // 0 = Inicio, 1 = Ventas, 2 = Chat, 3 = Secretarios, 4 = Perfil / Más
  DateTime? _ultimoToqueAtras;
  bool _mostrarImportes = true;

  String _mascaraImporte(double monto) =>
      monto.toStringAsFixed(2).replaceAll(RegExp(r'\d'), '*');

  @override
  void initState() {
    super.initState();
    ClientService.setActiveAdminSession(
      adminId: widget.admin.id,
      adminUid: FirebaseAuth.instance.currentUser?.uid,
    );
  }

  @override
  void didUpdateWidget(covariant AdminHomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.admin.id != widget.admin.id) {
      ClientService.setActiveAdminSession(
        adminId: widget.admin.id,
        adminUid: FirebaseAuth.instance.currentUser?.uid,
      );
    }
  }

  String _saludo() {
    final hora = DateTime.now().hour;
    if (hora < 12) return 'Buenos días';
    if (hora < 19) return 'Buenas tardes';
    return 'Buenas noches';
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;

        // 1. Si el usuario está en otra pestaña (Ventas Live, Secretarios, Más),
        // regresar suavemente a la pestaña 'Inicio'
        if (_footerIndex != 0) {
          setState(() => _footerIndex = 0);
          return;
        }

        // 2. Si ya está en 'Inicio', solicitar doble pulsación para salir limpiamente
        final ahora = DateTime.now();
        if (_ultimoToqueAtras == null ||
            ahora.difference(_ultimoToqueAtras!) > const Duration(seconds: 2)) {
          _ultimoToqueAtras = ahora;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Presiona atrás de nuevo para salir de la aplicación',
              ),
              duration: Duration(seconds: 2),
              behavior: SnackBarBehavior.floating,
            ),
          );
          return;
        }

        // 3. Salida limpia al sistema operativo evitando pantalla negra o congelamiento
        await SystemNavigator.pop();
      },
      child: EmprendimientoBloqueadoGuard(
        adminId: widget.admin.id,
        child: Scaffold(
        backgroundColor: AppTheme.bg(context),
        body: SafeArea(
          child: _footerIndex == 0
              ? _buildHomeContent()
              : _footerIndex == 1
              ? const QuickSalesScreen()
              : _footerIndex == 2
              ? StoreChatsListScreen(
                  adminId: widget.admin.id,
                  rolUsuario: ChatRol.admin,
                  nombreUsuario: widget.admin.nombreCompleto,
                  nombreEmprendimiento: widget.admin.nombreEmprendimiento,
                  esPestana: true,
                )
              : _footerIndex == 3
              ? AdminMoreScreen(admin: widget.admin)
              : AdminProfileScreen(admin: widget.admin),
        ),
        bottomNavigationBar: Container(
          decoration: BoxDecoration(
            color: AppTheme.surface(context),
            border: Border(
              top: BorderSide(color: AppTheme.borderOf(context), width: 1),
            ),
            boxShadow: [
              BoxShadow(
                color: AppTheme.shadowColor(context),
                blurRadius: 10,
                offset: const Offset(0, -2),
              ),
            ],
          ),
          child: StreamBuilder<int>(
            stream: ChatService.streamTotalNoLeidosEmprendimiento(
              widget.admin.id,
            ),
            builder: (context, unreadSnap) {
              final noLeidos = unreadSnap.data ?? 0;
              Widget iconoChat(bool seleccionado) {
                final icon = Icon(
                  seleccionado
                      ? Icons.chat_bubble_rounded
                      : Icons.chat_bubble_outline_rounded,
                  color: seleccionado ? AppTheme.accent(context) : null,
                );
                if (noLeidos <= 0) return icon;
                return Badge(
                  backgroundColor: const Color(0xFFE03E7D),
                  label: Text(
                    noLeidos > 99 ? '99+' : '$noLeidos',
                    style: const TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  child: icon,
                );
              }

              return Container(
                decoration: BoxDecoration(
                  color: AppTheme.surface(context),
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(24),
                  ),
                  border: Border(
                    top: BorderSide(color: AppTheme.borderOf(context), width: 1),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: AppTheme.shadowColor(context),
                      blurRadius: 16,
                      offset: const Offset(0, -4),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(24),
                  ),
                  child: NavigationBarTheme(
                    data: NavigationBarThemeData(
                      height: 68,
                      backgroundColor: AppTheme.surface(context),
                      indicatorColor: AppTheme.accentSoft(context),
                      labelTextStyle: WidgetStateProperty.resolveWith((states) {
                        final selected = states.contains(WidgetState.selected);
                        return TextStyle(
                          fontSize: 11,
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w500,
                          color: selected
                              ? AppTheme.accent(context)
                              : AppTheme.textMuted(context),
                        );
                      }),
                      iconTheme: WidgetStateProperty.resolveWith((states) {
                        final selected = states.contains(WidgetState.selected);
                        return IconThemeData(
                          size: 22,
                          color: selected
                              ? AppTheme.accent(context)
                              : AppTheme.textMuted(context),
                        );
                      }),
                    ),
                    child: NavigationBar(
                      selectedIndex: _footerIndex,
                      onDestinationSelected: (indice) {
                        setState(() => _footerIndex = indice);
                      },
                      destinations: [
                        const NavigationDestination(
                          icon: Icon(Icons.home_outlined),
                          selectedIcon: Icon(Icons.home_rounded),
                          label: 'Inicio',
                        ),
                        const NavigationDestination(
                          icon: Icon(Icons.flash_on_outlined),
                          selectedIcon: Icon(Icons.flash_on_rounded),
                          label: 'Ventas',
                        ),
                        NavigationDestination(
                          icon: iconoChat(false),
                          selectedIcon: iconoChat(true),
                          label: 'Chat',
                        ),
                        const NavigationDestination(
                          icon: Icon(Icons.badge_outlined),
                          selectedIcon: Icon(Icons.badge_rounded),
                          label: 'Equipo',
                        ),
                        const NavigationDestination(
                          icon: Icon(Icons.person_outline),
                          selectedIcon: Icon(Icons.person_rounded),
                          label: 'Perfil',
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        ),
      ),
    );
  }

  Widget _buildHomeContent() {
    final db = FirebaseFirestore.instance;
    final hoy = DateTime.now();
    final inicioHoy = DateTime(hoy.year, hoy.month, hoy.day);
    final finHoy = inicioHoy.add(const Duration(days: 1));

    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        // Cabecera minimalista curva con gradiente VendiX
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
          decoration: BoxDecoration(
            gradient: AppTheme.brandGradient(context),
            borderRadius: const BorderRadius.vertical(
              bottom: Radius.circular(30),
            ),
          ),
          child: Row(
            children: [
              if (Navigator.canPop(context)) ...[
                InkWell(
                  onTap: () => Navigator.maybePop(context),
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      Icons.arrow_back_ios_new,
                      size: 16,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
              ] else ...[
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.storefront_rounded,
                    size: 20,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'EMPRENDEDOR',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.8),
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.3,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${_saludo()}, ${widget.admin.nombre}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                      ),
                    ),
                  ],
                ),
              ),
              StreamBuilder<int>(
                stream: ChatService.streamTotalNoLeidosEmprendimiento(
                  widget.admin.id,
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
                              adminId: widget.admin.id,
                              rolUsuario: ChatRol.admin,
                              nombreUsuario: widget.admin.nombreCompleto,
                              nombreEmprendimiento:
                                  widget.admin.nombreEmprendimiento,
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
                              color: Colors.white.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: const Icon(
                              Icons.chat_bubble_outline_rounded,
                              size: 19,
                              color: Colors.white,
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
              InkWell(
                onTap: () => setState(() => _footerIndex = 4),
                borderRadius: BorderRadius.circular(22),
                child: Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.45),
                      width: 1.5,
                    ),
                  ),
                  child: StreamBuilder<String?>(
                    stream: PerfilFotoService.fotoStream(widget.admin.id),
                    builder: (context, fotoSnap) {
                      final foto = fotoSnap.data;
                      if (foto != null && foto.isNotEmpty) {
                        return CircleAvatar(
                          radius: 19,
                          backgroundColor: Colors.white.withValues(alpha: 0.22),
                          backgroundImage: NetworkImage(foto),
                        );
                      }
                      return CircleAvatar(
                        radius: 19,
                        backgroundColor: Colors.white.withValues(alpha: 0.22),
                        child: Text(
                          widget.admin.iniciales,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [

        // Live Banner en Tiempo Real desde Firestore
        StreamBuilder<QuerySnapshot>(
          stream: db
              .collection('jornadas')
              .where('estado', isEqualTo: 'activa')
              .snapshots(),
          builder: (context, snapJornadas) {
            final hayLive = snapJornadas.data?.docs.isNotEmpty ?? false;
            String detalleLive = 'No hay jornada en curso';

            if (hayLive) {
              final primerDoc =
                  snapJornadas.data!.docs.first.data() as Map<String, dynamic>;
              detalleLive =
                  primerDoc['nombre']?.toString() ?? 'TikTok & FB Live';
            }

            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: hayLive
                    ? AppTheme.accentSoft(context)
                    : AppTheme.surfaceAlt(context),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppTheme.borderOf(context)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: hayLive
                          ? AppTheme.greenOf(context)
                          : AppTheme.textMuted(context),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    hayLive ? 'EN VIVO AHORA' : 'SIN LIVE ACTIVO',
                    style: TextStyle(
                      color: hayLive
                          ? AppTheme.accent(context)
                          : AppTheme.textMuted(context),
                      fontWeight: FontWeight.bold,
                      fontSize: 11,
                      letterSpacing: 0.5,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    detalleLive,
                    style: TextStyle(color: AppTheme.textMuted(context), fontSize: 11),
                  ),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 18),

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
            IconButton(
              tooltip: _mostrarImportes
                  ? 'Ocultar importes'
                  : 'Mostrar importes',
              visualDensity: VisualDensity.compact,
              constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
              padding: EdgeInsets.zero,
              color: AppTheme.accent(context),
              onPressed: () => setState(
                () => _mostrarImportes = !_mostrarImportes,
              ),
              icon: Icon(
                _mostrarImportes
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),

        // KPIs en Grid 2x2 calculados 100% en tiempo real desde Firestore
        ValueListenableBuilder<int>(
          valueListenable: ClientService.sessionVersion,
          builder: (context, _, _) {
            return StreamBuilder<QuerySnapshot>(
              stream: db.collection('clientes').snapshots(),
              builder: (context, snapClientes) {
                final misClientesIds = (snapClientes.data?.docs ?? [])
                    .where((d) {
                      final data = d.data() as Map<String, dynamic>;
                      return ClientService.clientePerteneceATienda(
                        data,
                        widget.admin.id,
                      );
                    })
                    .map((d) => d.id)
                    .toSet();

                return StreamBuilder<QuerySnapshot>(
                  stream: db.collection('compras').snapshots(),
                  builder: (context, snapCompras) {
                    final docsCompras = snapCompras.data?.docs ?? [];

                    return StreamBuilder<QuerySnapshot>(
                      stream: db.collection('pagos').snapshots(),
                      builder: (context, snapPagos) {
                        final docsPagos = snapPagos.data?.docs ?? [];
                        final idsTienda = <String>{
                          widget.admin.id,
                          ...ClientService.activeStoreIds,
                        };

                        double totalVendidoHoy = 0;
                        int prendasVendidasHoy = 0;
                        double totalVendidoHistorico = 0;

                        for (final doc in docsCompras) {
                          final d = doc.data() as Map<String, dynamic>;
                          final admId = d['adminId']?.toString().trim() ?? '';
                          final cId = d['clienteId']?.toString() ?? '';
                          final pertenece =
                              (admId.isNotEmpty && idsTienda.contains(admId)) ||
                              misClientesIds.contains(cId);

                          if (!pertenece) continue;

                      final monto = (d['total'] ?? d['subtotal'] ?? 0)
                          .toDouble();
                      final cant = (d['cantidad'] is num)
                          ? (d['cantidad'] as num).toInt()
                          : 1;

                      totalVendidoHistorico += monto;

                      final ts = d['fecha'];
                      if (ts is Timestamp) {
                        final fecha = ts.toDate();
                        if (fecha.isAfter(inicioHoy) &&
                            fecha.isBefore(finHoy)) {
                          totalVendidoHoy += monto;
                          prendasVendidasHoy += cant;
                        }
                      }
                    }

                    double cobradoHoy = 0;
                    double totalCobradoHistorico = 0;

                    for (final doc in docsPagos) {
                      final d = doc.data() as Map<String, dynamic>;
                      final admId = d['adminId']?.toString().trim() ?? '';
                      final cId = d['clienteId']?.toString() ?? '';
                      final pertenece =
                          (admId.isNotEmpty && idsTienda.contains(admId)) ||
                          misClientesIds.contains(cId);

                      if (!pertenece) continue;

                      final monto = (d['monto'] ?? 0).toDouble();
                      totalCobradoHistorico += monto;

                      final ts = d['fecha'];
                      if (ts is Timestamp) {
                        final fecha = ts.toDate();
                        if (fecha.isAfter(inicioHoy) &&
                            fecha.isBefore(finHoy)) {
                          cobradoHoy += monto;
                        }
                      }
                    }

                    final saldoPorCobrar =
                        (totalVendidoHistorico - totalCobradoHistorico);
                    final porCobrar = saldoPorCobrar > 0.001
                        ? saldoPorCobrar
                        : 0.0;

                    return Column(
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: _buildMetricCard(
                                titulo: 'Total Vendido Hoy',
                                valor: _mostrarImportes
                                    ? '\$${totalVendidoHoy.toStringAsFixed(2)}'
                                    : _mascaraImporte(totalVendidoHoy),
                                colorValor: AppTheme.textPrimary(context),
                                icon: Icons.trending_up_rounded,
                                iconBg: AppTheme.accentSoft(context),
                                iconColor: AppTheme.accent(context),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _buildMetricCard(
                                titulo: 'Productos Vendidos',
                                valor: '$prendasVendidasHoy',
                                colorValor: AppTheme.accent(context),
                                icon: Icons.checkroom_outlined,
                                iconBg: AppTheme.pinkSoft(context),
                                iconColor: const Color(0xFFD84A75),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: _buildMetricCard(
                                titulo: 'Cobrado Hoy',
                                valor: _mostrarImportes
                                    ? '\$${cobradoHoy.toStringAsFixed(2)}'
                                    : _mascaraImporte(cobradoHoy),
                                colorValor: AppTheme.greenOf(context),
                                icon: Icons.account_balance_wallet_outlined,
                                iconBg: AppTheme.greenSoft(context),
                                iconColor: AppTheme.greenOf(context),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _buildMetricCard(
                                titulo: 'Por Cobrar',
                                valor: _mostrarImportes
                                    ? '\$${porCobrar.toStringAsFixed(2)}'
                                    : _mascaraImporte(porCobrar),
                                colorValor: const Color(0xFFD84A75),
                                icon: Icons.pending_actions_rounded,
                                iconBg: AppTheme.orangeSoft(context),
                                iconColor: AppTheme.orangeOf(context),
                              ),
                            ),
                          ],
                        ),
                      ],
                    );
                  },
                );
              },
            );
              },
            );
          },
        ),
        const SizedBox(height: 24),

        // Acceso a la ubicación física registrada de esta tienda.
        SizedBox(
          width: double.infinity,
          height: 52,
          child: ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.violet,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => AdminStoreLocationScreen(admin: widget.admin),
                ),
              );
            },
            icon: const Icon(Icons.location_on_outlined, size: 20),
            label: const Text(
              'MI UBICACIÓN',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
            ),
          ),
        ),
        const SizedBox(height: 24),

        // Accesos Rápidos en cuadrícula moderna 2x2
        Row(
          children: [
            Text(
              'Accesos Rápidos',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: AppTheme.textPrimary(context),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        StreamBuilder<int>(
          stream: ChatService.streamTotalNoLeidosEmprendimiento(
            widget.admin.id,
          ),
          builder: (context, unreadSnap) {
            final noLeidos = unreadSnap.data ?? 0;
            return GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 1.38,
              children: [
                _buildQuickAccessGridCard(
                  icon: Icons.forum_outlined,
                  iconBg: AppTheme.accentSoft(context),
                  iconColor: AppTheme.accent(context),
                  title: 'Mensajes',
                  subtitle: noLeidos > 0
                      ? '$noLeidos sin leer'
                      : 'Chat en vivo',
                  badgeCount: noLeidos,
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => StoreChatsListScreen(
                          adminId: widget.admin.id,
                          rolUsuario: ChatRol.admin,
                          nombreUsuario: widget.admin.nombreCompleto,
                          nombreEmprendimiento:
                              widget.admin.nombreEmprendimiento,
                        ),
                      ),
                    );
                  },
                ),
                _buildQuickAccessGridCard(
                  icon: Icons.people_outline,
                  iconBg: AppTheme.accentSoft(context),
                  iconColor: AppTheme.accent(context),
                  title: 'Clientas',
                  subtitle: 'Saldos y compras',
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const ClientsScreen()),
                    );
                  },
                ),
                _buildQuickAccessGridCard(
                  icon: Icons.checkroom_outlined,
                  iconBg: AppTheme.pinkSoft(context),
                  iconColor: const Color(0xFFD84A75),
                  title: 'Productos',
                  subtitle: 'Catálogo y precios',
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const ClothingPricesScreen(),
                      ),
                    );
                  },
                ),
                _buildQuickAccessGridCard(
                  icon: Icons.bar_chart_outlined,
                  iconBg: AppTheme.greenSoft(context),
                  iconColor: AppTheme.greenOf(context),
                  title: 'Estadísticas',
                  subtitle: 'Rendimiento del live',
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const StatisticsScreen(),
                      ),
                    );
                  },
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 12),

        // Gestión de Secretarios (Exclusivo Administrador)
        Container(
          decoration: BoxDecoration(
            color: AppTheme.amberSoft(context),
            border: Border.all(color: AppTheme.amberBorder(context), width: 1.2),
            borderRadius: BorderRadius.circular(16),
          ),
          child: ListTile(
            onTap: () {
              setState(() => _footerIndex = 3);
            },
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 4,
            ),
            leading: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFFFA000),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.badge_outlined,
                color: Colors.white,
                size: 20,
              ),
            ),
            title: Text(
              'Gestión de Secretarios',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 13,
                color: AppTheme.isDark(context)
                    ? const Color(0xFFFFD180)
                    : const Color(0xFF5D4037),
              ),
            ),
            subtitle: Text(
              'Aprobar solicitudes y ver equipo activo',
              style: TextStyle(
                fontSize: 10,
                color: AppTheme.isDark(context)
                    ? const Color(0xFFD7B78A)
                    : const Color(0xFF8D6E63),
                fontWeight: FontWeight.w600,
              ),
            ),
            trailing: const Icon(
              Icons.arrow_forward_ios,
              size: 14,
              color: Color(0xFFFFA000),
            ),
          ),
        ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMetricCard({
    required String titulo,
    required String valor,
    required Color colorValor,
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: AppTheme.cardDecoration(context, radius: 20, elevated: true),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, size: 18, color: iconColor),
          ),
          const SizedBox(height: 12),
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
          const SizedBox(height: 4),
          Text(
            valor,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: colorValor,
              letterSpacing: -0.3,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickAccessGridCard({
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    int badgeCount = 0,
  }) {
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
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: iconBg,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(icon, color: iconColor, size: 20),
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
                      Icons.arrow_forward_ios_rounded,
                      size: 13,
                      color: AppTheme.textMuted(context),
                    ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13.5,
                      color: AppTheme.textPrimary(context),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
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

class AdminStoreLocationScreen extends StatelessWidget {
  final AdministradorModel admin;

  const AdminStoreLocationScreen({super.key, required this.admin});

  Future<void> _abrirSelectorUbicacion(
    BuildContext context, {
    StoreLocation? ubicacionActual,
    String? direccionActual,
  }) async {
    final seleccion = await StoreLocationPickerPage.show(
      context,
      initialLocation: ubicacionActual,
      queryAddress: direccionActual ?? '',
      title: 'Ubicación de tu tienda',
    );

    if (seleccion == null) return;

    try {
      final db = FirebaseFirestore.instance;
      final batch = db.batch();
      final docAdmin = db.collection('emprendedores').doc(admin.id);
      final currentUid = FirebaseAuth.instance.currentUser?.uid;

      final dir = (seleccion.address ?? direccionActual ?? '').trim();
      final datos = {
        'direccionTienda': dir,
        'latitudTienda': seleccion.latitude,
        'longitudTienda': seleccion.longitude,
        'direccion': dir,
        'latitud': seleccion.latitude,
        'longitud': seleccion.longitude,
        'ubicacion_tienda': {
          'direccion': dir,
          'latitud': seleccion.latitude,
          'longitud': seleccion.longitude,
        },
        'actualizadoEn': FieldValue.serverTimestamp(),
      };

      batch.set(docAdmin, datos, SetOptions(merge: true));
      if (currentUid != null && currentUid.isNotEmpty) {
        final docUser = db.collection('usuarios').doc(currentUid);
        batch.set(docUser, datos, SetOptions(merge: true));
      }
      await batch.commit();

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('📍 ¡Ubicación de la tienda guardada con éxito!'),
            backgroundColor: AppTheme.violet,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('No se pudo guardar la ubicación: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('emprendedores')
          .doc(admin.id)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Scaffold(
            backgroundColor: AppTheme.bg(context),
            appBar: AppBar(
              title: const Text('Mi ubicación'),
              backgroundColor: AppTheme.surface(context),
              foregroundColor: AppTheme.accent(context),
            ),
            body: const Center(
              child: Text('No se pudo cargar la ubicación de la tienda.'),
            ),
          );
        }
        if (!snapshot.hasData) {
          return Scaffold(
            backgroundColor: AppTheme.bg(context),
            appBar: AppBar(
              title: const Text('Mi ubicación'),
              backgroundColor: AppTheme.surface(context),
              foregroundColor: AppTheme.accent(context),
            ),
            body: const Center(child: CircularProgressIndicator()),
          );
        }

        final tienda = snapshot.data?.data() ?? const <String, dynamic>{};
        double? latitud;
        double? longitud;
        String direccion = '';

        if (tienda['latitudTienda'] != null && tienda['longitudTienda'] != null) {
          latitud = (tienda['latitudTienda'] is num)
              ? (tienda['latitudTienda'] as num).toDouble()
              : double.tryParse(tienda['latitudTienda'].toString());
          longitud = (tienda['longitudTienda'] is num)
              ? (tienda['longitudTienda'] as num).toDouble()
              : double.tryParse(tienda['longitudTienda'].toString());
        }
        if (latitud == null || longitud == null) {
          if (tienda['latitud'] != null && tienda['longitud'] != null) {
            latitud = (tienda['latitud'] is num)
                ? (tienda['latitud'] as num).toDouble()
                : double.tryParse(tienda['latitud'].toString());
            longitud = (tienda['longitud'] is num)
                ? (tienda['longitud'] as num).toDouble()
                : double.tryParse(tienda['longitud'].toString());
          }
        }
        if ((latitud == null || longitud == null) &&
            tienda['ubicacion_tienda'] is Map) {
          final u = tienda['ubicacion_tienda'] as Map;
          if (u['latitud'] != null && u['longitud'] != null) {
            latitud = (u['latitud'] is num)
                ? (u['latitud'] as num).toDouble()
                : double.tryParse(u['latitud'].toString());
            longitud = (u['longitud'] is num)
                ? (u['longitud'] as num).toDouble()
                : double.tryParse(u['longitud'].toString());
          }
          if (direccion.isEmpty && u['direccion'] != null) {
            direccion = u['direccion'].toString().trim();
          }
        }
        if (direccion.isEmpty) {
          direccion = (tienda['direccionTienda'] ??
                  tienda['direccion'] ??
                  '')
              .toString()
              .trim();
        }

        final tieneUbicacion = latitud != null &&
            longitud != null &&
            !(latitud == 0 && longitud == 0);
        final lat = latitud ?? 0.0;
        final lng = longitud ?? 0.0;

        return Scaffold(
          backgroundColor: AppTheme.bg(context),
          appBar: AppBar(
            title: const Text('Mi ubicación'),
            backgroundColor: AppTheme.surface(context),
            foregroundColor: AppTheme.accent(context),
            actions: [
              IconButton(
                icon: const Icon(Icons.edit_location_alt_rounded),
                tooltip: 'Cambiar ubicación',
                onPressed: () => _abrirSelectorUbicacion(
                  context,
                  ubicacionActual: tieneUbicacion
                      ? StoreLocation(
                          latitude: lat,
                          longitude: lng,
                          address: direccion,
                        )
                      : null,
                  direccionActual: direccion,
                ),
              ),
            ],
          ),
          floatingActionButton: tieneUbicacion
              ? FloatingActionButton.extended(
                  heroTag: 'fab_cambiar_ubicacion_admin',
                  backgroundColor: AppTheme.violet,
                  foregroundColor: Colors.white,
                  icon: const Icon(Icons.edit_location_alt_rounded),
                  label: const Text('Cambiar ubicación (GPS / Mapa)'),
                  onPressed: () => _abrirSelectorUbicacion(
                    context,
                    ubicacionActual: StoreLocation(
                      latitude: lat,
                      longitude: lng,
                      address: direccion,
                    ),
                    direccionActual: direccion,
                  ),
                )
              : null,
          body: !tieneUbicacion
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.location_off_outlined,
                          size: 52,
                          color: AppTheme.muted,
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'Aún no has registrado la ubicación de tu tienda.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                            color: AppTheme.textPrimary(context),
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Tus clientes verán esta ubicación en tiempo real en la app y el asistente virtual podrá guiarlos con precisión.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 13, color: Colors.grey),
                        ),
                        const SizedBox(height: 20),
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: AppTheme.violet,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 22,
                              vertical: 13,
                            ),
                          ),
                          onPressed: () => _abrirSelectorUbicacion(context),
                          icon: const Icon(Icons.my_location_rounded),
                          label: const Text(
                            'Definir ubicación (GPS / Mapa)',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextButton.icon(
                          onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => AdminProfileScreen(admin: admin),
                            ),
                          ),
                          icon: const Icon(Icons.account_circle_outlined, size: 18),
                          label: const Text('Configurar datos en mi perfil'),
                        ),
                      ],
                    ),
                  ),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (direccion.isNotEmpty)
                      Container(
                        color: AppTheme.surface(context),
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(Icons.location_on, color: AppTheme.accent(context)),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                direccion,
                                style: TextStyle(
                                  color: AppTheme.textPrimary(context),
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            InkWell(
                              onTap: () => _abrirSelectorUbicacion(
                                context,
                                ubicacionActual: StoreLocation(
                                  latitude: lat,
                                  longitude: lng,
                                  address: direccion,
                                ),
                                direccionActual: direccion,
                              ),
                              child: const Padding(
                                padding: EdgeInsets.all(4.0),
                                child: Text(
                                  'Cambiar',
                                  style: TextStyle(
                                    color: AppTheme.violet,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, constraints) => StoreLocationPreview(
                          latitude: lat,
                          longitude: lng,
                          height: constraints.maxHeight,
                        ),
                      ),
                    ),
                  ],
                ),
        );
      },
    );
  }
}
