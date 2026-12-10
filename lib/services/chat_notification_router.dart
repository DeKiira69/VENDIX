import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:onesignal_flutter/onesignal_flutter.dart';

import '../models/chat_model.dart';
import '../screens/chat/store_chat_detail_screen.dart';
import '../screens/client/widgets/client_chatbot_sheet.dart';
import 'chat_service.dart';
import 'onesignal_service.dart';

/// Enrutador global para abrir la conversación correspondiente cuando el usuario
/// presiona una notificación push de tipo `chat_mensaje`.
class ChatNotificationRouter {
  ChatNotificationRouter._();

  static final GlobalKey<NavigatorState> navigatorKey =
      GlobalKey<NavigatorState>();

  static StreamSubscription<OSNotificationClickEvent>? _clickSubscription;
  static bool _iniciado = false;

  /// Inicia la escucha de pulsaciones de notificaciones push.
  static void iniciar() {
    if (_iniciado) return;
    _iniciado = true;

    _clickSubscription = OneSignalService.notificacionesPulsadasStream.listen(
      (event) {
        final data = event.notification.additionalData;
        if (data != null) {
          unawaited(manejarPayloadNotificacion(data));
        }
      },
    );

    // Procesar si la app se lanzó desde una notificación ya pulsada
    final pendiente = OneSignalService.consumirUltimaNotificacionPulsada();
    if (pendiente?.notification.additionalData != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        unawaited(
          manejarPayloadNotificacion(pendiente!.notification.additionalData!),
        );
      });
    }
  }

  /// Abre la conversación indicada en el payload de una notificación push.
  static Future<void> manejarPayloadNotificacion(
    Map<String, dynamic> data,
  ) async {
    final tipo =
        (data['tipo'] ?? data['tipoEvento'] ?? '').toString().trim();
    if (tipo != 'chat_mensaje') return;

    final chatId = (data['chatId'] ?? '').toString().trim();
    if (chatId.isEmpty) return;

    final uidActual = FirebaseAuth.instance.currentUser?.uid.trim() ?? '';
    if (uidActual.isEmpty) return;

    final navState = navigatorKey.currentState;
    final ctx = navigatorKey.currentContext;
    if (navState == null || ctx == null) return;

    final chat = await ChatService.obtenerConversacionPorId(chatId);
    if (chat == null) return;

    // Si es la clienta, abrir el panel del Asistente directamente en la pestaña Chat
    if (chat.clienteUid == uidActual) {
      if (!ctx.mounted) return;
      await ClientChatbotSheet.show(ctx, initialTab: 1);
      return;
    }

    // Si es el emprendedor o un secretario autorizado, abrir la pantalla de conversación compartida
    final esAdmin = chat.administradorUid == uidActual;
    final rol = esAdmin ? ChatRol.admin : ChatRol.secretario;
    final nombreEmisor = await ChatService.resolverNombreEmisorActual(rol: rol);

    navState.push(
      MaterialPageRoute(
        builder: (_) => StoreChatDetailScreen(
          chatId: chat.id,
          adminId: chat.adminId,
          clienteUid: chat.clienteUid,
          clienteDocId: chat.clienteDocId,
          clienteNombre: chat.clienteNombre,
          clienteFotoUrl: chat.clienteFotoUrl,
          nombreEmprendimiento: chat.nombreEmprendimiento,
          rolUsuario: rol,
          nombreUsuario: nombreEmisor,
        ),
      ),
    );
  }

  static Future<void> detener() async {
    await _clickSubscription?.cancel();
    _clickSubscription = null;
    _iniciado = false;
  }
}
