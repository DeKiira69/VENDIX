import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'id_service.dart';

class GoogleAuthService {
  GoogleAuthService._();

  static final FirebaseAuth _auth = FirebaseAuth.instance;
  static final FirebaseFirestore _db = FirebaseFirestore.instance;
  static bool _initialized = false;

  /// Traduce y formatea los errores habituales de autenticación con Google a mensajes comprensibles para el usuario
  static String formatearErrorGoogle(dynamic e) {
    if (e is FirebaseAuthException) {
      switch (e.code) {
        case 'popup-blocked':
          return 'El navegador bloqueó la ventana emergente de Google. Si usas Brave o un bloqueador de ventanas, desactiva el escudo (Brave Shields) o permite las ventanas emergentes en localhost.';
        case 'popup-closed-by-user':
          return 'Se cerró la ventana de Google antes de completar el inicio de sesión.';
        case 'cancelled-popup-request':
          return 'Se canceló la solicitud previa de autenticación con Google.';
        case 'network-request-failed':
          return 'Error de conexión. Verifica tu acceso a internet.';
        default:
          return 'Error de autenticación con Google: ${e.message ?? e.code}';
      }
    }
    final str = e.toString();
    if (str.contains('popup-blocked') || str.contains('blocked by the browser')) {
      return 'El navegador bloqueó la ventana emergente de Google. Si usas Brave o un bloqueador, desactiva el escudo (Brave Shields) o permite las ventanas emergentes en localhost.';
    }
    if (str.contains('16') || str.contains('Account reauth failed') || str.contains('DEVELOPER_ERROR') || str.contains('[10]')) {
      return 'Error Google [16]: La huella SHA-1 de este APK no está registrada en Firebase o tu correo no es usuario de prueba. Agrega la huella SHA-1 en Firebase Console.';
    }
    return 'Error al acceder con Google: $e';
  }

  /// ID de cliente web configurado en Firebase Console (OAuth 2.0 Web Client)
  static const String _webClientId =
      '1072094421175-b9pe80lgr9r5g33oao2jb697po91plbq.apps.googleusercontent.com';

  /// Inicia el flujo de autenticación con Google y devuelve las credenciales de Firebase.
  static Future<UserCredential?> autenticarConGoogle() async {
    if (kIsWeb) {
      final googleProvider = GoogleAuthProvider();
      googleProvider.addScope('email');
      googleProvider.addScope('profile');
      return await _auth.signInWithPopup(googleProvider);
    } else {
      if (!_initialized) {
        await GoogleSignIn.instance.initialize(
          serverClientId: _webClientId,
        );
        _initialized = true;
      }

      GoogleSignInAccount? account;
      try {
        // Limpiamos cualquier credencial previa corrupta o en caché para asegurar un diálogo limpio
        try {
          await GoogleSignIn.instance.signOut();
        } catch (_) {}

        account = await GoogleSignIn.instance.authenticate();
      } catch (e) {
        final str = e.toString();
        // Si falló por reauth [16] o cancelación de estado previo, limpiamos a fondo y reintentamos una vez
        if (str.contains('16') || str.contains('reauth') || str.contains('canceled')) {
          try {
            await GoogleSignIn.instance.signOut();
            await GoogleSignIn.instance.disconnect();
          } catch (_) {}
          try {
            account = await GoogleSignIn.instance.authenticate();
          } catch (_) {
            rethrow;
          }
        } else {
          rethrow;
        }
      }

      final AuthCredential credential = GoogleAuthProvider.credential(
        idToken: account.authentication.idToken,
      );

      return await _auth.signInWithCredential(credential);
    }
  }

  /// Verifica si el usuario ya tiene un documento en la colección 'usuarios'.
  static Future<DocumentSnapshot<Map<String, dynamic>>> obtenerPerfil(
    String uid,
  ) async {
    return await _db.collection('usuarios').doc(uid).get();
  }

