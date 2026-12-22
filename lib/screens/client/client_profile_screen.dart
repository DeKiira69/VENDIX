import 'package:cloud_firestore/cloud_firestore.dart';
import '../secretary/secretary_shell.dart';
import 'client_welcome_hub_screen.dart';
import 'entrepreneur_status_screen.dart';
import 'solicitud_empleo_screen.dart';
import 'enter_code_screen.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../services/client_service.dart';
import '../../services/perfil_foto_service.dart';
import '../../services/support_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/store_location_map.dart';
import '../../widgets/theme_toggle_widget.dart';
import '../auth/login_screen.dart';

class ClientProfileScreen extends StatefulWidget {
  const ClientProfileScreen({super.key});

  static const Color violeta = Color(0xFF7950C2);

  @override
  State<ClientProfileScreen> createState() => _ClientProfileScreenState();
}

class _ClientProfileScreenState extends State<ClientProfileScreen> {
  static const Color violeta = ClientProfileScreen.violeta;
  bool _empleosExpandidos = false;

  Future<void> _cambiarTiendaActiva(
    BuildContext context, {
    required String usuarioId,
    required Map<String, dynamic> tienda,
  }) async {
    final adminId = tienda['adminId']?.toString() ?? '';
    final codigo = tienda['codigoLive']?.toString() ?? '';
    final secretarioId = tienda['secretarioId']?.toString() ?? '';
    final nombreTienda = tienda['nombreEmprendimiento']?.toString() ?? 'Tienda';

    await ClientService.vincularUsuarioActualATienda(
      adminId: adminId,
      secretarioId: secretarioId,
      codigoLive: codigo,
      nombreEmprendimiento: nombreTienda,
      adminNombre: tienda['adminNombre']?.toString(),
      registrarEnMisTiendas: false,
    );

    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Cambiaste a $nombreTienda'),
        backgroundColor: AppTheme.violet,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _mostrarSelectorTiendas(
    BuildContext context, {
    required String usuarioId,
    required String adminIdActual,
    required List<QueryDocumentSnapshot> tiendas,
  }) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppTheme.surface(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Mis emprendimientos',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                  color: AppTheme.textPrimary(sheetCtx),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Elige la tienda que deseas ver o vincula una nueva con QR o código:',
                style: TextStyle(fontSize: 12, color: AppTheme.textMuted(sheetCtx)),
              ),
              const SizedBox(height: 12),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 280),
                child: ListView(
                  shrinkWrap: true,
                  children: tiendas.map((doc) {
                    final data = doc.data() as Map<String, dynamic>;
                    final emp = data['nombreEmprendimiento']?.toString() ?? 'Tienda';
                    final cod = data['codigoLive']?.toString() ?? '';
                    final aId = data['adminId']?.toString() ?? doc.id;
                    final esActiva = aId == adminIdActual && adminIdActual.isNotEmpty;

                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      decoration: BoxDecoration(
                        color: esActiva
                            ? AppTheme.accentSoft(sheetCtx)
                            : AppTheme.surfaceAlt(sheetCtx),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: esActiva
                              ? AppTheme.accent(sheetCtx)
                              : AppTheme.borderOf(sheetCtx),
                          width: esActiva ? 1.8 : 1,
                        ),
                      ),
                      child: ListTile(
                        dense: true,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        leading: CircleAvatar(
                          backgroundColor: esActiva
                              ? AppTheme.accent(sheetCtx)
                              : AppTheme.surface(sheetCtx),
                          child: Icon(
                            Icons.storefront_outlined,
                            color: esActiva
                                ? Colors.white
                                : AppTheme.accent(sheetCtx),
                            size: 18,
                          ),
                        ),
                        title: Row(
                          children: [
                            Expanded(
                              child: Text(
                                emp,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontWeight:
                                      esActiva ? FontWeight.bold : FontWeight.w500,
                                  color: AppTheme.textPrimary(sheetCtx),
                                ),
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
                                  color: AppTheme.greenSoft(sheetCtx),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  'Activa',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    color: AppTheme.greenOf(sheetCtx),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        subtitle: cod.isNotEmpty
                            ? Text(
                                'Código: $cod',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: AppTheme.textMuted(sheetCtx),
                                ),
                              )
                            : null,
                        trailing: esActiva
                            ? Icon(
                                Icons.check_circle,
                                color: AppTheme.accent(sheetCtx),
                              )
                            : Icon(
                                Icons.chevron_right,
                                color: AppTheme.textMuted(sheetCtx),
                              ),
                        onTap: () async {
                          Navigator.pop(sheetCtx);
                          await _cambiarTiendaActiva(
                            context,
                            usuarioId: usuarioId,
                            tienda: data,
                          );
                        },
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () {
                    Navigator.pop(sheetCtx);
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const EnterCodeScreen()),
                    );
                  },
                  icon: const Icon(Icons.qr_code_scanner_rounded, size: 18),
                  label: const Text('Vincular otro emprendimiento'),
                  style: FilledButton.styleFrom(
                    backgroundColor: violeta,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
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

  @override
  Widget build(BuildContext context) {
    final usuario = FirebaseAuth.instance.currentUser;

    return SafeArea(
      child: StreamBuilder<Map<String, dynamic>?>(
        stream: ClientService.clienteActual(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(child: Text('No se pudo cargar tu perfil.'));
          }

          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final cliente = snapshot.data;
          if (cliente == null) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Tu cuenta todavía no está vinculada a una ficha de cliente. '
                  'Comunícate con la tienda para completar el registro.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          final nombre = (cliente['nombre'] ?? 'Cliente').toString();
          final telefono = (cliente['telefono'] ?? 'Sin teléfono').toString();
          final direccion = (cliente['direccion'] ?? 'Sin dirección').toString();
          final usuarioId = usuario?.uid ?? cliente['id']?.toString() ?? '';
          final clienteDocId = cliente['id']?.toString() ?? usuarioId;
          final codigoLive = cliente['codigoLive']?.toString() ?? '';
          final adminId = cliente['adminId']?.toString() ?? '';

          final iniciales = nombre
              .trim()
              .split(RegExp(r'\s+'))
              .where((parte) => parte.isNotEmpty)
              .take(2)
              .map((parte) => parte[0])
              .join()
              .toUpperCase();

          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'CUENTA DE CLIENTE',
                  style: TextStyle(
                    color: violeta,
                    fontSize: 10,
                    letterSpacing: 1.2,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Text(
                  'Mi perfil',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),

                // Tarjeta principal compacta con avatar interactivo
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                  decoration: AppTheme.cardDecoration(context, radius: 16),
                  child: Row(
                    children: [
                      StreamBuilder<String?>(
                        stream: PerfilFotoService.fotoStream(usuarioId),
                        builder: (context, fotoSnap) {
                          final foto = fotoSnap.data ?? cliente['fotoBase64']?.toString();
                          return PerfilFotoService.avatarConInsignia(
                            fotoData: foto,
                            iniciales: iniciales.isEmpty ? 'C' : iniciales,
                            radio: 25,
                            onTap: () {
                              PerfilFotoService.mostrarOpcionesFotoWhatsApp(
                                context: context,
                                usuarioId: usuarioId,
                                fotoActual: foto,
                                rol: 'cliente',
                              );
                            },
                          );
                        },
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              nombre,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                              ),
                            ),
                            Text(
                              telefono,
                              style: const TextStyle(color: Colors.grey, fontSize: 12),
                            ),
                            if (direccion.isNotEmpty && direccion != 'Sin dirección')
                              Text(
                                direccion,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(color: Colors.grey, fontSize: 11),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),

                // Datos personales y correo (compacto)
                Container(
                  decoration: AppTheme.cardDecoration(context, radius: 16),
                  child: Column(
                    children: [
                      ListTile(
                        dense: true,
                        visualDensity: const VisualDensity(vertical: -2),
                        leading: const Icon(Icons.person_outline, color: violeta, size: 20),
                        title: const Text(
                          'Datos personales',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          '$nombre · $telefono',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 11),
                        ),
                        trailing: const Icon(Icons.chevron_right, size: 18),
                        onTap: () => _abrirFormularioDatos(context, cliente),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        dense: true,
                        visualDensity: const VisualDensity(vertical: -2),
                        leading: const Icon(Icons.email_outlined, color: violeta, size: 20),
                        title: const Text(
                          'Correo electrónico',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          usuario?.email ?? 'No disponible',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 11),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),

                // Selector de Modo Claro / Modo Oscuro
                const ThemeModeCardTile(compact: true),
                const SizedBox(height: 8),

                // Gestión multi-tienda (Mis emprendimientos + Vincular con QR/Código + Desvincular)
                StreamBuilder<QuerySnapshot>(
                  stream: usuarioId.isNotEmpty
                      ? FirebaseFirestore.instance
                          .collection('usuarios')
                          .doc(usuarioId)
                          .collection('mis_tiendas')
                          .snapshots()
                      : null,
                  builder: (context, tiendasSnap) {
                    final misTiendas = (tiendasSnap.data?.docs ?? []).where((d) {
                      final data = d.data() as Map<String, dynamic>;
                      return ClientService.clienteEstaActivo(data);
                    }).toList();
                    final tieneTiendaActiva = adminId.isNotEmpty || codigoLive.isNotEmpty;

                    String nombreTienda = 'Sin tienda vinculada';
                    if (tieneTiendaActiva) {
                      final match = misTiendas.where((d) {
                        final data = d.data() as Map<String, dynamic>;
                        return (adminId.isNotEmpty && data['adminId'] == adminId) ||
                            (codigoLive.isNotEmpty && data['codigoLive'] == codigoLive);
                      }).firstOrNull;
                      if (match != null) {
                        nombreTienda = (match.data() as Map<String, dynamic>)['nombreEmprendimiento']
                                ?.toString() ??
                            'Tienda Vinculada';
                      } else {
                        nombreTienda = 'Tienda Vinculada';
                      }
                    }

                    return Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: AppTheme.cardDecoration(context, radius: 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(7),
                                decoration: BoxDecoration(
                                  color: AppTheme.accentSoft(context),
                                  borderRadius: BorderRadius.circular(9),
                                ),
                                child: Icon(
                                  Icons.storefront,
                                  color: AppTheme.accent(context),
                                  size: 18,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      tieneTiendaActiva
                                          ? 'EMPRENDIMIENTO ACTIVO'
                                          : 'TIENDA EN VIVO',
                                      style: TextStyle(
                                        color: AppTheme.textMuted(context),
                                        fontSize: 9,
                                        fontWeight: FontWeight.bold,
                                        letterSpacing: 0.8,
                                      ),
                                    ),
                                    Text(
                                      nombreTienda,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (tieneTiendaActiva)
                                Container(
                                  margin: const EdgeInsets.only(right: 6),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 3,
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
                                          color: AppTheme.greenOf(context),
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              if (codigoLive.isNotEmpty)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: AppTheme.accentSoft(context),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    codigoLive,
                                    style: TextStyle(
                                      color: AppTheme.accent(context),
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: FilledButton.icon(
                                  onPressed: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(builder: (_) => const EnterCodeScreen()),
                                    );
                                  },
                                  icon: const Icon(Icons.qr_code_scanner_rounded, size: 15),
                                  label: Text(
                                    tieneTiendaActiva ? '+ Vincular' : 'Vincular con QR / Código',
                                    style: const TextStyle(fontSize: 11.5),
                                  ),
                                  style: FilledButton.styleFrom(
                                    backgroundColor: violeta,
                                    padding: const EdgeInsets.symmetric(vertical: 8),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                ),
                              ),
                              if (misTiendas.isNotEmpty) ...[
                                const SizedBox(width: 6),
                                OutlinedButton.icon(
                                  onPressed: () => _mostrarSelectorTiendas(
                                    context,
                                    usuarioId: usuarioId,
                                    adminIdActual: adminId,
                                    tiendas: misTiendas,
                                  ),
                                  icon: const Icon(Icons.swap_horiz_rounded, size: 15),
                                  label: Text(
                                    'Tiendas (${misTiendas.length})',
                                    style: const TextStyle(fontSize: 11.5),
                                  ),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AppTheme.accent(context),
                                    side: BorderSide(color: AppTheme.accent(context).withValues(alpha: 0.4)),
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                ),
                              ],
                              if (tieneTiendaActiva) ...[
                                const SizedBox(width: 6),
                                IconButton.outlined(
                                  onPressed: () => _desvincularDeEmprendimiento(
                                    context,
                                    usuarioId: usuarioId,
                                    clienteDocId: clienteDocId,
                                    nombreTienda: nombreTienda,
                                    adminId: adminId,
                                  ),
                                  icon: Icon(Icons.link_off, size: 16, color: Colors.red.shade700),
                                  tooltip: 'Desvincularme de esta tienda',
                                  visualDensity: VisualDensity.compact,
                                  style: IconButton.styleFrom(
                                    side: BorderSide(color: Colors.red.shade200),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
                const SizedBox(height: 8),

                // Lista desplegable de Modo Secretario / Empleos (contraída inicialmente)
                StreamBuilder<QuerySnapshot>(
                    stream: FirebaseFirestore.instance
                        .collection('secretarios')
                        .where(
                          Filter.or(
                            Filter('clienteId', isEqualTo: usuarioId),
                            Filter('uid', isEqualTo: usuarioId),
                          ),
                        )
                        .snapshots(),
                    builder: (context, snapEmpleos) {
                      final empleos = (snapEmpleos.data?.docs ?? []).where((doc) {
                        final d = doc.data() as Map<String, dynamic>;
                        final estadoSol = d['estado_solicitud']?.toString().toLowerCase();
                        return estadoSol != 'rechazado' &&
                            (d['aprobado'] == true || d['estado'] == true);
                      }).toList();

                      return Container(
                        decoration: AppTheme.cardDecoration(context, radius: 16),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            InkWell(
                              borderRadius: BorderRadius.circular(16),
                              onTap: () {
                                setState(() {
                                  _empleosExpandidos = !_empleosExpandidos;
                                });
                              },
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                child: Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(7),
                                      decoration: BoxDecoration(
                                        color: AppTheme.accentSoft(context),
                                        borderRadius: BorderRadius.circular(9),
                                      ),
                                      child: Icon(
                                        Icons.badge_outlined,
                                        size: 18,
                                        color: AppTheme.accent(context),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          const Text(
                                            'Modo Secretario y empleos',
                                            style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                          Text(
                                            empleos.isNotEmpty
                                                ? '${empleos.length} empleo(s) activo(s) y postulación'
                                                : 'Postularse para trabajar como secretario',
                                            style: TextStyle(
                                              fontSize: 11,
                                              color: AppTheme.textMuted(context),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Icon(
                                      _empleosExpandidos
                                          ? Icons.keyboard_arrow_up_rounded
                                          : Icons.keyboard_arrow_down_rounded,
                                      color: violeta,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            if (_empleosExpandidos) ...[
                              const Divider(height: 1),
                              Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                      if (empleos.isNotEmpty)
                                        ListTile(
                                          dense: true,
                                          visualDensity: VisualDensity.compact,
                                          leading: const Icon(
                                            Icons.badge_outlined,
                                            color: violeta,
                                            size: 20,
                                          ),
                                          title: Text(
                                            empleos.length > 1
                                                ? 'Cambiar a modo Secretario (${empleos.length} empleos)'
                                                : 'Cambiar a modo Secretario',
                                            style: const TextStyle(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          trailing: const Icon(Icons.chevron_right, size: 18),
                                          onTap: () {
                                            if (empleos.length == 1) {
                                              final data =
                                                  empleos.first.data() as Map<String, dynamic>;
                                              Navigator.of(context).pushReplacement(
                                                MaterialPageRoute(
                                                  builder: (_) => SecretaryShell(
                                                    adminIdInicial: data['adminId']?.toString(),
                                                    nombreEmprendimientoInicial:
                                                        data['nombreEmprendimiento']?.toString(),
                                                    adminNombreInicial:
                                                        data['adminNombre']?.toString(),
                                                  ),
                                                ),
                                              );
                                            } else {
                                              showModalBottomSheet(
                                                context: context,
                                                shape: const RoundedRectangleBorder(
                                                  borderRadius: BorderRadius.vertical(
                                                    top: Radius.circular(20),
                                                  ),
                                                ),
                                                builder: (sheetCtx) => SafeArea(
                                                  child: Padding(
                                                    padding: const EdgeInsets.all(18),
                                                    child: Column(
                                                      mainAxisSize: MainAxisSize.min,
                                                      crossAxisAlignment: CrossAxisAlignment.start,
                                                      children: [
                                                        const Text(
                                                          'Selecciona el Emprendimiento',
                                                          style: TextStyle(
                                                            fontWeight: FontWeight.bold,
                                                            fontSize: 16,
                                                          ),
                                                        ),
                                                        const SizedBox(height: 12),
                                                        ...empleos.map((doc) {
                                                          final data =
                                                              doc.data() as Map<String, dynamic>;
                                                          final emp =
                                                              data['nombreEmprendimiento']
                                                                      ?.toString() ??
                                                                  data['adminNombre']?.toString() ??
                                                                  'Emprendedor';
                                                          final adminNom =
                                                              data['adminNombre']?.toString() ?? '';
                                                          return ListTile(
                                                            leading: CircleAvatar(
                                                              backgroundColor: AppTheme.accentSoft(context),
                                                              child: Icon(
                                                                Icons.storefront_outlined,
                                                                color: AppTheme.accent(context),
                                                              ),
                                                            ),
                                                            title: Text(
                                                              emp,
                                                              style: const TextStyle(
                                                                fontWeight: FontWeight.bold,
                                                              ),
                                                            ),
                                                            subtitle: Text(
                                                              adminNom.isNotEmpty
                                                                  ? 'Emprendedor: $adminNom'
                                                                  : 'Operador de ventas',
                                                            ),
                                                            trailing: const Icon(
                                                              Icons.arrow_forward_ios,
                                                              size: 14,
                                                            ),
                                                            onTap: () {
                                                              Navigator.pop(sheetCtx);
                                                              Navigator.of(context).pushReplacement(
                                                                MaterialPageRoute(
                                                                  builder: (_) => SecretaryShell(
                                                                    adminIdInicial:
                                                                        data['adminId']?.toString(),
                                                                    nombreEmprendimientoInicial:
                                                                        emp,
                                                                    adminNombreInicial: adminNom,
                                                                  ),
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
                                          },
                                        ),
                                      if (empleos.isNotEmpty) const Divider(height: 1),
                                      ListTile(
                                        dense: true,
                                        visualDensity: VisualDensity.compact,
                                        leading: const Icon(
                                          Icons.work_outline,
                                          color: violeta,
                                          size: 20,
                                        ),
                                        title: const Text(
                                          'Trabajar como Secretario (Postularse)',
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        trailing: const Icon(Icons.chevron_right, size: 18),
                                        onTap: () {
                                          Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (_) => const SolicitudEmpleoScreen(),
                                            ),
                                          );
                                        },
                                      ),
                                    ],
                                  ),
                            ],
                          ],
                        ),
                      );
                    },
                ),

                const SizedBox(height: 8),

                // Tarjeta de solicitud de emprendimiento en espera (con botón «Cancelar espera»)
                if (usuarioId.isNotEmpty)
                  StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                    stream: FirebaseFirestore.instance
                        .collection('emprendedores')
                        .where('uid', isEqualTo: usuarioId)
                        .snapshots(),
                    builder: (context, empSnap) {
                      final docs = (empSnap.data?.docs ?? []).toList();
                      if (docs.isEmpty) return const SizedBox.shrink();
                      docs.sort((a, b) {
                        final tsA =
                            a.data()['fecha_solicitud'] ?? a.data()['creadoEn'];
                        final tsB =
                            b.data()['fecha_solicitud'] ?? b.data()['creadoEn'];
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
                      final est = SupportService.obtenerEstadoValidacion(data);
                      if (est != 'pendiente' &&
                          est != 'requiere_actualizacion') {
                        return const SizedBox.shrink();
                      }
                      final nomEmp = (data['nombreEmprendimiento'] ??
                              data['emprendimiento'] ??
                              'Tu emprendimiento')
                          .toString()
                          .trim();

                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.accentSoft(context),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppTheme.accent(context).withValues(alpha: 0.3)),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.hourglass_top_rounded,
                              color: AppTheme.accent(context),
                              size: 20,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Solicitud en espera ($nomEmp)',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.bold,
                                      color: AppTheme.textPrimary(context),
                                    ),
                                  ),
                                  Text(
                                    est == 'requiere_actualizacion'
                                        ? 'Requiere corrección de datos'
                                        : 'En revisión por el Administrador',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: AppTheme.textMuted(context),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            TextButton(
                              onPressed: () => EntrepreneurStatusScreen
                                  .mostrarDialogoCancelarEspera(
                                context,
                                adminDocId: doc.id,
                                nombreNegocio: nomEmp,
                              ),
                              style: TextButton.styleFrom(
                                foregroundColor: const Color(0xFFC62828),
                                visualDensity: VisualDensity.compact,
                              ),
                              child: const Text(
                                'Cancelar espera',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),

                // Botón de Cerrar Sesión siempre visible
                OutlinedButton.icon(
                  onPressed: () async {
                    final confirmar = await showDialog<bool>(
                      context: context,
                      builder: (dialogCtx) => AlertDialog(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                        title: const Text('Cerrar sesión'),
                        content: const Text(
                          '¿Estás seguro de que deseas salir de tu cuenta?',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(dialogCtx, false),
                            child: const Text('Cancelar'),
                          ),
                          FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: Colors.red.shade600,
                            ),
                            onPressed: () => Navigator.pop(dialogCtx, true),
                            child: const Text('Cerrar sesión'),
                          ),
                        ],
                      ),
                    );

                    if (confirmar != true) return;

                    await FirebaseAuth.instance.signOut();
                    ClientService.limpiarCache();
                    if (!context.mounted) return;

                    Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(
                      MaterialPageRoute(builder: (_) => const LoginScreen()),
                      (route) => false,
                    );
                  },
                  icon: const Icon(Icons.logout, size: 18),
                  label: const Text('Cerrar sesión'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.red.shade700,
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    side: BorderSide(color: Colors.red.shade300),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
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

  static Future<void> _desvincularDeEmprendimiento(
    BuildContext context, {
    required String usuarioId,
    required String clienteDocId,
    required String nombreTienda,
    required String adminId,
  }) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: const [
            Icon(Icons.link_off, color: Colors.redAccent),
            SizedBox(width: 8),
            Flexible(child: Text('Desvincularse de la tienda')),
          ],
        ),
        content: Text(
          '¿Deseas dejar de ser cliente de "$nombreTienda"?\n\n'
          '• Ya no verás el catálogo ni los pedidos en vivo de esta tienda.\n'
          '• Tu cuenta personal y tu perfil se conservarán intactos.\n'
          '• Podrás unirte a otro emprendimiento ingresando un nuevo código en cualquier momento.',
          style: const TextStyle(fontSize: 13, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.red.shade600,
            ),
            onPressed: () => Navigator.pop(dialogCtx, true),
            child: const Text('Desvincularme'),
          ),
        ],
      ),
    );

    if (confirmar != true) return;

    try {
      final db = FirebaseFirestore.instance;
      final batch = db.batch();

      // 1. Eliminar exhaustivamente de la subcolección mis_tiendas todas las coincidencias
      if (usuarioId.isNotEmpty) {
        try {
          final misTiendasSnap = await db
              .collection('usuarios')
              .doc(usuarioId)
              .collection('mis_tiendas')
              .get();

          final ntLower = nombreTienda.trim().toLowerCase();
          final soloHayUna = misTiendasSnap.docs.length == 1;

          for (final doc in misTiendasSnap.docs) {
            final data = doc.data();
            final docAdminId = data['adminId']?.toString().trim() ?? '';
            final docNombre = data['nombreEmprendimiento']?.toString().trim().toLowerCase() ?? '';
            final docAdminNombre = data['adminNombre']?.toString().trim().toLowerCase() ?? '';
            final docKey = doc.id.trim();

            final coincideId = adminId.isNotEmpty && (docKey == adminId || docAdminId == adminId);
            final coincideNombre = ntLower.isNotEmpty && (
                docNombre == ntLower ||
                docAdminNombre == ntLower ||
                (docNombre.isNotEmpty && ntLower.contains(docNombre)) ||
                (docAdminNombre.isNotEmpty && ntLower.contains(docAdminNombre))
            );

            if (soloHayUna || coincideId || coincideNombre) {
              batch.delete(doc.reference);
            }
          }
        } catch (_) {}
      }

      // 2. Limpiar completamente los campos de tienda activa en usuarios y clientes
      final actualizacionLimpieza = <String, dynamic>{
        'codigoLive': '',
        'adminId': '',
        'secretarioId': '',
        'fecha_desvinculacion': FieldValue.serverTimestamp(),
      };
      if (adminId.isNotEmpty) {
        actualizacionLimpieza['adminIds'] = FieldValue.arrayRemove([adminId]);
      }

      if (usuarioId.isNotEmpty) {
        batch.set(
          db.collection('usuarios').doc(usuarioId),
          actualizacionLimpieza,
          SetOptions(merge: true),
        );
      }

      if (clienteDocId.isNotEmpty) {
        batch.set(
          db.collection('clientes').doc(clienteDocId),
          actualizacionLimpieza,
          SetOptions(merge: true),
        );
      }

      if (usuarioId.isNotEmpty && clienteDocId != usuarioId) {
        batch.set(
          db.collection('clientes').doc(usuarioId),
          actualizacionLimpieza,
          SetOptions(merge: true),
        );
      }

      // Barrido en todos los documentos de clientes vinculados a este usuario
      if (usuarioId.isNotEmpty) {
        try {
          final qClientes = await db
              .collection('clientes')
              .where('uid', isEqualTo: usuarioId)
              .get();
          for (final cDoc in qClientes.docs) {
            batch.set(
              cDoc.reference,
              actualizacionLimpieza,
              SetOptions(merge: true),
            );
          }
        } catch (_) {}
      }

      await batch.commit();
      ClientService.limpiarEstadoTienda();

      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Te has desvinculado de "$nombreTienda" correctamente.'),
          backgroundColor: const Color(0xFF6C4AB6),
          behavior: SnackBarBehavior.floating,
        ),
      );

      // Ir siempre al Hub de bienvenida donde podrá elegir otra tienda o asociarse/postularse
      Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const ClientWelcomeHubScreen()),
        (route) => false,
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al desvincularse: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  static void _abrirFormularioDatos(
    BuildContext context,
    Map<String, dynamic> cliente,
  ) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _FormularioDatosPersonalesModal(cliente: cliente),
    );
  }
}

class _FormularioDatosPersonalesModal extends StatefulWidget {
  final Map<String, dynamic> cliente;

  const _FormularioDatosPersonalesModal({required this.cliente});

  @override
  State<_FormularioDatosPersonalesModal> createState() =>
      _FormularioDatosPersonalesModalState();
}

class _FormularioDatosPersonalesModalState
    extends State<_FormularioDatosPersonalesModal> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nombreController;
  late final TextEditingController _telefonoController;
  late final TextEditingController _direccionController;

  final FocusNode _nombreFocus = FocusNode();
  bool _estaEditando = false;
  bool _guardando = false;
  bool _esEmprendedor = false;
  String? _emprendedorDocId;
  double? _latitud;
  double? _longitud;

  static const Color violeta = Color(0xFF7950C2);

  @override
  void initState() {
    super.initState();
    _nombreController = TextEditingController(
      text: widget.cliente['nombre']?.toString() ?? '',
    );
    _telefonoController = TextEditingController(
      text: widget.cliente['telefono']?.toString() ?? '',
    );
    _direccionController = TextEditingController(
      text: widget.cliente['direccion']?.toString() ?? '',
    );
    _latitud = (widget.cliente['latitudTienda'] as num?)?.toDouble() ??
        (widget.cliente['latitud'] as num?)?.toDouble();
    _longitud = (widget.cliente['longitudTienda'] as num?)?.toDouble() ??
        (widget.cliente['longitud'] as num?)?.toDouble();
    _cargarContextoUbicacion();
  }

  Future<void> _cargarContextoUbicacion() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null || uid.isEmpty) return;

    try {
      final db = FirebaseFirestore.instance;
      final empSnap = await db
          .collection('emprendedores')
          .where('uid', isEqualTo: uid)
          .limit(1)
          .get();

      if (empSnap.docs.isNotEmpty) {
        final doc = empSnap.docs.first;
        final d = doc.data();
        if (!mounted) return;
        setState(() {
          _esEmprendedor = true;
          _emprendedorDocId = doc.id;
          _latitud ??= (d['latitudTienda'] as num?)?.toDouble() ??
              (d['latitud'] as num?)?.toDouble();
          _longitud ??= (d['longitudTienda'] as num?)?.toDouble() ??
              (d['longitud'] as num?)?.toDouble();
          if (_direccionController.text.trim().isEmpty) {
            final dirTienda =
                (d['direccionTienda'] ?? d['direccion'] ?? '').toString().trim();
            if (dirTienda.isNotEmpty) {
              _direccionController.text = dirTienda;
            }
          }
        });
        return;
      }

      if (_latitud == null || _longitud == null) {
        final userDoc = await db.collection('usuarios').doc(uid).get();
        final ud = userDoc.data();
        if (ud != null && mounted) {
          setState(() {
            _latitud ??= (ud['latitudTienda'] as num?)?.toDouble() ??
                (ud['latitud'] as num?)?.toDouble();
            _longitud ??= (ud['longitudTienda'] as num?)?.toDouble() ??
                (ud['longitud'] as num?)?.toDouble();
          });
        }
      }
    } catch (_) {}
  }

  Future<void> _abrirSelectorMapa() async {
    final selected = await StoreLocationPickerPage.show(
      context,
      initialLocation: _latitud != null && _longitud != null
          ? StoreLocation(latitude: _latitud!, longitude: _longitud!)
          : null,
      queryAddress: _direccionController.text.trim(),
      title: _esEmprendedor
          ? 'Ubicación del emprendimiento'
          : 'Ubicación de entrega',
    );
    if (selected == null || !mounted) return;

    setState(() {
      _latitud = selected.latitude;
      _longitud = selected.longitude;
      final addr = selected.address?.trim();
      if (addr != null && addr.isNotEmpty) {
        _direccionController.text = addr;
      }
    });
  }

  @override
  void dispose() {
    _nombreController.dispose();
    _telefonoController.dispose();
    _direccionController.dispose();
    _nombreFocus.dispose();
    super.dispose();
  }

  void _activarEdicion() {
    setState(() {
      _estaEditando = true;
    });
    Future.delayed(const Duration(milliseconds: 150), () {
      if (mounted) {
        _nombreFocus.requestFocus();
      }
    });
  }

  Future<void> _guardarDatos() async {
    if (!_formKey.currentState!.validate()) return;

    final clienteId = widget.cliente['id']?.toString();
    if (clienteId == null || clienteId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No se encontró el identificador del cliente.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    setState(() => _guardando = true);

    try {
      await ClientService.actualizarCliente(
        clienteId: clienteId,
        nombre: _nombreController.text,
        telefono: _telefonoController.text,
        direccion: _direccionController.text,
        latitud: _latitud,
        longitud: _longitud,
      );

      // Si el usuario tiene emprendimiento propio, sincronizar dirección y coordenadas en 'emprendedores'
      if (_emprendedorDocId != null && _emprendedorDocId!.isNotEmpty) {
        try {
          final dir = _direccionController.text.trim();
          final cambiosEmp = <String, dynamic>{
            'direccion': dir,
            'direccionTienda': dir,
            'actualizadoEn': FieldValue.serverTimestamp(),
            if (_latitud != null) 'latitud': _latitud,
            if (_longitud != null) 'longitud': _longitud,
            if (_latitud != null) 'latitudTienda': _latitud,
            if (_longitud != null) 'longitudTienda': _longitud,
            if (_latitud != null && _longitud != null)
              'ubicacion_tienda': {
                'direccion': dir,
                'latitud': _latitud,
                'longitud': _longitud,
              },
          };
          await FirebaseFirestore.instance
              .collection('emprendedores')
              .doc(_emprendedorDocId)
              .set(cambiosEmp, SetOptions(merge: true));
        } catch (_) {}
      }

      if (!mounted) return;

      setState(() {
        _guardando = false;
        _estaEditando = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Datos personales guardados correctamente'),
          backgroundColor: Color(0xFF15966B),
          behavior: SnackBarBehavior.floating,
        ),
      );

      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      setState(() => _guardando = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al guardar: $e'),
          backgroundColor: Colors.red.shade700,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surface(context),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 12,
        bottom: bottomInset + 24,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Barra superior de arrastre
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppTheme.borderOf(context),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Encabezado
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppTheme.accentSoft(context),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(Icons.person_outline, color: AppTheme.accent(context), size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Datos personales',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.textPrimary(context),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Consulta o actualiza tu información',
                          style: TextStyle(fontSize: 12, color: AppTheme.textMuted(context)),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.close, color: AppTheme.textMuted(context)),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // Campo: Nombre
              _campoLabel('Nombre completo'),
              TextFormField(
                controller: _nombreController,
                focusNode: _nombreFocus,
                enabled: _estaEditando && !_guardando,
                textCapitalization: TextCapitalization.words,
                decoration: _inputDecoration(
                  hintText: 'Tu nombre y apellido',
                  icono: Icons.person_outline,
                  activo: _estaEditando,
                ),
                validator: (valor) {
                  if (valor == null || valor.trim().isEmpty) {
                    return 'El nombre es obligatorio';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),

              // Campo: Teléfono
              _campoLabel('Teléfono'),
              TextFormField(
                controller: _telefonoController,
                enabled: _estaEditando && !_guardando,
                keyboardType: TextInputType.phone,
                decoration: _inputDecoration(
                  hintText: 'Número de teléfono o celular',
                  icono: Icons.phone_outlined,
                  activo: _estaEditando,
                ),
                validator: (valor) {
                  if (valor == null || valor.trim().isEmpty) {
                    return 'El teléfono es obligatorio';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),

              // Campo: Dirección con mapa Mapbox
              _campoLabel(
                _esEmprendedor
                    ? 'Dirección del emprendimiento'
                    : 'Dirección de entrega',
              ),
              StoreLocationAddressField(
                controller: _direccionController,
                enabled: _estaEditando && !_guardando,
                maxLines: 2,
                initialLocation: _latitud != null && _longitud != null
                    ? StoreLocation(latitude: _latitud!, longitude: _longitud!)
                    : null,
                mapTitle: _esEmprendedor
                    ? 'Ubicación del emprendimiento'
                    : 'Ubicación de entrega',
                decoration: _inputDecoration(
                  hintText: _esEmprendedor
                      ? 'Calle, sector o referencia del local'
                      : 'Calle, número, sector o referencia',
                  icono: Icons.location_on_outlined,
                  activo: _estaEditando,
                ),
                onLocationSelected: (ubicacion) {
                  setState(() {
                    _latitud = ubicacion.latitude;
                    _longitud = ubicacion.longitude;
                  });
                },
              ),
              if (_estaEditando && !_guardando) ...[
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: _abrirSelectorMapa,
                    style: TextButton.styleFrom(
                      foregroundColor: AppTheme.accent(context),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                    ),
                    icon: const Icon(Icons.map_rounded, size: 18),
                    label: Text(
                      _latitud != null && _longitud != null
                          ? 'Editar ubicación en el mapa'
                          : 'Seleccionar ubicación en el mapa',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
              if (_latitud != null && _longitud != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    'Ubicación guardada: ${_latitud!.toStringAsFixed(5)}, ${_longitud!.toStringAsFixed(5)}',
                    style: TextStyle(
                      fontSize: 11,
                      color: AppTheme.textMuted(context),
                    ),
                  ),
                ),
              const SizedBox(height: 24),

              // Botones: Editar y Guardar
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _guardando
                          ? null
                          : () {
                              if (!_estaEditando) {
                                _activarEdicion();
                              } else {
                                setState(() {
                                  _estaEditando = false;
                                  _nombreController.text =
                                      widget.cliente['nombre']?.toString() ?? '';
                                  _telefonoController.text =
                                      widget.cliente['telefono']?.toString() ?? '';
                                  _direccionController.text =
                                      widget.cliente['direccion']?.toString() ?? '';
                                });
                              }
                            },
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        side: BorderSide(
                          color: _estaEditando
                              ? AppTheme.borderOf(context)
                              : AppTheme.accent(context),
                        ),
                        foregroundColor: _estaEditando
                            ? AppTheme.textMuted(context)
                            : AppTheme.accent(context),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: Icon(
                        _estaEditando ? Icons.cancel_outlined : Icons.edit_outlined,
                        size: 18,
                      ),
                      label: Text(
                        _estaEditando ? 'Cancelar' : 'Editar',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: (!_estaEditando || _guardando)
                          ? null
                          : _guardarDatos,
                      style: FilledButton.styleFrom(
                        backgroundColor: violeta,
                        disabledBackgroundColor: violeta.withValues(alpha: 0.35),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: _guardando
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.check, size: 18),
                      label: Text(
                        _guardando ? 'Guardando...' : 'Guardar',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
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

  Widget _campoLabel(String texto) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        texto,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.bold,
          color: AppTheme.textPrimary(context),
        ),
      ),
    );
  }

  InputDecoration _inputDecoration({
    required String hintText,
    required IconData icono,
    required bool activo,
  }) {
    return InputDecoration(
      hintText: hintText,
      prefixIcon: Icon(
        icono,
        color: activo ? AppTheme.accent(context) : AppTheme.textMuted(context),
        size: 20,
      ),
      filled: true,
      fillColor: activo
          ? AppTheme.surface(context)
          : AppTheme.surfaceAlt(context),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: AppTheme.borderOf(context)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(
          color: activo
              ? AppTheme.accent(context).withValues(alpha: 0.45)
              : AppTheme.borderOf(context),
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: AppTheme.accent(context), width: 1.6),
      ),
      disabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: AppTheme.borderOf(context)),
      ),
    );
  }
}
