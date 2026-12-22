import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../models/chat_model.dart';
import 'client_service.dart';
import 'push_notification_service.dart';

/// Servicio centralizado para el chat interno en tiempo real de Vendix.
///
/// Regla de arquitectura:
/// - Existe exactamente UNA conversación compartida por cada par `(adminId, clienteUid)`
///   con identificador determinístico `chatId = "${adminId}_${clienteUid}"`.
/// - La clienta, el emprendedor (admin) y todos los secretarios autorizados del mismo
///   emprendimiento leen y escriben sobre la misma conversación y subcolección `mensajes`.
class ChatService {
  ChatService._();

  static final FirebaseFirestore _db = FirebaseFirestore.instance;
  static const String _coleccionChats = 'chats';
  static const String _subcoleccionMensajes = 'mensajes';

  static String get _uidActual =>
      FirebaseAuth.instance.currentUser?.uid.trim() ?? '';

  /// Genera un identificador determinístico y seguro para la conversación compartida.
  static String generarChatId({
    required String adminId,
    required String clienteUid,
  }) {
    final a = adminId.trim().replaceAll('/', '_');
    final c = clienteUid.trim().replaceAll('/', '_');
    if (a.isEmpty || c.isEmpty) return '';
    return '${a}_$c';
  }

  /// Determina si un documento de `secretarios` representa a un secretario activo y autorizado.
  static bool esSecretarioAutorizado(Map<String, dynamic> data) {
    final estSol = data['estado_solicitud']?.toString().trim().toLowerCase() ?? '';
    if (estSol == 'finalizado' ||
        estSol == 'renunciado' ||
        estSol == 'rechazado') {
      return false;
    }
    final estStr = data['estado']?.toString().trim().toLowerCase() ?? '';
    return data['aprobado'] == true &&
        (data['estado'] == true || estStr == 'activo' || estStr == 'aprobado');
  }

  /// Resuelve el UID del administrador y los UIDs de todos los secretarios autorizados
  /// pertenecientes al emprendimiento `adminId`.
  static Future<({
    String canonicalAdminId,
    String administradorUid,
    String nombreEmprendimiento,
    List<String> secretariosUids,
  })> resolverEquipoEmprendimiento(String adminId) async {
    String canonicalAdminId = adminId.trim();
    String administradorUid = '';
    String nombreEmprendimiento = '';
    final secretariosUids = <String>{};

    if (canonicalAdminId.isEmpty) {
      return (
        canonicalAdminId: '',
        administradorUid: '',
        nombreEmprendimiento: '',
        secretariosUids: const <String>[],
      );
    }

    try {
      // 1. Buscar datos en emprendedores/{adminId}
      final docAdmin =
          await _db.collection('emprendedores').doc(canonicalAdminId).get();
      if (docAdmin.exists) {
        final d = docAdmin.data() ?? const <String, dynamic>{};
        administradorUid =
            (d['uid'] ?? d['firebaseUid'] ?? '').toString().trim();
        nombreEmprendimiento =
            (d['nombreEmprendimiento'] ?? d['negocio'] ?? d['nombre'] ?? '')
                .toString()
                .trim();
      } else {
        // Fallback: adminId podría ser el UID de Firebase Auth del admin
        final snapPorUid = await _db
            .collection('emprendedores')
            .where('uid', isEqualTo: canonicalAdminId)
            .limit(1)
            .get();
        if (snapPorUid.docs.isNotEmpty) {
          final doc = snapPorUid.docs.first;
          final d = doc.data();
          canonicalAdminId = doc.id;
          administradorUid =
              (d['uid'] ?? d['firebaseUid'] ?? adminId).toString().trim();
          nombreEmprendimiento =
              (d['nombreEmprendimiento'] ?? d['negocio'] ?? d['nombre'] ?? '')
                  .toString()
                  .trim();
        }
      }

      // 2. Buscar todos los secretarios autorizados para este emprendimiento
      final idsBusqueda = <String>{
        canonicalAdminId,
        adminId.trim(),
        if (administradorUid.isNotEmpty) administradorUid,
      }.where((e) => e.isNotEmpty).toList();

      for (final idTienda in idsBusqueda) {
        final secSnap = await _db
            .collection('secretarios')
            .where('adminId', isEqualTo: idTienda)
            .get();
        for (final doc in secSnap.docs) {
          final d = doc.data();
          if (!esSecretarioAutorizado(d)) continue;
          final uid =
              (d['uid'] ?? d['clienteId'] ?? d['firebaseUid'] ?? '')
                  .toString()
                  .trim();
          if (uid.isNotEmpty) {
            secretariosUids.add(uid);
          }
        }
      }
    } catch (e) {
      debugPrint('[ChatService] Error resolviendo equipo del emprendimiento: $e');
    }

    return (
      canonicalAdminId: canonicalAdminId,
      administradorUid: administradorUid,
      nombreEmprendimiento: nombreEmprendimiento.isNotEmpty
          ? nombreEmprendimiento
          : 'Emprendimiento',
      secretariosUids: secretariosUids.toList(),
    );
  }

