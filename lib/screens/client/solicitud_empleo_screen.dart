import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../services/id_service.dart';
import '../../services/push_notification_service.dart';
import '../../theme/app_theme.dart';

class SolicitudEmpleoScreen extends StatefulWidget {
  const SolicitudEmpleoScreen({super.key});

  @override
  State<SolicitudEmpleoScreen> createState() => _SolicitudEmpleoScreenState();
}

class _SolicitudEmpleoScreenState extends State<SolicitudEmpleoScreen> {
  final _busquedaCtrl = TextEditingController();
  String _filtro = '';

  bool _esEmprendimientoAprobadoYActivo(Map<String, dynamic> d) {
    if (d['activo'] == false) return false;
    if (d['estado'] == false) return false;

    final estadoValidacion =
        (d['estado_validacion'] ?? '').toString().trim().toLowerCase();
    const estadosExcluidos = {
      'pendiente',
      'requiere_actualizacion',
      'rechazado',
      'bloqueado',
      'cancelado',
    };
    if (estadosExcluidos.contains(estadoValidacion)) return false;

    if (estadoValidacion == 'aprobado') return true;
    // Retrocompatibilidad para registros antiguos sin campo estado_validacion
    if (estadoValidacion.isEmpty && d['aprobado'] == true) return true;
    return false;
  }

  @override
  void dispose() {
    _busquedaCtrl.dispose();
    super.dispose();
  }

