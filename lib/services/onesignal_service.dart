import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:onesignal_flutter/onesignal_flutter.dart';

import '../config/notification_config.dart';

/// Servicio centralizado para gestionar el SDK de OneSignal en Flutter:
/// - Inicialización y registro del dispositivo
/// - Asociación del External ID con el UID de Firebase Auth
/// - Gestión de sesión y cierre de sesión
/// - Gestión de permisos de notificaciones (incluyendo Android 13+)
/// - Manejo de notificaciones recibidas en primer plano y pulsadas
class OneSignalService {
  OneSignalService._();

  static bool _inicializado = false;
  static bool _authListenerActivo = false;
  static String? _externalIdActual;
  static OSNotificationClickEvent? _ultimaNotificacionPulsada;
  static StreamSubscription<User?>? _authSubscription;

  static final StreamController<OSNotification> _recibidasController =
      StreamController<OSNotification>.broadcast();
  static final StreamController<OSNotificationClickEvent> _pulsadasController =
      StreamController<OSNotificationClickEvent>.broadcast();

  static Stream<OSNotification> get notificacionesRecibidasStream =>
      _recibidasController.stream;

  static Stream<OSNotificationClickEvent> get notificacionesPulsadasStream =>
      _pulsadasController.stream;

  static OSNotificationClickEvent? get ultimaNotificacionPulsada =>
      _ultimaNotificacionPulsada;

  static String? get externalIdActual => _externalIdActual;

  static bool get estaInicializado => _inicializado;

  static bool get esPlataformaSoportada =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  static bool get tienePermisoNotificaciones {
    if (!_inicializado || !esPlataformaSoportada) return false;
    return OneSignal.Notifications.permission;
  }

  static String? get pushSubscriptionId {
    if (!_inicializado || !esPlataformaSoportada) return null;
    return OneSignal.User.pushSubscription.id;
  }

  static String? get pushToken {
    if (!_inicializado || !esPlataformaSoportada) return null;
    return OneSignal.User.pushSubscription.token;
  }

  static bool get estaSuscrito {
    if (!_inicializado || !esPlataformaSoportada) return false;
    return OneSignal.User.pushSubscription.optedIn ?? false;
  }

  /// Inicializa OneSignal de forma segura e idempotente y vincula el ciclo de
  /// vida de la sesión de Firebase Authentication.
  static Future<void> inicializar() async {
    if (!esPlataformaSoportada) {
      debugPrint(
        '[OneSignalService] Plataforma actual no requiere SDK nativo de OneSignal.',
      );
      return;
    }

    if (!NotificationConfig.hasOneSignalConfig) {
      debugPrint(
        '[OneSignalService] ONESIGNAL_APP_ID no configurado. '
        'Define ONESIGNAL_APP_ID en lib/secrets.dart o con --dart-define.',
      );
      return;
    }

    if (!_inicializado) {
      try {
        OneSignal.Debug.setLogLevel(
          kDebugMode ? OSLogLevel.verbose : OSLogLevel.warn,
        );

        await OneSignal.initialize(NotificationConfig.oneSignalAppId.trim());
        _registrarListeners();
        _inicializado = true;

        debugPrint('[OneSignalService] SDK de OneSignal inicializado.');
      } catch (e) {
        debugPrint('[OneSignalService] Error al inicializar OneSignal: $e');
        return;
      }
    }

    _vincularAuthStateChanges();
  }

  static void _registrarListeners() {
    OneSignal.User.pushSubscription.addObserver((state) {
      debugPrint(
        '[OneSignalService] Suscripción push actualizada: '
        'id=${state.current.id}, optedIn=${state.current.optedIn}',
      );
    });

    OneSignal.Notifications.addPermissionObserver((permission) {
      debugPrint(
        '[OneSignalService] Permiso de notificaciones cambió: $permission',
      );
    });

    OneSignal.Notifications.addForegroundWillDisplayListener((event) {
      final n = event.notification;
      debugPrint(
        '[OneSignalService] Notificación recibida en primer plano: '
        'title="${n.title}", body="${n.body}", data=${n.additionalData}',
      );
      if (!_recibidasController.isClosed) {
        _recibidasController.add(n);
      }
    });

    OneSignal.Notifications.addClickListener((event) {
      final n = event.notification;
      _ultimaNotificacionPulsada = event;
      debugPrint(
        '[OneSignalService] Notificación pulsada: '
        'id=${n.notificationId}, title="${n.title}", data=${n.additionalData}',
      );
      if (!_pulsadasController.isClosed) {
        _pulsadasController.add(event);
      }
    });
  }

