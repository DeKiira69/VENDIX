import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../config/notification_config.dart';

/// Servicio reutilizable y no bloqueante para enviar notificaciones push
/// genéricas mediante Supabase Edge Functions + OneSignal en eventos clave
/// de VendiX (comprobantes de pago y ciclo laboral de secretarios).
///
/// No reemplaza ni altera `SaleNotificationService` (que atiende `notificar-venta`).
class PushNotificationService {
  PushNotificationService._();

  static final FirebaseFirestore _db = FirebaseFirestore.instance;
  static const Duration _httpTimeout = Duration(seconds: 10);

  static Uri? get _eventFunctionUri {
    final base = NotificationConfig.supabaseUrl
        .trim()
        .replaceAll(RegExp(r'/+$'), '');
    if (base.isEmpty) return null;
    final parsed = Uri.tryParse('$base/functions/v1/notificar-evento');
    if (parsed == null || !parsed.hasScheme || parsed.host.isEmpty) {
      return null;
    }
    return parsed;
  }

  /// Envía una notificación push genérica de forma estrictamente no bloqueante.
  static Future<void> enviarPushGenerica({
    required String tipoEvento,
    required List<String> destinatarioUids,
    required String titulo,
    required String mensaje,
    Map<String, dynamic> data = const {},
  }) async {
    try {
      final uidsLimpios = destinatarioUids
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toSet()
          .toList();
      if (uidsLimpios.isEmpty) return;

      final uri = _eventFunctionUri;
      if (uri == null) {
        debugPrint(
          '[PushNotificationService] SUPABASE_URL no configurada; se omite push ($tipoEvento).',
        );
        return;
      }

      final usuario = FirebaseAuth.instance.currentUser;
      if (usuario == null) return;
      final token = await usuario.getIdToken();
      if (token == null || token.isEmpty) return;

      final headers = <String, String>{
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      };
      final anon = NotificationConfig.supabaseAnonKey.trim();
      if (anon.isNotEmpty) {
        headers['apikey'] = anon;
      }

      final client = http.Client();
      try {
        await client
            .post(
              uri,
              headers: headers,
              body: jsonEncode({
                'tipo': 'evento_generico',
                'tipoEvento': tipoEvento,
                'destinatarioUids': uidsLimpios,
                'externalUserIds': uidsLimpios,
                'titulo': titulo,
                'mensaje': mensaje,
                'data': data,
              }),
            )
            .timeout(_httpTimeout);
      } finally {
        client.close();
      }
    } catch (e) {
      debugPrint(
        '[PushNotificationService] Push ($tipoEvento) omitida/fallida sin afectar Firestore: $e',
      );
    }
  }

  static Future<String> _resolverAdminUid(String adminId) async {
    if (adminId.trim().isEmpty) return '';
    try {
      final doc = await _db.collection('Administradores').doc(adminId).get();
      final d = doc.data() ?? {};
      return (d['uid'] ?? d['firebaseUid'] ?? '').toString().trim();
    } catch (_) {
      return '';
    }
  }

  /// Evento 1: Nuevo comprobante de pago subido (Admin + Secretarios activos).
  static Future<void> notificarNuevoComprobante({
    required String adminId,
    required String clienteNombre,
    required double monto,
    required String comprobanteId,
  }) async {
    try {
      final destinatarios = <String>{};
      final adminUid = await _resolverAdminUid(adminId);
      if (adminUid.isNotEmpty) destinatarios.add(adminUid);

      final secSnap = await _db
          .collection('secretarios')
          .where('adminId', isEqualTo: adminId.trim())
          .get();
      for (final doc in secSnap.docs) {
        final d = doc.data();
        final estSol = d['estado_solicitud']?.toString().toLowerCase() ?? '';
        final activo = d['estado'] == true &&
            d['aprobado'] == true &&
            estSol != 'finalizado' &&
            estSol != 'renunciado' &&
            estSol != 'rechazado';
        if (activo) {
          final uid =
              (d['uid'] ?? d['clienteId'] ?? d['firebaseUid'] ?? '')
                  .toString()
                  .trim();
          if (uid.isNotEmpty) destinatarios.add(uid);
        }
      }

      final nombreCli =
          clienteNombre.trim().isNotEmpty ? clienteNombre.trim() : 'Un cliente';

      await enviarPushGenerica(
        tipoEvento: 'nuevo_comprobante',
        destinatarioUids: destinatarios.toList(),
        titulo: 'Nuevo comprobante recibido',
        mensaje:
            '$nombreCli subió un comprobante por \$${monto.toStringAsFixed(2)} y está pendiente de verificación.',
        data: {
          'adminId': adminId,
          'comprobanteId': comprobanteId,
        },
      );
    } catch (_) {}
  }

