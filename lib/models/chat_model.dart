import 'package:cloud_firestore/cloud_firestore.dart';

/// Roles posibles de un emisor dentro del chat interno de Vendix.
class ChatRol {
  ChatRol._();

  static const String cliente = 'cliente';
  static const String admin = 'admin';
  static const String secretario = 'secretario';

  static String etiqueta(String rol) {
    switch (rol) {
      case admin:
        return 'Emprendedor';
      case secretario:
        return 'Secretario';
      case cliente:
      default:
        return 'Clienta';
    }
  }
}

/// Representa una conversación compartida entre una clienta y un emprendimiento.
/// Todos los participantes autorizados (clienta, emprendedor y secretarios activos)
/// comparten exactamente el mismo documento en `chats/{chatId}`.
class ChatConversacion {
  final String id;
  final String clienteUid;
  final String clienteDocId;
  final String clienteNombre;
  final String clienteFotoUrl;
  final String emprendimientoId;
  final String adminId;
  final String administradorUid;
  final String nombreEmprendimiento;
  final List<String> participantes;
  final String ultimoMensaje;
  final String ultimoEmisorId;
  final String ultimoEmisorNombre;
  final String ultimoEmisorRol;
  final DateTime? ultimaActualizacion;
  final DateTime? creadoEn;
  final Map<String, int> noLeidosPor;

  const ChatConversacion({
    required this.id,
    required this.clienteUid,
    required this.clienteDocId,
    required this.clienteNombre,
    required this.clienteFotoUrl,
    required this.emprendimientoId,
    required this.adminId,
    required this.administradorUid,
    required this.nombreEmprendimiento,
    required this.participantes,
    required this.ultimoMensaje,
    required this.ultimoEmisorId,
    required this.ultimoEmisorNombre,
    required this.ultimoEmisorRol,
    required this.ultimaActualizacion,
    required this.creadoEn,
    required this.noLeidosPor,
  });

  int noLeidosPara(String uid) => noLeidosPor[uid] ?? 0;

  factory ChatConversacion.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const <String, dynamic>{};
    return ChatConversacion.fromMap(doc.id, data);
  }

  factory ChatConversacion.fromMap(String id, Map<String, dynamic> data) {
    final rawParticipantes = data['participantes'];
    final participantes = rawParticipantes is List
        ? rawParticipantes
            .map((e) => e?.toString().trim() ?? '')
            .where((e) => e.isNotEmpty)
            .toList()
        : <String>[];

    final rawNoLeidos = data['noLeidosPor'];
    final noLeidos = <String, int>{};
    if (rawNoLeidos is Map) {
      rawNoLeidos.forEach((key, value) {
        final k = key.toString().trim();
        if (k.isNotEmpty) {
          if (value is num) {
            noLeidos[k] = value.toInt();
          } else {
            noLeidos[k] = int.tryParse(value?.toString() ?? '') ?? 0;
          }
        }
      });
    }

    DateTime? parseFecha(dynamic value) {
      if (value is Timestamp) return value.toDate();
      if (value is DateTime) return value;
      return null;
    }

    final adminId = (data['adminId'] ?? data['emprendimientoId'] ?? '')
        .toString()
        .trim();

    return ChatConversacion(
      id: id,
      clienteUid: (data['clienteUid'] ?? '').toString().trim(),
      clienteDocId: (data['clienteDocId'] ?? '').toString().trim(),
      clienteNombre: (data['clienteNombre'] ?? 'Clienta').toString().trim(),
      clienteFotoUrl: (data['clienteFotoUrl'] ?? '').toString().trim(),
      emprendimientoId:
          (data['emprendimientoId'] ?? adminId).toString().trim(),
      adminId: adminId,
      administradorUid: (data['administradorUid'] ?? '').toString().trim(),
      nombreEmprendimiento:
          (data['nombreEmprendimiento'] ?? 'Emprendimiento').toString().trim(),
      participantes: participantes,
      ultimoMensaje: (data['ultimoMensaje'] ?? '').toString(),
      ultimoEmisorId: (data['ultimoEmisorId'] ?? '').toString().trim(),
      ultimoEmisorNombre: (data['ultimoEmisorNombre'] ?? '').toString().trim(),
      ultimoEmisorRol: (data['ultimoEmisorRol'] ?? '').toString().trim(),
      ultimaActualizacion: parseFecha(data['ultimaActualizacion']),
      creadoEn: parseFecha(data['creadoEn']),
      noLeidosPor: noLeidos,
    );
  }
}

/// Representa un mensaje individual dentro de `chats/{chatId}/mensajes/{mensajeId}`.
class ChatMensaje {
  final String id;
  final String emisorId;
  final String emisorNombre;
  final String emisorRol;
  final String contenido;
  final String tipo;
  final DateTime? fecha;
  final List<String> leidoPor;

  const ChatMensaje({
    required this.id,
    required this.emisorId,
    required this.emisorNombre,
    required this.emisorRol,
    required this.contenido,
    this.tipo = 'texto',
    required this.fecha,
    required this.leidoPor,
  });

  bool esMio(String uidActual) =>
      uidActual.isNotEmpty && emisorId == uidActual;

  bool leidoPorAlguienMas(String uidEmisor) {
    return leidoPor.any((uid) => uid.isNotEmpty && uid != uidEmisor);
  }

  factory ChatMensaje.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const <String, dynamic>{};
    return ChatMensaje.fromMap(doc.id, data);
  }

  factory ChatMensaje.fromMap(String id, Map<String, dynamic> data) {
    final rawLeidoPor = data['leidoPor'];
    final leidoPor = rawLeidoPor is List
        ? rawLeidoPor
            .map((e) => e?.toString().trim() ?? '')
            .where((e) => e.isNotEmpty)
            .toList()
        : <String>[];

    DateTime? fecha;
    final rawFecha = data['fecha'];
    if (rawFecha is Timestamp) {
      fecha = rawFecha.toDate();
    } else if (rawFecha is DateTime) {
      fecha = rawFecha;
    }

    return ChatMensaje(
      id: id,
      emisorId: (data['emisorId'] ?? '').toString().trim(),
      emisorNombre: (data['emisorNombre'] ?? '').toString().trim(),
      emisorRol: (data['emisorRol'] ?? ChatRol.cliente).toString().trim(),
      contenido: (data['contenido'] ?? '').toString(),
      tipo: (data['tipo'] ?? 'texto').toString().trim(),
      fecha: fecha,
      leidoPor: leidoPor,
    );
  }
}

/// Contexto resuelto para que la clienta abra su chat con su emprendimiento vinculado.
class ContextoChatCliente {
  final String chatId;
  final String clienteUid;
  final String clienteDocId;
  final String clienteNombre;
  final String clienteFotoUrl;
  final String adminId;
  final String administradorUid;
  final String nombreEmprendimiento;
  final List<String> equipoUids;

  const ContextoChatCliente({
    required this.chatId,
    required this.clienteUid,
    required this.clienteDocId,
    required this.clienteNombre,
    required this.clienteFotoUrl,
    required this.adminId,
    required this.administradorUid,
    required this.nombreEmprendimiento,
    required this.equipoUids,
  });

  bool get tieneEmprendimiento =>
      adminId.isNotEmpty && clienteUid.isNotEmpty && chatId.isNotEmpty;
}
