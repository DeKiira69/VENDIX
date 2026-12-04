import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../config/notification_config.dart';

/// Resultado de la solicitud de envío de notificación de venta a Supabase Edge Functions.
class SaleNotificationResult {
  final bool enviada;
  final bool duplicada;
  final bool sinUidCliente;
  final String motivo;
  final int? statusCode;
  final String? notificationId;

  const SaleNotificationResult({
    required this.enviada,
    this.duplicada = false,
    this.sinUidCliente = false,
    required this.motivo,
    this.statusCode,
    this.notificationId,
  });
}

/// Servicio cliente encargado de invocar de forma segura la Supabase Edge Function
/// que valida la venta en Firestore y envía la notificación push mediante OneSignal.
class SaleNotificationService {
  SaleNotificationService._();

  static const Duration _httpTimeout = Duration(seconds: 12);

  /// Solicita el envío de la notificación push para una o más compras recién
  /// registradas en Firestore para un cliente específico.
  ///
  /// Nunca lanza excepciones hacia la UI para no interrumpir ni revertir una venta
  /// que ya fue guardada correctamente en Firestore.
  static Future<SaleNotificationResult> notificarVentaRegistrada({
    required String clienteId,
    required List<String> ventaIds,
    String? clienteUidOpcional,
    http.Client? httpClient,
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  }) async {
    final clienteIdLimpio = clienteId.trim();
    final idsLimpios = normalizarVentaIds(ventaIds);

    if (clienteIdLimpio.isEmpty || idsLimpios.isEmpty) {
      return const SaleNotificationResult(
        enviada: false,
        motivo: 'datos_incompletos',
      );
    }

    try {
      final authInstance = auth ?? FirebaseAuth.instance;
      final usuarioActual = authInstance.currentUser;
      if (usuarioActual == null) {
        return const SaleNotificationResult(
          enviada: false,
          motivo: 'sin_sesion_firebase',
        );
      }

      final clienteUid = (clienteUidOpcional?.trim().isNotEmpty == true)
          ? clienteUidOpcional!.trim()
          : await resolverUidCliente(
              clienteIdLimpio,
              firestore: firestore ?? FirebaseFirestore.instance,
            );

      if (clienteUid.isEmpty) {
        debugPrint(
          '[SaleNotificationService] El cliente "$clienteIdLimpio" no tiene UID de Firebase vinculado; se omite push.',
        );
        return const SaleNotificationResult(
          enviada: false,
          sinUidCliente: true,
          motivo: 'cliente_sin_uid',
        );
      }

      final functionUri = NotificationConfig.supabaseFunctionUri;
      if (functionUri == null) {
        debugPrint(
          '[SaleNotificationService] SUPABASE_URL no configurada. '
          'Define SUPABASE_URL en lib/secrets.dart o con --dart-define.',
        );
        return const SaleNotificationResult(
          enviada: false,
          motivo: 'supabase_no_configurado',
        );
      }

      final firebaseIdToken = await usuarioActual.getIdToken();
      if (firebaseIdToken == null || firebaseIdToken.isEmpty) {
        return const SaleNotificationResult(
          enviada: false,
          motivo: 'sin_token_firebase',
        );
      }

      return await enviarSolicitudEdgeFunction(
        functionUri: functionUri,
        firebaseIdToken: firebaseIdToken,
        clienteId: clienteIdLimpio,
        clienteUid: clienteUid,
        ventaIds: idsLimpios,
        supabaseAnonKey: NotificationConfig.supabaseAnonKey,
        httpClient: httpClient,
      );
    } catch (e) {
      debugPrint(
        '[SaleNotificationService] Error inesperado solicitando notificación: $e',
      );
      return SaleNotificationResult(
        enviada: false,
        motivo: 'error_cliente: $e',
      );
    }
  }

  /// Normaliza y deduplica la lista de IDs de venta manteniendo el orden.
  static List<String> normalizarVentaIds(List<String> ventaIds) {
    final vistos = <String>{};
    final resultado = <String>[];
    for (final raw in ventaIds) {
      final id = raw.trim();
      if (id.isNotEmpty && vistos.add(id)) {
        resultado.add(id);
      }
    }
    return resultado;
  }

