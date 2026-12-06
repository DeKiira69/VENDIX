import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'client_service.dart';
import 'cloudinary_service.dart';
import 'id_service.dart';
import 'push_notification_service.dart';

/// Servicio centralizado del módulo de Comprobantes de Pago.
///
/// Gestiona la colección `comprobantes_pago` en Cloud Firestore y el
/// almacenamiento único de imágenes en Cloudinary (`vendix/comprobantes/...`)
/// bajo una arquitectura de doble flujo:
/// - Flujo A: Pago registrado previamente por el negocio (`pagoId` presente).
/// - Flujo B: Pago informado por el cliente (`pagoId` vacío hasta confirmación).
class ComprobanteService {
  ComprobanteService._();

  static final FirebaseFirestore _db = FirebaseFirestore.instance;
  static const String coleccion = 'comprobantes_pago';

  static const List<String> metodosPago = [
    'Transferencia bancaria',
    'Depósito bancario',
    'Otro método',
  ];

  static double _toDouble(dynamic v) {
    if (v == null) return 0.0;
    if (v is num) return v.toDouble();
    if (v is String) return double.tryParse(v.replaceAll(',', '.')) ?? 0.0;
    return 0.0;
  }

  /// Genera un identificador legible consecutivo (`COMP-001`) usando
  /// `IdService.obtenerSiguienteNumero` sobre una entidad propia sin alterar
  /// los contadores existentes de pagos o compras.
  static Future<String> _generarIdComprobante() async {
    final num = await IdService.obtenerSiguienteNumero(coleccion);
    final consecutivo = IdService.formatearConsecutivo(num);
    return 'COMP-$consecutivo';
  }

  /// Resuelve el UID, nombre y rol del revisor actual desde `usuarios/{uid}`.
  static Future<Map<String, String>> _obtenerDatosRevisorActual() async {
    final user = FirebaseAuth.instance.currentUser;
    final uid = user?.uid ?? '';
    String nombre = user?.displayName?.trim() ?? '';
    String rol = 'administrador';

    if (uid.isNotEmpty) {
      try {
        final doc = await _db.collection('usuarios').doc(uid).get();
        final data = doc.data() ?? {};
        final nom = data['nombre']?.toString().trim() ?? '';
        final ape = data['apellido']?.toString().trim() ?? '';
        final completo = [nom, ape].where((s) => s.isNotEmpty).join(' ');
        if (completo.isNotEmpty) nombre = completo;

        final rawRol = data['rol']?.toString().trim().toLowerCase() ?? '';
        if (rawRol == 'secretario' || rawRol == 'secretaria') {
          rol = 'secretario';
        } else if (rawRol == 'administrador' || rawRol == 'admin') {
          rol = 'administrador';
        }
      } catch (_) {}
    }

    if (nombre.isEmpty) {
      nombre = rol == 'secretario' ? 'Secretario' : 'Administrador';
    }

    return {
      'uid': uid,
      'nombre': nombre,
      'rol': rol,
    };
  }

  /// Resuelve el UID de Firebase Auth de un cliente a partir de `clientes/{clienteId}`.
  static Future<String> _resolverClienteUid(
    String clienteId, {
    String? clienteUidOpcional,
  }) async {
    final directo = clienteUidOpcional?.trim() ?? '';
    if (directo.isNotEmpty) return directo;
    if (clienteId.trim().isEmpty) return '';

    try {
      final doc = await _db.collection('clientes').doc(clienteId.trim()).get();
      final data = doc.data() ?? {};
      return (data['uid'] ?? data['clienteUid'] ?? data['firebaseUid'] ?? '')
          .toString()
          .trim();
    } catch (_) {
      return '';
    }
  }

  /// Resuelve el UID del administrador propietario de `Administradores/{adminId}`.
  static Future<String> _resolverAdminUid(String adminId) async {
    if (adminId.trim().isEmpty) return '';
    try {
      final doc = await _db.collection('Administradores').doc(adminId).get();
      final data = doc.data() ?? {};
      return (data['uid'] ?? data['firebaseUid'] ?? '').toString().trim();
    } catch (_) {
      return '';
    }
  }

