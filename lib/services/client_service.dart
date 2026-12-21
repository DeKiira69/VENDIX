import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'comprobante_service.dart';
import 'id_service.dart';
import 'onesignal_service.dart';
import 'sale_notification_service.dart';

class ClientService {
  ClientService._();

  static final FirebaseFirestore _db = FirebaseFirestore.instance;

  /// Notificador para reconstruir pantallas cuando se resuelven IDs equivalentes de la tienda.
  static final ValueNotifier<int> sessionVersion = ValueNotifier<int>(0);

  // Estado de la sesión activa del administrador/emprendedor propietario
  static String? activeOwnerAdminId;
  static String? activeOwnerUid;

  // Estado de la sesión activa del secretario (soporte multi-emprendimiento)
  static String? activeSecretaryAdminId;
  static String? activeSecretaryAdminUid;
  static String? activeSecretaryNombreEmprendimiento;
  static String? activeSecretaryAdminNombre;

  // Código Live oficial de la tienda activa (admin o secretario)
  static String? activeStoreCodigoLive;

  static String? _ultimoAdminResuelto;
  static final Set<String> _tiendasSincronizadas = <String>{};

  static void _notificarCambioSesion() {
    sessionVersion.value++;
  }

  /// Inicializa el contexto activo cuando entra un Administrador / Emprendedor.
  static void setActiveAdminSession({
    required String adminId,
    String? adminUid,
    String? codigoLive,
  }) {
    final cambio = activeOwnerAdminId != adminId ||
        activeSecretaryAdminId != null ||
        (adminUid != null && adminUid.isNotEmpty && activeOwnerUid != adminUid);

    activeSecretaryAdminId = null;
    activeSecretaryAdminUid = null;
    activeSecretaryNombreEmprendimiento = null;
    activeSecretaryAdminNombre = null;

    activeOwnerAdminId = adminId.trim();
    final uidResuelto = (adminUid != null && adminUid.trim().isNotEmpty)
        ? adminUid.trim()
        : (uid ?? '');
    if (uidResuelto.isNotEmpty) {
      activeOwnerUid = uidResuelto;
    }
    if (codigoLive != null && codigoLive.trim().isNotEmpty) {
      activeStoreCodigoLive = codigoLive.trim().toUpperCase();
    } else if (cambio) {
      activeStoreCodigoLive = null;
    }

    if (cambio) {
      _notificarCambioSesion();
    }
    unawaited(_resolverDetallesTiendaYSincronizar(adminId.trim(), esSecretario: false));
  }

  static void setActiveSecretarySession({
    required String adminId,
    String? adminUid,
    String? nombreEmprendimiento,
    String? adminNombre,
    String? codigoLive,
  }) {
    final adminLimpio = adminId.trim();
    final cambio = activeSecretaryAdminId != adminLimpio ||
        (adminUid != null &&
            adminUid.trim().isNotEmpty &&
            activeSecretaryAdminUid != adminUid.trim());

    activeSecretaryAdminId = adminLimpio;
    if (adminUid != null && adminUid.trim().isNotEmpty) {
      activeSecretaryAdminUid = adminUid.trim();
    } else if (cambio) {
      activeSecretaryAdminUid = null;
    }
    if (nombreEmprendimiento != null) {
      activeSecretaryNombreEmprendimiento = nombreEmprendimiento;
    }
    if (adminNombre != null) {
      activeSecretaryAdminNombre = adminNombre;
    }
    if (codigoLive != null && codigoLive.trim().isNotEmpty) {
      activeStoreCodigoLive = codigoLive.trim().toUpperCase();
    } else if (cambio) {
      activeStoreCodigoLive = null;
    }

    if (cambio) {
      _notificarCambioSesion();
    }
    if (adminLimpio.isNotEmpty) {
      unawaited(_resolverDetallesTiendaYSincronizar(adminLimpio, esSecretario: true));
    }
  }

  /// Limpia solo la caché de tienda activa (por ejemplo al cambiar de tienda en modo cliente)
  /// sin cerrar la sesión de notificaciones push.
  static void limpiarEstadoTienda() {
    activeSecretaryAdminId = null;
    activeSecretaryAdminUid = null;
    activeSecretaryNombreEmprendimiento = null;
    activeSecretaryAdminNombre = null;
    activeStoreCodigoLive = null;
    _ultimoAdminResuelto = null;
    _notificarCambioSesion();
  }

  /// Limpia la sesión completa al cerrar sesión de usuario.
  static void limpiarCache() {
    activeOwnerAdminId = null;
    activeOwnerUid = null;
    activeSecretaryAdminId = null;
    activeSecretaryAdminUid = null;
    activeSecretaryNombreEmprendimiento = null;
    activeSecretaryAdminNombre = null;
    activeStoreCodigoLive = null;
    _ultimoAdminResuelto = null;
    _tiendasSincronizadas.clear();
    _notificarCambioSesion();
    unawaited(OneSignalService.cerrarSesion());
  }

  // Identificador del usuario que inició sesión.
  static String? get uid => FirebaseAuth.instance.currentUser?.uid;

  /// Devuelve el adminId principal del emprendimiento activo:
  /// - Si hay sesión de secretario activa, devuelve activeSecretaryAdminId.
  /// - Si hay sesión de administrador activa, devuelve activeOwnerAdminId.
  /// - Como respaldo final, devuelve el uid actual.
  static String get activeAdminId {
    if (activeSecretaryAdminId != null && activeSecretaryAdminId!.isNotEmpty) {
      return activeSecretaryAdminId!;
    }
    if (activeOwnerAdminId != null && activeOwnerAdminId!.isNotEmpty) {
      return activeOwnerAdminId!;
    }
    return uid ?? '';
  }

  /// Conjunto de todos los identificadores válidos del emprendimiento activo
  /// (tanto `AdminNNN_...` como el `uid` de Firebase Auth del emprendedor).
  static Set<String> get activeStoreIds {
    final ids = <String>{};
    if (activeSecretaryAdminId != null && activeSecretaryAdminId!.isNotEmpty) {
      ids.add(activeSecretaryAdminId!.trim());
      if (activeSecretaryAdminUid != null &&
          activeSecretaryAdminUid!.isNotEmpty) {
        ids.add(activeSecretaryAdminUid!.trim());
      }
      return ids;
    }

    if (activeOwnerAdminId != null && activeOwnerAdminId!.isNotEmpty) {
      ids.add(activeOwnerAdminId!.trim());
    }
    if (activeOwnerUid != null && activeOwnerUid!.isNotEmpty) {
      ids.add(activeOwnerUid!.trim());
    }
    final currentUid = uid?.trim() ?? '';
    if (currentUid.isNotEmpty) {
      ids.add(currentUid);
    }
    return ids;
  }

