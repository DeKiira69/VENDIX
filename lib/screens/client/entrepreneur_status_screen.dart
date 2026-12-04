import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/administrador_model.dart';
import '../../services/support_service.dart';
import '../../theme/app_theme.dart';
import '../admin/admin_home_screen.dart';
import 'create_entrepreneur_request_screen.dart';

/// Pantalla de seguimiento de verificación y notificaciones del emprendedor
/// (estilo PedidosYa / inDrive) para estados `pendiente`,
/// `requiere_actualizacion`, `aprobado` y `rechazado`.
class EntrepreneurStatusScreen extends StatelessWidget {
  const EntrepreneurStatusScreen({super.key});

  String _formatearFecha(dynamic valor) {
    if (valor is Timestamp) {
      final dt = valor.toDate();
      final d = dt.day.toString().padLeft(2, '0');
      final m = dt.month.toString().padLeft(2, '0');
      final y = dt.year;
      final hh = dt.hour.toString().padLeft(2, '0');
      final mm = dt.minute.toString().padLeft(2, '0');
      return '$d/$m/$y · $hh:$mm';
    }
    return '';
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: const Text('Estado de mi Emprendimiento'),
        backgroundColor: AppTheme.background,
        foregroundColor: AppTheme.dark,
        elevation: 0,
      ),
      body: uid.isEmpty
          ? const Center(child: Text('No hay sesión activa.'))
          : StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: FirebaseFirestore.instance
                  .collection('Administradores')
                  .where('uid', isEqualTo: uid)
                  .snapshots(),
              builder: (context, snapAdmins) {
                final docs = (snapAdmins.data?.docs ?? []).toList();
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

                final docActual = docs.isNotEmpty ? docs.first : null;
                final data = docActual?.data();
                final estado = data != null
                    ? SupportService.obtenerEstadoValidacion(data)
                    : 'sin_solicitud';
                final nombreNegocio = (data?['nombreEmprendimiento'] ??
                        data?['emprendimiento'] ??
                        'Tu emprendimiento')
                    .toString()
                    .trim();
                final motivo = data?['motivo_rechazo']?.toString().trim() ?? '';

                return ListView(
                  padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
                  children: [
                    if (docActual != null && data != null)
                      _buildEstadoPrincipal(
                        context,
                        adminDocId: docActual.id,
                        data: data,
                        estado: estado,
                        nombreNegocio: nombreNegocio,
                        motivo: motivo,
                      ),
                    const SizedBox(height: 22),
                    const Text(
                      'Notificaciones de Soporte',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.dark,
                      ),
                    ),
                    const SizedBox(height: 10),
                    StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                      stream: SupportService.streamNotificacionesUsuario(uid),
                      builder: (context, snapNotif) {
                        final notifs = (snapNotif.data?.docs ?? []).toList();
                        notifs.sort((a, b) {
                          final tsA = a.data()['creadoEn'];
                          final tsB = b.data()['creadoEn'];
                          final dtA = tsA is Timestamp
                              ? tsA.toDate()
                              : DateTime.fromMillisecondsSinceEpoch(0);
                          final dtB = tsB is Timestamp
                              ? tsB.toDate()
                              : DateTime.fromMillisecondsSinceEpoch(0);
                          return dtB.compareTo(dtA);
                        });

                        if (notifs.isEmpty) {
                          return Container(
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: AppTheme.border),
                            ),
                            child: const Text(
                              'Aún no tienes notificaciones de Soporte Técnico.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: AppTheme.muted,
                                fontSize: 13,
                              ),
                            ),
                          );
                        }

