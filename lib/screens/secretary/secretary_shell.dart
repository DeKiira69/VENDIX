import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'home_screen.dart';
import 'quick_sales_screen.dart';
import 'clients_screen.dart';
import 'statistics_screen.dart';
import 'more_screen.dart';
import '../chat/store_chats_list_screen.dart';
import '../../models/chat_model.dart';
import '../../services/chat_service.dart';
import '../../services/client_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/emprendimiento_bloqueado_view.dart';

class SecretaryShell extends StatefulWidget {
  final String? adminIdInicial;
  final String? nombreEmprendimientoInicial;
  final String? adminNombreInicial;

  const SecretaryShell({
    super.key,
    this.adminIdInicial,
    this.nombreEmprendimientoInicial,
    this.adminNombreInicial,
  });

  @override
  State<SecretaryShell> createState() => _SecretaryShellState();
}

class _SecretaryShellState extends State<SecretaryShell> {
  int _indiceActual = 0;
  DateTime? _ultimoToqueAtras;

  @override
  void initState() {
    super.initState();
    _inicializarSesionEmprendimiento();
  }

  Future<void> _inicializarSesionEmprendimiento() async {
    if (widget.adminIdInicial != null && widget.adminIdInicial!.isNotEmpty) {
      ClientService.setActiveSecretarySession(
        adminId: widget.adminIdInicial!,
        nombreEmprendimiento: widget.nombreEmprendimientoInicial,
        adminNombre: widget.adminNombreInicial,
      );
      if (mounted) setState(() {});
      return;
    }

    if (ClientService.activeSecretaryAdminId != null &&
        ClientService.activeSecretaryAdminId!.isNotEmpty) {
      return;
    }

    // Resolver el primer empleo activo de secretarios en Firestore sin requerir índice compuesto
    final currentUser = FirebaseAuth.instance.currentUser;
    final uid = currentUser?.uid;
    if (uid == null) return;

    final db = FirebaseFirestore.instance;
    Map<String, dynamic>? dataActiva;

    bool esEmpleoAprobado(Map<String, dynamic> d) {
      final estadoSol = d['estado_solicitud']?.toString().toLowerCase();
      if (estadoSol == 'rechazado') return false;
      final estStr = d['estado']?.toString().toLowerCase();
      return d['aprobado'] == true ||
          d['estado'] == true ||
          estStr == 'activo' ||
          estStr == 'aprobado';
    }

    try {
      final snap = await db
          .collection('secretarios')
          .where(
            Filter.or(
              Filter('clienteId', isEqualTo: uid),
              Filter('uid', isEqualTo: uid),
            ),
          )
          .get();

      for (final doc in snap.docs) {
        final d = doc.data();
        if (esEmpleoAprobado(d) &&
            (d['adminId']?.toString().trim() ?? '').isNotEmpty) {
          dataActiva = d;
          break;
        }
      }
    } catch (_) {}

    if (dataActiva == null) {
      try {
        final docDir = await db.collection('secretarios').doc(uid).get();
        if (docDir.exists && docDir.data() != null) {
          final d = docDir.data()!;
          if (esEmpleoAprobado(d)) dataActiva = d;
        }
      } catch (_) {}
    }

    if (dataActiva == null &&
        currentUser?.email != null &&
        currentUser!.email!.trim().isNotEmpty) {
      try {
        final porCorreo = await db
            .collection('secretarios')
            .where('correo', isEqualTo: currentUser.email!.trim().toLowerCase())
            .get();
        for (final doc in porCorreo.docs) {
          final d = doc.data();
          if (esEmpleoAprobado(d) &&
              (d['adminId']?.toString().trim() ?? '').isNotEmpty) {
            dataActiva = d;
            break;
          }
        }
      } catch (_) {}
    }

    if (dataActiva == null) {
      try {
        final uDoc = await db.collection('usuarios').doc(uid).get();
        final uData = uDoc.data();
        if (uData != null &&
            (uData['adminId']?.toString().trim() ?? '').isNotEmpty) {
          dataActiva = uData;
        }
      } catch (_) {}
    }

    if (dataActiva != null) {
      final adminId = dataActiva['adminId']?.toString().trim() ?? '';
      final emp = dataActiva['nombreEmprendimiento']?.toString();
      final adminNom = dataActiva['adminNombre']?.toString();
      final cod = dataActiva['codigoLive']?.toString();

      if (adminId.isNotEmpty) {
        ClientService.setActiveSecretarySession(
          adminId: adminId,
          nombreEmprendimiento: emp,
          adminNombre: adminNom,
          codigoLive: cod,
        );
        if (mounted) setState(() {});
      }
    }
  }

