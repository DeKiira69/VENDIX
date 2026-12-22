import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../models/administrador_model.dart';
import '../../services/client_service.dart';
import '../../services/perfil_foto_service.dart';
import '../../services/support_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/theme_toggle_widget.dart';
import '../admin/admin_home_screen.dart';
import '../auth/login_screen.dart';
import '../secretary/secretary_shell.dart';
import 'client_shell.dart';
import 'create_entrepreneur_request_screen.dart';
import 'enter_code_screen.dart';
import 'entrepreneur_status_screen.dart';
import 'solicitud_empleo_screen.dart';

/// Pantalla inteligente de bienvenida / selección para el rol Cliente.
///
/// Detecta asociaciones existentes (tiendas y empleos) y enruta
/// automáticamente cuando solo hay una, o muestra un picker cuando hay varias.
/// Si no hay ninguna, muestra las 2 tarjetas originales.
class ClientWelcomeHubScreen extends StatefulWidget {
  const ClientWelcomeHubScreen({super.key});

  @override
  State<ClientWelcomeHubScreen> createState() => _ClientWelcomeHubScreenState();
}

class _ClientWelcomeHubScreenState extends State<ClientWelcomeHubScreen> {
  static const Color violeta = Color(0xFF6C4AB6);
  static const Color violetaOscuro = Color(0xFF4D2C91);
  static const Color rosa = Color(0xFFE9A6C8);

  bool _cargando = true;
  List<Map<String, dynamic>> _misTiendas = [];
  List<Map<String, dynamic>> _misEmpleos = [];

  String _saludo() {
    final hora = DateTime.now().hour;
    if (hora < 12) return 'Buenos días';
    if (hora < 19) return 'Buenas tardes';
    return 'Buenas noches';
  }

  @override
  void initState() {
    super.initState();
    _detectarAsociaciones();
  }