  /// Resuelve el nombre del emprendimiento desde `Administradores/{adminId}`.
  static Future<String> resolverNombreEmprendimiento(String adminId) async {
    if (adminId.trim().isEmpty) return 'Emprendimiento';
    try {
      final doc = await _db.collection('Administradores').doc(adminId).get();
      final data = doc.data() ?? {};
      final nombre = (data['nombreEmprendimiento'] ?? data['emprendimiento'] ?? '')
          .toString()
          .trim();
      if (nombre.isNotEmpty) return nombre;
    } catch (_) {}
    return 'Emprendimiento';
  }

  /// Escribe una notificación interna no bloqueante en `usuarios/{uid}/notificaciones`.
  static Future<void> _enviarNotificacionInterna({
    required String targetUid,
    required Map<String, dynamic> payload,
  }) async {
    if (targetUid.trim().isEmpty) return;
    try {
      await _db
          .collection('usuarios')
          .doc(targetUid.trim())
          .collection('notificaciones')
          .add({
        ...payload,
        'leida': false,
        'creadoEn': FieldValue.serverTimestamp(),
      });
    } catch (_) {}
  }

  /// Stream en tiempo real de los comprobantes de un cliente (opcionalmente filtrado por tienda).
  static Stream<List<Map<String, dynamic>>> streamComprobantesCliente({
    required String clienteId,
    String? adminId,
  }) {
    if (clienteId.trim().isEmpty) return Stream.value(const []);
    return _db
        .collection(coleccion)
        .where('clienteId', isEqualTo: clienteId.trim())
        .snapshots()
        .map((snap) {
      final lista = snap.docs
          .map((d) => <String, dynamic>{...d.data(), 'id': d.id})
          .where((item) {
        if (adminId == null || adminId.trim().isEmpty) return true;
        return item['adminId']?.toString() == adminId.trim();
      }).toList();

      lista.sort((a, b) {
        final ta = a['creadoEn'];
        final tb = b['creadoEn'];
        final da = ta is Timestamp ? ta.toDate() : DateTime(2000);
        final db = tb is Timestamp ? tb.toDate() : DateTime(2000);
        return db.compareTo(da);
      });
      return lista;
    });
  }

  /// Stream en tiempo real de todos los comprobantes recibidos por una tienda (`adminId`).
  static Stream<List<Map<String, dynamic>>> streamComprobantesTienda(
    String adminId,
  ) {
    if (adminId.trim().isEmpty) return Stream.value(const []);
    return _db
        .collection(coleccion)
        .where('adminId', isEqualTo: adminId.trim())
        .snapshots()
        .map((snap) {
      final lista = snap.docs
          .map((d) => <String, dynamic>{...d.data(), 'id': d.id})
          .toList();
      lista.sort((a, b) {
        final ta = a['creadoEn'];
        final tb = b['creadoEn'];
        final da = ta is Timestamp ? ta.toDate() : DateTime(2000);
        final db = tb is Timestamp ? tb.toDate() : DateTime(2000);
        return db.compareTo(da);
      });
      return lista;
    });
  }

  /// Stream con el conteo de comprobantes pendientes de verificación para badges en UI.
  static Stream<int> streamPendientesCountTienda(String adminId) {
    if (adminId.trim().isEmpty) return Stream.value(0);
    return streamComprobantesTienda(adminId).map(
      (lista) => lista.where((c) => c['estado'] == 'pendiente').length,
    );
  }