  void cambiarPantalla(int indice) {
    if (indice < 0 || indice > 5) return;

    setState(() {
      _indiceActual = indice;
    });
  }

  @override
  Widget build(BuildContext context) {
    final List<Widget> pantallas = [
      HomeScreen(
        alAbrirVentas: () => cambiarPantalla(1),
        alAbrirClientes: () => cambiarPantalla(2),
        alAbrirEstadisticas: () => cambiarPantalla(4),
        alAbrirMas: () => cambiarPantalla(5),
      ),
      QuickSalesScreen(onVolver: () => cambiarPantalla(0)),
      ClientsScreen(onVolver: () => cambiarPantalla(0)),
      StoreChatsListScreen(
        rolUsuario: ChatRol.secretario,
        nombreEmprendimiento:
            ClientService.activeSecretaryNombreEmprendimiento ?? '',
        esPestana: true,
      ),
      StatisticsScreen(onVolver: () => cambiarPantalla(0)),
      const MoreScreen(),
    ];

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;

        // 1. Si no estamos en Inicio, regresar a Inicio
        if (_indiceActual != 0) {
          cambiarPantalla(0);
          return;
        }

        // 2. Si ya estamos en Inicio, confirmación para salir limpiamente
        final ahora = DateTime.now();
        if (_ultimoToqueAtras == null ||
            ahora.difference(_ultimoToqueAtras!) > const Duration(seconds: 2)) {
          _ultimoToqueAtras = ahora;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Presiona atrás de nuevo para salir de la aplicación'),
              duration: Duration(seconds: 2),
              behavior: SnackBarBehavior.floating,
            ),
          );
          return;
        }

        // 3. Salida limpia al sistema operativo sin pantalla negra ni congelamiento
        await SystemNavigator.pop();
      },
      child: ValueListenableBuilder<int>(
        valueListenable: ClientService.sessionVersion,
        builder: (context, _, _) => EmprendimientoBloqueadoGuard(
          adminId: ClientService.activeAdminId,
          child: Scaffold(
        backgroundColor: AppTheme.background,
        body: IndexedStack(index: _indiceActual, children: pantallas),
        bottomNavigationBar: ValueListenableBuilder<int>(
          valueListenable: ClientService.sessionVersion,
          builder: (context, _, _) {
            final adminIdActivo = ClientService.activeAdminId;
            return StreamBuilder<int>(
              stream: adminIdActivo.isNotEmpty
                  ? ChatService.streamTotalNoLeidosEmprendimiento(adminIdActivo)
                  : Stream.value(0),
              builder: (context, unreadSnap) {
                final noLeidos = unreadSnap.data ?? 0;
                final chatIcon = noLeidos > 0
                    ? Badge(
                        backgroundColor: const Color(0xFFE03E7D),
                        label: Text(
                          noLeidos > 99 ? '99+' : '$noLeidos',
                          style: const TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        child: const Icon(Icons.chat_bubble_outline_rounded),
                      )
                    : const Icon(Icons.chat_bubble_outline_rounded);

                return BottomNavigationBar(
                  currentIndex: _indiceActual,
                  onTap: cambiarPantalla,
                  type: BottomNavigationBarType.fixed,
                  backgroundColor: Colors.white,
                  selectedItemColor: AppTheme.violet,
                  unselectedItemColor: AppTheme.muted,
                  selectedFontSize: 10,
                  unselectedFontSize: 10,
                  items: [
                    const BottomNavigationBarItem(
                      icon: Icon(Icons.home_outlined),
                      label: 'Inicio',
                    ),
                    const BottomNavigationBarItem(
                      icon: Icon(Icons.receipt_long_outlined),
                      label: 'Ventas',
                    ),
                    const BottomNavigationBarItem(
                      icon: Icon(Icons.people_outline),
                      label: 'Clientas',
                    ),
                    BottomNavigationBarItem(
                      icon: chatIcon,
                      label: 'Chat',
                    ),
                    const BottomNavigationBarItem(
                      icon: Icon(Icons.bar_chart_outlined),
                      label: 'Stats',
                    ),
                    const BottomNavigationBarItem(
                      icon: Icon(Icons.more_horiz),
                      label: 'Más',
                    ),
                  ],
                );
              },
            );
          },
        ),
      ),
      ),
      ),
    );
  }
}