  /// Registra un nuevo usuario con cuenta de Google con el rol especificado.
  /// Si el rol es 'cliente', se aprueba de inmediato y se crea en 'clientes'.
  /// Si el rol es 'secretario', se crea con estado 'pendiente' y aprobado = false.
  static Future<void> registrarUsuarioGoogle({
    required User usuario,
    required String rol,
    String? nombre,
    String? apellido,
    String telefono = '',
    String direccion = '',
    String adminId = '',
    String secretarioId = '',
    String codigoLive = '',
    String nombreEmprendimiento = '',
  }) async {
    final lote = _db.batch();
    final uid = usuario.uid;
    final email = usuario.email?.trim().toLowerCase() ?? '';
    final fotoUrl = usuario.photoURL ?? '';

    // Si no se pasaron nombre/apellido explícitamente, extraer del displayName de Google
    final nombreGoogle = usuario.displayName ?? 'Usuario';
    final partes = nombreGoogle.trim().split(RegExp(r'\s+'));
    final finalNombre = (nombre != null && nombre.trim().isNotEmpty)
        ? nombre.trim()
        : (partes.isNotEmpty ? partes.first : 'Usuario');
    final finalApellido = (apellido != null && apellido.trim().isNotEmpty)
        ? apellido.trim()
        : (partes.length > 1 ? partes.sublist(1).join(' ') : '');
    final nombreCompleto = '$finalNombre $finalApellido'.trim();

    if (rol == 'cliente') {
      final idCliente = await IdService.generarIdCliente(nombreCompleto);

      // 1. Guardar en 'usuarios'
      final docUsuario = _db.collection('usuarios').doc(uid);
      final Map<String, dynamic> datosUsuario = {
        'uid': uid,
        'firebaseUid': uid,
        'clienteDocId': idCliente,
        'codigo': idCliente,
        'nombre': finalNombre,
        'apellido': finalApellido,
        'correo': email,
        'telefono': telefono.trim(),
        'direccion': direccion.trim(),
        'rol': 'cliente',
        'estado': true,
        'aprobado': true,
        'fotoUrl': fotoUrl,
        'creadoEn': FieldValue.serverTimestamp(),
        'metodo_registro': 'google',
      };
      if (adminId.isNotEmpty) datosUsuario['adminId'] = adminId;
      if (secretarioId.isNotEmpty) datosUsuario['secretarioId'] = secretarioId;
      if (codigoLive.isNotEmpty) datosUsuario['codigoLive'] = codigoLive;
      lote.set(docUsuario, datosUsuario, SetOptions(merge: true));

      // 2. Guardar en 'clientes' con identificador legible cliNNN_NombreApellido
      final docCliente = _db.collection('clientes').doc(idCliente);
      final Map<String, dynamic> datosCliente = {
        'id': idCliente,
        'codigo': idCliente,
        'nombre': nombreCompleto,
        'telefono': telefono.trim(),
        'direccion': direccion.trim(),
        'correo': email,
        'uid': uid,
        'firebaseUid': uid,
        'fotoUrl': fotoUrl,
        'totalCompras': 0.0,
        'totalPagado': 0.0,
        'creadoEn': FieldValue.serverTimestamp(),
        'metodo_registro': 'google',
      };
      if (adminId.isNotEmpty) datosCliente['adminId'] = adminId;
      if (secretarioId.isNotEmpty) datosCliente['secretarioId'] = secretarioId;
      if (codigoLive.isNotEmpty) datosCliente['codigoLive'] = codigoLive;
      lote.set(docCliente, datosCliente, SetOptions(merge: true));

      // 3. Foto de perfil
      if (fotoUrl.isNotEmpty) {
        final docFoto = _db.collection('fotos_perfil').doc(uid);
        lote.set(docFoto, {
          'usuarioId': uid,
          'fotoUrl': fotoUrl,
          'rol': 'cliente',
          'actualizadoEn': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }
    } else if (rol == 'secretario' || rol == 'secretaria') {
      final idSec = await IdService.generarIdSecretario('$finalNombre $finalApellido');

      // 1. Guardar en 'usuarios' como pendiente
      final docUsuario = _db.collection('usuarios').doc(uid);
      lote.set(docUsuario, {
        'uid': uid,
        'firebaseUid': uid,
        'secretarioDocId': idSec,
        'codigo': idSec,
        'nombre': finalNombre,
        'apellido': finalApellido,
        'correo': email,
        'telefono': telefono.trim(),
        'direccion': direccion.trim(),
        'rol': 'secretario',
        'estado': false, // Inactivo hasta aprobación
        'aprobado': false,
        'estado_solicitud': 'pendiente',
        'fotoUrl': fotoUrl,
        'creadoEn': FieldValue.serverTimestamp(),
        'metodo_registro': 'google',
      }, SetOptions(merge: true));

      // 2. Guardar en 'secretarios' con identificador SecreNNN_NombreApellido
      final docSecretario = _db.collection('secretarios').doc(idSec);
      lote.set(docSecretario, {
        'id': idSec,
        'codigo': idSec,
        'uid': uid,
        'clienteId': uid,
        'firebaseUid': uid,
        'nombre': finalNombre,
        'apellido': finalApellido,
        'correo': email,
        'telefono': telefono.trim(),
        'direccion': direccion.trim(),
        'estado': false,
        'aprobado': false,
        'estado_solicitud': 'pendiente',
        'fecha_registro': FieldValue.serverTimestamp(),
        'fotoUrl': fotoUrl,
        'metodo_registro': 'google',
      }, SetOptions(merge: true));

      // 3. Foto de perfil
      if (fotoUrl.isNotEmpty) {
        final docFoto = _db.collection('fotos_perfil').doc(uid);
        lote.set(docFoto, {
          'usuarioId': uid,
          'fotoUrl': fotoUrl,
          'rol': 'secretario',
          'actualizadoEn': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }
    } else if (rol == 'administrador' || rol == 'admin') {
      final idAdmin = await IdService.generarIdAdministrador('$finalNombre $finalApellido');
      final empFinal = nombreEmprendimiento.trim();

      // 1. Guardar en 'usuarios' como administrador activo
      final docUsuario = _db.collection('usuarios').doc(uid);
      lote.set(docUsuario, {
        'uid': uid,
        'firebaseUid': uid,
        'adminId': idAdmin,
        'codigo': idAdmin,
        'nombre': finalNombre,
        'apellido': finalApellido,
        'nombreEmprendimiento': empFinal,
        'emprendimiento': empFinal,
        'correo': email,
        'telefono': telefono.trim(),
        'direccion': direccion.trim(),
        'direccionTienda': '',
        'latitudTienda': null,
        'longitudTienda': null,
        'rol': 'administrador',
        'estado': true,
        'aprobado': true,
        'fotoUrl': fotoUrl,
        'creadoEn': FieldValue.serverTimestamp(),
        'metodo_registro': 'google',
      }, SetOptions(merge: true));

      // 2. Guardar en 'Administradores' con identificador AdminNNN_NombreApellido
      final docAdmin = _db.collection('Administradores').doc(idAdmin);
      lote.set(docAdmin, {
        'id': idAdmin,
        'codigo': idAdmin,
        'uid': uid,
        'firebaseUid': uid,
        'nombre': finalNombre,
        'apellido': finalApellido,
        'nombreEmprendimiento': empFinal,
        'emprendimiento': empFinal,
        'correo': email,
        'telefono': telefono.trim(),
        'direccionTienda': '',
        'latitudTienda': null,
        'longitudTienda': null,
        'estado': true,
        'fotoUrl': fotoUrl,
        'creadoEn': FieldValue.serverTimestamp(),
        'metodo_registro': 'google',
      }, SetOptions(merge: true));

      // 3. Foto de perfil
      if (fotoUrl.isNotEmpty) {
        final docFoto = _db.collection('fotos_perfil').doc(uid);
        lote.set(docFoto, {
          'usuarioId': uid,
          'fotoUrl': fotoUrl,
          'rol': 'administrador',
          'actualizadoEn': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }
    }

    await lote.commit();
  }
}