  Future<void> _detectarAsociaciones() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null || uid.isEmpty) {
      if (mounted) setState(() => _cargando = false);
      return;
    }

    try {
      final db = FirebaseFirestore.instance;

      // Consultar tiendas del cliente y empleos aprobados en paralelo
      final resultados = await Future.wait([
        db.collection('usuarios').doc(uid).collection('mis_tiendas').get(),
        db
            .collection('secretarios')
            .where('clienteId', isEqualTo: uid)
            .get(),
      ]);

      final tiendasSnap = resultados[0] as QuerySnapshot;
      final empleosSnap = resultados[1] as QuerySnapshot;

      final tiendas = tiendasSnap.docs
          .where((d) {
            final data = d.data() as Map<String, dynamic>;
            return ClientService.clienteEstaActivo(data);
          })
          .map((d) {
            final data = d.data() as Map<String, dynamic>;
            return {...data, 'docId': d.id};
          })
          .toList();

      final empleos = empleosSnap.docs.where((d) {
        final data = d.data() as Map<String, dynamic>;
        final est = data['estado_solicitud']?.toString().toLowerCase() ?? '';
        return (data['aprobado'] == true || data['estado'] == true) &&
            est != 'renunciado' &&
            est != 'rechazado';
      }).map((d) {
        final data = d.data() as Map<String, dynamic>;
        return {...data, 'docId': d.id};
      }).toList();

      if (!mounted) return;

      setState(() {
        _misTiendas = tiendas;
        _misEmpleos = empleos;
        _cargando = false;
      });
    } catch (_) {
      if (mounted) setState(() => _cargando = false);
    }
  }

  /// Abre la segunda página completa de registro y verificación de emprendedor
  /// (nombre de negocio, cédula de 10 dígitos, giro/descripción y fotos de cédula).
  void _mostrarModalEmprendedor() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => const CreateEntrepreneurRequestScreen(),
      ),
    );
  }

  /// Activa una tienda como la tienda activa y navega a ClientShell
  Future<void> _activarTiendaYEntrar(Map<String, dynamic> tienda) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    final adminId = tienda['adminId']?.toString() ?? '';
    final codigo = tienda['codigoLive']?.toString() ?? '';
    final secretarioId = tienda['secretarioId']?.toString() ?? '';

    final nombreTienda =
        tienda['nombreEmprendimiento']?.toString().trim() ?? 'Tienda';

    try {
      await ClientService.vincularUsuarioActualATienda(
        adminId: adminId,
        secretarioId: secretarioId,
        codigoLive: codigo,
        nombreEmprendimiento: nombreTienda,
        adminNombre: tienda['adminNombre']?.toString(),
        registrarEnMisTiendas: false,
      );
    } catch (_) {}

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Cambiaste a $nombreTienda'),
        backgroundColor: AppTheme.violet,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const ClientShell()),
      (route) => false,
    );
  }

  /// Navega al modo secretario con los datos del empleo, verificando que el
  /// emprendimiento no esté bloqueado.
  Future<void> _entrarComoSecretario(Map<String, dynamic> empleo) async {
    final adminId = empleo['adminId']?.toString().trim() ?? '';
    if (adminId.isNotEmpty) {
      try {
        final empDoc = await FirebaseFirestore.instance
            .collection('emprendedores')
            .doc(adminId)
            .get();
        final empData = empDoc.data();
        if (empData != null &&
            SupportService.obtenerEstadoValidacion(empData) == 'bloqueado') {
          final motivo = empData['motivo_bloqueo']?.toString().trim() ?? '';
          final nombreEmp = (empData['nombreEmprendimiento'] ??
                  empleo['nombreEmprendimiento'] ??
                  'este emprendimiento')
              .toString()
              .trim();
          if (!mounted) return;
          await showDialog<void>(
            context: context,
            builder: (dialogCtx) => AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              title: const Row(
                children: [
                  Icon(Icons.block_rounded, color: Color(0xFFC62828)),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Emprendimiento bloqueado',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                  ),
                ],
              ),
              content: Text(
                motivo.isNotEmpty
                    ? 'El emprendimiento "$nombreEmp" está suspendido temporalmente.\n\nMotivo: $motivo\n\nNo puedes operar como secretario hasta que el Administrador lo desbloquee.'
                    : 'El emprendimiento "$nombreEmp" está suspendido temporalmente. No puedes operar como secretario hasta que el Administrador lo desbloquee.',
                style: const TextStyle(fontSize: 13, height: 1.4),
              ),
              actions: [
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: violeta),
                  onPressed: () => Navigator.pop(dialogCtx),
                  child: const Text('Entendido'),
                ),
              ],
            ),
          );
          return;
        }
      } catch (_) {}
    }

    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => SecretaryShell(
          adminIdInicial: empleo['adminId']?.toString(),
          nombreEmprendimientoInicial: empleo['nombreEmprendimiento']?.toString(),
          adminNombreInicial: empleo['adminNombre']?.toString(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final usuario = FirebaseAuth.instance.currentUser;
    final usuarioId = usuario?.uid ?? '';

    return Scaffold(
      backgroundColor: AppTheme.bg(context),
      body: SafeArea(
        child: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance
              .collection('usuarios')
              .doc(usuarioId)
              .snapshots(),
          builder: (context, snapshot) {
            final datos = snapshot.data?.data() ?? {};
            final nombre = datos['nombre']?.toString().trim() ?? '';
            final apellido = datos['apellido']?.toString().trim() ?? '';
            final nombreCompleto = [nombre, apellido]
                .where((s) => s.isNotEmpty)
                .join(' ');
            final nombreMostrar = nombreCompleto.isNotEmpty
                ? nombreCompleto
                : (usuario?.displayName ?? 'Cliente');

            final inicial = nombreMostrar.isNotEmpty
                ? nombreMostrar[0].toUpperCase()
                : 'C';

            if (_cargando) {
              return const Center(child: CircularProgressIndicator(color: violeta));
            }

            final activeAdminIdUsuario =
                datos['adminId']?.toString().trim() ?? '';
            final tieneTiendas = _misTiendas.isNotEmpty;
            final tieneEmpleos = _misEmpleos.isNotEmpty;
            final tieneAsociaciones = tieneTiendas || tieneEmpleos;

            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 30),
              children: [
                // ─── Header superior con perfil y salir ───
                _buildHeader(usuarioId, inicial, nombreMostrar),
                const SizedBox(height: 22),

                // ─── Banner Hero ───
                _buildBanner(tieneAsociaciones),
                const SizedBox(height: 24),

                // ─── Contenido dinámico según asociaciones ───
                if (tieneAsociaciones) ...[
                  // Sección: Mis Tiendas (Cliente)
                  if (tieneTiendas) ...[
                    _buildSeccionTitulo('Mis Tiendas', Icons.storefront_outlined, const Color(0xFFE91E63)),
                    const SizedBox(height: 10),
                    ..._misTiendas.map(
                      (tienda) => _buildTiendaCard(
                        tienda,
                        activeAdminIdUsuario: activeAdminIdUsuario,
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  // Sección: Mis Empleos (Secretario)
                  if (tieneEmpleos) ...[
                    _buildSeccionTitulo('Mis Empleos', Icons.badge_outlined, violeta),
                    const SizedBox(height: 10),
                    ..._misEmpleos.map((empleo) => _buildEmpleoCard(empleo)),
                    const SizedBox(height: 16),
                  ],

                  // Acciones adicionales
                  const Divider(height: 32),
                  _buildAccionSecundaria(
                    icono: Icons.add_business_outlined,
                    texto: 'Unirme a otro emprendimiento (código)',
                    color: const Color(0xFFE91E63),
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const EnterCodeScreen())),
                  ),
                  const SizedBox(height: 8),
                  _buildAccionSecundaria(
                    icono: Icons.work_outline_rounded,
                    texto: 'Solicitar empleo en otra tienda',
                    color: violeta,
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SolicitudEmpleoScreen())),
                  ),
                ] else ...[
                  // ─── Sin asociaciones: Mostrar tarjetas originales ───
                  Text(
                    'Selecciona una opción',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textPrimary(context),
                    ),
                  ),
                  const SizedBox(height: 14),
                  _HubCard(
                    titulo: 'Asociarse a un emprendimiento',
                    subtitulo:
                        'Ingresa el código proporcionado por el vendedor o secretario durante el live para comprar y consultar tus productos.',
                    etiqueta: 'MODO COMPRADOR',
                    etiquetaColor: const Color(0xFFE91E63),
                    icono: Icons.shopping_bag_outlined,
                    colorFondoIcono: AppTheme.pinkSoft(context),
                    colorIcono: const Color(0xFFE91E63),
                    botonTexto: 'Ingresar código del Live',
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const EnterCodeScreen()),
                      );
                    },
                  ),
                  const SizedBox(height: 14),
                  _HubCard(
                    titulo: 'Solicitar empleo',
                    subtitulo:
                        'Explora todos los emprendimientos registrados y postúlate para ser secretario y operador de ventas en transmisiones en vivo.',
                    etiqueta: 'OPORTUNIDAD LABORAL',
                    etiquetaColor: AppTheme.accent(context),
                    icono: Icons.work_outline_rounded,
                    colorFondoIcono: AppTheme.accentSoft(context),
                    colorIcono: AppTheme.accent(context),
                    botonTexto: 'Ver tiendas y postular',
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const SolicitudEmpleoScreen()),
                      );
                    },
                  ),
                  const SizedBox(height: 14),
                  _HubCard(
                    titulo: 'Trabajar como emprendedor',
                    subtitulo:
                        'Crea tu propia tienda en VendiX, registra productos, gestiona ventas en vivo y haz crecer tu negocio.',
                    etiqueta: 'EMPRENDIMIENTO',
                    etiquetaColor: AppTheme.greenOf(context),
                    icono: Icons.storefront_outlined,
                    colorFondoIcono: AppTheme.greenSoft(context),
                    colorIcono: AppTheme.greenOf(context),
                    botonTexto: 'Crear mi emprendimiento',
                    onTap: () => _mostrarModalEmprendedor(),
                  ),
                ],

                const SizedBox(height: 20),
                _MiSolicitudEmprendimientoSection(
                  usuarioId: usuarioId,
                  onNuevaSolicitud: _mostrarModalEmprendedor,
                ),
                const SizedBox(height: 12),
                _MisSolicitudesSection(usuarioId: usuarioId),
              ],
            );
          },
        ),
      ),
    );
  }

  // ─── Widgets auxiliares del Hub Inteligente ───

  Widget _buildHeader(String usuarioId, String inicial, String nombreMostrar) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: AppTheme.cardDecoration(context, radius: 20),
      child: Row(
        children: [
          StreamBuilder<String?>(
            stream: PerfilFotoService.fotoStream(usuarioId),
            builder: (context, fotoSnap) {
              final foto = fotoSnap.data;
              if (foto != null && foto.isNotEmpty) {
                return CircleAvatar(
                  radius: 23,
                  backgroundColor: violeta,
                  backgroundImage: NetworkImage(foto),
                );
              }
              return CircleAvatar(
                radius: 23,
                backgroundColor: rosa,
                child: Text(
                  inicial,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
              );
            },
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'BIENVENIDO A VENDIX',
                  style: TextStyle(
                    color: AppTheme.accent(context),
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${_saludo()}, $nombreMostrar',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.textPrimary(context),
                  ),
                ),
              ],
            ),
          ),
          const ThemeModeIconButton(),
          IconButton(
            tooltip: 'Cerrar sesión',
            icon: Icon(Icons.logout_rounded, color: AppTheme.textMuted(context)),
            onPressed: () => _confirmarCerrarSesion(context),
          ),
        ],
      ),
    );
  }

  Widget _buildBanner(bool tieneAsociaciones) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [violetaOscuro, violeta, Color(0xFF9B59B6)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: violeta.withValues(alpha: 0.25),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.auto_awesome, color: Colors.amberAccent, size: 14),
                    const SizedBox(width: 5),
                    Text(
                      tieneAsociaciones ? 'TUS EMPRENDIMIENTOS' : 'TU ESPACIO COMERCIAL',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            tieneAsociaciones ? '¡Bienvenido de vuelta!' : '¿Cómo deseas participar hoy?',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 21,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            tieneAsociaciones
                ? 'Selecciona la tienda o empleo al que deseas ingresar, o únete a un nuevo emprendimiento.'
                : 'Elige si deseas ingresar como comprador a una tienda o postularte para trabajar como secretario en transmisiones en vivo.',
            style: const TextStyle(color: Colors.white70, fontSize: 13, height: 1.3),
          ),
        ],
      ),
    );
  }

  Widget _buildSeccionTitulo(String titulo, IconData icono, Color color) {
    return Row(
      children: [
        Icon(icono, color: color, size: 18),
        const SizedBox(width: 6),
        Text(
          titulo,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
      ],
    );
  }

  Widget _buildTiendaCard(
    Map<String, dynamic> tienda, {
    String activeAdminIdUsuario = '',
  }) {
    final nombre = tienda['nombreEmprendimiento']?.toString() ?? 'Tienda';
    final admin = tienda['adminNombre']?.toString() ?? '';
    final codigo = tienda['codigoLive']?.toString() ?? '';
    final adminIdTienda =
        (tienda['adminId'] ?? tienda['docId'] ?? '').toString().trim();
    final clienteDocIdTienda = tienda['clienteDocId']?.toString().trim();
    final uidActual = FirebaseAuth.instance.currentUser?.uid ?? '';
    final esActiva = activeAdminIdUsuario.isNotEmpty &&
        adminIdTienda == activeAdminIdUsuario;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: AppTheme.cardDecoration(
        context,
        radius: 20,
        elevated: true,
        color: esActiva ? AppTheme.accentSoft(context) : null,
        borderColor: esActiva ? AppTheme.accent(context) : null,
        borderWidth: esActiva ? 1.8 : 1,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          onTap: () => _activarTiendaYEntrar(tienda),
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: esActiva
                        ? AppTheme.accent(context)
                        : AppTheme.pinkSoft(context),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    Icons.storefront_rounded,
                    color: esActiva ? Colors.white : const Color(0xFFE91E63),
                    size: 24,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              nombre,
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                                color: AppTheme.textPrimary(context),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (esActiva) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AppTheme.greenSoft(context),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.check_circle,
                                    size: 11,
                                    color: AppTheme.greenOf(context),
                                  ),
                                  const SizedBox(width: 3),
                                  Text(
                                    'Activa',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                      color: AppTheme.greenOf(context),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                      if (admin.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          admin,
                          style: TextStyle(
                            fontSize: 12,
                            color: AppTheme.textMuted(context),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                      if (uidActual.isNotEmpty && adminIdTienda.isNotEmpty)
                        _SaldoTiendaBadge(
                          adminId: adminIdTienda,
                          clienteDocId: clienteDocIdTienda,
                        )
                      else if (codigo.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            'Código: $codigo',
                            style: TextStyle(
                              color: AppTheme.accent(context),
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                IconButton(
                  icon: Icon(
                    Icons.link_off_rounded,
                    size: 19,
                    color: AppTheme.textMuted(context),
                  ),
                  tooltip: 'Desvincularme',
                  onPressed: () => _desvincularTiendaDesdeHub(tienda),
                ),
                const SizedBox(width: 4),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE91E63),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Text(
                    'Entrar',
                    style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _desvincularTiendaDesdeHub(Map<String, dynamic> tienda) async {
    final nombre = tienda['nombreEmprendimiento']?.toString() ?? 'esta tienda';
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.link_off, color: Colors.redAccent),
            SizedBox(width: 8),
            Flexible(child: Text('Desvincularse')),
          ],
        ),
        content: Text(
          '¿Deseas desvincularte de "$nombre"?\n\nYa no verás sus productos ni pedidos en vivo.',
          style: const TextStyle(fontSize: 13, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade600),
            onPressed: () => Navigator.pop(dialogCtx, true),
            child: const Text('Desvincularme'),
          ),
        ],
      ),
    );

    if (confirmar != true) return;

    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null || uid.isEmpty) return;

    try {
      final db = FirebaseFirestore.instance;
      final batch = db.batch();

      final docId = tienda['docId']?.toString() ?? '';
      if (docId.isNotEmpty) {
        batch.delete(db.collection('usuarios').doc(uid).collection('mis_tiendas').doc(docId));
      }

      // Si no tiene docId o por seguridad, buscar todas las coincidencias
      final misTiendasSnap = await db
          .collection('usuarios')
          .doc(uid)
          .collection('mis_tiendas')
          .get();
      final adminId = tienda['adminId']?.toString() ?? '';
      for (final d in misTiendasSnap.docs) {
        if (d.id == docId || (adminId.isNotEmpty && (d.id == adminId || d.data()['adminId'] == adminId))) {
          batch.delete(d.reference);
        }
      }

      // Limpieza de campos raíz
      final actualizacion = <String, dynamic>{
        'codigoLive': '',
        'adminId': '',
        'secretarioId': '',
        'fecha_desvinculacion': FieldValue.serverTimestamp(),
      };
      if (adminId.isNotEmpty) {
        actualizacion['adminIds'] = FieldValue.arrayRemove([adminId]);
      }
      batch.set(db.collection('usuarios').doc(uid), actualizacion, SetOptions(merge: true));
      batch.set(db.collection('clientes').doc(uid), actualizacion, SetOptions(merge: true));

      try {
        final qClientes = await db.collection('clientes').where('uid', isEqualTo: uid).get();
        for (final cDoc in qClientes.docs) {
          batch.set(cDoc.reference, actualizacion, SetOptions(merge: true));
        }
      } catch (_) {}

      await batch.commit();
      ClientService.limpiarEstadoTienda();

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Te has desvinculado de "$nombre" correctamente.'),
          backgroundColor: const Color(0xFF6C4AB6),
          behavior: SnackBarBehavior.floating,
        ),
      );
      _detectarAsociaciones();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error al desvincularse: $e')),
      );
    }
  }

  Widget _buildEmpleoCard(Map<String, dynamic> empleo) {
    final nombre = empleo['nombreEmprendimiento']?.toString() ??
        empleo['adminNombre']?.toString() ??
        'Emprendimiento';
    final adminNom = empleo['adminNombre']?.toString() ?? '';
    final codigo = empleo['codigoLive']?.toString() ?? '';

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: AppTheme.cardDecoration(context, radius: 16, elevated: true),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: () => _entrarComoSecretario(empleo),
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppTheme.accentSoft(context),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(Icons.badge_outlined, color: AppTheme.accent(context), size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        nombre,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (adminNom.isNotEmpty)
                        Text('Emprendedor: $adminNom', style: const TextStyle(fontSize: 11, color: Colors.grey)),
                      if (codigo.isNotEmpty)
                        Text('Código: $codigo', style: const TextStyle(fontSize: 10, color: Colors.grey)),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.logout_rounded, size: 20, color: Color(0xFF9E9E9E)),
                  tooltip: 'Renunciar a este empleo',
                  onPressed: () => _renunciarEmpleoDesdeHub(empleo),
                ),
                const SizedBox(width: 4),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: violeta,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Text(
                    'Entrar',
                    style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _renunciarEmpleoDesdeHub(Map<String, dynamic> empleo) async {
    final nombre = empleo['nombreEmprendimiento']?.toString() ??
        empleo['adminNombre']?.toString() ??
        'este emprendimiento';
    final adminId = empleo['adminId']?.toString() ?? '';
    final docId = empleo['docId']?.toString() ?? '';

    final confirmar = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Colors.orange, size: 24),
            SizedBox(width: 8),
            Text('Renunciar al empleo', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ],
        ),
        content: Text(
          '¿Deseas renunciar como secretario de "$nombre"?\n\nYa no tendrás acceso a la administración ni ventas de esta tienda.',
          style: const TextStyle(fontSize: 13, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFD32F2F)),
            onPressed: () => Navigator.pop(dialogCtx, true),
            child: const Text('Sí, renunciar'),
          ),
        ],
      ),
    );

    if (confirmar != true) return;

    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null || uid.isEmpty) return;

    try {
      final db = FirebaseFirestore.instance;
      final lote = db.batch();

      if (docId.isNotEmpty) {
        lote.update(db.collection('secretarios').doc(docId), {
          'estado': false,
          'aprobado': false,
          'estado_solicitud': 'renunciado',
          'fecha_renuncia': FieldValue.serverTimestamp(),
        });
      }

      if (adminId.isNotEmpty) {
        lote.set(
          db.collection('usuarios').doc(uid).collection('mis_empleos').doc(adminId),
          {
            'estado': 'renunciado',
            'aprobado': false,
            'fecha_renuncia': FieldValue.serverTimestamp(),
          },
          SetOptions(merge: true),
        );
      }

      await lote.commit();
      ClientService.limpiarCache();

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Has renunciado como secretario de $nombre.'),
          backgroundColor: const Color(0xFF27AE60),
          behavior: SnackBarBehavior.floating,
        ),
      );
      _detectarAsociaciones();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error al renunciar: $e')),
      );
    }
  }

  Widget _buildAccionSecundaria({
    required IconData icono,
    required String texto,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
          child: Row(
            children: [
              Icon(icono, color: color, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  texto,
                  style: TextStyle(
                    color: color,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: color, size: 20),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _confirmarCerrarSesion(BuildContext context) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('Cerrar sesión'),
        content: const Text('¿Estás seguro de que deseas salir de VENDIX?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade600),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Salir'),
          ),
        ],
      ),
    );

    if (confirmar == true && context.mounted) {
      await FirebaseAuth.instance.signOut();
      ClientService.limpiarCache();
      if (!context.mounted) return;
      Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (route) => false,
      );
    }
  }
}