  /// Sube un comprobante (Flujo A si trae `pagoId`, o Flujo B si `pagoId` viene vacío).
  ///
  /// - Sube la imagen a Cloudinary en `vendix/comprobantes/$adminId/$clienteId`.
  /// - Crea el documento en `comprobantes_pago` con `estado: 'pendiente'`.
  /// - NO descuenta `saldoPendiente` todavía.
  /// - Si incluye `pagoId`, enlaza `tieneComprobante: true` y `comprobanteId` en `pagos/{pagoId}`.
  /// - Envía notificación interna no bloqueante al administrador del emprendimiento.
  static Future<String> subirComprobante({
    required Uint8List imagenBytes,
    required String adminId,
    required String nombreEmprendimiento,
    required String clienteId,
    required String clienteUid,
    required String clienteNombre,
    required double monto,
    required String metodoPago,
    String observacion = '',
    String pagoId = '',
  }) async {
    if (adminId.trim().isEmpty || clienteId.trim().isEmpty) {
      throw ArgumentError('Faltan identificadores del cliente o emprendimiento.');
    }
    if (monto <= 0) {
      throw ArgumentError('El monto del comprobante debe ser mayor a cero.');
    }

    final tsMs = DateTime.now().millisecondsSinceEpoch;
    final url = await CloudinaryService.subirImagen(
      imagenBytes,
      archivoNombre: 'comprobante_${clienteId}_$tsMs.jpg',
      folder: 'vendix/comprobantes/$adminId/$clienteId',
    );

    final idComprobante = await _generarIdComprobante();
    final nombreEmp = nombreEmprendimiento.trim().isNotEmpty
        ? nombreEmprendimiento.trim()
        : await resolverNombreEmprendimiento(adminId);
    final uidClienteFinal = await _resolverClienteUid(
      clienteId,
      clienteUidOpcional: clienteUid,
    );
    final pagoIdLimpio = pagoId.trim();

    await _db.collection(coleccion).doc(idComprobante).set({
      'id': idComprobante,
      'adminId': adminId.trim(),
      'nombreEmprendimiento': nombreEmp,
      'clienteId': clienteId.trim(),
      'clienteUid': uidClienteFinal,
      'clienteNombre': clienteNombre.trim(),
      'pagoId': pagoIdLimpio,
      'monto': monto,
      'metodoPago': metodoPago.trim(),
      'observacion': observacion.trim(),
      'comprobanteUrl': url,
      'estado': 'pendiente',
      'motivoRechazo': '',
      'creadoEn': FieldValue.serverTimestamp(),
      'revisadoEn': null,
      'revisadoPorUid': '',
      'revisadoPorNombre': '',
      'revisadoPorRol': '',
    });

    if (pagoIdLimpio.isNotEmpty) {
      try {
        await _db.collection('pagos').doc(pagoIdLimpio).set({
          'tieneComprobante': true,
          'comprobanteId': idComprobante,
          'comprobanteUrl': url,
          'comprobanteConfirmado': false,
        }, SetOptions(merge: true));
      } catch (_) {}
    }

    final adminUid = await _resolverAdminUid(adminId);
    await _enviarNotificacionInterna(
      targetUid: adminUid,
      payload: {
        'tipo': 'comprobante_pendiente',
        'estado': 'pendiente',
        'adminId': adminId.trim(),
        'comprobanteId': idComprobante,
        'clienteId': clienteId.trim(),
        'titulo': 'Nuevo comprobante de pago recibido',
        'mensaje':
            '${clienteNombre.trim().isNotEmpty ? clienteNombre.trim() : "Un cliente"} adjuntó un comprobante de \$${monto.toStringAsFixed(2)} ($metodoPago).',
      },
    );

    try {
      await PushNotificationService.notificarNuevoComprobante(
        adminId: adminId.trim(),
        clienteNombre: clienteNombre.trim(),
        monto: monto,
        comprobanteId: idComprobante,
      );
    } catch (_) {}

    return idComprobante;
  }

  /// Flujo A (cuando el comprobante ya venía vinculado a un `pagoId`):
  /// Confirma la validez del comprobante sin crear otro pago ni descontar saldo dos veces.
  static Future<void> confirmarComprobanteDePagoExistente({
    required String comprobanteId,
    required Map<String, dynamic> comprobanteData,
  }) async {
    final pagoId = comprobanteData['pagoId']?.toString().trim() ?? '';
    if (pagoId.isEmpty) {
      throw ArgumentError('El comprobante no tiene un pago vinculado.');
    }
    await vincularAPagoExistente(
      comprobanteId: comprobanteId,
      comprobanteData: comprobanteData,
      pagoId: pagoId,
    );
  }