  /// Indica si un cliente está activo (retrocompatible: sin campo `activo` se trata como activo).
  static bool clienteEstaActivo(Map<String, dynamic> data) {
    if (data['activo'] == false) return false;
    final estadoAsoc =
        data['estadoAsociacion']?.toString().trim().toLowerCase() ?? '';
    if (estadoAsoc == 'desasociado') return false;
    return true;
  }

  /// Determina si un documento de cliente pertenece al emprendimiento indicado.
  static bool clientePerteneceATienda(
    Map<String, dynamic> data,
    String targetAdminId, {
    bool incluirDesasociados = false,
  }) {
    if (!incluirDesasociados && !clienteEstaActivo(data)) {
      return false;
    }
    final targetLimpio = targetAdminId.trim();
    final idsValidos = <String>{
      if (targetLimpio.isNotEmpty) targetLimpio,
    };

    // Si se está consultando por el emprendimiento activo, incluir todos sus IDs equivalentes
    final activos = activeStoreIds;
    if (targetLimpio.isEmpty || activos.contains(targetLimpio)) {
      idsValidos.addAll(activos);
    }

    if (idsValidos.isEmpty) return false;

    final admId = data['adminId']?.toString().trim() ?? '';
    if (admId.isNotEmpty && idsValidos.contains(admId)) return true;

    final adminIds = data['adminIds'];
    if (adminIds is List) {
      for (final item in adminIds) {
        final s = item?.toString().trim() ?? '';
        if (s.isNotEmpty && idsValidos.contains(s)) return true;
      }
    }

    // Respaldo adicional por código Live activo del emprendimiento
    final codTienda = activeStoreCodigoLive?.trim().toUpperCase() ?? '';
    if (codTienda.isNotEmpty && activos.intersection(idsValidos).isNotEmpty) {
      final codCliente = data['codigoLive']?.toString().trim().toUpperCase() ?? '';
      if (codCliente.isNotEmpty && codCliente == codTienda) {
        return true;
      }
    }

    return false;
  }

  /// Resuelve en segundo plano los IDs equivalentes del administrador (`AdminNNN_...` y `uid`)
  /// y su `codigoLive`, y sincroniza fichas de clientes que ya hayan escaneado el QR.
  static Future<void> _resolverDetallesTiendaYSincronizar(
    String adminIdBase, {
    required bool esSecretario,
  }) async {
    if (adminIdBase.isEmpty) return;
    final llave = '${esSecretario ? "sec" : "adm"}:$adminIdBase';
    if (_ultimoAdminResuelto == llave &&
        _tiendasSincronizadas.contains(adminIdBase)) {
      return;
    }
    _ultimoAdminResuelto = llave;

    try {
      String canonicalAdminId = adminIdBase;
      String adminUid = '';
      String codigoLive = activeStoreCodigoLive ?? '';

      final docDirecto =
          await _db.collection('emprendedores').doc(adminIdBase).get();
      if (docDirecto.exists) {
        final d = docDirecto.data() ?? {};
        adminUid =
            d['uid']?.toString().trim() ?? d['firebaseUid']?.toString().trim() ?? '';
        final cod = d['codigoLive']?.toString().trim().toUpperCase() ?? '';
        if (cod.isNotEmpty) codigoLive = cod;
      }

      // Si adminIdBase era un UID de Auth (o docDirecto no tenía id AdminNNN_), buscar por uid
      final snapPorUid = await _db
          .collection('emprendedores')
          .where('uid', isEqualTo: adminUid.isNotEmpty ? adminUid : adminIdBase)
          .get();
      for (final doc in snapPorUid.docs) {
        final d = doc.data();
        if (doc.id.startsWith('Admin') || canonicalAdminId == adminUid) {
          canonicalAdminId = doc.id;
        }
        final u = d['uid']?.toString().trim() ?? '';
        if (u.isNotEmpty) adminUid = u;
        final cod = d['codigoLive']?.toString().trim().toUpperCase() ?? '';
        if (cod.isNotEmpty && codigoLive.isEmpty) codigoLive = cod;
      }

      if (adminUid.isEmpty && !esSecretario) {
        adminUid = uid ?? '';
      }

      if (adminUid.isNotEmpty) {
        final uDoc = await _db.collection('usuarios').doc(adminUid).get();
        final uData = uDoc.data() ?? {};
        final admFromUser = uData['adminId']?.toString().trim() ?? '';
        if (admFromUser.isNotEmpty && canonicalAdminId == adminUid) {
          canonicalAdminId = admFromUser;
        }
        final codUser =
            uData['codigoLive']?.toString().trim().toUpperCase() ?? '';
        if (codUser.isNotEmpty && codigoLive.isEmpty) codigoLive = codUser;
      }

      bool huboCambio = false;
      if (esSecretario) {
        if (canonicalAdminId.isNotEmpty &&
            activeSecretaryAdminId != canonicalAdminId) {
          activeSecretaryAdminId = canonicalAdminId;
          huboCambio = true;
        }
        if (adminUid.isNotEmpty && activeSecretaryAdminUid != adminUid) {
          activeSecretaryAdminUid = adminUid;
          huboCambio = true;
        }
      } else {
        if (canonicalAdminId.isNotEmpty &&
            activeOwnerAdminId != canonicalAdminId) {
          activeOwnerAdminId = canonicalAdminId;
          huboCambio = true;
        }
        if (adminUid.isNotEmpty && activeOwnerUid != adminUid) {
          activeOwnerUid = adminUid;
          huboCambio = true;
        }
      }

      if (codigoLive.isNotEmpty && activeStoreCodigoLive != codigoLive) {
        activeStoreCodigoLive = codigoLive;
        huboCambio = true;
      }

      if (huboCambio) {
        _notificarCambioSesion();
      }

      final storeIds = <String>{
        adminIdBase,
        if (canonicalAdminId.isNotEmpty) canonicalAdminId,
        if (adminUid.isNotEmpty) adminUid,
      };

      if (!_tiendasSincronizadas.contains(canonicalAdminId)) {
        _tiendasSincronizadas.add(canonicalAdminId);
        await sincronizarClientesVinculadosTienda(
          storeIds: storeIds,
          canonicalAdminId: canonicalAdminId,
          codigoLive: codigoLive,
        );
      }
    } catch (_) {}
  }