  /// Resuelve el UID de Firebase Auth del cliente desde Firestore (`clientes` y respaldo `usuarios`).
  static Future<String> resolverUidCliente(
    String clienteId, {
    required FirebaseFirestore firestore,
  }) async {
    final idLimpio = clienteId.trim();
    if (idLimpio.isEmpty) return '';

    try {
      final docCliente =
          await firestore.collection('clientes').doc(idLimpio).get();
      if (docCliente.exists) {
        final data = docCliente.data() ?? const <String, dynamic>{};
        final uid = (data['uid'] ?? data['firebaseUid'] ?? '').toString().trim();
        if (uid.isNotEmpty) return uid;
      }

      final docUsuario =
          await firestore.collection('usuarios').doc(idLimpio).get();
      if (docUsuario.exists) {
        final data = docUsuario.data() ?? const <String, dynamic>{};
        final uid = (data['uid'] ?? docUsuario.id).toString().trim();
        if (uid.isNotEmpty) return uid;
      }
    } catch (e) {
      debugPrint(
        '[SaleNotificationService] No se pudo resolver UID del cliente $idLimpio: $e',
      );
    }

    return '';
  }

  /// Construye los headers HTTP requeridos para invocar la Supabase Edge Function.
  static Map<String, String> construirHeaders({
    required String firebaseIdToken,
    String supabaseAnonKey = '',
  }) {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $firebaseIdToken',
    };
    final anon = supabaseAnonKey.trim();
    if (anon.isNotEmpty) {
      headers['apikey'] = anon;
    }
    return headers;
  }

  /// Construye el payload JSON enviado a la Supabase Edge Function.
  ///
  /// No incluye importes confiables desde el cliente: la Edge Function consulta
  /// Firestore directamente para obtener el total real de la venta.
  static Map<String, dynamic> construirPayload({
    required String clienteId,
    required String clienteUid,
    required List<String> ventaIds,
  }) {
    return <String, dynamic>{
      'clienteId': clienteId.trim(),
      'clienteUid': clienteUid.trim(),
      'ventaIds': normalizarVentaIds(ventaIds),
    };
  }

  /// Ejecuta la llamada HTTP POST hacia la Supabase Edge Function y parsea la respuesta.
  static Future<SaleNotificationResult> enviarSolicitudEdgeFunction({
    required Uri functionUri,
    required String firebaseIdToken,
    required String clienteId,
    required String clienteUid,
    required List<String> ventaIds,
    String supabaseAnonKey = '',
    http.Client? httpClient,
  }) async {
    final client = httpClient ?? http.Client();
    final debeCerrar = httpClient == null;

    try {
      final response = await client
          .post(
            functionUri,
            headers: construirHeaders(
              firebaseIdToken: firebaseIdToken,
              supabaseAnonKey: supabaseAnonKey,
            ),
            body: jsonEncode(
              construirPayload(
                clienteId: clienteId,
                clienteUid: clienteUid,
                ventaIds: ventaIds,
              ),
            ),
          )
          .timeout(_httpTimeout);

      return parsearRespuesta(
        statusCode: response.statusCode,
        responseBody: response.body,
      );
    } on TimeoutException {
      debugPrint(
        '[SaleNotificationService] Tiempo de espera agotado llamando a Edge Function.',
      );
      return const SaleNotificationResult(
        enviada: false,
        motivo: 'timeout',
      );
    } catch (e) {
      debugPrint(
        '[SaleNotificationService] Error de red llamando a Edge Function: $e',
      );
      return SaleNotificationResult(
        enviada: false,
        motivo: 'error_red: $e',
      );
    } finally {
      if (debeCerrar) {
        client.close();
      }
    }
  }

  /// Interpreta la respuesta HTTP y JSON de la Edge Function.
  static SaleNotificationResult parsearRespuesta({
    required int statusCode,
    required String responseBody,
  }) {
    Map<String, dynamic> data = const {};
    if (responseBody.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(responseBody);
        if (decoded is Map<String, dynamic>) {
          data = decoded;
        }
      } catch (_) {}
    }

    final ok = statusCode >= 200 && statusCode < 300;
    final duplicada = data['duplicate'] == true || statusCode == 409;
    final sinUid = data['reason'] == 'client_without_uid';
    final enviada = ok && data['sent'] == true;
    final notificationId = data['notificationId']?.toString();
    final motivo = (data['reason'] ?? data['error'] ?? data['message'] ?? (ok ? 'ok' : 'http_$statusCode'))
        .toString();

    if (!ok) {
      debugPrint(
        '[SaleNotificationService] Edge Function respondió $statusCode: $responseBody',
      );
    } else {
      debugPrint(
        '[SaleNotificationService] Resultado Edge Function: sent=$enviada, duplicate=$duplicada, id=$notificationId',
      );
    }

    return SaleNotificationResult(
      enviada: enviada,
      duplicada: duplicada,
      sinUidCliente: sinUid,
      motivo: motivo,
      statusCode: statusCode,
      notificationId: notificationId,
    );
  }
}