  static void _vincularAuthStateChanges() {
    if (_authListenerActivo || Firebase.apps.isEmpty) return;
    _authListenerActivo = true;

    final usuarioActual = FirebaseAuth.instance.currentUser;
    if (usuarioActual != null) {
      unawaited(_sincronizarUsuario(usuarioActual));
    }

    _authSubscription = FirebaseAuth.instance.authStateChanges().listen(
      (usuario) {
        unawaited(_sincronizarUsuario(usuario));
      },
      onError: (Object error) {
        debugPrint('[OneSignalService] Error en authStateChanges: $error');
      },
    );
  }

  static Future<void> _sincronizarUsuario(User? usuario) async {
    if (usuario == null) {
      await cerrarSesion();
      return;
    }

    await asociarUsuario(usuario.uid);
    await solicitarPermisoSiEsNecesario();
  }

  /// Asocia el dispositivo actual en OneSignal con el UID de Firebase Auth como External ID.
  static Future<void> asociarUsuario(String firebaseUid) async {
    final uidLimpio = firebaseUid.trim();
    if (!_inicializado || !esPlataformaSoportada || uidLimpio.isEmpty) return;

    if (_externalIdActual == uidLimpio) return;

    try {
      await OneSignal.login(uidLimpio);
      _externalIdActual = uidLimpio;
      debugPrint(
        '[OneSignalService] External ID asociado con Firebase UID: $uidLimpio',
      );
    } catch (e) {
      debugPrint('[OneSignalService] Error en OneSignal.login: $e');
    }
  }

  /// Desvincula el External ID actual al cerrar sesión en Firebase.
  static Future<void> cerrarSesion() async {
    if (!_inicializado || !esPlataformaSoportada) {
      _externalIdActual = null;
      return;
    }

    try {
      _externalIdActual = null;
      await OneSignal.logout();
      debugPrint('[OneSignalService] Sesión de OneSignal cerrada (logout).');
    } catch (e) {
      debugPrint('[OneSignalService] Error en OneSignal.logout: $e');
    }
  }

  /// Solicita permiso nativo de notificaciones push (incluye POST_NOTIFICATIONS en Android 13+).
  static Future<bool> solicitarPermisoNotificaciones({
    bool fallbackToSettings = false,
  }) async {
    if (!_inicializado || !esPlataformaSoportada) return false;

    try {
      final concedido = await OneSignal.Notifications.requestPermission(
        fallbackToSettings,
      );
      debugPrint(
        '[OneSignalService] Resultado de solicitud de permiso: $concedido',
      );
      return concedido;
    } catch (e) {
      debugPrint('[OneSignalService] Error al solicitar permiso: $e');
      return false;
    }
  }

  /// Solicita el permiso solo si aún no ha sido concedido y el sistema permite mostrar el diálogo.
  static Future<bool> solicitarPermisoSiEsNecesario() async {
    if (!_inicializado || !esPlataformaSoportada) return false;
    if (OneSignal.Notifications.permission) return true;

    try {
      final puedeSolicitar = await OneSignal.Notifications.canRequest();
      if (!puedeSolicitar) return false;
      return await solicitarPermisoNotificaciones(fallbackToSettings: false);
    } catch (e) {
      debugPrint('[OneSignalService] Error verificando canRequest(): $e');
      return false;
    }
  }

  static OSNotificationClickEvent? consumirUltimaNotificacionPulsada() {
    final ultima = _ultimaNotificacionPulsada;
    _ultimaNotificacionPulsada = null;
    return ultima;
  }

  @visibleForTesting
  static Future<void> resetParaPruebas() async {
    await _authSubscription?.cancel();
    _authSubscription = null;
    _authListenerActivo = false;
    _inicializado = false;
    _externalIdActual = null;
    _ultimaNotificacionPulsada = null;
  }
}