  /// Reconcilia usuarios clientes que ya escanearon el QR o ingresaron código
  /// para garantizar que todos tengan su ficha completa y visible en `clientes`.
  static Future<void> sincronizarClientesVinculadosTienda({
    required Set<String> storeIds,
    required String canonicalAdminId,
    String codigoLive = '',
  }) async {
    if (storeIds.isEmpty || canonicalAdminId.isEmpty) return;

    try {
      final usuariosSnap = await _db
          .collection('usuarios')
          .where('rol', isEqualTo: 'cliente')
          .get();
      final clientesSnap = await _db.collection('clientes').get();

      final clientesPorUid = <String, List<QueryDocumentSnapshot<Map<String, dynamic>>>>{};
      final clientesPorId = <String, QueryDocumentSnapshot<Map<String, dynamic>>>{};

      for (final cDoc in clientesSnap.docs) {
        clientesPorId[cDoc.id] = cDoc;
        final cUid = (cDoc.data()['uid'] ?? cDoc.data()['firebaseUid'] ?? '')
            .toString()
            .trim();
        if (cUid.isNotEmpty) {
          clientesPorUid.putIfAbsent(cUid, () => []).add(cDoc);
        }
      }

      final codUpper = codigoLive.trim().toUpperCase();

      for (final uDoc in usuariosSnap.docs) {
        final uData = uDoc.data();
        final clientUid = uDoc.id;

        final uAdminId = uData['adminId']?.toString().trim() ?? '';
        final uAdminIds = (uData['adminIds'] is List)
            ? (uData['adminIds'] as List)
                .map((e) => e?.toString().trim() ?? '')
                .where((s) => s.isNotEmpty)
                .toSet()
            : <String>{};
        final uCod = uData['codigoLive']?.toString().trim().toUpperCase() ?? '';

        final coincide = (uAdminId.isNotEmpty && storeIds.contains(uAdminId)) ||
            uAdminIds.intersection(storeIds).isNotEmpty ||
            (codUpper.isNotEmpty && uCod.isNotEmpty && uCod == codUpper);

        if (!coincide) continue;

        final nom = uData['nombre']?.toString().trim() ?? '';
        final ape = uData['apellido']?.toString().trim() ?? '';
        final nombreCompleto = [nom, ape]
            .where((s) => s.isNotEmpty)
            .join(' ')
            .trim();
        final nombreFinal = nombreCompleto.isNotEmpty
            ? nombreCompleto
            : (uData['correo']?.toString().split('@').first ?? 'Cliente');
        final telefono = uData['telefono']?.toString().trim() ?? '';
        final correo = uData['correo']?.toString().trim() ?? '';
        final direccion = uData['direccion']?.toString().trim() ?? '';
        final fotoUrl = uData['fotoUrl']?.toString().trim() ?? '';
        final clienteDocIdPref = uData['clienteDocId']?.toString().trim() ?? '';

        final docsExistentes = <QueryDocumentSnapshot<Map<String, dynamic>>>[
          ...(clientesPorUid[clientUid] ?? const []),
        ];
        if (clienteDocIdPref.isNotEmpty &&
            clientesPorId.containsKey(clienteDocIdPref) &&
            !docsExistentes.any((d) => d.id == clienteDocIdPref)) {
          docsExistentes.add(clientesPorId[clienteDocIdPref]!);
        }
        if (clientesPorId.containsKey(clientUid) &&
            !docsExistentes.any((d) => d.id == clientUid)) {
          docsExistentes.add(clientesPorId[clientUid]!);
        }

        // Preferir ficha cliNNN_ existente
        QueryDocumentSnapshot<Map<String, dynamic>>? docPrincipal;
        for (final d in docsExistentes) {
          if (d.id.toLowerCase().startsWith('cli')) {
            docPrincipal = d;
            break;
          }
        }
        docPrincipal ??= docsExistentes.isNotEmpty ? docsExistentes.first : null;

        final todosIdsAdmin = storeIds.where((s) => s.isNotEmpty).toList();

        if (docPrincipal != null) {
          final dActual = docPrincipal.data();
          final nombreActual = dActual['nombre']?.toString().trim() ?? '';
          final uidActual = dActual['uid']?.toString().trim() ?? '';
          final adminIdsActuales = (dActual['adminIds'] is List)
              ? (dActual['adminIds'] as List)
                  .map((e) => e?.toString().trim() ?? '')
                  .toSet()
              : <String>{};

          final faltaAdmin =
              !adminIdsActuales.contains(canonicalAdminId) &&
              dActual['adminId']?.toString().trim() != canonicalAdminId;
          final faltaNombre =
              nombreActual.isEmpty || nombreActual == 'Sin nombre';
          final faltaUid = uidActual.isEmpty;

          if (faltaAdmin || faltaNombre || faltaUid) {
            final upd = <String, dynamic>{
              'uid': clientUid,
              'firebaseUid': clientUid,
              'adminIds': FieldValue.arrayUnion(todosIdsAdmin),
            };
            if ((dActual['adminId']?.toString().trim() ?? '').isEmpty ||
                storeIds.contains(dActual['adminId']?.toString().trim())) {
              upd['adminId'] = canonicalAdminId;
            }
            if (faltaNombre) upd['nombre'] = nombreFinal;
            if ((dActual['telefono']?.toString().trim() ?? '').isEmpty &&
                telefono.isNotEmpty) {
              upd['telefono'] = telefono;
            }
            if ((dActual['correo']?.toString().trim() ?? '').isEmpty &&
                correo.isNotEmpty) {
              upd['correo'] = correo;
            }
            if ((dActual['direccion']?.toString().trim() ?? '').isEmpty &&
                direccion.isNotEmpty) {
              upd['direccion'] = direccion;
            }
            await docPrincipal.reference.set(upd, SetOptions(merge: true));
          }

          // Si existía además un documento duplicado con ID == clientUid sin código cliNNN_, limpiarlo
          for (final otro in docsExistentes) {
            if (otro.id != docPrincipal.id && otro.id == clientUid) {
              await otro.reference.set({
                'adminId': '',
                'adminIds': FieldValue.arrayRemove(todosIdsAdmin),
                'codigoLive': '',
              }, SetOptions(merge: true));
            }
          }
        } else {
          // Crear ficha completa en clientes si no tenía ninguna
          final nuevoId = await IdService.generarIdCliente(nombreFinal);
          await _db.collection('clientes').doc(nuevoId).set({
            'id': nuevoId,
            'codigo': nuevoId,
            'uid': clientUid,
            'firebaseUid': clientUid,
            'nombre': nombreFinal,
            'telefono': telefono,
            'correo': correo,
            'direccion': direccion,
            'fotoUrl': fotoUrl,
            'adminId': canonicalAdminId,
            'adminIds': todosIdsAdmin,
            'secretarioId': uData['secretarioId']?.toString() ?? '',
            'codigoLive': uData['codigoLive']?.toString() ?? codigoLive,
            'saldoPendiente': 0.0,
            'totalCompras': 0.0,
            'totalPagado': 0.0,
            'creadoEn': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));

          await uDoc.reference.set({
            'clienteDocId': nuevoId,
          }, SetOptions(merge: true));
        }
      }
    } catch (_) {}
  }