  /// Evento 2: Nueva solicitud de empleo como secretario (hacia el Administrador).
  static Future<void> notificarNuevaSolicitudSecretario({
    required String adminId,
    required String nombreUsuario,
    required String nombreEmprendimiento,
  }) async {
    try {
      final adminUid = await _resolverAdminUid(adminId);
      if (adminUid.isEmpty) return;

      final nombre =
          nombreUsuario.trim().isNotEmpty ? nombreUsuario.trim() : 'Un usuario';
      final emp = nombreEmprendimiento.trim().isNotEmpty
          ? nombreEmprendimiento.trim()
          : 'tu emprendimiento';

      await enviarPushGenerica(
        tipoEvento: 'nueva_solicitud_secretario',
        destinatarioUids: [adminUid],
        titulo: 'Nueva solicitud de equipo',
        mensaje: '$nombre solicitó unirse como secretario(a) a $emp.',
        data: {'adminId': adminId},
      );
    } catch (_) {}
  }

  /// Evento 3: Solicitud de secretario aprobada (hacia el Secretario).
  static Future<void> notificarSecretarioAprobado({
    required String secretarioUid,
    required String adminId,
    required String nombreEmprendimiento,
  }) async {
    try {
      if (secretarioUid.trim().isEmpty) return;
      final emp = nombreEmprendimiento.trim().isNotEmpty
          ? nombreEmprendimiento.trim()
          : 'el emprendimiento';

      await enviarPushGenerica(
        tipoEvento: 'secretario_aprobado',
        destinatarioUids: [secretarioUid.trim()],
        titulo: '¡Bienvenido al equipo!',
        mensaje:
            'Tu solicitud para colaborar en $emp fue aprobada. Ya puedes ingresar a tu panel.',
        data: {'adminId': adminId},
      );
    } catch (_) {}
  }

  /// Evento 4: Finalización de vinculación / retiro de secretario activo.
  static Future<void> notificarVinculacionFinalizada({
    required String secretarioUid,
    required String adminId,
    required String nombreEmprendimiento,
  }) async {
    try {
      if (secretarioUid.trim().isEmpty) return;
      final emp = nombreEmprendimiento.trim().isNotEmpty
          ? nombreEmprendimiento.trim()
          : 'el emprendimiento';

      await enviarPushGenerica(
        tipoEvento: 'vinculacion_finalizada',
        destinatarioUids: [secretarioUid.trim()],
        titulo: 'Actualización de vinculación',
        mensaje: 'Tu participación como secretario(a) en $emp ha finalizado.',
        data: {'adminId': adminId},
      );
    } catch (_) {}
  }

  /// Evento 5: Nuevo mensaje en el chat interno (clienta <-> emprendedor/secretarios).
  /// Excluye explícitamente al usuario autenticado actual para evitar auto-notificaciones.
  static Future<void> notificarMensajeChat({
    required List<String> destinatarioUids,
    required String chatId,
    required String adminId,
    required String clienteUid,
    required String emisorNombre,
    required String emisorRol,
    required String titulo,
    required String mensaje,
  }) async {
    try {
      final emisorActual = FirebaseAuth.instance.currentUser?.uid.trim() ?? '';
      final destinos = destinatarioUids
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty && e != emisorActual)
          .toSet()
          .toList();
      if (destinos.isEmpty) return;

      await enviarPushGenerica(
        tipoEvento: 'chat_mensaje',
        destinatarioUids: destinos,
        titulo: titulo,
        mensaje: mensaje,
        data: {
          'tipo': 'chat_mensaje',
          'chatId': chatId,
          'adminId': adminId,
          'clienteUid': clienteUid,
          'emisorNombre': emisorNombre,
          'emisorRol': emisorRol,
        },
      );
    } catch (_) {}
  }
}