// ─────────────────────────────────────────────────────────────
// Widget de Tarjeta Principal del Hub
// ─────────────────────────────────────────────────────────────
class _HubCard extends StatelessWidget {
  final String titulo;
  final String subtitulo;
  final String etiqueta;
  final Color etiquetaColor;
  final IconData icono;
  final Color colorFondoIcono;
  final Color colorIcono;
  final String botonTexto;
  final VoidCallback onTap;

  const _HubCard({
    required this.titulo,
    required this.subtitulo,
    required this.etiqueta,
    required this.etiquetaColor,
    required this.icono,
    required this.colorFondoIcono,
    required this.colorIcono,
    required this.botonTexto,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: AppTheme.cardDecoration(context, radius: 20, elevated: true),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: colorFondoIcono,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(icono, color: colorIcono, size: 24),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: etiquetaColor.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              etiqueta,
                              style: TextStyle(
                                color: etiquetaColor,
                                fontSize: 9,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.8,
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            titulo,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.textPrimary(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 16,
                      color: AppTheme.textMuted(context),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  subtitulo,
                  style: TextStyle(
                    fontSize: 12,
                    color: AppTheme.textMuted(context),
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(
                      botonTexto,
                      style: TextStyle(
                        color: colorIcono,
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(Icons.chevron_right_rounded, size: 18, color: colorIcono),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Sección para monitorear solicitudes de empleo enviadas
// ─────────────────────────────────────────────────────────────
class _MisSolicitudesSection extends StatelessWidget {
  final String usuarioId;

  const _MisSolicitudesSection({required this.usuarioId});

  @override
  Widget build(BuildContext context) {
    if (usuarioId.isEmpty) return const SizedBox.shrink();

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('secretarios')
          .where('clienteId', isEqualTo: usuarioId)
          .snapshots(),
      builder: (context, snapshot) {
        final docs = snapshot.data?.docs ?? [];
        if (docs.isEmpty) return const SizedBox.shrink();

        final aprobados = docs.where((d) {
          final data = d.data() as Map<String, dynamic>;
          final est = data['estado_solicitud']?.toString().toLowerCase();
          return (data['aprobado'] == true || data['estado'] == true) &&
              est != 'renunciado' &&
              est != 'rechazado';
        }).toList();

        final pendientes = docs.where((d) {
          final data = d.data() as Map<String, dynamic>;
          final est = data['estado_solicitud']?.toString().toLowerCase();
          return est == 'pendiente' || (data['aprobado'] != true && est != 'rechazado' && est != 'renunciado');
        }).toList();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Tus Solicitudes de Empleo',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: AppTheme.textPrimary(context),
              ),
            ),
            const SizedBox(height: 10),

            // Si tiene empleos aprobados, permitir entrar directo al modo secretario
            if (aprobados.isNotEmpty) ...[
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppTheme.greenSoft(context),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: AppTheme.greenOf(context).withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: AppTheme.greenOf(context),
                      radius: 18,
                      child: const Icon(Icons.check, color: Colors.white, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '¡Has sido contratado!',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.greenOf(context),
                            ),
                          ),
                          Text(
                            'Tienes ${aprobados.length} empleo(s) activo(s) como secretario.',
                            style: TextStyle(
                              fontSize: 11,
                              color: AppTheme.textPrimary(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF27AE60),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      ),
                      onPressed: () {
                        final primerEmpleo = aprobados.first.data() as Map<String, dynamic>;
                        Navigator.of(context).pushReplacement(
                          MaterialPageRoute(
                            builder: (_) => SecretaryShell(
                              adminIdInicial: primerEmpleo['adminId']?.toString(),
                              nombreEmprendimientoInicial: primerEmpleo['nombreEmprendimiento']?.toString(),
                              adminNombreInicial: primerEmpleo['adminNombre']?.toString(),
                            ),
                          ),
                        );
                      },
                      child: const Text('Entrar', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                    ),
                  ],
                ),
              ),
            ],

            // Lista de solicitudes en revisión pendiente
            ...pendientes.map((d) {
              final data = d.data() as Map<String, dynamic>;
              final tienda = data['nombreEmprendimiento']?.toString() ??
                  data['adminNombre']?.toString() ??
                  'Emprendimiento';

              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: AppTheme.cardDecoration(context, radius: 14),
                child: Row(
                  children: [
                    Icon(
                      Icons.schedule_rounded,
                      size: 18,
                      color: AppTheme.orangeOf(context),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            tienda,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.textPrimary(context),
                            ),
                          ),
                          Text(
                            'Solicitud en revisión por el emprendedor',
                            style: TextStyle(
                              fontSize: 10,
                              color: AppTheme.textMuted(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.orangeSoft(context),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'En Pendiente',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.orangeOf(context),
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
  }
}

/// Muestra en tiempo real el estado de la solicitud de creación de
/// emprendimiento del usuario actual (Pendiente, Aprobado o Rechazado).
class _MiSolicitudEmprendimientoSection extends StatelessWidget {
  final String usuarioId;
  final VoidCallback onNuevaSolicitud;

  const _MiSolicitudEmprendimientoSection({
    required this.usuarioId,
    required this.onNuevaSolicitud,
  });

  @override
  Widget build(BuildContext context) {
    if (usuarioId.isEmpty) return const SizedBox.shrink();

    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('emprendedores')
          .where('uid', isEqualTo: usuarioId)
          .snapshots(),
      builder: (context, snapshot) {
        final docs = snapshot.data?.docs ?? [];
        if (docs.isEmpty) return const SizedBox.shrink();

        // Tomar la solicitud más reciente
        docs.sort((a, b) {
          final tsA = a.data()['fecha_solicitud'] ?? a.data()['creadoEn'];
          final tsB = b.data()['fecha_solicitud'] ?? b.data()['creadoEn'];
          final dtA = tsA is Timestamp
              ? tsA.toDate()
              : DateTime.fromMillisecondsSinceEpoch(0);
          final dtB = tsB is Timestamp
              ? tsB.toDate()
              : DateTime.fromMillisecondsSinceEpoch(0);
          return dtB.compareTo(dtA);
        });

        final doc = docs.first;
        final data = doc.data();
        final estado = SupportService.obtenerEstadoValidacion(data);
        final nombreNegocio = (data['nombreEmprendimiento'] ??
                data['emprendimiento'] ??
                'Tu emprendimiento')
            .toString()
            .trim();
        final motivo = data['motivo_rechazo']?.toString().trim() ?? '';
        final motivoBloqueo = data['motivo_bloqueo']?.toString().trim() ?? '';
        final motivoCancelacion =
            data['motivo_cancelacion']?.toString().trim() ?? '';

        Color bg;
        Color border;
        Color accent;
        IconData icono;
        String titulo;
        String descripcion;

        if (estado == 'aprobado') {
          bg = AppTheme.greenSoft(context);
          border = AppTheme.greenOf(context).withValues(alpha: 0.35);
          accent = AppTheme.greenOf(context);
          icono = Icons.verified_rounded;
          titulo = '¡Tu emprendimiento fue aprobado! ($nombreNegocio)';
          descripcion =
              'Ya puedes usar todas las funciones de VendiX en tu panel de Emprendedor.';
        } else if (estado == 'bloqueado') {
          bg = AppTheme.redSoft(context);
          border = AppTheme.redOf(context).withValues(alpha: 0.35);
          accent = AppTheme.redOf(context);
          icono = Icons.block_rounded;
          titulo = 'Tu emprendimiento está bloqueado ($nombreNegocio)';
          descripcion = motivoBloqueo.isNotEmpty
              ? 'Motivo: $motivoBloqueo. Conservas tu acceso como Cliente.'
              : 'Tu emprendimiento fue suspendido temporalmente por el Administrador. Conservas tu acceso como Cliente.';
        } else if (estado == 'cancelado') {
          bg = AppTheme.surface(context);
          border = AppTheme.borderOf(context);
          accent = AppTheme.textMuted(context);
          icono = Icons.cancel_schedule_send_rounded;
          titulo = 'Solicitud cancelada ($nombreNegocio)';
          descripcion = motivoCancelacion.isNotEmpty
              ? 'Cancelaste tu espera ($motivoCancelacion). Puedes enviar una nueva solicitud cuando desees.'
              : 'Cancelaste tu espera. Conservas tu cuenta de Cliente y puedes solicitar de nuevo cuando desees.';
        } else if (estado == 'requiere_actualizacion') {
          bg = AppTheme.amberSoft(context);
          border = AppTheme.amberBorder(context);
          accent = AppTheme.orangeOf(context);
          icono = Icons.edit_document;
          titulo = 'Actualiza tus datos para aprobar tu cuenta';
          descripcion = motivo.isNotEmpty
              ? 'Motivo: $motivo'
              : 'El Administrador solicitó corregir algunos datos o fotos de tu cédula.';
        } else if (estado == 'rechazado') {
          bg = AppTheme.redSoft(context);
          border = AppTheme.redOf(context).withValues(alpha: 0.35);
          accent = AppTheme.redOf(context);
          icono = Icons.error_outline_rounded;
          titulo = 'Tu solicitud fue rechazada ($nombreNegocio)';
          descripcion = motivo.isNotEmpty
              ? 'Motivo: $motivo'
              : 'Tu solicitud no cumplió los criterios de validación.';
        } else {
          bg = AppTheme.accentSoft(context);
          border = AppTheme.accent(context).withValues(alpha: 0.3);
          accent = AppTheme.accent(context);
          icono = Icons.hourglass_top_rounded;
          titulo = 'Estamos revisando tus documentos ($nombreNegocio)';
          descripcion =
              'El Administrador está validando tu emprendimiento. Te notificaremos en cuanto haya una respuesta.';
        }

        return Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(icono, color: accent, size: 22),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          titulo,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.bold,
                            color: accent,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          descripcion,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: AppTheme.textPrimary(context),
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (estado == 'aprobado') ...[
                const SizedBox(height: 12),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF2E7D32),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () {
                    final admin = AdministradorModel.fromMap(doc.id, data);
                    Navigator.of(context).pushAndRemoveUntil(
                      MaterialPageRoute(
                        builder: (_) => AdminHomeScreen(admin: admin),
                      ),
                      (route) => false,
                    );
                  },
                  icon: const Icon(Icons.storefront_rounded, size: 18),
                  label: const Text(
                    'Ir a mi panel de Emprendedor',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ] else if (estado == 'requiere_actualizacion') ...[
                const SizedBox(height: 12),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFE65100),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => CreateEntrepreneurRequestScreen(
                          adminDocIdExistente: doc.id,
                          dataExistente: data,
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.edit_rounded, size: 18),
                  label: const Text(
                    'Actualizar información',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFFC62828),
                    side: const BorderSide(color: Color(0xFFC62828)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () =>
                      EntrepreneurStatusScreen.mostrarDialogoCancelarEspera(
                    context,
                    adminDocId: doc.id,
                    nombreNegocio: nombreNegocio,
                  ),
                  icon: const Icon(Icons.cancel_schedule_send_rounded, size: 17),
                  label: const Text('Cancelar espera'),
                ),
              ] else if (estado == 'pendiente') ...[
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFFC62828),
                    side: const BorderSide(color: Color(0xFFC62828)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () =>
                      EntrepreneurStatusScreen.mostrarDialogoCancelarEspera(
                    context,
                    adminDocId: doc.id,
                    nombreNegocio: nombreNegocio,
                  ),
                  icon: const Icon(Icons.cancel_schedule_send_rounded, size: 17),
                  label: const Text('Cancelar espera'),
                ),
              ] else if (estado == 'rechazado' || estado == 'cancelado') ...[
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF6C4AB6),
                    side: const BorderSide(color: Color(0xFF6C4AB6)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: onNuevaSolicitud,
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text('Enviar nueva solicitud'),
                ),
              ],
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const EntrepreneurStatusScreen(),
                    ),
                  );
                },
                icon: const Icon(
                  Icons.notifications_outlined,
                  size: 16,
                  color: Color(0xFF6C4AB6),
                ),
                label: const Text(
                  'Ver seguimiento y notificaciones',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF6C4AB6),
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

/// Badge reactivo que calcula el saldo pendiente estricto para una tienda
/// específica usando ClientService.compras y ClientService.pagos con adminId.
class _SaldoTiendaBadge extends StatelessWidget {
  final String adminId;
  final String? clienteDocId;

  const _SaldoTiendaBadge({
    required this.adminId,
    required this.clienteDocId,
  });

  @override
  Widget build(BuildContext context) {
    final docId = (clienteDocId ?? '').trim();
    if (docId.isEmpty) return const SizedBox.shrink();

    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: ClientService.compras(docId, adminId: adminId),
      builder: (context, comprasSnap) {
        return StreamBuilder<List<Map<String, dynamic>>>(
          stream: ClientService.pagos(docId, adminId: adminId),
          builder: (context, pagosSnap) {
            final compras = comprasSnap.data ?? const [];
            final pagos = pagosSnap.data ?? const [];

            double totalComprado = 0;
            for (final c in compras) {
              totalComprado +=
                  ((c['total'] ?? c['subtotal'] ?? 0) as num).toDouble();
            }

            double totalPagado = 0;
            for (final p in pagos) {
              totalPagado += ((p['monto'] ?? 0) as num).toDouble();
            }

            final saldo = (totalComprado - totalPagado).clamp(0.0, double.infinity);
            final tieneSaldo = saldo > 0.009;

            return Container(
              margin: const EdgeInsets.only(top: 4),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: tieneSaldo
                    ? AppTheme.orangeSoft(context)
                    : AppTheme.greenSoft(context),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                tieneSaldo
                    ? 'Saldo: \$${saldo.toStringAsFixed(2)}'
                    : 'Al día',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: tieneSaldo
                      ? AppTheme.orangeOf(context)
                      : AppTheme.greenOf(context),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