  /// Vincula de forma atómica al usuario cliente actual con un emprendimiento
  /// (usado al escanear QR, ingresar código único o activar tienda).
  static Future<void> vincularUsuarioActualATienda({
    required String adminId,
    String adminAuthUid = '',
    String secretarioId = '',
    required String codigoLive,
    String? nombreEmprendimiento,
    String? adminNombre,
    bool registrarEnMisTiendas = true,
  }) async {
    final currentUser = FirebaseAuth.instance.currentUser;
    final currentUid = currentUser?.uid;
    if (currentUid == null || currentUid.isEmpty) {
      throw Exception('No hay sesión activa.');
    }

    String canonicalAdminId = adminId.trim();
    String resolvedAdminUid = adminAuthUid.trim();

    // Resolver tanto AdminNNN_ como el UID de Firebase del emprendedor
    if (canonicalAdminId.isNotEmpty) {
      try {
        final admDoc =
            await _db.collection('emprendedores').doc(canonicalAdminId).get();
        if (admDoc.exists) {
          final d = admDoc.data() ?? {};
          final u = d['uid']?.toString().trim() ??
              d['firebaseUid']?.toString().trim() ??
              '';
          if (u.isNotEmpty) resolvedAdminUid = u;
        }
        final snapPorUid = await _db
            .collection('emprendedores')
            .where(
              'uid',
              isEqualTo:
                  resolvedAdminUid.isNotEmpty ? resolvedAdminUid : canonicalAdminId,
            )
            .get();
        for (final doc in snapPorUid.docs) {
          if (doc.id.startsWith('Admin')) {
            canonicalAdminId = doc.id;
          }
          final u = doc.data()['uid']?.toString().trim() ?? '';
          if (u.isNotEmpty) resolvedAdminUid = u;
        }
      } catch (_) {}
    }

    final todosIdsTienda = <String>{
      if (canonicalAdminId.isNotEmpty) canonicalAdminId,
      if (adminId.trim().isNotEmpty) adminId.trim(),
      if (resolvedAdminUid.isNotEmpty) resolvedAdminUid,
    }.toList();

    // Obtener datos personales del usuario actual para asegurar ficha completa en 'clientes'
    final userDoc = await _db.collection('usuarios').doc(currentUid).get();
    final userData = userDoc.data() ?? {};
    final nom = userData['nombre']?.toString().trim() ?? '';
    final ape = userData['apellido']?.toString().trim() ?? '';
    String nombreCompleto =
        [nom, ape].where((s) => s.isNotEmpty).join(' ').trim();
    if (nombreCompleto.isEmpty) {
      nombreCompleto = currentUser?.displayName?.trim() ?? '';
    }
    if (nombreCompleto.isEmpty) {
      nombreCompleto =
          (userData['correo'] ?? currentUser?.email ?? 'Cliente')
              .toString()
              .split('@')
              .first;
    }
    final telefono = userData['telefono']?.toString().trim() ??
        currentUser?.phoneNumber?.trim() ??
        '';
    final correo =
        userData['correo']?.toString().trim() ?? currentUser?.email?.trim() ?? '';
    final direccion = userData['direccion']?.toString().trim() ?? '';
    final fotoUrl = userData['fotoUrl']?.toString().trim() ??
        currentUser?.photoURL?.trim() ??
        '';
    final clienteDocIdPref = userData['clienteDocId']?.toString().trim() ?? '';

    final actualizacionUsuario = <String, dynamic>{
      'adminId': canonicalAdminId,
      'secretarioId': secretarioId,
      'codigoLive': codigoLive,
      if (todosIdsTienda.isNotEmpty)
        'adminIds': FieldValue.arrayUnion(todosIdsTienda),
    };

    // Buscar documentos existentes en 'clientes' para este usuario
    final qPorUid = await _db
        .collection('clientes')
        .where('uid', isEqualTo: currentUid)
        .get();
    final docsEncontrados = <String, DocumentSnapshot<Map<String, dynamic>>>{
      for (final d in qPorUid.docs) d.id: d,
    };

    if (clienteDocIdPref.isNotEmpty &&
        !docsEncontrados.containsKey(clienteDocIdPref)) {
      final docPref =
          await _db.collection('clientes').doc(clienteDocIdPref).get();
      if (docPref.exists) docsEncontrados[docPref.id] = docPref;
    }

    if (!docsEncontrados.containsKey(currentUid)) {
      final docDirecto = await _db.collection('clientes').doc(currentUid).get();
      if (docDirecto.exists) docsEncontrados[docDirecto.id] = docDirecto;
    }

    // Elegir la ficha específica de ESTE emprendimiento (nunca reutilizar la ficha de otro negocio)
    bool fichaPerteneceATiendaActual(Map<String, dynamic> data) {
      final fAdmin = data['adminId']?.toString().trim() ?? '';
      if (fAdmin.isNotEmpty) {
        return todosIdsTienda.contains(fAdmin);
      }
      final rawIds = data['adminIds'];
      if (rawIds is List && rawIds.isNotEmpty) {
        for (final id in rawIds) {
          if (todosIdsTienda.contains(id?.toString().trim() ?? '')) {
            return true;
          }
        }
        return false;
      }
      return true;
    }

    final fichasDeEstaTienda = docsEncontrados.values
        .where((d) => fichaPerteneceATiendaActual(d.data() ?? const {}))
        .toList();

    DocumentSnapshot<Map<String, dynamic>>? docPrincipal;
    for (final d in fichasDeEstaTienda) {
      if (d.id.toLowerCase().startsWith('cli')) {
        docPrincipal = d;
        break;
      }
    }
    docPrincipal ??=
        fichasDeEstaTienda.isNotEmpty ? fichasDeEstaTienda.first : null;

    final lote = _db.batch();
    String clienteDocIdFinal = '';

    if (docPrincipal != null) {
      clienteDocIdFinal = docPrincipal.id;
      final dActual = docPrincipal.data() ?? {};
      final datosFicha = <String, dynamic>{
        'uid': currentUid,
        'firebaseUid': currentUid,
        'adminId': canonicalAdminId,
        'secretarioId': secretarioId,
        'codigoLive': codigoLive,
        if (todosIdsTienda.isNotEmpty)
          'adminIds': FieldValue.arrayUnion(todosIdsTienda),
      };
      final nomActual = dActual['nombre']?.toString().trim() ?? '';
      if (nomActual.isEmpty || nomActual == 'Sin nombre') {
        datosFicha['nombre'] = nombreCompleto;
      }
      if ((dActual['telefono']?.toString().trim() ?? '').isEmpty &&
          telefono.isNotEmpty) {
        datosFicha['telefono'] = telefono;
      }
      if ((dActual['correo']?.toString().trim() ?? '').isEmpty &&
          correo.isNotEmpty) {
        datosFicha['correo'] = correo;
      }
      if ((dActual['direccion']?.toString().trim() ?? '').isEmpty &&
          direccion.isNotEmpty) {
        datosFicha['direccion'] = direccion;
      }
      lote.set(docPrincipal.reference, datosFicha, SetOptions(merge: true));
      actualizacionUsuario['clienteDocId'] = docPrincipal.id;

      // Limpiar posibles duplicados huérfanos con docId == currentUid
      for (final otro in docsEncontrados.values) {
        if (otro.id != docPrincipal.id && otro.id == currentUid) {
          lote.set(
            otro.reference,
            {
              'adminId': '',
              'codigoLive': '',
              if (todosIdsTienda.isNotEmpty)
                'adminIds': FieldValue.arrayRemove(todosIdsTienda),
            },
            SetOptions(merge: true),
          );
        }
      }
    } else {
      final nuevoIdCliente = await IdService.generarIdCliente(nombreCompleto);
      clienteDocIdFinal = nuevoIdCliente;
      lote.set(
        _db.collection('clientes').doc(nuevoIdCliente),
        {
          'id': nuevoIdCliente,
          'codigo': nuevoIdCliente,
          'uid': currentUid,
          'firebaseUid': currentUid,
          'nombre': nombreCompleto,
          'telefono': telefono,
          'correo': correo,
          'direccion': direccion,
          'fotoUrl': fotoUrl,
          'adminId': canonicalAdminId,
          'adminIds': todosIdsTienda,
          'secretarioId': secretarioId,
          'codigoLive': codigoLive,
          'activo': true,
          'saldoPendiente': 0.0,
          'totalCompras': 0.0,
          'totalPagado': 0.0,
          'creadoEn': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );
      actualizacionUsuario['clienteDocId'] = nuevoIdCliente;
    }

    lote.set(
      _db.collection('usuarios').doc(currentUid),
      actualizacionUsuario,
      SetOptions(merge: true),
    );

    final claveTienda =
        canonicalAdminId.isNotEmpty ? canonicalAdminId : secretarioId;
    if (registrarEnMisTiendas && claveTienda.isNotEmpty) {
      lote.set(
        _db
            .collection('usuarios')
            .doc(currentUid)
            .collection('mis_tiendas')
            .doc(claveTienda),
        {
          'adminId': canonicalAdminId.isNotEmpty ? canonicalAdminId : claveTienda,
          if (clienteDocIdFinal.isNotEmpty) 'clienteDocId': clienteDocIdFinal,
          if (nombreEmprendimiento != null && nombreEmprendimiento.isNotEmpty)
            'nombreEmprendimiento': nombreEmprendimiento,
          if (adminNombre != null && adminNombre.isNotEmpty)
            'adminNombre': adminNombre,
          'codigoLive': codigoLive,
          'secretarioId': secretarioId,
          'fecha_asociacion': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );
    }

    await lote.commit();
    limpiarEstadoTienda();
  }

  // ============================================================
  // CLIENTES
  // ============================================================

  // Busca la ficha del cliente vinculado a la tienda activa de la cuenta actual en tiempo real.
  static Stream<Map<String, dynamic>?> clienteActual() {
    final usuarioId = uid;

    if (usuarioId == null || usuarioId.isEmpty) {
      return Stream.value(null);
    }

    return _db
        .collection('usuarios')
        .doc(usuarioId)
        .snapshots()
        .asyncExpand((userSnap) {
          final userData = userSnap.data() ?? const <String, dynamic>{};
          final activeStoreAdminId =
              userData['adminId']?.toString().trim() ?? '';
          final preferredDocId =
              userData['clienteDocId']?.toString().trim() ?? '';

          return _db
              .collection('clientes')
              .where('uid', isEqualTo: usuarioId)
              .snapshots()
              .map((resultado) {
                final activos = resultado.docs
                    .where((d) => clienteEstaActivo(d.data()))
                    .toList();
                if (activos.isEmpty) return null;

                QueryDocumentSnapshot<Map<String, dynamic>>? seleccionado;

                if (activeStoreAdminId.isNotEmpty) {
                  final deTienda = activos
                      .where(
                        (d) => clientePerteneceATienda(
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

                final documento = seleccionado ?? activos.first;
                return {...documento.data(), 'id': documento.id};
              });
        });
  }

  // Obtiene los clientes del emprendimiento activo para el módulo de secretaria/admin.
  static Stream<List<Map<String, dynamic>>> todosLosClientes() {
    final adminIdActivo = activeAdminId;
    return _db.collection('clientes').snapshots().map((resultado) {
      return resultado.docs
          .where((documento) =>
              clientePerteneceATienda(documento.data(), adminIdActivo))
          .map((documento) => {...documento.data(), 'id': documento.id})
          .toList();
    });
  }

  // Registra una nueva ficha comercial con identificador consecutivo cliNNN_NombreApellido.
  static Future<String> registrarCliente({
    required String nombre,
    required String telefono,
    String direccion = '',
    String? uidCliente,
    String correo = '',
    String? adminId,
  }) async {
    final nombreLimpio = nombre.trim();
    final telefonoLimpio = telefono.trim();

    if (nombreLimpio.isEmpty || telefonoLimpio.isEmpty) {
      throw ArgumentError(
        'El nombre y el teléfono del cliente son obligatorios.',
      );
    }

    final idCliente = await IdService.generarIdCliente(nombreLimpio);

    String adminIdFinal =
        (adminId != null && adminId.isNotEmpty) ? adminId : activeAdminId;
    final idsTienda = <String>{
      if (adminIdFinal.isNotEmpty) adminIdFinal,
      if (adminIdFinal.isEmpty || activeStoreIds.contains(adminIdFinal))
        ...activeStoreIds,
    }.toList();

    final referencia = _db.collection('clientes').doc(idCliente);

    await referencia.set({
      'id': idCliente,
      'codigo': idCliente,
      'nombre': nombreLimpio,
      'telefono': telefonoLimpio,
      'direccion': direccion.trim(),
      'correo': correo.trim(),
      'uid': uidCliente ?? '',
      'firebaseUid': uidCliente ?? '',
      'adminId': adminIdFinal,
      'adminIds': idsTienda,
      'saldoPendiente': 0.0,
      'totalCompras': 0.0,
      'totalPagado': 0.0,
      'creadoEn': FieldValue.serverTimestamp(),
    });

    return idCliente;
  }

  // Actualiza los datos personales de un cliente en Firestore y Firebase Auth.
  static Future<void> actualizarCliente({
    required String clienteId,
    required String nombre,
    required String telefono,
    required String direccion,
    double? latitud,
    double? longitud,
  }) async {
    final nombreLimpio = nombre.trim();
    final telefonoLimpio = telefono.trim();
    final direccionLimpia = direccion.trim();

    if (nombreLimpio.isEmpty || telefonoLimpio.isEmpty) {
      throw ArgumentError(
        'El nombre y el teléfono son obligatorios.',
      );
    }

    final payload = <String, dynamic>{
      'nombre': nombreLimpio,
      'telefono': telefonoLimpio,
      'direccion': direccionLimpia,
      'actualizadoEn': FieldValue.serverTimestamp(),
    };
    if (latitud != null) {
      payload['latitud'] = latitud;
      payload['latitudTienda'] = latitud;
    }
    if (longitud != null) {
      payload['longitud'] = longitud;
      payload['longitudTienda'] = longitud;
    }

    // 1. Actualizar documento en la colección 'clientes'
    await _db.collection('clientes').doc(clienteId).update(payload);

    // 2. Sincronizar también en la colección 'usuarios' si existe UID
    final usuarioId = uid;
    if (usuarioId != null) {
      try {
        await _db
            .collection('usuarios')
            .doc(usuarioId)
            .set(payload, SetOptions(merge: true));
      } catch (_) {}

      // 3. Actualizar el displayName en Firebase Auth
      try {
        await FirebaseAuth.instance.currentUser?.updateDisplayName(nombreLimpio);
      } catch (_) {}
    }
  }

  // ============================================================
  // COMPRAS
  // ============================================================

  // Obtiene las compras de un cliente específico en tiempo real directamente de Firestore.
  // Si se indica `adminId`, filtra estrictamente las compras pertenecientes a ese emprendimiento.
  static Stream<List<Map<String, dynamic>>> compras(
    String clienteId, {
    String? adminId,
  }) {
    if (clienteId.trim().isEmpty) return Stream.value(const []);
    final targetAdmin = adminId?.trim() ?? '';

    return _db
        .collection('compras')
        .where('clienteId', isEqualTo: clienteId.trim())
        .snapshots()
        .map((resultado) {
          final lista = resultado.docs
              .map((documento) => {...documento.data(), 'id': documento.id})
              .where((item) {
                if (targetAdmin.isEmpty) return true;
                final itemAdmin = item['adminId']?.toString().trim() ?? '';
                return itemAdmin.isEmpty || itemAdmin == targetAdmin;
              })
              .toList();

          lista.sort((a, b) => fecha(b['fecha']).compareTo(fecha(a['fecha'])));

          return lista;
        });
  }

  // Registra una compra para un cliente con ID consecutivo VentNNN y trazabilidad completa.
  static Future<String> registrarCompra({
    required String clienteId,
    required String prendaNombre,
    required double precioUnitario,
    required int cantidad,
    String? prendaId,
    String? jornadaId,
  }) async {
    if (clienteId.trim().isEmpty ||
        prendaNombre.trim().isEmpty ||
        precioUnitario <= 0 ||
        cantidad <= 0) {
      throw ArgumentError(
        'Revisa el cliente, la prenda, el precio y la cantidad.',
      );
    }

    final meta = await obtenerMetadatosVenta(clienteId);
    final adminId = meta['adminId']?.toString() ?? '';
    final idVenta = await IdService.generarIdCompra(adminId: adminId);
    final referencia = _db.collection('compras').doc(idVenta);

    final jornadaFinal = jornadaId ?? meta['jornadaId'];

    await referencia.set({
      'id': idVenta,
      'codigo': idVenta,
      'clienteId': clienteId,
      'prendaId': prendaId,
      'prendaNombre': prendaNombre.trim(),
      'prenda': prendaNombre.trim(),
      'precioUnitario': precioUnitario,
      'precio': precioUnitario,
      'cantidad': cantidad,
      'subtotal': precioUnitario * cantidad,
      'total': precioUnitario * cantidad,
      'jornadaId': jornadaFinal,
      'fecha': FieldValue.serverTimestamp(),
      ...meta,
    });

    unawaited(
      SaleNotificationService.notificarVentaRegistrada(
        clienteId: clienteId,
        ventaIds: [idVenta],
      ),
    );

    return idVenta;
  }

  // ============================================================
  // PAGOS
  // ============================================================

  // Obtiene los pagos de un cliente específico en tiempo real directamente de Firestore.
  // Si se indica `adminId`, filtra estrictamente los pagos pertenecientes a ese emprendimiento.
  static Stream<List<Map<String, dynamic>>> pagos(
    String clienteId, {
    String? adminId,
  }) {
    if (clienteId.trim().isEmpty) return Stream.value(const []);
    final targetAdmin = adminId?.trim() ?? '';

    return _db
        .collection('pagos')
        .where('clienteId', isEqualTo: clienteId.trim())
        .snapshots()
        .map((resultado) {
          final lista = resultado.docs
              .map((documento) => {...documento.data(), 'id': documento.id})
              .where((item) {
                if (targetAdmin.isEmpty) return true;
                final itemAdmin = item['adminId']?.toString().trim() ?? '';
                return itemAdmin.isEmpty || itemAdmin == targetAdmin;
              })
              .toList();

          lista.sort((a, b) => fecha(b['fecha']).compareTo(fecha(a['fecha'])));

          return lista;
        });
  }

  // Registra un abono para un cliente con ID consecutivo PagoNNN y trazabilidad de recaudación.
  static Future<String> registrarPago({
    required String clienteId,
    required double monto,
    String observacion = '',
    String formaPago = 'Efectivo',
    String? jornadaId,
  }) async {
    if (clienteId.trim().isEmpty || monto <= 0) {
      throw ArgumentError(
        'Selecciona un cliente e introduce un monto positivo.',
      );
    }

    final meta = await obtenerMetadatosPago(clienteId);
    final adminId = meta['adminId']?.toString() ?? '';
    final idPago = await IdService.generarIdPago(adminId: adminId);

    final jornadaFinal = jornadaId ?? meta['jornadaId'];

    await _db.collection('pagos').doc(idPago).set({
      'id': idPago,
      'codigo': idPago,
      'clienteId': clienteId,
      'monto': monto,
      'formaPago': formaPago,
      'metodoPago': formaPago,
      'observacion': observacion.trim(),
      'jornadaId': jornadaFinal,
      'fecha': FieldValue.serverTimestamp(),
      ...meta,
    });

    try {
      await ComprobanteService.notificarPagoRegistradoFlujoA(
        clienteId: clienteId,
        pagoId: idPago,
        monto: monto,
        adminId: adminId,
      );
    } catch (_) {}

    return idPago;
  }

  /// Verifica si un usuario (`uid`) fue desasociado previamente de una tienda (`adminId`).
  /// Retorna el motivo si está restringido, o `null` si puede vincularse.
  static Future<String?> verificarBloqueoDesasociacion({
    required String uid,
    required String adminId,
  }) async {
    final uidLimpio = uid.trim();
    final adminLimpio = adminId.trim();
    if (uidLimpio.isEmpty || adminLimpio.isEmpty) return null;

    try {
      final qClientes = await _db
          .collection('clientes')
          .where('uid', isEqualTo: uidLimpio)
          .get();
      for (final doc in qClientes.docs) {
        final d = doc.data();
        final pertenece = d['adminId']?.toString().trim() == adminLimpio ||
            (d['adminIds'] is List &&
                (d['adminIds'] as List)
                    .map((e) => e.toString().trim())
                    .contains(adminLimpio));
        if (pertenece && !clienteEstaActivo(d)) {
          return d['motivoDesasociacion']?.toString().trim() ?? '';
        }
      }

      final tiendaDoc = await _db
          .collection('usuarios')
          .doc(uidLimpio)
          .collection('mis_tiendas')
          .doc(adminLimpio)
          .get();
      if (tiendaDoc.exists && tiendaDoc.data() != null) {
        final d = tiendaDoc.data()!;
        if (!clienteEstaActivo(d)) {
          return d['motivoDesasociacion']?.toString().trim() ?? '';
        }
      }
    } catch (_) {}

    return null;
  }

  /// Desasocia un cliente de un emprendimiento preservando íntegramente su
  /// historial comercial (`clientes`, `compras`, `pagos`, `comprobantes_pago`).
  static Future<void> desasociarClienteDelEmprendimiento({
    required String clienteId,
    required String motivo,
    String? adminIdOpcional,
  }) async {
    final motivoLimpio = motivo.trim();
    if (motivoLimpio.length < 5) {
      throw ArgumentError(
        'El motivo de desasociación debe tener al menos 5 caracteres.',
      );
    }

    final user = FirebaseAuth.instance.currentUser;
    final respUid = user?.uid ?? '';
    String respNombre = user?.displayName?.trim() ?? '';
    String respRol = 'secretaria';
    String targetAdminId =
        (adminIdOpcional != null && adminIdOpcional.trim().isNotEmpty)
            ? adminIdOpcional.trim()
            : activeAdminId;

    if (respUid.isNotEmpty) {
      try {
        final uDoc = await _db.collection('usuarios').doc(respUid).get();
        final uData = uDoc.data() ?? {};
        final nom = uData['nombre']?.toString().trim() ?? '';
        final ape = uData['apellido']?.toString().trim() ?? '';
        final full = [nom, ape].where((s) => s.isNotEmpty).join(' ');
        if (full.isNotEmpty) respNombre = full;

        final rawRol = uData['rol']?.toString().trim().toLowerCase() ?? '';
        if (rawRol == 'administrador' || rawRol == 'admin') {
          respRol = 'administrador';
          if (targetAdminId.isEmpty) {
            targetAdminId = uData['adminId']?.toString().trim() ?? respUid;
          }
        } else {
          if (targetAdminId.isEmpty) {
            targetAdminId = uData['adminId']?.toString().trim() ?? '';
          }
        }
      } catch (_) {}
    }

    if (respNombre.isEmpty) {
      respNombre =
          respRol == 'administrador' ? 'Administrador' : 'Secretario';
    }

    final clienteRef = _db.collection('clientes').doc(clienteId.trim());
    final clienteSnap = await clienteRef.get();
    final clienteData = clienteSnap.data() ?? {};
    final clienteUid =
        (clienteData['uid'] ?? clienteData['firebaseUid'] ?? '')
            .toString()
            .trim();
    if (targetAdminId.isEmpty) {
      targetAdminId = clienteData['adminId']?.toString().trim() ?? '';
    }

    await clienteRef.set({
      'activo': false,
      'estadoAsociacion': 'desasociado',
      'motivoDesasociacion': motivoLimpio,
      'desasociadoPorUid': respUid,
      'desasociadoPorNombre': respNombre,
      'desasociadoPorRol': respRol,
      'desasociadoEn': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    if (clienteUid.isNotEmpty && targetAdminId.isNotEmpty) {
      try {
        final misTiendasRef = _db
            .collection('usuarios')
            .doc(clienteUid)
            .collection('mis_tiendas');
        final snapTiendas = await misTiendasRef.get();
        bool actualizado = false;
        for (final doc in snapTiendas.docs) {
          final dAdmin = doc.data()['adminId']?.toString().trim() ?? '';
          if (doc.id == targetAdminId || dAdmin == targetAdminId) {
            await doc.reference.set({
              'activo': false,
              'estadoAsociacion': 'desasociado',
              'motivoDesasociacion': motivoLimpio,
              'desasociadoEn': FieldValue.serverTimestamp(),
            }, SetOptions(merge: true));
            actualizado = true;
          }
        }
        if (!actualizado) {
          await misTiendasRef.doc(targetAdminId).set({
            'adminId': targetAdminId,
            'activo': false,
            'estadoAsociacion': 'desasociado',
            'motivoDesasociacion': motivoLimpio,
            'desasociadoEn': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));
        }
      } catch (_) {}

      try {
        final uClienteDoc =
            await _db.collection('usuarios').doc(clienteUid).get();
        final uClienteData = uClienteDoc.data() ?? {};
        if (uClienteData['adminId']?.toString().trim() == targetAdminId) {
          await uClienteDoc.reference.set({
            'adminId': '',
            'codigoLive': '',
            'secretarioId': '',
          }, SetOptions(merge: true));
        }
      } catch (_) {}

      String nombreEmp = 'el emprendimiento';
      try {
        final empDoc =
            await _db.collection('emprendedores').doc(targetAdminId).get();
        final nom = (empDoc.data()?['nombreEmprendimiento'] ??
                empDoc.data()?['emprendimiento'] ??
                '')
            .toString()
            .trim();
        if (nom.isNotEmpty) nombreEmp = nom;
      } catch (_) {}

      try {
        await _db
            .collection('usuarios')
            .doc(clienteUid)
            .collection('notificaciones')
            .add({
          'tipo': 'cliente_desasociado',
          'estado': 'desasociado',
          'adminId': targetAdminId,
          'titulo': 'Acceso restringido en $nombreEmp',
          'mensaje':
              'Fuiste desasociado de $nombreEmp. Motivo: $motivoLimpio',
          'motivo': motivoLimpio,
          'leida': false,
          'creadoEn': FieldValue.serverTimestamp(),
        });
      } catch (_) {}
    }
  }

  // ============================================================
  // CÁLCULOS Y METADATOS DE TRAZABILIDAD
  // ============================================================

  /// Resuelve los metadatos de autoría, tienda (adminId) y jornada activa para vincular cada venta.
  static Future<Map<String, dynamic>> obtenerMetadatosVenta(String clienteId) async {
    final user = FirebaseAuth.instance.currentUser;
    final userUid = user?.uid ?? '';
    String adminId = activeSecretaryAdminId ?? '';
    String rolResponsable = 'secretario';
    String registradoPorNombre = user?.displayName ?? '';

    if (userUid.isNotEmpty) {
      try {
        final uDoc = await _db.collection('usuarios').doc(userUid).get();
        final uData = uDoc.data() ?? {};
        final rol = uData['rol']?.toString().toLowerCase() ?? '';
        final nom = uData['nombre']?.toString() ?? '';
        final ape = uData['apellido']?.toString() ?? '';
        final nComp = [nom, ape].where((s) => s.isNotEmpty).join(' ');
        if (nComp.isNotEmpty) registradoPorNombre = nComp;

        if (rol == 'administrador' || rol == 'admin') {
          rolResponsable = 'administrador';
          if (adminId.isEmpty) {
            adminId = uData['adminId']?.toString() ?? userUid;
          }
        } else {
          if (adminId.isEmpty) {
            adminId = uData['adminId']?.toString() ?? '';
          }
        }
      } catch (_) {}
    }

    if (adminId.isEmpty && clienteId.isNotEmpty) {
      try {
        final cDoc = await _db.collection('clientes').doc(clienteId).get();
        adminId = cDoc.data()?['adminId']?.toString() ?? '';
      } catch (_) {}
    }

    // Vincular jornada activa si existe para este emprendimiento
    String? jornadaId;
    if (adminId.isNotEmpty) {
      try {
        final jSnap = await _db
            .collection('jornadas')
            .where('adminId', isEqualTo: adminId)
            .where('estado', isEqualTo: 'activa')
            .limit(1)
            .get();
        if (jSnap.docs.isNotEmpty) {
          jornadaId = jSnap.docs.first.id;
        }
      } catch (_) {}
    }

    return {
      'adminId': adminId,
      'registradoPorId': userUid,
      'registradoPorNombre': registradoPorNombre.isNotEmpty
          ? registradoPorNombre
          : (rolResponsable == 'administrador' ? 'Emprendedor' : 'Secretario'),
      'rolResponsable': rolResponsable,
      'estado': 'confirmada',
      'jornadaId': jornadaId,
    };
  }

  /// Resuelve los metadatos de autoría y tienda para registrar pagos.
  static Future<Map<String, dynamic>> obtenerMetadatosPago(String clienteId) async {
    final user = FirebaseAuth.instance.currentUser;
    final userUid = user?.uid ?? '';
    String adminId = activeSecretaryAdminId ?? '';
    String rolResponsable = 'secretario';
    String recibidoPorNombre = user?.displayName ?? '';

    if (userUid.isNotEmpty) {
      try {
        final uDoc = await _db.collection('usuarios').doc(userUid).get();
        final uData = uDoc.data() ?? {};
        final rol = uData['rol']?.toString().toLowerCase() ?? '';
        final nom = uData['nombre']?.toString() ?? '';
        final ape = uData['apellido']?.toString() ?? '';
        final nComp = [nom, ape].where((s) => s.isNotEmpty).join(' ');
        if (nComp.isNotEmpty) recibidoPorNombre = nComp;

        if (rol == 'administrador' || rol == 'admin') {
          rolResponsable = 'administrador';
          if (adminId.isEmpty) {
            adminId = uData['adminId']?.toString() ?? userUid;
          }
        } else {
          if (adminId.isEmpty) {
            adminId = uData['adminId']?.toString() ?? '';
          }
        }
      } catch (_) {}
    }

    if (adminId.isEmpty && clienteId.isNotEmpty) {
      try {
        final cDoc = await _db.collection('clientes').doc(clienteId).get();
        adminId = cDoc.data()?['adminId']?.toString() ?? '';
      } catch (_) {}
    }

    // Vincular jornada activa si existe para este emprendimiento
    String? jornadaId;
    if (adminId.isNotEmpty) {
      try {
        final jSnap = await _db
            .collection('jornadas')
            .where('adminId', isEqualTo: adminId)
            .where('estado', isEqualTo: 'activa')
            .limit(1)
            .get();
        if (jSnap.docs.isNotEmpty) {
          jornadaId = jSnap.docs.first.id;
        }
      } catch (_) {}
    }

    return {
      'adminId': adminId,
      'recibidoPorId': userUid,
      'recibidoPorNombre': recibidoPorNombre.isNotEmpty
          ? recibidoPorNombre
          : (rolResponsable == 'administrador' ? 'Emprendedor' : 'Secretario'),
      'cobradoPorId': userUid,
      'cobradoPorNombre': recibidoPorNombre.isNotEmpty
          ? recibidoPorNombre
          : (rolResponsable == 'administrador' ? 'Emprendedor' : 'Secretario'),
      'rolResponsable': rolResponsable,
      'jornadaId': jornadaId,
    };
  }

  // Convierte los valores numéricos que devuelve Firestore.
  static double numero(dynamic valor) {
    if (valor is num) {
      return valor.toDouble();
    }

    return double.tryParse(valor?.toString() ?? '') ?? 0;
  }

  // Formatea un valor monetario.
  static String dinero(dynamic valor) {
    return '\$${numero(valor).toStringAsFixed(2)}';
  }

  // Convierte fechas de Firestore a DateTime.
  static DateTime fecha(dynamic valor) {
    if (valor is Timestamp) {
      return valor.toDate();
    }

    if (valor is DateTime) {
      return valor;
    }

    return DateTime(2000);
  }

  // Calcula el total comprado a partir de una lista de compras.
  static double calcularTotalComprado(List<Map<String, dynamic>> listaCompras) {
    return listaCompras.fold<double>(0, (total, compra) {
      final subtotal = compra['subtotal'] is num
          ? numero(compra['subtotal'])
          : numero(compra['precioUnitario']) * numero(compra['cantidad']);

      return total + subtotal;
    });
  }

  // Calcula el total pagado.
  static double calcularTotalPagado(List<Map<String, dynamic>> listaPagos) {
    return listaPagos.fold<double>(
      0,
      (total, pago) => total + numero(pago['monto']),
    );
  }

  // Calcula el saldo pendiente sin mostrar valores negativos.
  static double calcularSaldo({
    required double totalComprado,
    required double totalPagado,
  }) {
    final saldo = totalComprado - totalPagado;
    return saldo > 0 ? saldo : 0;
  }
}
