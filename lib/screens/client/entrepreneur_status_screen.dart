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
/// `requiere_actualizacion`, `aprobado`, `rechazado`, `bloqueado` y `cancelado`.
class EntrepreneurStatusScreen extends StatelessWidget {
  const EntrepreneurStatusScreen({super.key});

  /// Diálogo reutilizable para confirmar la cancelación de espera de una solicitud
  /// de emprendimiento (`pendiente` o `requiere_actualizacion`).
  static Future<bool> mostrarDialogoCancelarEspera(
    BuildContext context, {
    required String adminDocId,
    required String nombreNegocio,
  }) async {
    final motivoCtrl = TextEditingController();
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.cancel_schedule_send_rounded, color: Color(0xFFC62828)),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Cancelar espera',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '¿Deseas cancelar la solicitud de "$nombreNegocio"?\n\n'
                'Conservarás tu cuenta normal de Cliente y podrás enviar una nueva solicitud de emprendimiento cuando lo desees.',
                style: TextStyle(
                  fontSize: 13,
                  color: AppTheme.textPrimary(dialogCtx),
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: motivoCtrl,
                maxLines: 3,
                minLines: 2,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: 'Motivo de cancelación (opcional)',
                  hintText: 'Ej. Corregiré mis datos después...',
                  filled: true,
                  fillColor: AppTheme.surfaceAlt(dialogCtx),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: const Text('Volver'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFC62828),
            ),
            onPressed: () => Navigator.pop(dialogCtx, true),
            child: const Text('Confirmar cancelación'),
          ),
        ],
      ),
    );

    final motivo = motivoCtrl.text.trim();
    motivoCtrl.dispose();
    if (confirmado != true) return false;

    try {
      await SupportService.cancelarSolicitudEmprendimiento(
        adminDocId: adminDocId,
        motivo: motivo,
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Solicitud cancelada. Conservas tu acceso normal como Cliente.',
            ),
            backgroundColor: AppTheme.violet,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return true;
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('No se pudo cancelar la solicitud: $e'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return false;
    }
  }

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
      backgroundColor: AppTheme.bg(context),
      appBar: AppBar(
        title: const Text('Estado de mi Emprendimiento'),
        backgroundColor: AppTheme.bg(context),
        foregroundColor: AppTheme.textPrimary(context),
        elevation: 0,
      ),
      body: uid.isEmpty
          ? const Center(child: Text('No hay sesión activa.'))
          : StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: FirebaseFirestore.instance
                  .collection('emprendedores')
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
                    Text(
                      'Notificaciones del Administrador',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textPrimary(context),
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
                            decoration: AppTheme.cardDecoration(context, radius: 16),
                            child: Text(
                              'Aún no tienes notificaciones del Administrador.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: AppTheme.textMuted(context),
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
                                    ? AppTheme.surface(context)
                                    : AppTheme.accentSoft(context),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: leida
                                      ? AppTheme.borderOf(context)
                                      : AppTheme.accent(context).withValues(alpha: 0.35),
                                ),
                              ),
                              child: ListTile(
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 8,
                                ),
                                leading: CircleAvatar(
                                  backgroundColor:
                                      color.withValues(alpha: 0.14),
                                  child: Icon(icono, color: color, size: 20),
                                ),
                                title: Text(
                                  titulo,
                                  style: TextStyle(
                                    fontWeight: leida
                                        ? FontWeight.w600
                                        : FontWeight.bold,
                                    fontSize: 13.5,
                                    color: AppTheme.textPrimary(context),
                                  ),
                                ),
                                subtitle: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const SizedBox(height: 4),
                                    Text(
                                      mensaje,
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        color: AppTheme.textPrimary(context),
                                        height: 1.35,
                                      ),
                                    ),
                                    if (fecha.isNotEmpty) ...[
                                      const SizedBox(height: 4),
                                      Text(
                                        fecha,
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: AppTheme.textMuted(context),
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
          color: AppTheme.greenSoft(context),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppTheme.greenOf(context).withValues(alpha: 0.35)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Icon(
              Icons.verified_rounded,
              color: AppTheme.greenOf(context),
              size: 46,
            ),
            const SizedBox(height: 12),
            Text(
              '¡Tu emprendimiento fue aprobado!',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: AppTheme.greenOf(context),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Ya puedes usar todas las funciones de VendiX con "$nombreNegocio".',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: AppTheme.textPrimary(context)),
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
          color: AppTheme.amberSoft(context),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppTheme.amberBorder(context)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Icon(
              Icons.edit_document,
              color: AppTheme.orangeOf(context),
              size: 44,
            ),
            const SizedBox(height: 12),
            Text(
              'Actualiza tus datos para aprobar tu cuenta',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
                color: AppTheme.orangeOf(context),
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.surface(context),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                motivo.isNotEmpty
                    ? 'Motivo: $motivo'
                    : 'El Administrador solicitó corregir algunos datos o fotos de tu solicitud.',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textPrimary(context),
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
            const SizedBox(height: 10),
            SizedBox(
              height: 46,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFFC62828),
                  side: const BorderSide(color: Color(0xFFC62828)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: () => mostrarDialogoCancelarEspera(
                  context,
                  adminDocId: adminDocId,
                  nombreNegocio: nombreNegocio,
                ),
                icon: const Icon(Icons.cancel_schedule_send_rounded, size: 18),
                label: const Text(
                  'Cancelar espera',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (estado == 'bloqueado') {
      final motivoBloq = (data['motivo_bloqueo'] ?? '').toString().trim();
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: AppTheme.redSoft(context),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppTheme.redOf(context).withValues(alpha: 0.35)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Icon(
              Icons.block_rounded,
              color: AppTheme.redOf(context),
              size: 46,
            ),
            const SizedBox(height: 12),
            Text(
              'Tu emprendimiento está bloqueado',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: AppTheme.redOf(context),
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.surface(context),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                motivoBloq.isNotEmpty
                    ? 'Motivo: $motivoBloq'
                    : 'Tu cuenta de emprendimiento fue suspendida temporalmente por el Administrador. Conservas tu acceso como Cliente.',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textPrimary(context),
                  height: 1.4,
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (estado == 'cancelado') {
      final motivoCanc = (data['motivo_cancelacion'] ?? '').toString().trim();
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: AppTheme.cardDecoration(context, radius: 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Icon(
              Icons.cancel_schedule_send_rounded,
              color: AppTheme.textMuted(context),
              size: 46,
            ),
            const SizedBox(height: 12),
            Text(
              'Solicitud cancelada',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: AppTheme.textPrimary(context),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              motivoCanc.isNotEmpty
                  ? 'Cancelaste tu espera para "$nombreNegocio". Motivo: $motivoCanc'
                  : 'Cancelaste tu solicitud de espera para "$nombreNegocio". Puedes crear una nueva solicitud cuando desees.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: AppTheme.textMuted(context),
                height: 1.4,
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.violet,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                padding: const EdgeInsets.symmetric(vertical: 13),
              ),
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const CreateEntrepreneurRequestScreen(),
                  ),
                );
              },
              icon: const Icon(Icons.add_business_rounded),
              label: const Text(
                'Crear nueva solicitud',
                style: TextStyle(fontWeight: FontWeight.bold),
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
          color: AppTheme.redSoft(context),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppTheme.redOf(context).withValues(alpha: 0.35)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Icon(
              Icons.cancel_rounded,
              color: AppTheme.redOf(context),
              size: 46,
            ),
            const SizedBox(height: 12),
            Text(
              'Tu solicitud fue rechazada',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: AppTheme.redOf(context),
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.surface(context),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                motivo.isNotEmpty
                    ? 'Motivo: $motivo'
                    : 'No cumplió los criterios de validación de VendiX.',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textPrimary(context),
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
                      'Correo del Administrador copiado: susan@vendix.com',
                    ),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              },
              icon: const Icon(Icons.support_agent_rounded),
              label: const Text(
                'Contactar al Administrador',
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
      decoration: AppTheme.cardDecoration(context, radius: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Icon(
            Icons.hourglass_top_rounded,
            color: AppTheme.accent(context),
            size: 46,
          ),
          const SizedBox(height: 12),
          Text(
            'Estamos revisando tus documentos',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: AppTheme.textPrimary(context),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Tu emprendimiento "$nombreNegocio" está en cola de verificación por el Administrador.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              color: AppTheme.textMuted(context),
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
          const SizedBox(height: 18),
          SizedBox(
            height: 46,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFFC62828),
                side: const BorderSide(color: Color(0xFFC62828)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: () => mostrarDialogoCancelarEspera(
                context,
                adminDocId: adminDocId,
                nombreNegocio: nombreNegocio,
              ),
              icon: const Icon(Icons.cancel_schedule_send_rounded, size: 18),
              label: const Text(
                'Cancelar espera',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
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