                        return Column(
                          children: notifs.map((nDoc) {
                            final n = nDoc.data();
                            final titulo =
                                n['titulo']?.toString() ?? 'Notificación';
                            final mensaje = n['mensaje']?.toString() ?? '';
                            final leida = n['leida'] == true;
                            final tipoEstado = n['estado']?.toString() ?? '';
                            final fecha = _formatearFecha(n['creadoEn']);

                            IconData icono = Icons.notifications_active_outlined;
                            Color color = AppTheme.violet;
                            if (tipoEstado == 'aprobado') {
                              icono = Icons.verified_rounded;
                              color = AppTheme.green;
                            } else if (tipoEstado == 'requiere_actualizacion') {
                              icono = Icons.edit_document;
                              color = const Color(0xFFE65100);
                            } else if (tipoEstado == 'rechazado') {
                              icono = Icons.cancel_rounded;
                              color = Colors.red;
                            }

                            return Container(
                              margin: const EdgeInsets.only(bottom: 10),
                              decoration: BoxDecoration(
                                color: leida
                                    ? Colors.white
                                    : const Color(0xFFF6F2FC),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: leida
                                      ? AppTheme.border
                                      : AppTheme.violet.withValues(alpha: 0.3),
                                ),
                              ),
                              child: ListTile(
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 8,
                                ),
                                leading: CircleAvatar(
                                  backgroundColor:
                                      color.withValues(alpha: 0.12),
                                  child: Icon(icono, color: color, size: 20),
                                ),
                                title: Text(
                                  titulo,
                                  style: TextStyle(
                                    fontWeight: leida
                                        ? FontWeight.w600
                                        : FontWeight.bold,
                                    fontSize: 13.5,
                                    color: AppTheme.dark,
                                  ),
                                ),
                                subtitle: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const SizedBox(height: 4),
                                    Text(
                                      mensaje,
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        color: AppTheme.dark,
                                        height: 1.35,
                                      ),
                                    ),
                                    if (fecha.isNotEmpty) ...[
                                      const SizedBox(height: 4),
                                      Text(
                                        fecha,
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: AppTheme.muted,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                onTap: () {
                                  if (!leida) {
                                    SupportService.marcarNotificacionLeida(
                                      uid,
                                      nDoc.id,
                                    );
                                  }
                                },
                              ),
                            );
                          }).toList(),
                        );
                      },
                    ),
                  ],
                );
              },
            ),
    );
  }

  Widget _buildEstadoPrincipal(
    BuildContext context, {
    required String adminDocId,
    required Map<String, dynamic> data,
    required String estado,
    required String nombreNegocio,
    required String motivo,
  }) {
    if (estado == 'aprobado') {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: const Color(0xFFF1F9F2),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFC8E6C9)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Icon(
              Icons.verified_rounded,
              color: Color(0xFF2E7D32),
              size: 46,
            ),
            const SizedBox(height: 12),
            const Text(
              '¡Tu emprendimiento fue aprobado!',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Color(0xFF2E7D32),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Ya puedes usar todas las funciones de VendiX con "$nombreNegocio".',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, color: AppTheme.dark),
            ),
            const SizedBox(height: 18),
            SizedBox(
              height: 48,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF2E7D32),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: () {
                  final admin = AdministradorModel.fromMap(adminDocId, data);
                  Navigator.of(context).pushAndRemoveUntil(
                    MaterialPageRoute(
                      builder: (_) => AdminHomeScreen(admin: admin),
                    ),
                    (route) => false,
                  );
                },
                icon: const Icon(Icons.storefront_rounded),
                label: const Text(
                  'Ir a mi panel de Emprendedor',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (estado == 'requiere_actualizacion') {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF8E1),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFFFCC80)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Icon(
              Icons.edit_document,
              color: Color(0xFFE65100),
              size: 44,
            ),
            const SizedBox(height: 12),
            const Text(
              'Actualiza tus datos para aprobar tu cuenta',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
                color: Color(0xFFE65100),
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                motivo.isNotEmpty
                    ? 'Motivo: $motivo'
                    : 'Soporte Técnico solicitó corregir algunos datos o fotos de tu solicitud.',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.dark,
                  height: 1.4,
                ),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 50,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.violet,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => CreateEntrepreneurRequestScreen(
                        adminDocIdExistente: adminDocId,
                        dataExistente: data,
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.edit_rounded),
                label: const Text(
                  'Actualizar información',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (estado == 'rechazado') {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF5F5),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFFFCDD2)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Icon(
              Icons.cancel_rounded,
              color: Color(0xFFC62828),
              size: 46,
            ),
            const SizedBox(height: 12),
            const Text(
              'Tu solicitud fue rechazada',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Color(0xFFC62828),
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                motivo.isNotEmpty
                    ? 'Motivo: $motivo'
                    : 'No cumplió los criterios de validación de VendiX.',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.dark,
                  height: 1.4,
                ),
              ),
            ),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: AppTheme.violet,
                side: const BorderSide(color: AppTheme.violet),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                padding: const EdgeInsets.symmetric(vertical: 13),
              ),
              onPressed: () {
                Clipboard.setData(
                  const ClipboardData(text: 'susan@vendix.com'),
                );
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Correo de Soporte copiado: susan@vendix.com',
                    ),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              },
              icon: const Icon(Icons.support_agent_rounded),
              label: const Text(
                'Contactar a Soporte Técnico',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      );
    }

    // Estado: pendiente
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Icon(
            Icons.hourglass_top_rounded,
            color: AppTheme.violet,
            size: 46,
          ),
          const SizedBox(height: 12),
          const Text(
            'Estamos revisando tus documentos',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: AppTheme.dark,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Tu emprendimiento "$nombreNegocio" está en cola de verificación por Soporte Técnico.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13,
              color: AppTheme.muted,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 16),
          _pasoSeguimiento(
            completado: true,
            titulo: 'Solicitud y documentos enviados',
          ),
          _pasoSeguimiento(
            completado: false,
            enCurso: true,
            titulo: 'Revisión de cédula y giro del negocio',
          ),
          _pasoSeguimiento(
            completado: false,
            titulo: 'Activación de tu panel de Emprendedor',
          ),
        ],
      ),
    );
  }

  Widget _pasoSeguimiento({
    required bool completado,
    bool enCurso = false,
    required String titulo,
  }) {
    final color = completado
        ? AppTheme.green
        : (enCurso ? AppTheme.violet : AppTheme.muted);
    final icono = completado
        ? Icons.check_circle_rounded
        : (enCurso ? Icons.timelapse_rounded : Icons.radio_button_unchecked);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Icon(icono, color: color, size: 19),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              titulo,
              style: TextStyle(
                fontSize: 13,
                fontWeight:
                    (completado || enCurso) ? FontWeight.w600 : FontWeight.w400,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
