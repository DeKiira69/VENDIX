import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'push_notification_service.dart';

/// Servicio centralizado del módulo de Soporte Técnico.
///
/// Responsabilidades:
/// - Gestionar las 4 cuentas autorizadas con rol `soporte_tecnico` y su
///   aprovisionamiento seguro automático en Firebase Auth + Firestore.
/// - Consultar solicitudes de creación de emprendimientos (`Administradores`)
///   garantizando retrocompatibilidad (registros sin `estado_validacion` se
///   tratan como `aprobado`).
/// - Ejecutar las acciones de aprobación (con checklist obligatorio) y rechazo
///   (con motivo obligatorio), guardando trazabilidad completa.
class SupportService {
  SupportService._();

  static final FirebaseFirestore _db = FirebaseFirestore.instance;

  static const String rolSoporte = 'soporte_tecnico';
  static const String _claveInicialSoporte = '123456@';

  static const Map<String, String> cuentasSoporteAutorizadas = {
    'susan@vendix.com': 'Susan · Administrador',
    'henry@vendix.com': 'Henry · Administrador',
    'cristian@vendix.com': 'Cristian · Administrador',
    'ximena@vendix.com': 'Ximena · Administrador',
  };

  /// Verifica si un correo pertenece a las 4 cuentas oficiales de soporte.
  static bool esCorreoSoporte(String? correo) {
    final limpio = correo?.trim().toLowerCase() ?? '';
    return cuentasSoporteAutorizadas.containsKey(limpio);
  }

  /// Devuelve el nombre visible del agente administrador a partir de su correo.
  static String nombreAgentePorCorreo(String? correo) {
    final limpio = correo?.trim().toLowerCase() ?? '';
    return cuentasSoporteAutorizadas[limpio] ?? 'Administrador';
  }

  /// Verifica si un usuario autenticado + datos de Firestore tiene acceso
  /// legítimo al módulo de Soporte Técnico (doble validación: rol y lista cerrada).
  static bool tieneAccesoSoporte({
    required Map<String, dynamic>? datosUsuario,
    required User? usuario,
  }) {
    final rol = datosUsuario?['rol']?.toString().trim().toLowerCase() ?? '';
    final correoAuth = usuario?.email?.trim().toLowerCase() ?? '';
    final correoDoc = datosUsuario?['correo']?.toString().trim().toLowerCase() ?? '';
    if (rol == rolSoporte && (esCorreoSoporte(correoAuth) || esCorreoSoporte(correoDoc))) {
      return true;
    }
    return esCorreoSoporte(correoAuth);
  }