  Future<void> _enviarSolicitud({
    required BuildContext context,
    required String adminId,
    required String adminNombre,
    required String nombreEmprendimiento,
  }) async {
    final usuario = FirebaseAuth.instance.currentUser;
    if (usuario == null) return;

    final db = FirebaseFirestore.instance;

    // Obtener datos del cliente actual
    final userDoc = await db.collection('usuarios').doc(usuario.uid).get();
    final dataUser = userDoc.data() ?? {};
    final nombreCliente = dataUser['nombre']?.toString() ?? usuario.displayName ?? 'Cliente';
    final apellidoCliente = dataUser['apellido']?.toString() ?? '';
    final telefonoCliente = dataUser['telefono']?.toString() ?? '';

    // Verificar que no exista ya una solicitud para este admin
    final solicitudId = '${usuario.uid}_$adminId';
    final existente = await db.collection('secretarios').doc(solicitudId).get();
    if (existente.exists) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Ya enviaste una solicitud a este emprendimiento.'),
          backgroundColor: Color(0xFFE67E22),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    // Generar ID legible para referencia
    final idSecre = await IdService.generarIdSecretario('$nombreCliente $apellidoCliente');

    final datosSecretario = {
      'id': idSecre,
      'codigo': idSecre,
      'solicitudId': solicitudId,
      'clienteId': usuario.uid,
      'uid': usuario.uid,
      'firebaseUid': usuario.uid,
      'nombre': '$nombreCliente $apellidoCliente'.trim(),
      'correo': usuario.email ?? '',
      'telefono': telefonoCliente,
      'adminId': adminId,
      'adminNombre': adminNombre,
      'nombreEmprendimiento': nombreEmprendimiento,
      'aprobado': false,
      'estado': false,
      'estado_solicitud': 'pendiente',
      'fecha_solicitud': FieldValue.serverTimestamp(),
      'fecha_registro': FieldValue.serverTimestamp(),
    };

    // Guardar UN solo documento con ID compuesto (uid_adminId) → único por usuario+admin
    await db.collection('secretarios').doc(solicitudId).set(datosSecretario);

    // También registrar en subcolección del usuario para seguimiento
    await db
        .collection('usuarios')
        .doc(usuario.uid)
        .collection('mis_empleos')
        .doc(adminId)
        .set({
      'adminId': adminId,
      'adminNombre': adminNombre,
      'nombreEmprendimiento': nombreEmprendimiento,
      'estado': 'pendiente',
      'aprobado': false,
      'fecha_solicitud': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    try {
      await PushNotificationService.notificarNuevaSolicitudSecretario(
        adminId: adminId,
        nombreUsuario: '$nombreCliente $apellidoCliente'.trim(),
        nombreEmprendimiento: nombreEmprendimiento,
      );
    } catch (_) {}

    if (!context.mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('¡Solicitud enviada a $nombreEmprendimiento con éxito!'),
        backgroundColor: const Color(0xFF27AE60),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final usuario = FirebaseAuth.instance.currentUser;
    final usuarioId = usuario?.uid ?? '';

    return Scaffold(
      backgroundColor: AppTheme.bg(context),
      appBar: AppBar(
        title: const Text(
          'Solicitar Empleo',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        backgroundColor: AppTheme.surface(context),
        foregroundColor: AppTheme.textPrimary(context),
        elevation: 0,
        centerTitle: true,
      ),
      body: Column(
        children: [
          // Cabecera explicativa
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppTheme.surface(context),
              border: Border(bottom: BorderSide(color: AppTheme.borderOf(context))),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Elige un emprendedor para ser su secretario(a)',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
                const SizedBox(height: 4),
                Text(
                  'Puedes enviar solicitudes a varios emprendimientos y gestionar sus lives cuando te aprueben.',
                  style: TextStyle(color: AppTheme.textMuted(context), fontSize: 12),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _busquedaCtrl,
                  onChanged: (val) => setState(() => _filtro = val.trim().toLowerCase()),
                  decoration: InputDecoration(
                    hintText: 'Buscar por tienda o emprendedor...',
                    prefixIcon: Icon(Icons.search, color: AppTheme.accent(context)),
                    filled: true,
                    fillColor: AppTheme.surfaceAlt(context),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  ),
                ),
              ],
            ),
          ),

          // Lista de Emprendedores disponibles
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance.collection('emprendedores').snapshots(),
              builder: (context, snapAdmins) {
                if (snapAdmins.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                final docs = (snapAdmins.data?.docs ?? []).where((doc) {
                  final d = doc.data() as Map<String, dynamic>;
                  return _esEmprendimientoAprobadoYActivo(d);
                }).toList();

                if (docs.isEmpty) {
                  return Center(
                    child: Text(
                      'No hay emprendimientos aprobados disponibles en este momento.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppTheme.textMuted(context)),
                    ),
                  );
                }

                // Obtener las solicitudes que ya envió este usuario
                return StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance
                      .collection('secretarios')
                      .where('clienteId', isEqualTo: usuarioId)
                      .snapshots(),
                  builder: (context, snapMisSolicitudes) {
                    final misDocs = snapMisSolicitudes.data?.docs ?? [];
                    final mapaEstados = <String, String>{}; // adminId -> estado

                    for (final doc in misDocs) {
                      final data = doc.data() as Map<String, dynamic>;
                      final aId = data['adminId']?.toString() ?? '';
                      final est = data['estado_solicitud']?.toString() ??
                          (data['aprobado'] == true ? 'aprobado' : 'pendiente');
                      mapaEstados[aId] = est;
                    }

                    final filtrados = docs.where((doc) {
                      final d = doc.data() as Map<String, dynamic>;
                      final emp = (d['nombreEmprendimiento'] ?? '').toString().toLowerCase();
                      final nom = '${d['nombre'] ?? ""} ${d['apellido'] ?? ""}'.toLowerCase();
                      return emp.contains(_filtro) || nom.contains(_filtro);
                    }).toList();

                    if (filtrados.isEmpty) {
                      return const Center(child: Text('No se encontraron resultados.'));
                    }

                    return ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: filtrados.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 12),
                      itemBuilder: (context, i) {
                        final doc = filtrados[i];
                        final d = doc.data() as Map<String, dynamic>;
                        final adminId = doc.id;
                        final nombreAdmin = '${d['nombre'] ?? ""} ${d['apellido'] ?? ""}'.trim();
                        final emp = (d['nombreEmprendimiento'] ?? '').toString().trim();
                        final nombreMostrar = emp.isNotEmpty ? emp : (nombreAdmin.isNotEmpty ? nombreAdmin : 'Emprendimiento');
                        final estadoActual = mapaEstados[adminId];

                        return Container(
                          padding: const EdgeInsets.all(14),
                          decoration: AppTheme.cardDecoration(context, radius: 16, elevated: true),
                          child: Row(
                            children: [
                              CircleAvatar(
                                radius: 24,
                                backgroundColor: AppTheme.accentSoft(context),
                                child: Icon(Icons.storefront_outlined, color: AppTheme.accent(context)),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      nombreMostrar,
                                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                    ),
                                    if (emp.isNotEmpty && nombreAdmin.isNotEmpty) ...[
                                      const SizedBox(height: 2),
                                      Text(
                                        'Titular: $nombreAdmin',
                                        style: TextStyle(fontSize: 11, color: AppTheme.textMuted(context)),
                                      ),
                                    ],
                                    if ((d['correo'] ?? '').toString().isNotEmpty) ...[
                                      const SizedBox(height: 2),
                                      Text(
                                        d['correo'].toString(),
                                        style: TextStyle(fontSize: 10, color: AppTheme.textMuted(context)),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),

                              // Estado / Botón
                              if (estadoActual == 'aprobado')
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: AppTheme.greenSoft(context),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    'Aprobado ✓',
                                    style: TextStyle(
                                      color: AppTheme.greenOf(context),
                                      fontWeight: FontWeight.bold,
                                      fontSize: 11,
                                    ),
                                  ),
                                )
                              else if (estadoActual == 'pendiente')
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: AppTheme.orangeSoft(context),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    'Enviada',
                                    style: TextStyle(
                                      color: AppTheme.orangeOf(context),
                                      fontWeight: FontWeight.bold,
                                      fontSize: 11,
                                    ),
                                  ),
                                )
                              else
                                ElevatedButton.icon(
                                  onPressed: () => _enviarSolicitud(
                                    context: context,
                                    adminId: adminId,
                                    adminNombre: nombreAdmin,
                                    nombreEmprendimiento: nombreMostrar,
                                  ),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppTheme.violet,
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  icon: const Icon(Icons.send_outlined, size: 14),
                                  label: const Text('Postular', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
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
        ],
      ),
    );
  }
}
