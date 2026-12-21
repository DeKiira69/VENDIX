import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../client/client_shell.dart';
import '../secretary/secretary_shell.dart';
import '../admin/admin_home_screen.dart';
import '../../models/administrador_model.dart';
import '../../services/client_service.dart';
import '../../services/google_auth_service.dart';
import '../client/client_welcome_hub_screen.dart';
import 'register_client_screen.dart';
import '../../services/support_service.dart';
import '../support/support_dashboard_screen.dart';
import '../../theme/app_theme.dart';
import '../../widgets/theme_toggle_widget.dart';
import '../../widgets/vendix_logo.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _correoController = TextEditingController();
  final _contrasenaController = TextEditingController();

  bool _ocultarContrasena = true;
  bool _recordarSesion = true;
  bool _cargando = false;
  DateTime? _ultimoToqueAtras;

  static const Color violeta = Color(0xFF6C4AB6);

  @override
  void initState() {
    super.initState();
    _verificarSesionExistente();
  }

  @override
  void dispose() {
    _correoController.dispose();
    _contrasenaController.dispose();
    super.dispose();
  }

  /// Si el usuario ya tenía una sesión activa y no la cerró, ingresa automáticamente
  /// de forma instantánea usando la caché local de Firestore.
  Future<void> _verificarSesionExistente() async {
    final usuario = FirebaseAuth.instance.currentUser;
    if (usuario == null) return;

    setState(() => _cargando = true);

    try {
      final pantalla = await _resolverPantalla(usuario);
      if (!mounted) return;

      if (pantalla != null) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => pantalla),
          (route) => false,
        );
        return;
      }
    } catch (_) {}

    if (mounted) {
      setState(() => _cargando = false);
    }
  }

  /// Construye la pantalla correspondiente a partir del rol y datos del usuario.
  Widget? _crearPantallaSegunRol(Map<String, dynamic> datos, User usuario) {
    if (SupportService.tieneAccesoSoporte(
      datosUsuario: datos,
      usuario: usuario,
    )) {
      return const SupportDashboardScreen();
    }

    final rol = datos['rol']?.toString().trim().toLowerCase();
    final estado = datos['estado']?.toString().trim().toLowerCase();
    final aprobado = datos['aprobado'] == true;

    if (rol == 'cliente') {
      final codigo = datos['codigoLive']?.toString().trim() ?? '';
      if (codigo.isEmpty) {
        return const ClientWelcomeHubScreen();
      }
      return const ClientShell();
    } else if (rol == 'secretaria' ||
        rol == 'secretario' ||
        rol == 'operador') {
      if (estado == 'pendiente' || !aprobado) {
        return null; // Cuenta en revisión
      }
      return const SecretaryShell();
    } else if (rol == 'administrador' || rol == 'admin') {
      final estadoValidacion = SupportService.obtenerEstadoValidacion(datos);
      if (estadoValidacion != 'aprobado') {
        return const ClientWelcomeHubScreen();
      }
      final nombre = datos['nombre'] ?? usuario.displayName ?? 'Emprendedor';
      final adminId = datos['adminId']?.toString().trim();
      final admin = AdministradorModel(
        id: (adminId != null && adminId.isNotEmpty) ? adminId : usuario.uid,
        nombre: nombre,
        apellido: datos['apellido'] ?? '',
        correo: datos['correo'] ?? usuario.email ?? '',
        telefono: datos['telefono'] ?? '',
        estado: datos['estado'] ?? true,
      );
      return AdminHomeScreen(admin: admin);
    }
    return null;
  }

  /// Determina la pantalla adecuada según el rol del usuario utilizando
  /// una estrategia de alto rendimiento con comprobación de estado de cuenta:
  Future<Widget?> _resolverPantalla(User usuario) async {
    final uid = usuario.uid;
    final email = usuario.email?.trim().toLowerCase();

    // Acceso directo y automático para las 4 cuentas oficiales de Soporte Técnico
    if (SupportService.esCorreoSoporte(email)) {
      try {
        await SupportService.asegurarPerfilSoporte(usuario);
      } catch (_) {}
      return const SupportDashboardScreen();
    }

    // 1. INTENTO ULTRARRÁPIDO EN CACHÉ LOCAL (< 10 ms)
    try {
      final cacheDoc = await FirebaseFirestore.instance
          .collection('usuarios')
          .doc(uid)
          .get(const GetOptions(source: Source.cache));

      if (cacheDoc.exists && cacheDoc.data() != null) {
        final pantalla = _crearPantallaSegunRol(cacheDoc.data()!, usuario);
        if (pantalla != null) return pantalla;
      }
    } catch (_) {}

    // 2. CONSULTA AL SERVIDOR EN 'usuarios' (con timeout)
    try {
      final serverDoc = await FirebaseFirestore.instance
          .collection('usuarios')
          .doc(uid)
          .get()
          .timeout(const Duration(milliseconds: 3500));

      if (serverDoc.exists && serverDoc.data() != null) {
        final pantalla = _crearPantallaSegunRol(serverDoc.data()!, usuario);
        if (pantalla != null) return pantalla;
      }
    } catch (_) {}

    // 3. CONSULTAS DE RESPALDO EN PARALELO (Future.wait)
    try {
      final futures = <Future<dynamic>>[
        FirebaseFirestore.instance
            .collection('emprendedores')
            .where('uid', isEqualTo: uid)
            .limit(1)
            .get(),
        FirebaseFirestore.instance.collection('clientes').doc(uid).get(),
        FirebaseFirestore.instance
            .collection('clientes')
            .where('uid', isEqualTo: uid)
            .limit(1)
            .get(),
      ];

      if (email != null && email.isNotEmpty) {
        futures.add(
          FirebaseFirestore.instance
              .collection('secretarios')
              .where('correo', isEqualTo: email)
              .limit(1)
              .get(),
        );
      }

      final respuestas = await Future.wait(futures)
          .timeout(const Duration(seconds: 4));

      final adminQuery = respuestas[0] as QuerySnapshot<Map<String, dynamic>>;
      final clienteDocDirecto =
          respuestas[1] as DocumentSnapshot<Map<String, dynamic>>;
      final clienteQuery = respuestas[2] as QuerySnapshot<Map<String, dynamic>>;

      if (adminQuery.docs.isNotEmpty) {
        final doc = adminQuery.docs.first;
        final estadoVal = SupportService.obtenerEstadoValidacion(doc.data());
        if (estadoVal != 'aprobado') {
          return const ClientWelcomeHubScreen();
        }
        final admin = AdministradorModel.fromMap(doc.id, doc.data());
        return AdminHomeScreen(admin: admin);
      }

      if (clienteDocDirecto.exists || clienteQuery.docs.isNotEmpty) {
        final data = clienteDocDirecto.exists
            ? clienteDocDirecto.data()
            : clienteQuery.docs.first.data();
        final cod = data?['codigoLive']?.toString().trim() ?? '';
        if (cod.isEmpty) {
          return const ClientWelcomeHubScreen();
        }
        return const ClientShell();
      }

      if (respuestas.length > 3) {
        final secQuery = respuestas[3] as QuerySnapshot<Map<String, dynamic>>;
        if (secQuery.docs.isNotEmpty) {
          final data = secQuery.docs.first.data();
          final estado = data['estado'];
          final aprobado = data['aprobado'] == true;
          final estadoSol = data['estado_solicitud']?.toString().toLowerCase();

          if (estado == true || (aprobado && estadoSol != 'pendiente')) {
            return const SecretaryShell();
          }
        }
      }
      if (await _tieneSecretarioAprobado(usuario)) {
        return const SecretaryShell();
      }
    } catch (_) {}

    return null;
  }

  Future<bool> _tieneSecretarioAprobado(User usuario) async {
    final db = FirebaseFirestore.instance;
    final uid = usuario.uid;
    final email = usuario.email?.trim().toLowerCase() ?? '';

    final queries = <Future<QuerySnapshot<Map<String, dynamic>>>>[
      db.collection('secretarios').where('uid', isEqualTo: uid).get(),
      db.collection('secretarios').where('clienteId', isEqualTo: uid).get(),
      if (email.isNotEmpty)
        db.collection('secretarios').where('correo', isEqualTo: email).get(),
    ];

    final snapshots = await Future.wait(queries);
    for (final snap in snapshots) {
      for (final doc in snap.docs) {
        final d = doc.data();
        final estado = d['estado'];
        final aprobado = d['aprobado'] == true;
        final estadoSol = d['estado_solicitud']?.toString().toLowerCase();
        if (estadoSol != 'rechazado' &&
            (estado == true || (aprobado && estadoSol != 'pendiente'))) {
          return true;
        }
      }
    }
    return false;
  }

  // Comprueba el rol guardado en Firestore y abre la interfaz correcta.
  Future<void> _abrirInterfazPorRol(User usuario) async {
    Widget? pantalla;
    String? mensajeBloqueo;

    // Verificar si está en estado pendiente en 'usuarios', contrastando siempre con 'secretarios'
    try {
      final userDoc = await FirebaseFirestore.instance
          .collection('usuarios')
          .doc(usuario.uid)
          .get();

      if (userDoc.exists && userDoc.data() != null) {
        final d = userDoc.data()!;
        final rol = d['rol']?.toString().toLowerCase();
        final estado = d['estado']?.toString().toLowerCase();
        final aprobado = d['aprobado'] == true;

        if (rol == 'secretaria' || rol == 'secretario' || rol == 'operador') {
          if (estado == 'pendiente' || !aprobado) {
            final aprobadoEnSecretarios = await _tieneSecretarioAprobado(usuario);
            if (aprobadoEnSecretarios) {
              // Auto-reparar estado obsoleto en usuarios/{uid}
              await FirebaseFirestore.instance
                  .collection('usuarios')
                  .doc(usuario.uid)
                  .set({
                'aprobado': true,
                'estado': 'aprobado',
              }, SetOptions(merge: true));
              pantalla = const SecretaryShell();
            } else {
              mensajeBloqueo =
                  'Tu cuenta de secretario está en revisión pendiente. El emprendedor debe verificarla y aprobarla antes de ingresar.';
            }
          }
        }
      }
    } catch (_) {}

    if (mensajeBloqueo == null && pantalla == null) {
      pantalla = await _resolverPantalla(usuario);
    }

    if (!mounted) return;

    if (mensajeBloqueo != null) {
      await FirebaseAuth.instance.signOut();
      ClientService.limpiarCache();
      if (!mounted) return;
      _mostrarDialogoPendiente(mensajeBloqueo);
      return;
    }

    if (pantalla == null) {
      await FirebaseAuth.instance.signOut();
      ClientService.limpiarCache();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Esta cuenta no tiene un rol registrado o sigue en revisión pendiente. '
            'Solicita al emprendedor su activación.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => pantalla!),
      (route) => false,
    );
  }

  /// Inicia sesión o registra con cuenta de Google
  Future<void> _iniciarConGoogle() async {
    setState(() => _cargando = true);
    try {
      final credencial = await GoogleAuthService.autenticarConGoogle();
      if (credencial == null || credencial.user == null) {
        if (mounted) setState(() => _cargando = false);
        return;
      }

      final usuario = credencial.user!;
      final perfilDoc = await GoogleAuthService.obtenerPerfil(usuario.uid);

      if (!perfilDoc.exists || perfilDoc.data() == null) {
        // Usuario nuevo con Google: completamos datos básicos y lo llevamos al Hub de bienvenida
        if (!mounted) return;
        setState(() => _cargando = false);
        await _mostrarModalDatosGoogle(
          usuario: usuario,
        );
        return;
      }

      // Si ya tiene perfil, abrimos según su rol
      await _abrirInterfazPorRol(usuario);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(GoogleAuthService.formatearErrorGoogle(e)),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  /// Modal para completar Nombre, Apellido y Teléfono (opcional) con Google
  Future<void> _mostrarModalDatosGoogle({
    required User usuario,
  }) async {
    final partes = (usuario.displayName ?? '').trim().split(RegExp(r'\s+'));
    final nombreDefecto = partes.isNotEmpty ? partes.first : '';
    final apellidoDefecto = partes.length > 1
        ? partes.sublist(1).join(' ')
        : '';

    final nombreCtrl = TextEditingController(text: nombreDefecto);
    final apellidoCtrl = TextEditingController(text: apellidoDefecto);
    final telefonoCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (bottomCtx) {
        return Container(
          padding: EdgeInsets.only(
            left: 22,
            right: 22,
            top: 20,
            bottom: MediaQuery.of(bottomCtx).viewInsets.bottom + 24,
          ),
          decoration: BoxDecoration(
            color: AppTheme.surface(bottomCtx),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
          ),
          child: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 44,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppTheme.borderOf(bottomCtx),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'Completa tus datos personales',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textPrimary(bottomCtx),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Vinculado a: ${usuario.email ?? ""}',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      color: AppTheme.textMuted(bottomCtx),
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Nombre
                  Text(
                    'Nombre',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                      color: AppTheme.textPrimary(bottomCtx),
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextFormField(
                    controller: nombreCtrl,
                    style: TextStyle(color: AppTheme.textPrimary(bottomCtx)),
                    decoration: InputDecoration(
                      hintText: 'Tu nombre',
                      hintStyle: TextStyle(color: AppTheme.textMuted(bottomCtx)),
                      prefixIcon: Icon(
                        Icons.person_outline,
                        color: AppTheme.accent(bottomCtx),
                      ),
                      filled: true,
                      fillColor: AppTheme.surfaceAlt(bottomCtx),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: AppTheme.borderOf(bottomCtx)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: AppTheme.borderOf(bottomCtx)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(
                          color: AppTheme.accent(bottomCtx),
                          width: 1.5,
                        ),
                      ),
                    ),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'Ingresa tu nombre'
                        : null,
                  ),
                  const SizedBox(height: 14),

                  // Apellido
                  Text(
                    'Apellido',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                      color: AppTheme.textPrimary(bottomCtx),
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextFormField(
                    controller: apellidoCtrl,
                    style: TextStyle(color: AppTheme.textPrimary(bottomCtx)),
                    decoration: InputDecoration(
                      hintText: 'Tu apellido',
                      hintStyle: TextStyle(color: AppTheme.textMuted(bottomCtx)),
                      prefixIcon: Icon(
                        Icons.badge_outlined,
                        color: AppTheme.accent(bottomCtx),
                      ),
                      filled: true,
                      fillColor: AppTheme.surfaceAlt(bottomCtx),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: AppTheme.borderOf(bottomCtx)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: AppTheme.borderOf(bottomCtx)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(
                          color: AppTheme.accent(bottomCtx),
                          width: 1.5,
                        ),
                      ),
                    ),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'Ingresa tu apellido'
                        : null,
                  ),
                  const SizedBox(height: 14),

                  // Teléfono (obligatorio)
                  Text(
                    'Número de teléfono',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                      color: AppTheme.textPrimary(bottomCtx),
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextFormField(
                    controller: telefonoCtrl,
                    keyboardType: TextInputType.phone,
                    style: TextStyle(color: AppTheme.textPrimary(bottomCtx)),
                    decoration: InputDecoration(
                      hintText: 'Ej. 0991234567',
                      hintStyle: TextStyle(color: AppTheme.textMuted(bottomCtx)),
                      prefixIcon: Icon(
                        Icons.phone_outlined,
                        color: AppTheme.accent(bottomCtx),
                      ),
                      filled: true,
                      fillColor: AppTheme.surfaceAlt(bottomCtx),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: AppTheme.borderOf(bottomCtx)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: AppTheme.borderOf(bottomCtx)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(
                          color: AppTheme.accent(bottomCtx),
                          width: 1.5,
                        ),
                      ),
                    ),
                    validator: (v) {
                      final tel = v?.trim() ?? '';
                      if (tel.isEmpty) {
                        return 'Ingresa tu número de teléfono';
                      }
                      if (tel.replaceAll(RegExp(r'\D'), '').length < 7) {
                        return 'Ingresa un número de teléfono válido';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 24),

                  // Botón Confirmar
                  SizedBox(
                    height: 50,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: violeta,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: () async {
                        if (!formKey.currentState!.validate()) return;
                        Navigator.pop(bottomCtx);
                        setState(() => _cargando = true);
                        try {
                          await GoogleAuthService.registrarUsuarioGoogle(
                            usuario: usuario,
                            rol: 'cliente',
                            nombre: nombreCtrl.text.trim(),
                            apellido: apellidoCtrl.text.trim(),
                            direccion: '',
                            telefono: telefonoCtrl.text.trim(),
                          );
                          if (!mounted) return;
                          Navigator.of(context).pushAndRemoveUntil(
                            MaterialPageRoute(builder: (_) => const ClientWelcomeHubScreen()),
                            (route) => false,
                          );
                        } catch (e) {
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Error al registrar: $e')),
                            );
                          }
                        } finally {
                          if (mounted) setState(() => _cargando = false);
                        }
                      },
                      child: const Text(
                        'Guardar y Continuar',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _mostrarDialogoPendiente(String mensaje) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        icon: const Icon(
          Icons.hourglass_empty_rounded,
          color: Color(0xFFF39C12),
          size: 48,
        ),
        title: const Text(
          'Acceso Pendiente de Aprobación',
          textAlign: TextAlign.center,
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        content: Text(
          mensaje,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 14, height: 1.4),
        ),
        actions: [
          SizedBox(
            width: double.infinity,
            height: 44,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: violeta,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: () => Navigator.pop(ctx),
              child: const Text(
                'Entendido',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _iniciarSesion() async {
    FocusScope.of(context).unfocus();

    if (_cargando) return;
    if (!_formKey.currentState!.validate()) return;

    setState(() => _cargando = true);

    try {
      final correoIngresado = _correoController.text.trim();
      final credencial = SupportService.esCorreoSoporte(correoIngresado)
          ? await SupportService.intentarAutenticarOAprovisionarSoporte(
              correo: correoIngresado,
              contrasena: _contrasenaController.text,
            )
          : await FirebaseAuth.instance.signInWithEmailAndPassword(
              email: correoIngresado,
              password: _contrasenaController.text,
            );

      final usuario = credencial?.user;

      if (usuario == null) {
        throw Exception('No se pudo obtener el usuario autenticado.');
      }

      await _abrirInterfazPorRol(usuario);
    } on FirebaseAuthException catch (e) {
      String mensaje;

      switch (e.code) {
        case 'user-not-found':
          mensaje = 'No existe una cuenta con este correo.';
          break;
        case 'wrong-password':
          mensaje = 'La contraseña es incorrecta.';
          break;
        case 'invalid-email':
          mensaje = 'El correo electrónico no es válido.';
          break;
        case 'user-disabled':
          mensaje = 'Esta cuenta ha sido inhabilitada.';
          break;
        case 'invalid-credential':
          mensaje = 'Correo o contraseña incorrectos. Verifica tus datos.';
          break;
        default:
          mensaje = 'Error al iniciar sesión: ${e.message ?? e.code}';
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(mensaje), behavior: SnackBarBehavior.floating),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error inesperado: $e'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _cargando = false);
      }
    }
  }

  void _irARegistro() {
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const RegisterClientScreen()));
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;

        final ahora = DateTime.now();
        if (_ultimoToqueAtras == null ||
            ahora.difference(_ultimoToqueAtras!) > const Duration(seconds: 2)) {
          _ultimoToqueAtras = ahora;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Presiona atrás de nuevo para salir de la aplicación',
              ),
              duration: Duration(seconds: 2),
              behavior: SnackBarBehavior.floating,
            ),
          );
          return;
        }

        await SystemNavigator.pop();
      },
      child: Scaffold(
        backgroundColor: AppTheme.bg(context),
        body: SingleChildScrollView(
          child: Column(
            children: [
              // Hero superior curvo con gradiente de marca VendiX
              Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  gradient: AppTheme.brandGradient(context),
                  borderRadius: const BorderRadius.vertical(
                    bottom: Radius.circular(36),
                  ),
                ),
                child: SafeArea(
                  bottom: false,
                  child: Stack(
                    children: [
                      Positioned(
                        right: -36,
                        top: -28,
                        child: Container(
                          width: 150,
                          height: 150,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white.withValues(alpha: 0.08),
                          ),
                        ),
                      ),
                      Positioned(
                        left: -24,
                        bottom: 12,
                        child: Container(
                          width: 96,
                          height: 96,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white.withValues(alpha: 0.06),
                          ),
                        ),
                      ),
                      const Positioned(
                        top: 8,
                        right: 14,
                        child: ThemeModeIconButton(onBrandSurface: true),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(24, 24, 24, 52),
                        child: Column(
                          children: [
                            Center(
                              child: Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(24),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.28),
                                  ),
                                ),
                                child: const Hero(
                                  tag: 'vendix_logo_hero',
                                  child: VendixLogo(
                                    size: 72,
                                    showText: false,
                                    animateEntrance: false,
                                    continuousLoop: true,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                            const Text(
                              'Bienvenido a VendiX',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 26,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                                letterSpacing: -0.5,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Gestiona tus pedidos y ventas en transmisiones en vivo',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13.5,
                                color: Colors.white.withValues(alpha: 0.88),
                                height: 1.35,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Tarjeta de formulario superpuesta
              Transform.translate(
                offset: const Offset(0, -28),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(22, 24, 22, 22),
                      decoration: AppTheme.cardDecoration(
                        context,
                        radius: 26,
                        elevated: true,
                      ),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'Iniciar sesión',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.textPrimary(context),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Ingresa con tu correo o cuenta de Google',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: AppTheme.textMuted(context),
                              ),
                            ),
                            const SizedBox(height: 20),

                            // Campo de Correo
                            Text(
                              'Correo electrónico',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.textPrimary(context),
                              ),
                            ),
                            const SizedBox(height: 8),
                            TextFormField(
                              controller: _correoController,
                              keyboardType: TextInputType.emailAddress,
                              textInputAction: TextInputAction.next,
                              decoration: InputDecoration(
                                hintText: 'ejemplo@correo.com',
                                prefixIcon: Icon(
                                  Icons.email_outlined,
                                  color: AppTheme.accent(context),
                                  size: 20,
                                ),
                                filled: true,
                                fillColor: AppTheme.surfaceAlt(context),
                              ),
                              validator: (valor) {
                                final texto = valor?.trim() ?? '';
                                if (texto.isEmpty) {
                                  return 'Ingresa tu correo electrónico';
                                }
                                if (!texto.contains('@') ||
                                    !texto.contains('.')) {
                                  return 'Ingresa un correo electrónico válido';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 16),

                            // Campo de Contraseña
                            Text(
                              'Contraseña',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.textPrimary(context),
                              ),
                            ),
                            const SizedBox(height: 8),
                            TextFormField(
                              controller: _contrasenaController,
                              obscureText: _ocultarContrasena,
                              textInputAction: TextInputAction.done,
                              onFieldSubmitted: (_) => _iniciarSesion(),
                              decoration: InputDecoration(
                                hintText: 'Tu contraseña',
                                prefixIcon: Icon(
                                  Icons.lock_outline,
                                  color: AppTheme.accent(context),
                                  size: 20,
                                ),
                                suffixIcon: IconButton(
                                  icon: Icon(
                                    _ocultarContrasena
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                    color: AppTheme.textMuted(context),
                                    size: 20,
                                  ),
                                  onPressed: () {
                                    setState(() {
                                      _ocultarContrasena = !_ocultarContrasena;
                                    });
                                  },
                                ),
                                filled: true,
                                fillColor: AppTheme.surfaceAlt(context),
                              ),
                              validator: (valor) {
                                if (valor == null || valor.isEmpty) {
                                  return 'Ingresa tu contraseña';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 12),

                            // Opciones secundarias
                            Row(
                              children: [
                                SizedBox(
                                  height: 24,
                                  width: 24,
                                  child: Checkbox(
                                    value: _recordarSesion,
                                    activeColor: AppTheme.violet,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(5),
                                    ),
                                    onChanged: (val) {
                                      setState(
                                        () => _recordarSesion = val ?? false,
                                      );
                                    },
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'Recordar sesión',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: AppTheme.textMuted(context),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 22),

                            // Botón Iniciar Sesión
                            SizedBox(
                              height: 52,
                              child: FilledButton(
                                onPressed: _cargando ? null : _iniciarSesion,
                                style: FilledButton.styleFrom(
                                  backgroundColor: AppTheme.violet,
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  elevation: 0,
                                ),
                                child: _cargando
                                    ? const SizedBox(
                                        width: 22,
                                        height: 22,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2.5,
                                          color: Colors.white,
                                        ),
                                      )
                                    : const Text(
                                        'Iniciar Sesión',
                                        style: TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                              ),
                            ),
                            const SizedBox(height: 12),

                            // Botón Continuar con Google
                            SizedBox(
                              height: 52,
                              child: OutlinedButton(
                                onPressed: _cargando ? null : _iniciarConGoogle,
                                style: OutlinedButton.styleFrom(
                                  backgroundColor: AppTheme.surface(context),
                                  foregroundColor: AppTheme.textPrimary(context),
                                  side: BorderSide(
                                    color: AppTheme.borderOf(context),
                                    width: 1.4,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(4),
                                      child: Image.network(
                                        'https://i.ibb.co/q3b1Qb2v/Google-G-logo-svg.webp',
                                        width: 22,
                                        height: 22,
                                        errorBuilder:
                                            (context, error, stackTrace) =>
                                                const Icon(
                                          Icons.g_mobiledata_rounded,
                                          size: 26,
                                          color: Color(0xFFDB4437),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    const Text(
                                      'Continuar con Google',
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 22),

                            // Acceso limpio de registro unificado
                            Divider(color: AppTheme.borderOf(context)),
                            const SizedBox(height: 14),
                            InkWell(
                              onTap: _cargando ? null : _irARegistro,
                              borderRadius: BorderRadius.circular(14),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 13,
                                  horizontal: 16,
                                ),
                                decoration: BoxDecoration(
                                  color: AppTheme.accentSoft(context),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: AppTheme.accent(context)
                                        .withValues(alpha: 0.25),
                                  ),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      '¿No tienes cuenta? ',
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w500,
                                        color: AppTheme.textMuted(context),
                                      ),
                                    ),
                                    Text(
                                      'Regístrate',
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.bold,
                                        color: AppTheme.accent(context),
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    Icon(
                                      Icons.arrow_forward_rounded,
                                      size: 16,
                                      color: AppTheme.accent(context),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