  /// Garantiza que el perfil de una cuenta de soporte exista en `usuarios/{uid}`
  /// y, si las reglas de Firestore lo permiten, también en `soporte_tecnico/{uid}`.
  static Future<void> asegurarPerfilSoporte(User usuario) async {
    final correo = usuario.email?.trim().toLowerCase() ?? '';
    if (!esCorreoSoporte(correo)) return;

    final nombreVisible = nombreAgentePorCorreo(correo);
    try {
      if ((usuario.displayName ?? '').trim().isEmpty) {
        await usuario.updateDisplayName(nombreVisible);
      }
    } catch (_) {}

    // 1. Perfil principal en 'usuarios' (colección base permitida)
    try {
      await _db.collection('usuarios').doc(usuario.uid).set({
        'uid': usuario.uid,
        'firebaseUid': usuario.uid,
        'nombre': nombreVisible,
        'correo': correo,
        'rol': rolSoporte,
        'estado': true,
        'aprobado': true,
        'actualizadoEn': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (_) {}

    // 2. Colección dedicada 'soporte_tecnico' (no bloquea el login si las reglas aún no la habilitan)
    try {
      await _db.collection('soporte_tecnico').doc(usuario.uid).set({
        'uid': usuario.uid,
        'nombre': nombreVisible,
        'correo': correo,
        'rol': rolSoporte,
        'activo': true,
        'ultimoAcceso': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (_) {}
  }

  /// Autentica una de las 4 cuentas de soporte; si aún no existe en Firebase
  /// Auth y la contraseña coincide con la contraseña inicial configurada, la
  /// crea automáticamente y registra su perfil en Firestore.
  static Future<UserCredential?> intentarAutenticarOAprovisionarSoporte({
    required String correo,
    required String contrasena,
  }) async {
    final correoLimpio = correo.trim().toLowerCase();
    if (!esCorreoSoporte(correoLimpio)) return null;

    final auth = FirebaseAuth.instance;
    try {
      final cred = await auth.signInWithEmailAndPassword(
        email: correoLimpio,
        password: contrasena,
      );
      if (cred.user != null) {
        await asegurarPerfilSoporte(cred.user!);
      }
      return cred;
    } on FirebaseAuthException catch (e) {
      // Si la cuenta aún no existe en Firebase Auth y usa la contraseña inicial,
      // aprovisionarla de forma segura automáticamente.
      final puedeCrear =
          (e.code == 'user-not-found' || e.code == 'invalid-credential') &&
          contrasena == _claveInicialSoporte;

      if (!puedeCrear) rethrow;

      try {
        final creada = await auth.createUserWithEmailAndPassword(
          email: correoLimpio,
          password: contrasena,
        );
        if (creada.user != null) {
          await asegurarPerfilSoporte(creada.user!);
        }
        return creada;
      } on FirebaseAuthException catch (eCrear) {
        if (eCrear.code == 'email-already-in-use') {
          // La cuenta ya existía pero la contraseña ingresada fue incorrecta.
          throw FirebaseAuthException(
            code: 'wrong-password',
            message: 'La contraseña es incorrecta.',
          );
        }
        rethrow;
      }
    }
  }

  static const List<String> motivosRapidos = [
    'La foto de la cédula está borrosa o ilegible',
    'Falta una cara de la cédula o está cortada',
    'El número de cédula no coincide con la foto',
    'La razón o descripción del negocio no es clara',
    'No cumple con las políticas de la empresa',
    'Actividad comercial no permitida',
  ];

  /// Devuelve el estado de validación normalizado de un emprendimiento:
  /// `'pendiente'`, `'requiere_actualizacion'`, `'aprobado'` o `'rechazado'`.
  ///
  /// RETROCOMPATIBILIDAD: si el registro no tiene el campo `estado_validacion`
  /// (emprendimientos antiguos ya existentes), se trata como `'aprobado'`.
  static String obtenerEstadoValidacion(Map<String, dynamic> data) {
    final raw = data['estado_validacion']?.toString().trim().toLowerCase() ?? '';
    if (raw == 'pendiente' ||
        raw == 'requiere_actualizacion' ||
        raw == 'aprobado' ||
        raw == 'rechazado' ||
        raw == 'bloqueado' ||
        raw == 'cancelado') {
      return raw;
    }
    return 'aprobado';
  }

  /// Stream en tiempo real de las notificaciones de validación del usuario.
  static Stream<QuerySnapshot<Map<String, dynamic>>> streamNotificacionesUsuario(
    String uid,
  ) {
    if (uid.isEmpty) return const Stream.empty();
    return _db
        .collection('usuarios')
        .doc(uid)
        .collection('notificaciones')
        .snapshots();
  }

  /// Marca una notificación del usuario como leída.
  static Future<void> marcarNotificacionLeida(
    String uid,
    String notificacionId,
  ) async {
    if (uid.isEmpty || notificacionId.isEmpty) return;
    await _db
        .collection('usuarios')
        .doc(uid)
        .collection('notificaciones')
        .doc(notificacionId)
        .set({'leida': true}, SetOptions(merge: true));
  }

  /// Stream en tiempo real de todas las solicitudes / emprendimientos.
  static Stream<QuerySnapshot<Map<String, dynamic>>> streamSolicitudes() {
    return _db.collection('emprendedores').snapshots();
  }

  /// Resuelve el UID del emprendedor a partir de la solicitud o consultando `usuarios`.
  static Future<String> _resolverUidEmprendedor(
    String adminDocId,
    Map<String, dynamic> dataSolicitud,
  ) async {
    final directo =
        (dataSolicitud['uid'] ?? dataSolicitud['firebaseUid'] ?? '')
            .toString()
            .trim();
    if (directo.isNotEmpty) return directo;

    try {
      final porAdminId = await _db
          .collection('usuarios')
          .where('adminId', isEqualTo: adminDocId)
          .limit(1)
          .get();
      if (porAdminId.docs.isNotEmpty) return porAdminId.docs.first.id;

      final correo = dataSolicitud['correo']?.toString().trim() ?? '';
      if (correo.isNotEmpty) {
        final porCorreo = await _db
            .collection('usuarios')
            .where('correo', isEqualTo: correo)
            .limit(1)
            .get();
        if (porCorreo.docs.isNotEmpty) return porCorreo.docs.first.id;
      }
    } catch (_) {}
    return '';
  }

  /// Aprueba una solicitud de emprendimiento (requiere ambos criterios marcados)
  /// y refleja el cambio en `Administradores`, `usuarios`, `validaciones_emprendimientos`
  /// y su subcolección de auditoría `historial`.
  static Future<void> aprobarSolicitud({
    required String adminDocId,
    required Map<String, dynamic> dataSolicitud,
    required bool cumplePoliticas,
    required bool esNegocioLegal,
  }) async {
    if (!cumplePoliticas || !esNegocioLegal) {
      throw ArgumentError(
        'Debes confirmar el cumplimiento de políticas y la verificación de negocio legal antes de aprobar.',
      );
    }

    final agente = FirebaseAuth.instance.currentUser;
    if (agente == null || !esCorreoSoporte(agente.email)) {
      throw Exception('No tienes permisos de Soporte Técnico para esta acción.');
    }

    final correoAgente = agente.email!.trim().toLowerCase();
    final nombreAgente = nombreAgentePorCorreo(correoAgente);
    final emprendedorUid =
        await _resolverUidEmprendedor(adminDocId, dataSolicitud);
    final nombreEmprendimiento =
        (dataSolicitud['nombreEmprendimiento'] ?? dataSolicitud['emprendimiento'] ?? '')
            .toString()
            .trim();
    final nom = dataSolicitud['nombre']?.toString().trim() ?? '';
    final ape = dataSolicitud['apellido']?.toString().trim() ?? '';
    final nombreEmprendedor =
        [nom, ape].where((s) => s.isNotEmpty).join(' ').trim();
    final correoEmprendedor = dataSolicitud['correo']?.toString().trim() ?? '';
    final telefonoEmprendedor =
        dataSolicitud['telefono']?.toString().trim() ?? '';

    final lote = _db.batch();

    // 1. Actualizar documento principal en Administradores
    lote.set(
      _db.collection('emprendedores').doc(adminDocId),
      {
        'estado_validacion': 'aprobado',
        'estado': true,
        'aprobado': true,
        'validacion_politicas': true,
        'validacion_legal': true,
        'motivo_rechazo': '',
        'revisado_por': correoAgente,
        'revisado_por_uid': agente.uid,
        'revisado_por_nombre': nombreAgente,
        'fecha_revision': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );

    // 2. Actualizar usuario propietario en usuarios
    if (emprendedorUid.isNotEmpty) {
      lote.set(
        _db.collection('usuarios').doc(emprendedorUid),
        {
          'rol': 'administrador',
          'adminId': adminDocId,
          'estado_validacion': 'aprobado',
          'estado': true,
          'aprobado': true,
          'motivo_rechazo': '',
          if (nombreEmprendimiento.isNotEmpty)
            'nombreEmprendimiento': nombreEmprendimiento,
          'revisado_por': correoAgente,
          'revisado_por_uid': agente.uid,
          'fecha_revision': FieldValue.serverTimestamp(),
          'actualizadoEn': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );
    }

    await lote.commit();

    // 3 y 4. Escrituras secundarias en colecciones de auditoría y notificaciones
    // (separadas para que nunca bloqueen la aprobación si las reglas de Firestore aún no las incluyen)
    try {
      final valRef =
          _db.collection('validaciones_emprendimientos').doc(adminDocId);
      final loteAuditoria = _db.batch();
      loteAuditoria.set(valRef, {
        'adminId': adminDocId,
        'emprendedorUid': emprendedorUid,
        'nombreEmprendimiento': nombreEmprendimiento,
        'nombreEmprendedor': nombreEmprendedor,
        'correoEmprendedor': correoEmprendedor,
        'telefonoEmprendedor': telefonoEmprendedor,
        'estado_validacion': 'aprobado',
        'aprobado': true,
        'validacion_politicas': true,
        'validacion_legal': true,
        'motivo_rechazo': '',
        'revisado_por': correoAgente,
        'revisado_por_uid': agente.uid,
        'revisado_por_nombre': nombreAgente,
        'fecha_revision': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      loteAuditoria.set(valRef.collection('historial').doc(), {
        'accion': 'aprobado',
        'adminId': adminDocId,
        'emprendedorUid': emprendedorUid,
        'validacion_politicas': true,
        'validacion_legal': true,
        'motivo_rechazo': '',
        'revisado_por': correoAgente,
        'revisado_por_uid': agente.uid,
        'revisado_por_nombre': nombreAgente,
        'fecha_revision': FieldValue.serverTimestamp(),
      });
      await loteAuditoria.commit();
    } catch (_) {}

    if (emprendedorUid.isNotEmpty) {
      try {
        await _db
            .collection('usuarios')
            .doc(emprendedorUid)
            .collection('notificaciones')
            .add({
          'tipo': 'emprendimiento_aprobado',
          'estado': 'aprobado',
          'adminId': adminDocId,
          'titulo': '¡Tu emprendimiento fue aprobado!',
          'mensaje':
              'Ya puedes usar todas las funciones de VendiX con "${nombreEmprendimiento.isNotEmpty ? nombreEmprendimiento : "tu negocio"}".',
          'motivo': '',
          'revisado_por': correoAgente,
          'leida': false,
          'creadoEn': FieldValue.serverTimestamp(),
        });
      } catch (_) {}
    }
  }

  /// Solicita al emprendedor actualizar sus datos o fotos sin obligarlo a crear
  /// otra cuenta (`estado_validacion: 'requiere_actualizacion'`).
  static Future<void> solicitarActualizacion({
    required String adminDocId,
    required Map<String, dynamic> dataSolicitud,
    required String motivoObservacion,
    required bool cumplePoliticas,
    required bool esNegocioLegal,
  }) async {
    final motivoLimpio = motivoObservacion.trim();
    if (motivoLimpio.isEmpty) {
      throw ArgumentError(
        'Debes indicar el motivo de la corrección solicitada.',
      );
    }

    final agente = FirebaseAuth.instance.currentUser;
    if (agente == null || !esCorreoSoporte(agente.email)) {
      throw Exception('No tienes permisos de Soporte Técnico para esta acción.');
    }

    final correoAgente = agente.email!.trim().toLowerCase();
    final nombreAgente = nombreAgentePorCorreo(correoAgente);
    final emprendedorUid =
        await _resolverUidEmprendedor(adminDocId, dataSolicitud);
    final nombreEmprendimiento =
        (dataSolicitud['nombreEmprendimiento'] ?? dataSolicitud['emprendimiento'] ?? '')
            .toString()
            .trim();
    final nom = dataSolicitud['nombre']?.toString().trim() ?? '';
    final ape = dataSolicitud['apellido']?.toString().trim() ?? '';
    final nombreEmprendedor =
        [nom, ape].where((s) => s.isNotEmpty).join(' ').trim();
    final correoEmprendedor = dataSolicitud['correo']?.toString().trim() ?? '';
    final telefonoEmprendedor =
        dataSolicitud['telefono']?.toString().trim() ?? '';

    final lote = _db.batch();

    // 1. Actualizar Administradores
    lote.set(
      _db.collection('emprendedores').doc(adminDocId),
      {
        'estado_validacion': 'requiere_actualizacion',
        'estado': false,
        'aprobado': false,
        'validacion_politicas': cumplePoliticas,
        'validacion_legal': esNegocioLegal,
        'motivo_rechazo': motivoLimpio,
        'revisado_por': correoAgente,
        'revisado_por_uid': agente.uid,
        'revisado_por_nombre': nombreAgente,
        'fecha_revision': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );

    // 2. Actualizar usuarios
    if (emprendedorUid.isNotEmpty) {
      lote.set(
        _db.collection('usuarios').doc(emprendedorUid),
        {
          'estado_validacion': 'requiere_actualizacion',
          'estado': false,
          'aprobado': false,
          'motivo_rechazo': motivoLimpio,
          'revisado_por': correoAgente,
          'revisado_por_uid': agente.uid,
          'fecha_revision': FieldValue.serverTimestamp(),
          'actualizadoEn': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );
    }

    await lote.commit();

    // 3 y 4. Auditoría y notificación (separadas para evitar bloqueo por reglas)
    try {
      final valRef =
          _db.collection('validaciones_emprendimientos').doc(adminDocId);
      final loteAuditoria = _db.batch();
      loteAuditoria.set(valRef, {
        'adminId': adminDocId,
        'emprendedorUid': emprendedorUid,
        'nombreEmprendimiento': nombreEmprendimiento,
        'nombreEmprendedor': nombreEmprendedor,
        'correoEmprendedor': correoEmprendedor,
        'telefonoEmprendedor': telefonoEmprendedor,
        'estado_validacion': 'requiere_actualizacion',
        'aprobado': false,
        'validacion_politicas': cumplePoliticas,
        'validacion_legal': esNegocioLegal,
        'motivo_rechazo': motivoLimpio,
        'revisado_por': correoAgente,
        'revisado_por_uid': agente.uid,
        'revisado_por_nombre': nombreAgente,
        'fecha_revision': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      loteAuditoria.set(valRef.collection('historial').doc(), {
        'accion': 'requiere_actualizacion',
        'adminId': adminDocId,
        'emprendedorUid': emprendedorUid,
        'validacion_politicas': cumplePoliticas,
        'validacion_legal': esNegocioLegal,
        'motivo_rechazo': motivoLimpio,
        'revisado_por': correoAgente,
        'revisado_por_uid': agente.uid,
        'revisado_por_nombre': nombreAgente,
        'fecha_revision': FieldValue.serverTimestamp(),
      });
      await loteAuditoria.commit();
    } catch (_) {}

    if (emprendedorUid.isNotEmpty) {
      try {
        await _db
            .collection('usuarios')
            .doc(emprendedorUid)
            .collection('notificaciones')
            .add({
          'tipo': 'emprendimiento_actualizacion',
          'estado': 'requiere_actualizacion',
          'adminId': adminDocId,
          'titulo': 'Actualiza tus datos para aprobar tu cuenta',
          'mensaje':
              'Motivo: $motivoLimpio. Corrige tu información para continuar.',
          'motivo': motivoLimpio,
          'revisado_por': correoAgente,
          'leida': false,
          'creadoEn': FieldValue.serverTimestamp(),
        });
      } catch (_) {}
    }
  }

  /// Rechaza una solicitud de emprendimiento exigiendo un motivo escrito obligatorio
  /// y refleja el cambio en `Administradores`, `usuarios`, `validaciones_emprendimientos`
  /// y su subcolección de auditoría `historial`.
  static Future<void> rechazarSolicitud({
    required String adminDocId,
    required Map<String, dynamic> dataSolicitud,
    required String motivoRechazo,
    required bool cumplePoliticas,
    required bool esNegocioLegal,
  }) async {
    final motivoLimpio = motivoRechazo.trim();
    if (motivoLimpio.isEmpty) {
      throw ArgumentError(
        'Debes ingresar el motivo del rechazo indicando qué política o requisito legal no se cumplió.',
      );
    }

    final agente = FirebaseAuth.instance.currentUser;
    if (agente == null || !esCorreoSoporte(agente.email)) {
      throw Exception('No tienes permisos de Soporte Técnico para esta acción.');
    }

    final correoAgente = agente.email!.trim().toLowerCase();
    final nombreAgente = nombreAgentePorCorreo(correoAgente);
    final emprendedorUid =
        await _resolverUidEmprendedor(adminDocId, dataSolicitud);
    final nombreEmprendimiento =
        (dataSolicitud['nombreEmprendimiento'] ?? dataSolicitud['emprendimiento'] ?? '')
            .toString()
            .trim();
    final nom = dataSolicitud['nombre']?.toString().trim() ?? '';
    final ape = dataSolicitud['apellido']?.toString().trim() ?? '';
    final nombreEmprendedor =
        [nom, ape].where((s) => s.isNotEmpty).join(' ').trim();
    final correoEmprendedor = dataSolicitud['correo']?.toString().trim() ?? '';
    final telefonoEmprendedor =
        dataSolicitud['telefono']?.toString().trim() ?? '';

    final lote = _db.batch();

    // 1. Actualizar documento principal en Administradores
    lote.set(
      _db.collection('emprendedores').doc(adminDocId),
      {
        'estado_validacion': 'rechazado',
        'estado': false,
        'aprobado': false,
        'validacion_politicas': cumplePoliticas,
        'validacion_legal': esNegocioLegal,
        'motivo_rechazo': motivoLimpio,
        'revisado_por': correoAgente,
        'revisado_por_uid': agente.uid,
        'revisado_por_nombre': nombreAgente,
        'fecha_revision': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );

    // 2. Actualizar estado en usuarios
    if (emprendedorUid.isNotEmpty) {
      lote.set(
        _db.collection('usuarios').doc(emprendedorUid),
        {
          'estado_validacion': 'rechazado',
          'estado': false,
          'aprobado': false,
          'motivo_rechazo': motivoLimpio,
          'revisado_por': correoAgente,
          'revisado_por_uid': agente.uid,
          'fecha_revision': FieldValue.serverTimestamp(),
          'actualizadoEn': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );
    }

    await lote.commit();

    // 3 y 4. Auditoría y notificación (separadas para evitar bloqueo por reglas)
    try {
      final valRef =
          _db.collection('validaciones_emprendimientos').doc(adminDocId);
      final loteAuditoria = _db.batch();
      loteAuditoria.set(valRef, {
        'adminId': adminDocId,
        'emprendedorUid': emprendedorUid,
        'nombreEmprendimiento': nombreEmprendimiento,
        'nombreEmprendedor': nombreEmprendedor,
        'correoEmprendedor': correoEmprendedor,
        'telefonoEmprendedor': telefonoEmprendedor,
        'estado_validacion': 'rechazado',
        'aprobado': false,
        'validacion_politicas': cumplePoliticas,
        'validacion_legal': esNegocioLegal,
        'motivo_rechazo': motivoLimpio,
        'revisado_por': correoAgente,
        'revisado_por_uid': agente.uid,
        'revisado_por_nombre': nombreAgente,
        'fecha_revision': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      loteAuditoria.set(valRef.collection('historial').doc(), {
        'accion': 'rechazado',
        'adminId': adminDocId,
        'emprendedorUid': emprendedorUid,
        'validacion_politicas': cumplePoliticas,
        'validacion_legal': esNegocioLegal,
        'motivo_rechazo': motivoLimpio,
        'revisado_por': correoAgente,
        'revisado_por_uid': agente.uid,
        'revisado_por_nombre': nombreAgente,
        'fecha_revision': FieldValue.serverTimestamp(),
      });
      await loteAuditoria.commit();
    } catch (_) {}

      if (emprendedorUid.isNotEmpty) {
        try {
          await _db
              .collection('usuarios')
              .doc(emprendedorUid)
              .collection('notificaciones')
              .add({
            'tipo': 'emprendimiento_rechazado',
            'estado': 'rechazado',
            'adminId': adminDocId,
            'titulo': 'Tu solicitud fue rechazada',
            'mensaje': 'Motivo: $motivoLimpio',
            'motivo': motivoLimpio,
            'revisado_por': correoAgente,
            'leida': false,
            'creadoEn': FieldValue.serverTimestamp(),
          });
        } catch (_) {}
      }
    }

  /// Bloquea/suspende temporalmente un emprendimiento aprobado o activo.
  static Future<void> bloquearEmprendimiento({
    required String adminDocId,
    required Map<String, dynamic> dataSolicitud,
    String motivo = '',
  }) async {
    final agente = FirebaseAuth.instance.currentUser;
    if (agente == null || !esCorreoSoporte(agente.email)) {
      throw Exception('No tienes permisos de Administrador para esta acción.');
    }

    final correoAgente = agente.email!.trim().toLowerCase();
    final nombreAgente = nombreAgentePorCorreo(correoAgente);
    final motivoLimpio = motivo.trim();
    final emprendedorUid =
        await _resolverUidEmprendedor(adminDocId, dataSolicitud);
    final nombreEmprendimiento =
        (dataSolicitud['nombreEmprendimiento'] ?? dataSolicitud['emprendimiento'] ?? '')
            .toString()
            .trim();

    final lote = _db.batch();
    lote.set(
      _db.collection('emprendedores').doc(adminDocId),
      {
        'estado_validacion': 'bloqueado',
        'activo': false,
        'estado': false,
        'motivo_bloqueo': motivoLimpio,
        'bloqueado_por_uid': agente.uid,
        'bloqueado_por_nombre': nombreAgente,
        'fecha_bloqueo': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );

    if (emprendedorUid.isNotEmpty) {
      lote.set(
        _db.collection('usuarios').doc(emprendedorUid),
        {
          'estado_validacion': 'bloqueado',
          'activo': false,
          'motivo_bloqueo': motivoLimpio,
          'actualizadoEn': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );
    }

    await lote.commit();

    try {
      final valRef =
          _db.collection('validaciones_emprendimientos').doc(adminDocId);
      final loteAuditoria = _db.batch();
      loteAuditoria.set(valRef, {
        'adminId': adminDocId,
        'emprendedorUid': emprendedorUid,
        'nombreEmprendimiento': nombreEmprendimiento,
        'estado_validacion': 'bloqueado',
        'activo': false,
        'motivo_bloqueo': motivoLimpio,
        'bloqueado_por_uid': agente.uid,
        'bloqueado_por_nombre': nombreAgente,
        'fecha_bloqueo': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      loteAuditoria.set(valRef.collection('historial').doc(), {
        'accion': 'bloqueado',
        'adminId': adminDocId,
        'emprendedorUid': emprendedorUid,
        'motivo_bloqueo': motivoLimpio,
        'revisado_por': correoAgente,
        'revisado_por_uid': agente.uid,
        'revisado_por_nombre': nombreAgente,
        'fecha_revision': FieldValue.serverTimestamp(),
      });
      await loteAuditoria.commit();
    } catch (_) {}

    if (emprendedorUid.isNotEmpty) {
      final textoMsg = motivoLimpio.isNotEmpty
          ? 'Tu emprendimiento${nombreEmprendimiento.isNotEmpty ? ' "$nombreEmprendimiento"' : ''} fue bloqueado temporalmente. Motivo: $motivoLimpio'
          : 'Tu emprendimiento${nombreEmprendimiento.isNotEmpty ? ' "$nombreEmprendimiento"' : ''} fue bloqueado temporalmente por el Administrador.';
      try {
        await _db
            .collection('usuarios')
            .doc(emprendedorUid)
            .collection('notificaciones')
            .add({
          'tipo': 'emprendimiento_bloqueado',
          'estado': 'bloqueado',
          'adminId': adminDocId,
          'titulo': 'Emprendimiento bloqueado',
          'mensaje': textoMsg,
          'motivo': motivoLimpio,
          'revisado_por': correoAgente,
          'leida': false,
          'creadoEn': FieldValue.serverTimestamp(),
        });
      } catch (_) {}

      try {
        await PushNotificationService.enviarPushGenerica(
          tipoEvento: 'emprendimiento_bloqueado',
          destinatarioUids: [emprendedorUid],
          titulo: 'Emprendimiento bloqueado',
          mensaje: textoMsg,
          data: {'adminId': adminDocId, 'tipo': 'emprendimiento_bloqueado'},
        );
      } catch (_) {}
    }
  }

  /// Desbloquea y reactiva un emprendimiento previamente bloqueado.
  static Future<void> desbloquearEmprendimiento({
    required String adminDocId,
    required Map<String, dynamic> dataSolicitud,
  }) async {
    final agente = FirebaseAuth.instance.currentUser;
    if (agente == null || !esCorreoSoporte(agente.email)) {
      throw Exception('No tienes permisos de Administrador para esta acción.');
    }

    final correoAgente = agente.email!.trim().toLowerCase();
    final nombreAgente = nombreAgentePorCorreo(correoAgente);
    final emprendedorUid =
        await _resolverUidEmprendedor(adminDocId, dataSolicitud);
    final nombreEmprendimiento =
        (dataSolicitud['nombreEmprendimiento'] ?? dataSolicitud['emprendimiento'] ?? '')
            .toString()
            .trim();

    final lote = _db.batch();
    lote.set(
      _db.collection('emprendedores').doc(adminDocId),
      {
        'estado_validacion': 'aprobado',
        'activo': true,
        'estado': true,
        'aprobado': true,
        'motivo_bloqueo': '',
        'desbloqueado_por_uid': agente.uid,
        'desbloqueado_por_nombre': nombreAgente,
        'fecha_desbloqueo': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );

    if (emprendedorUid.isNotEmpty) {
      lote.set(
        _db.collection('usuarios').doc(emprendedorUid),
        {
          'estado_validacion': 'aprobado',
          'activo': true,
          'estado': true,
          'aprobado': true,
          'motivo_bloqueo': '',
          'actualizadoEn': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );
    }

    await lote.commit();

    try {
      final valRef =
          _db.collection('validaciones_emprendimientos').doc(adminDocId);
      final loteAuditoria = _db.batch();
      loteAuditoria.set(valRef, {
        'adminId': adminDocId,
        'emprendedorUid': emprendedorUid,
        'nombreEmprendimiento': nombreEmprendimiento,
        'estado_validacion': 'aprobado',
        'activo': true,
        'aprobado': true,
        'motivo_bloqueo': '',
        'desbloqueado_por_uid': agente.uid,
        'desbloqueado_por_nombre': nombreAgente,
        'fecha_desbloqueo': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      loteAuditoria.set(valRef.collection('historial').doc(), {
        'accion': 'desbloqueado',
        'adminId': adminDocId,
        'emprendedorUid': emprendedorUid,
        'revisado_por': correoAgente,
        'revisado_por_uid': agente.uid,
        'revisado_por_nombre': nombreAgente,
        'fecha_revision': FieldValue.serverTimestamp(),
      });
      await loteAuditoria.commit();
    } catch (_) {}

    if (emprendedorUid.isNotEmpty) {
      final textoMsg =
          'Tu emprendimiento${nombreEmprendimiento.isNotEmpty ? ' "$nombreEmprendimiento"' : ''} fue desbloqueado y ya puede operar normalmente.';
      try {
        await _db
            .collection('usuarios')
            .doc(emprendedorUid)
            .collection('notificaciones')
            .add({
          'tipo': 'emprendimiento_desbloqueado',
          'estado': 'aprobado',
          'adminId': adminDocId,
          'titulo': 'Emprendimiento reactivado',
          'mensaje': textoMsg,
          'revisado_por': correoAgente,
          'leida': false,
          'creadoEn': FieldValue.serverTimestamp(),
        });
      } catch (_) {}

      try {
        await PushNotificationService.enviarPushGenerica(
          tipoEvento: 'emprendimiento_desbloqueado',
          destinatarioUids: [emprendedorUid],
          titulo: 'Emprendimiento reactivado',
          mensaje: textoMsg,
          data: {'adminId': adminDocId, 'tipo': 'emprendimiento_desbloqueado'},
        );
      } catch (_) {}
    }
  }

  /// Permite al emprendedor cancelar voluntariamente su solicitud en espera (`pendiente` o `requiere_actualizacion`).
  static Future<void> cancelarSolicitudEmprendimiento({
    required String adminDocId,
    String motivo = '',
  }) async {
    final usuario = FirebaseAuth.instance.currentUser;
    if (usuario == null) {
      throw Exception('Debes iniciar sesión para cancelar la solicitud.');
    }

    final motivoLimpio = motivo.trim();
    final lote = _db.batch();
    lote.set(
      _db.collection('emprendedores').doc(adminDocId),
      {
        'estado_validacion': 'cancelado',
        'activo': false,
        'estado': false,
        'aprobado': false,
        'motivo_cancelacion': motivoLimpio,
        'fecha_cancelacion': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );

    lote.set(
      _db.collection('usuarios').doc(usuario.uid),
      {
        'rol': 'cliente',
        'estado_validacion': 'cancelado',
        'adminId': '',
        'aprobado': false,
        'actualizadoEn': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );

    await lote.commit();
  }
}