  /// Resuelve el contexto completo del cliente autenticado y su emprendimiento vinculado.
  static Future<ContextoChatCliente?> resolverContextoChatCliente() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return null;
    final uid = user.uid.trim();
    if (uid.isEmpty) return null;

    try {
      String clienteDocId = '';
      String clienteNombre = '';
      String clienteFotoUrl = '';
      String adminId = '';
      String codigoLive = '';
      String activeStoreAdminId = '';
      String preferredDocId = '';

      // 1. Leer primero `usuarios/{uid}` para conocer la tienda activa seleccionada
      final docUsuario = await _db.collection('usuarios').doc(uid).get();
      if (docUsuario.exists) {
        final u = docUsuario.data() ?? const <String, dynamic>{};
        activeStoreAdminId = (u['adminId'] ?? '').toString().trim();
        preferredDocId = (u['clienteDocId'] ?? '').toString().trim();
        final nom = (u['nombre'] ?? '').toString().trim();
        final ape = (u['apellido'] ?? '').toString().trim();
        clienteNombre = [nom, ape].where((s) => s.isNotEmpty).join(' ').trim();
        clienteFotoUrl = (u['fotoUrl'] ?? '').toString().trim();
        codigoLive = (u['codigoLive'] ?? '').toString().trim();
      }

      // 2. Buscar ficha activa en `clientes` coincidente con la tienda activa
      final snapClientes = await _db
          .collection('clientes')
          .where('uid', isEqualTo: uid)
          .get();
      final activos = snapClientes.docs
          .where((d) => ClientService.clienteEstaActivo(d.data()))
          .toList();

      QueryDocumentSnapshot<Map<String, dynamic>>? seleccionado;
      if (activos.isNotEmpty) {
        if (activeStoreAdminId.isNotEmpty) {
          final deTienda = activos
              .where(
                (d) => ClientService.clientePerteneceATienda(
                  d.data(),
                  activeStoreAdminId,
                ),
              )
              .toList();
          if (deTienda.isNotEmpty) {
            if (preferredDocId.isNotEmpty) {
              for (final d in deTienda) {
                if (d.id == preferredDocId) {
                  seleccionado = d;
                  break;
                }
              }
            }
            seleccionado ??= deTienda.first;
          }
        }

        if (seleccionado == null && preferredDocId.isNotEmpty) {
          for (final d in activos) {
            if (d.id == preferredDocId) {
              seleccionado = d;
              break;
            }
          }
        }

        seleccionado ??= activos.first;
        final d = seleccionado.data();
        clienteDocId = seleccionado.id;
        final nomCliente = (d['nombre'] ?? '').toString().trim();
        if (nomCliente.isNotEmpty) clienteNombre = nomCliente;
        final fotoCliente = (d['fotoUrl'] ?? '').toString().trim();
        if (fotoCliente.isNotEmpty) clienteFotoUrl = fotoCliente;
        adminId = activeStoreAdminId.isNotEmpty
            ? activeStoreAdminId
            : (d['adminId'] ?? '').toString().trim();
        final codCli = (d['codigoLive'] ?? '').toString().trim();
        if (codCli.isNotEmpty) codigoLive = codCli;
      } else {
        adminId = activeStoreAdminId;
        if (clienteDocId.isEmpty) {
          clienteDocId = preferredDocId.isNotEmpty ? preferredDocId : uid;
        }
      }

      if (clienteNombre.isEmpty) {
        clienteNombre = user.displayName?.trim().isNotEmpty == true
            ? user.displayName!.trim()
            : (user.email?.split('@').first ?? 'Cliente');
      }
      if (clienteFotoUrl.isEmpty) {
        clienteFotoUrl = user.photoURL?.trim() ?? '';
      }
      if (clienteDocId.isEmpty) {
        clienteDocId = uid;
      }

      // 3. Si aún no hay adminId, intentar resolver por codigoLive
      if (adminId.isEmpty && codigoLive.isNotEmpty) {
        final snapSec = await _db
            .collection('secretarios')
            .where('codigoLive', isEqualTo: codigoLive)
            .limit(1)
            .get();
        if (snapSec.docs.isNotEmpty) {
          adminId = (snapSec.docs.first.data()['adminId'] ?? '').toString().trim();
        }
      }

      if (adminId.isEmpty) {
        return null;
      }

      final equipo = await resolverEquipoEmprendimiento(adminId);
      final canonicalAdminId = equipo.canonicalAdminId.isNotEmpty
          ? equipo.canonicalAdminId
          : adminId;
      final chatId = generarChatId(
        adminId: canonicalAdminId,
        clienteUid: uid,
      );

      final equipoUids = <String>{
        if (equipo.administradorUid.isNotEmpty) equipo.administradorUid,
        ...equipo.secretariosUids,
      }.toList();

      return ContextoChatCliente(
        chatId: chatId,
        clienteUid: uid,
        clienteDocId: clienteDocId,
        clienteNombre: clienteNombre,
        clienteFotoUrl: clienteFotoUrl,
        adminId: canonicalAdminId,
        administradorUid: equipo.administradorUid,
        nombreEmprendimiento: equipo.nombreEmprendimiento,
        equipoUids: equipoUids,
      );
    } catch (e) {
      debugPrint('[ChatService] Error resolviendo contexto de chat cliente: $e');
      return null;
    }
  }

  /// Crea o actualiza los metadatos de la conversación compartida sin sobrescribir mensajes.
  static Future<String> asegurarConversacion({
    required String adminId,
    required String clienteUid,
    String clienteDocId = '',
    String clienteNombre = '',
    String clienteFotoUrl = '',
    String? nombreEmprendimiento,
  }) async {
    final equipo = await resolverEquipoEmprendimiento(adminId);
    final canonicalAdminId =
        equipo.canonicalAdminId.isNotEmpty ? equipo.canonicalAdminId : adminId.trim();
    final chatId = generarChatId(
      adminId: canonicalAdminId,
      clienteUid: clienteUid,
    );
    if (chatId.isEmpty) {
      throw Exception('No se pudo determinar el identificador de conversación.');
    }

    final uidCaller = _uidActual;
    final participantes = <String>{
      clienteUid.trim(),
      if (equipo.administradorUid.isNotEmpty) equipo.administradorUid,
      ...equipo.secretariosUids,
      if (uidCaller.isNotEmpty) uidCaller,
    }.where((e) => e.isNotEmpty).toList();

    final ref = _db.collection(_coleccionChats).doc(chatId);
    final snap = await ref.get();

    final dataExistente = snap.data() ?? const <String, dynamic>{};
    final adminIdFinal = snap.exists &&
            (dataExistente['adminId']?.toString().trim().isNotEmpty ?? false)
        ? dataExistente['adminId'].toString().trim()
        : canonicalAdminId;
    final clienteUidFinal = snap.exists &&
            (dataExistente['clienteUid']?.toString().trim().isNotEmpty ?? false)
        ? dataExistente['clienteUid'].toString().trim()
        : clienteUid.trim();

    final payload = <String, dynamic>{
      'chatId': chatId,
      'clienteUid': clienteUidFinal,
      if (clienteDocId.trim().isNotEmpty) 'clienteDocId': clienteDocId.trim(),
      if (clienteNombre.trim().isNotEmpty) 'clienteNombre': clienteNombre.trim(),
      if (clienteFotoUrl.trim().isNotEmpty)
        'clienteFotoUrl': clienteFotoUrl.trim(),
      'emprendimientoId': adminIdFinal,
      'adminId': adminIdFinal,
      if (equipo.administradorUid.isNotEmpty)
        'administradorUid': equipo.administradorUid,
      'nombreEmprendimiento': (nombreEmprendimiento != null &&
              nombreEmprendimiento.trim().isNotEmpty)
          ? nombreEmprendimiento.trim()
          : equipo.nombreEmprendimiento,
      'participantes': participantes,
    };

    if (!snap.exists) {
      payload['ultimoMensaje'] = '';
      payload['ultimoEmisorId'] = '';
      payload['ultimoEmisorNombre'] = '';
      payload['ultimoEmisorRol'] = '';
      payload['creadoEn'] = FieldValue.serverTimestamp();
      payload['ultimaActualizacion'] = FieldValue.serverTimestamp();
      payload['noLeidosPor'] = {
        for (final p in participantes) p: 0,
      };
      await ref.set(payload);
    } else {
      await ref.set(payload, SetOptions(merge: true));
    }
    return chatId;
  }

  /// Envía un mensaje de texto en tiempo real a la conversación compartida.
  ///
  /// Actualiza:
  /// 1. Subcolección `chats/{chatId}/mensajes/{autoId}`
  /// 2. Documento padre `chats/{chatId}` (último mensaje, fecha, participantes y noLeidosPor)
  /// 3. Dispara notificación push no bloqueante hacia los destinatarios correspondientes.
  static Future<void> enviarMensaje({
    required String chatId,
    required String adminId,
    required String clienteUid,
    required String contenido,
    required String emisorRol,
    required String emisorNombre,
    String clienteDocId = '',
    String clienteNombre = '',
    String clienteFotoUrl = '',
    String? nombreEmprendimiento,
  }) async {
    final texto = contenido.trim();
    final emisorId = _uidActual;
    if (texto.isEmpty || emisorId.isEmpty || chatId.trim().isEmpty) return;

    final equipo = await resolverEquipoEmprendimiento(adminId);
    final canonicalAdminId =
        equipo.canonicalAdminId.isNotEmpty ? equipo.canonicalAdminId : adminId.trim();
    final nombreTienda = (nombreEmprendimiento != null &&
            nombreEmprendimiento.trim().isNotEmpty)
        ? nombreEmprendimiento.trim()
        : equipo.nombreEmprendimiento;

    final participantes = <String>{
      clienteUid.trim(),
      if (equipo.administradorUid.isNotEmpty) equipo.administradorUid,
      ...equipo.secretariosUids,
      emisorId,
    }.where((e) => e.isNotEmpty).toList();

    final chatRef = _db.collection(_coleccionChats).doc(chatId.trim());
    final msgRef = chatRef.collection(_subcoleccionMensajes).doc();

    // Determinar quiénes incrementan su contador de no leídos y quiénes reciben push
    final destinatariosPush = <String>{};
    final actualizacionesNoLeidos = <String, dynamic>{
      'noLeidosPor.$emisorId': 0,
    };

    if (emisorRol == ChatRol.cliente) {
      // Mensaje de la clienta -> notificar e incrementar no leídos al emprendedor y secretarios activos
      for (final uidDestino in {
        if (equipo.administradorUid.isNotEmpty) equipo.administradorUid,
        ...equipo.secretariosUids,
      }) {
        if (uidDestino != emisorId) {
          actualizacionesNoLeidos['noLeidosPor.$uidDestino'] =
              FieldValue.increment(1);
          destinatariosPush.add(uidDestino);
        }
      }
    } else {
      // Respuesta de emprendedor o secretario -> notificar e incrementar no leídos a la clienta
      final cliUid = clienteUid.trim();
      if (cliUid.isNotEmpty && cliUid != emisorId) {
        actualizacionesNoLeidos['noLeidosPor.$cliUid'] =
            FieldValue.increment(1);
        destinatariosPush.add(cliUid);
      }
    }

    // 1. Verificar si el documento padre de la conversación ya existe
    bool chatExiste = false;
    try {
      final chatSnap = await chatRef.get();
      chatExiste = chatSnap.exists;
    } on FirebaseException catch (e) {
      if (e.code != 'not-found') {
        rethrow;
      }
      chatExiste = false;
    }

    final emisorNombreFinal = emisorNombre.trim().isNotEmpty
        ? emisorNombre.trim()
        : ChatRol.etiqueta(emisorRol);

    final metadatosBase = <String, dynamic>{
      'chatId': chatId.trim(),
      'clienteUid': clienteUid.trim(),
      if (clienteDocId.trim().isNotEmpty) 'clienteDocId': clienteDocId.trim(),
      if (clienteNombre.trim().isNotEmpty) 'clienteNombre': clienteNombre.trim(),
      if (clienteFotoUrl.trim().isNotEmpty)
        'clienteFotoUrl': clienteFotoUrl.trim(),
      'emprendimientoId': canonicalAdminId,
      'adminId': canonicalAdminId,
      if (equipo.administradorUid.isNotEmpty)
        'administradorUid': equipo.administradorUid,
      'nombreEmprendimiento': nombreTienda,
      'participantes': participantes,
      'ultimoMensaje': texto,
      'ultimoEmisorId': emisorId,
      'ultimoEmisorNombre': emisorNombreFinal,
      'ultimoEmisorRol': emisorRol,
      'ultimaActualizacion': FieldValue.serverTimestamp(),
    };

    final payloadMensaje = <String, dynamic>{
      'emisorId': emisorId,
      'emisorNombre': emisorNombreFinal,
      'emisorRol': emisorRol,
      'contenido': texto,
      'tipo': 'texto',
      'fecha': FieldValue.serverTimestamp(),
      'leidoPor': [emisorId],
    };

    if (!chatExiste) {
      // Crear PRIMERO el documento padre `chats/{chatId}` para que las reglas de
      // seguridad de Firestore encuentren el chat al validar `chats/{chatId}/mensajes`.
      metadatosBase['creadoEn'] = FieldValue.serverTimestamp();
      final noLeidosInicial = <String, int>{
        for (final p in participantes) p: 0,
      };
      for (final d in destinatariosPush) {
        noLeidosInicial[d] = 1;
      }
      metadatosBase['noLeidosPor'] = noLeidosInicial;
      await chatRef.set(metadatosBase, SetOptions(merge: true));
      await msgRef.set(payloadMensaje);
    } else {
      final batch = _db.batch();
      batch.set(msgRef, payloadMensaje);
      // Combinar metadatos y contadores en un único update sobre chatRef
      // (evita doble escritura set+update sobre el mismo documento en el batch)
      batch.update(chatRef, {
        ...metadatosBase,
        ...actualizacionesNoLeidos,
      });
      await batch.commit();
    }

    // 3. Notificación push no bloqueante (nunca notifica al emisor actual)
    if (destinatariosPush.isNotEmpty) {
      final tituloPush = emisorRol == ChatRol.cliente
          ? 'Nuevo mensaje de ${emisorNombre.trim().isNotEmpty ? emisorNombre.trim() : "un cliente"}'
          : 'Nuevo mensaje de $nombreTienda';
      final cuerpoPush =
          texto.length > 140 ? '${texto.substring(0, 137)}...' : texto;

      unawaited(
        PushNotificationService.notificarMensajeChat(
          destinatarioUids: destinatariosPush.toList(),
          chatId: chatId.trim(),
          adminId: canonicalAdminId,
          clienteUid: clienteUid.trim(),
          emisorNombre: emisorNombre.trim().isNotEmpty
              ? emisorNombre.trim()
              : ChatRol.etiqueta(emisorRol),
          emisorRol: emisorRol,
          titulo: tituloPush,
          mensaje: cuerpoPush,
        ),
      );
    }
  }

  /// Marca la conversación como leída para el usuario autenticado actual.
  static Future<void> marcarComoLeido(String chatId) async {
    final uid = _uidActual;
    if (uid.isEmpty || chatId.trim().isEmpty) return;

    try {
      final chatRef = _db.collection(_coleccionChats).doc(chatId.trim());
      final chatSnap = await chatRef.get();
      if (!chatSnap.exists) return;

      final data = chatSnap.data() ?? const <String, dynamic>{};
      final noLeidos = data['noLeidosPor'];
      final actualNoLeidos =
          (noLeidos is Map && noLeidos[uid] is num)
              ? (noLeidos[uid] as num).toInt()
              : 0;

      if (actualNoLeidos > 0) {
        await chatRef.update({'noLeidosPor.$uid': 0});
      }

      // Marcar los últimos 25 mensajes de otros emisores como leídos por este UID
      final ultimosSnap = await chatRef
          .collection(_subcoleccionMensajes)
          .orderBy('fecha', descending: true)
          .limit(25)
          .get();

      final batch = _db.batch();
      int cambios = 0;
      for (final doc in ultimosSnap.docs) {
        final d = doc.data();
        final emisor = (d['emisorId'] ?? '').toString().trim();
        if (emisor == uid) continue;
        final leidoPor = d['leidoPor'] is List
            ? (d['leidoPor'] as List).map((e) => e.toString()).toSet()
            : <String>{};
        if (!leidoPor.contains(uid)) {
          batch.update(doc.reference, {
            'leidoPor': FieldValue.arrayUnion([uid]),
          });
          cambios++;
        }
      }
      if (cambios > 0) {
        await batch.commit();
      }
    } catch (e) {
      debugPrint('[ChatService] Error marcando chat como leído: $e');
    }
  }

  /// Stream en tiempo real de los mensajes de una conversación (orden cronológico).
  static Stream<List<ChatMensaje>> streamMensajes(String chatId) {
    if (chatId.trim().isEmpty) {
      return Stream.value(const <ChatMensaje>[]);
    }
    return _db
        .collection(_coleccionChats)
        .doc(chatId.trim())
        .collection(_subcoleccionMensajes)
        .orderBy('fecha', descending: false)
        .snapshots()
        .map(
          (snap) => snap.docs
              .map((doc) => ChatMensaje.fromFirestore(doc))
              .toList(),
        );
  }

  /// Stream en tiempo real del documento de una conversación puntual.
  static Stream<ChatConversacion?> streamConversacion(String chatId) {
    if (chatId.trim().isEmpty) {
      return Stream.value(null);
    }
    return _db
        .collection(_coleccionChats)
        .doc(chatId.trim())
        .snapshots()
        .map((doc) => doc.exists ? ChatConversacion.fromFirestore(doc) : null);
  }

  /// Obtiene una conversación puntual por ID (usado al abrir desde notificaciones push).
  static Future<ChatConversacion?> obtenerConversacionPorId(
    String chatId,
  ) async {
    if (chatId.trim().isEmpty) return null;
    try {
      final doc = await _db.collection(_coleccionChats).doc(chatId.trim()).get();
      if (!doc.exists) return null;
      return ChatConversacion.fromFirestore(doc);
    } catch (_) {
      return null;
    }
  }

  /// Stream en tiempo real de todas las conversaciones de un emprendimiento
  /// (para el emprendedor y todos los secretarios autorizados del mismo negocio).
  ///
  /// Consulta por `participantes arrayContains uidActual` para cumplir de forma
  /// garantizada las reglas de seguridad de Firestore (sin índices compuestos)
  /// y filtra por el emprendimiento activo.
  static Stream<List<ChatConversacion>> streamConversacionesEmprendimiento(
    String adminId,
  ) {
    final limpio = adminId.trim();
    final uid = _uidActual;
    if (limpio.isEmpty || uid.isEmpty) {
      return Stream.value(const <ChatConversacion>[]);
    }

    final idsTienda = <String>{
      limpio,
      ...ClientService.activeStoreIds,
    }.where((e) => e.isNotEmpty).toSet();

    return _db
        .collection(_coleccionChats)
        .where('participantes', arrayContains: uid)
        .snapshots()
        .map((snap) {
          final lista = snap.docs
              .map((doc) => ChatConversacion.fromFirestore(doc))
              .where((chat) =>
                  chat.adminId == limpio ||
                  idsTienda.contains(chat.adminId) ||
                  idsTienda.contains(chat.emprendimientoId))
              .toList();
          lista.sort((a, b) {
            final fa = a.ultimaActualizacion ?? a.creadoEn ?? DateTime(2000);
            final fb = b.ultimaActualizacion ?? b.creadoEn ?? DateTime(2000);
            return fb.compareTo(fa);
          });
          return lista;
        });
  }

  /// Stream con el total de mensajes no leídos para el usuario actual en un emprendimiento.
  static Stream<int> streamTotalNoLeidosEmprendimiento(String adminId) {
    final uid = _uidActual;
    if (uid.isEmpty || adminId.trim().isEmpty) {
      return Stream.value(0);
    }
    return streamConversacionesEmprendimiento(adminId).map((chats) {
      int total = 0;
      for (final c in chats) {
        total += c.noLeidosPara(uid);
      }
      return total;
    });
  }

  /// Stream con la cantidad de mensajes no leídos de una clienta en su conversación activa.
  static Stream<int> streamNoLeidosCliente(String chatId) {
    final uid = _uidActual;
    if (uid.isEmpty || chatId.trim().isEmpty) {
      return Stream.value(0);
    }
    return streamConversacion(chatId).map((chat) {
      if (chat == null) return 0;
      return chat.noLeidosPara(uid);
    });
  }

  /// Resuelve el nombre visible del usuario actual (emprendedor o secretario) para firmar mensajes.
  static Future<String> resolverNombreEmisorActual({
    required String rol,
    String fallback = '',
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      return fallback.isNotEmpty ? fallback : ChatRol.etiqueta(rol);
    }
    try {
      final uDoc = await _db.collection('usuarios').doc(user.uid).get();
      if (uDoc.exists) {
        final d = uDoc.data() ?? const <String, dynamic>{};
        final nom = (d['nombre'] ?? '').toString().trim();
        final ape = (d['apellido'] ?? '').toString().trim();
        final comp = [nom, ape].where((s) => s.isNotEmpty).join(' ').trim();
        if (comp.isNotEmpty) return comp;
      }
    } catch (_) {}

    if (fallback.trim().isNotEmpty) return fallback.trim();
    if (user.displayName?.trim().isNotEmpty == true) {
      return user.displayName!.trim();
    }
    return ChatRol.etiqueta(rol);
  }

  /// Formatea la hora de un mensaje (HH:mm) o "Ahora" si aún está pendiente del serverTimestamp.
  static String formatearHora(DateTime? fecha) {
    if (fecha == null) return 'Enviando...';
    final h = fecha.hour.toString().padLeft(2, '0');
    final m = fecha.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  /// Formatea la fecha/hora para la lista de conversaciones.
  static String formatearFechaLista(DateTime? fecha) {
    if (fecha == null) return '';
    final ahora = DateTime.now();
    final hoy = DateTime(ahora.year, ahora.month, ahora.day);
    final diaMsg = DateTime(fecha.year, fecha.month, fecha.day);
    final diff = hoy.difference(diaMsg).inDays;

    if (diff == 0) {
      return formatearHora(fecha);
    }
    if (diff == 1) {
      return 'Ayer';
    }
    final d = fecha.day.toString().padLeft(2, '0');
    final m = fecha.month.toString().padLeft(2, '0');
    return '$d/$m';
  }

  /// Formatea un separador de día dentro del historial del chat.
  static String formatearEtiquetaDia(DateTime fecha) {
    final ahora = DateTime.now();
    final hoy = DateTime(ahora.year, ahora.month, ahora.day);
    final diaMsg = DateTime(fecha.year, fecha.month, fecha.day);
    final diff = hoy.difference(diaMsg).inDays;

    if (diff == 0) return 'Hoy';
    if (diff == 1) return 'Ayer';
    final d = fecha.day.toString().padLeft(2, '0');
    final m = fecha.month.toString().padLeft(2, '0');
    return '$d/$m/${fecha.year}';
  }
}