  /// Flujo B (cuando el comprobante NO tenía `pagoId`):
  /// Registra el pago oficial en `pagos` usando `IdService.generarIdPago()`,
  /// actualiza `totalPagado` y `saldoPendiente` en `clientes/{clienteId}`,
  /// marca el comprobante como `'confirmado'` y notifica al cliente.
  static Future<String> confirmarYRegistrarPago({
    required String comprobanteId,
    required Map<String, dynamic> comprobanteData,
  }) async {
    final estadoActual = comprobanteData['estado']?.toString() ?? '';
    final pagoPrevio = comprobanteData['pagoId']?.toString().trim() ?? '';
    if (estadoActual == 'confirmado' && pagoPrevio.isNotEmpty) {
      return pagoPrevio;
    }

    final adminId = comprobanteData['adminId']?.toString().trim() ?? '';
    final clienteId = comprobanteData['clienteId']?.toString().trim() ?? '';
    final clienteNombre =
        comprobanteData['clienteNombre']?.toString().trim() ?? '';
    final monto = _toDouble(comprobanteData['monto']);
    final metodoPago =
        comprobanteData['metodoPago']?.toString().trim() ?? 'Transferencia bancaria';
    final observacion = comprobanteData['observacion']?.toString().trim() ?? '';
    final comprobanteUrl =
        comprobanteData['comprobanteUrl']?.toString().trim() ?? '';

    if (clienteId.isEmpty || monto <= 0) {
      throw ArgumentError('Datos incompletos para confirmar el pago.');
    }

    final revisor = await _obtenerDatosRevisorActual();
    final meta = await ClientService.obtenerMetadatosPago(clienteId);
    final adminIdFinal =
        adminId.isNotEmpty ? adminId : (meta['adminId']?.toString() ?? '');
    final idPago = await IdService.generarIdPago(adminId: adminIdFinal);

    // Calcular totales actuales antes del nuevo pago para mantener coherencia en `clientes`
    final comprasSnap = await _db
        .collection('compras')
        .where('clienteId', isEqualTo: clienteId)
        .get();
    double totalComprado = 0;
    for (final d in comprasSnap.docs) {
      final data = d.data();
      totalComprado += _toDouble(data['total'] ?? data['subtotal']);
    }

    final pagosSnap = await _db
        .collection('pagos')
        .where('clienteId', isEqualTo: clienteId)
        .get();
    double totalPagadoAntes = 0;
    for (final d in pagosSnap.docs) {
      totalPagadoAntes += _toDouble(d.data()['monto']);
    }

    final nuevoTotalPagado = totalPagadoAntes + monto;
    final nuevoSaldo =
        (totalComprado - nuevoTotalPagado).clamp(0.0, double.infinity);

    await _db.collection('pagos').doc(idPago).set({
      'id': idPago,
      'codigo': idPago,
      'clienteId': clienteId,
      'clienteNombre': clienteNombre,
      'monto': monto,
      'formaPago': metodoPago,
      'metodoPago': metodoPago,
      'observacion': observacion.isNotEmpty
          ? '$observacion (Comprobante $comprobanteId)'
          : 'Comprobante $comprobanteId',
      'fecha': FieldValue.serverTimestamp(),
      'tieneComprobante': true,
      'comprobanteId': comprobanteId,
      'comprobanteUrl': comprobanteUrl,
      'comprobanteConfirmado': true,
      ...meta,
      if (adminIdFinal.isNotEmpty) 'adminId': adminIdFinal,
      'recibidoPorId': revisor['uid'],
      'recibidoPorNombre': revisor['nombre'],
      'rolResponsable': revisor['rol'],
    });

    try {
      await _db.collection('clientes').doc(clienteId).set({
        'totalPagado': nuevoTotalPagado,
        'saldoPendiente': nuevoSaldo,
        'saldo': nuevoSaldo,
        'ultimoPago': monto,
        'fechaUltimoPago': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (_) {}

    await _db.collection(coleccion).doc(comprobanteId).set({
      'estado': 'confirmado',
      'pagoId': idPago,
      'motivoRechazo': '',
      'revisadoEn': FieldValue.serverTimestamp(),
      'revisadoPorUid': revisor['uid'],
      'revisadoPorNombre': revisor['nombre'],
      'revisadoPorRol': revisor['rol'],
    }, SetOptions(merge: true));

    final clienteUid = await _resolverClienteUid(
      clienteId,
      clienteUidOpcional: comprobanteData['clienteUid']?.toString(),
    );
    await _enviarNotificacionInterna(
      targetUid: clienteUid,
      payload: {
        'tipo': 'comprobante_confirmado',
        'estado': 'confirmado',
        'adminId': adminIdFinal,
        'comprobanteId': comprobanteId,
        'pagoId': idPago,
        'titulo': 'Pago confirmado',
        'mensaje':
            'Tu comprobante $comprobanteId por \$${monto.toStringAsFixed(2)} fue verificado y tu saldo fue actualizado.',
      },
    );

    return idPago;
  }

  /// Vincula un comprobante con un pago que ya había sido registrado previamente
  /// en `pagos`, evitando crear un segundo pago o descontar saldo dos veces.
  static Future<void> vincularAPagoExistente({
    required String comprobanteId,
    required Map<String, dynamic> comprobanteData,
    required String pagoId,
  }) async {
    final pagoIdLimpio = pagoId.trim();
    if (pagoIdLimpio.isEmpty) {
      throw ArgumentError('Debes seleccionar un pago existente.');
    }

    final revisor = await _obtenerDatosRevisorActual();
    final comprobanteUrl =
        comprobanteData['comprobanteUrl']?.toString().trim() ?? '';
    final monto = _toDouble(comprobanteData['monto']);
    final adminId = comprobanteData['adminId']?.toString().trim() ?? '';
    final clienteId = comprobanteData['clienteId']?.toString().trim() ?? '';

    await _db.collection('pagos').doc(pagoIdLimpio).set({
      'tieneComprobante': true,
      'comprobanteId': comprobanteId,
      'comprobanteUrl': comprobanteUrl,
      'comprobanteConfirmado': true,
      'comprobanteRechazado': false,
    }, SetOptions(merge: true));

    await _db.collection(coleccion).doc(comprobanteId).set({
      'estado': 'confirmado',
      'pagoId': pagoIdLimpio,
      'motivoRechazo': '',
      'revisadoEn': FieldValue.serverTimestamp(),
      'revisadoPorUid': revisor['uid'],
      'revisadoPorNombre': revisor['nombre'],
      'revisadoPorRol': revisor['rol'],
    }, SetOptions(merge: true));

    final clienteUid = await _resolverClienteUid(
      clienteId,
      clienteUidOpcional: comprobanteData['clienteUid']?.toString(),
    );
    await _enviarNotificacionInterna(
      targetUid: clienteUid,
      payload: {
        'tipo': 'comprobante_confirmado',
        'estado': 'confirmado',
        'adminId': adminId,
        'comprobanteId': comprobanteId,
        'pagoId': pagoIdLimpio,
        'titulo': 'Comprobante confirmado',
        'mensaje':
            'Tu comprobante $comprobanteId por \$${monto.toStringAsFixed(2)} fue confirmado y vinculado al pago $pagoIdLimpio.',
      },
    );
  }

  /// Rechaza un comprobante exigiendo motivo obligatorio y notifica al cliente.
  static Future<void> rechazarComprobante({
    required String comprobanteId,
    required Map<String, dynamic> comprobanteData,
    required String motivo,
  }) async {
    final motivoLimpio = motivo.trim();
    if (motivoLimpio.isEmpty) {
      throw ArgumentError('Debes ingresar el motivo del rechazo.');
    }

    final revisor = await _obtenerDatosRevisorActual();
    final pagoId = comprobanteData['pagoId']?.toString().trim() ?? '';
    final adminId = comprobanteData['adminId']?.toString().trim() ?? '';
    final clienteId = comprobanteData['clienteId']?.toString().trim() ?? '';
    final monto = _toDouble(comprobanteData['monto']);

    await _db.collection(coleccion).doc(comprobanteId).set({
      'estado': 'rechazado',
      'motivoRechazo': motivoLimpio,
      'revisadoEn': FieldValue.serverTimestamp(),
      'revisadoPorUid': revisor['uid'],
      'revisadoPorNombre': revisor['nombre'],
      'revisadoPorRol': revisor['rol'],
    }, SetOptions(merge: true));

    if (pagoId.isNotEmpty) {
      try {
        await _db.collection('pagos').doc(pagoId).set({
          'comprobanteConfirmado': false,
          'comprobanteRechazado': true,
        }, SetOptions(merge: true));
      } catch (_) {}
    }

    final clienteUid = await _resolverClienteUid(
      clienteId,
      clienteUidOpcional: comprobanteData['clienteUid']?.toString(),
    );
    await _enviarNotificacionInterna(
      targetUid: clienteUid,
      payload: {
        'tipo': 'comprobante_rechazado',
        'estado': 'rechazado',
        'adminId': adminId,
        'comprobanteId': comprobanteId,
        'pagoId': pagoId,
        'titulo': 'Comprobante rechazado',
        'mensaje':
            'Tu comprobante $comprobanteId (\$${monto.toStringAsFixed(2)}) fue rechazado. Motivo: $motivoLimpio',
        'motivo': motivoLimpio,
      },
    );
  }

  /// Obtiene los pagos recientes de un cliente que todavía no tienen comprobante confirmado.
  static Future<List<Map<String, dynamic>>> obtenerPagosSinComprobanteCliente({
    required String clienteId,
    required String adminId,
  }) async {
    if (clienteId.trim().isEmpty) return const [];
    final snap = await _db
        .collection('pagos')
        .where('clienteId', isEqualTo: clienteId.trim())
        .get();

    final lista = snap.docs
        .map((d) => <String, dynamic>{...d.data(), 'id': d.id})
        .where((p) {
      final pAdmin = p['adminId']?.toString().trim() ?? '';
      if (adminId.trim().isNotEmpty && pAdmin.isNotEmpty && pAdmin != adminId.trim()) {
        return false;
      }
      final yaConfirmado = p['comprobanteConfirmado'] == true;
      return !yaConfirmado;
    }).toList();

    lista.sort((a, b) {
      final ta = a['fecha'];
      final tb = b['fecha'];
      final da = ta is Timestamp ? ta.toDate() : DateTime(2000);
      final db = tb is Timestamp ? tb.toDate() : DateTime(2000);
      return db.compareTo(da);
    });
    return lista;
  }

  /// Flujo A: Notificación automática no bloqueante al registrar un pago en `pagos`,
  /// invitando al cliente a adjuntar su respaldo en "Mis comprobantes".
  static Future<void> notificarPagoRegistradoFlujoA({
    required String clienteId,
    required String pagoId,
    required double monto,
    String adminId = '',
  }) async {
    try {
      final clienteUid = await _resolverClienteUid(clienteId);
      if (clienteUid.isEmpty) return;

      await _enviarNotificacionInterna(
        targetUid: clienteUid,
        payload: {
          'tipo': 'pago_registrado_solicitar_comprobante',
          'estado': 'pendiente',
          'adminId': adminId.trim(),
          'pagoId': pagoId.trim(),
          'monto': monto,
          'titulo': 'Abono registrado por \$${monto.toStringAsFixed(2)}',
          'mensaje':
              'Se registró un abono por \$${monto.toStringAsFixed(2)}. Adjunta tu comprobante de respaldo en Mis comprobantes.',
        },
      );
    } catch (_) {}
  }
}
