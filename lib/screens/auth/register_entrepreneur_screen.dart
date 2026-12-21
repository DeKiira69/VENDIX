import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../services/client_service.dart';
import '../../services/google_auth_service.dart';
import '../../theme/app_theme.dart';

class RegisterEntrepreneurScreen extends StatefulWidget {
  const RegisterEntrepreneurScreen({super.key});

  @override
  State<RegisterEntrepreneurScreen> createState() =>
      _RegisterEntrepreneurScreenState();
}

class _RegisterEntrepreneurScreenState
    extends State<RegisterEntrepreneurScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nombre = TextEditingController();
  final _telefono = TextEditingController();
  final _correo = TextEditingController();
  final _contrasena = TextEditingController();
  final _confirmacion = TextEditingController();

  bool _ocultar = true;
  bool _cargando = false;

  static const violeta = Color(0xFF6C4AB6);
  static const rosa = Color(0xFFE9A6C8);

  @override
  void dispose() {
    _nombre.dispose();
    _telefono.dispose();
    _correo.dispose();
    _contrasena.dispose();
    _confirmacion.dispose();
    super.dispose();
  }

  String? _validarContrasena(String? v) {
    if (v == null || v.trim().isEmpty) {
      return 'Ingresa una contraseña.';
    }
    if (v.length < 6) {
      return 'Usa al menos 6 caracteres.';
    }
    if (!RegExp(r'[a-zA-Z0-9]').hasMatch(v)) {
      return 'Debe incluir caracteres alfanuméricos (letras o números).';
    }
    if (!RegExp(r'[^a-zA-Z0-9]').hasMatch(v)) {
      return 'Debe incluir al menos un carácter especial (ej. @, #, \$, *, !).';
    }
    return null;
  }

  Future<void> _registrar() async {
    FocusScope.of(context).unfocus();

    if (!_formKey.currentState!.validate() || _cargando) return;

    setState(() => _cargando = true);

    User? usuarioCreado;

    try {
      final credencial = await FirebaseAuth.instance
          .createUserWithEmailAndPassword(
            email: _correo.text.trim(),
            password: _contrasena.text,
          );

      usuarioCreado = credencial.user;

      if (usuarioCreado == null) {
        throw Exception('Firebase no devolvió la cuenta creada.');
      }

      final uid = usuarioCreado.uid;
      final nombreCompleto = _nombre.text.trim();
      final email = _correo.text.trim();
      final telefono = _telefono.text.trim();
      const direccion = '';

      final db = FirebaseFirestore.instance;
      final lote = db.batch();

      // Guardar en colección general 'usuarios'
      lote.set(db.collection('usuarios').doc(uid), {
        'uid': uid,
        'nombre': nombreCompleto,
        'correo': email,
        'telefono': telefono,
        'direccion': direccion,
        'rol': 'secretaria',
        'estado': 'pendiente',
        'aprobado': false,
        'creadoEn': FieldValue.serverTimestamp(),
      });

      // Guardar en la colección 'secretarios' con estado "pendiente" para aprobación del Administrador
      lote.set(db.collection('secretarios').doc(uid), {
        'uid': uid,
        'clienteId': uid,
        'nombre': nombreCompleto,
        'correo': email,
        'telefono': telefono,
        'direccion': direccion,
        'estado': false, // Inactivo hasta que el admin lo apruebe
        'aprobado': false,
        'estado_solicitud': 'pendiente',
        'fecha_registro': FieldValue.serverTimestamp(),
      });

      await lote.commit();

      // Cerramos sesión para que no pueda entrar hasta ser aprobado
      await FirebaseAuth.instance.signOut();

      if (!mounted) return;

      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          icon: const Icon(
            Icons.hourglass_top_rounded,
            color: Color(0xFFF39C12),
            size: 52,
          ),
          title: const Text(
            'Cuenta de Secretario en Revisión',
            textAlign: TextAlign.center,
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          content: const Text(
            'Tu solicitud de cuenta como Secretario ha sido registrada con éxito.\n\n'
            'Actualmente tu cuenta se encuentra en estado PENDIENTE. El administrador '
            'deberá verificar y aprobar tu acceso antes de que puedas iniciar sesión.',
            textAlign: TextAlign.center,
            style: TextStyle(height: 1.4),
          ),
          actions: [
            SizedBox(
              width: double.infinity,
              height: 46,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: violeta,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () {
                  Navigator.of(dialogContext).pop();
                  Navigator.of(context).popUntil((route) => route.isFirst);
                },
                child: const Text(
                  'Entendido, volver al inicio',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        ),
      );
    } on FirebaseAuthException catch (e) {
      String mensaje;

      switch (e.code) {
        case 'email-already-in-use':
          mensaje = 'Ese correo ya está registrado.';
          break;
        case 'invalid-email':
          mensaje = 'Escribe un correo electrónico válido.';
          break;
        case 'weak-password':
          mensaje = 'Usa una contraseña más segura.';
          break;
        case 'operation-not-allowed':
          mensaje = 'Activa el acceso con correo y contraseña en Firebase.';
          break;
        default:
          mensaje = 'No se pudo crear la cuenta: ${e.message ?? e.code}';
      }

      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(mensaje)));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Ocurrió un problema al guardar la cuenta. Detalle: $e',
            ),
            duration: const Duration(seconds: 5),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  Future<void> _registrarConGoogle() async {
    setState(() => _cargando = true);
    try {
      final credencial = await GoogleAuthService.autenticarConGoogle();
      if (credencial == null || credencial.user == null) {
        if (mounted) setState(() => _cargando = false);
        return;
      }

      final usuario = credencial.user!;
      if (!mounted) return;
      setState(() => _cargando = false);
      await _mostrarModalDatosGoogle(usuario);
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

  Future<void> _mostrarModalDatosGoogle(User usuario) async {
    final partes = (usuario.displayName ?? '').trim().split(RegExp(r'\s+'));
    final nombreDefecto = _nombre.text.trim().isNotEmpty
        ? _nombre.text.trim()
        : (partes.isNotEmpty ? partes.first : '');
    final apellidoDefecto = partes.length > 1 ? partes.sublist(1).join(' ') : '';

    final nombreCtrl = TextEditingController(text: nombreDefecto);
    final apellidoCtrl = TextEditingController(text: apellidoDefecto);
    final telefonoCtrl = TextEditingController(text: _telefono.text.trim());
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
                    'Completa tus datos de Secretario',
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
                    style: TextStyle(fontSize: 12, color: AppTheme.textMuted(bottomCtx)),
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
                      prefixIcon: Icon(Icons.person_outline, color: AppTheme.accent(bottomCtx)),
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
                        borderSide: BorderSide(color: AppTheme.accent(bottomCtx), width: 1.5),
                      ),
                    ),
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Ingresa tu nombre' : null,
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
                      prefixIcon: Icon(Icons.badge_outlined, color: AppTheme.accent(bottomCtx)),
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
                        borderSide: BorderSide(color: AppTheme.accent(bottomCtx), width: 1.5),
                      ),
                    ),
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Ingresa tu apellido' : null,
                  ),
                  const SizedBox(height: 14),

                  // Teléfono (opcional)
                  Text(
                    'Número de teléfono (opcional)',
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
                      hintText: 'Ej. 0991234567 (opcional)',
                      hintStyle: TextStyle(color: AppTheme.textMuted(bottomCtx)),
                      prefixIcon: Icon(Icons.phone_outlined, color: AppTheme.accent(bottomCtx)),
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
                        borderSide: BorderSide(color: AppTheme.accent(bottomCtx), width: 1.5),
                      ),
                    ),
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
                            rol: 'secretario',
                            nombre: nombreCtrl.text.trim(),
                            apellido: apellidoCtrl.text.trim(),
                            direccion: '',
                            telefono: telefonoCtrl.text.trim(),
                          );

                          await FirebaseAuth.instance.signOut();
                          ClientService.limpiarCache();

                          if (!mounted) return;

                          await showDialog<void>(
                            context: context,
                            barrierDismissible: false,
                            builder: (dialogContext) => AlertDialog(
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(20),
                              ),
                              icon: const Icon(
                                Icons.hourglass_top_rounded,
                                color: Color(0xFFF39C12),
                                size: 52,
                              ),
                              title: const Text(
                                'Cuenta de Secretario en Revisión',
                                textAlign: TextAlign.center,
                                style: TextStyle(fontWeight: FontWeight.bold),
                              ),
                              content: const Text(
                                'Tu solicitud de cuenta como Secretario con Google ha sido registrada con éxito.\n\n'
                                'Actualmente tu cuenta se encuentra en estado PENDIENTE. El administrador '
                                'deberá verificar y aprobar tu acceso antes de que puedas iniciar sesión.',
                                textAlign: TextAlign.center,
                                style: TextStyle(height: 1.4),
                              ),
                              actions: [
                                SizedBox(
                                  width: double.infinity,
                                  height: 46,
                                  child: FilledButton(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: violeta,
                                      foregroundColor: Colors.white,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                    onPressed: () {
                                      Navigator.of(dialogContext).pop();
                                      Navigator.of(context).popUntil((route) => route.isFirst);
                                    },
                                    child: const Text(
                                      'Entendido, volver al inicio',
                                      style: TextStyle(fontWeight: FontWeight.bold),
                                    ),
                                  ),
                                ),
                              ],
                            ),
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
                        'Enviar Solicitud',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.bg(context),
      appBar: AppBar(
        title: const Text('Crear cuenta como secretario'),
        foregroundColor: AppTheme.accent(context),
        backgroundColor: AppTheme.bg(context),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(22),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 430),
              child: Form(
                key: _formKey,
                child: Container(
                  padding: const EdgeInsets.all(22),
                  decoration: AppTheme.cardDecoration(context, radius: 23),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        width: 68,
                        height: 68,
                        alignment: Alignment.center,
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(colors: [violeta, rosa]),
                          borderRadius: BorderRadius.all(Radius.circular(22)),
                        ),
                        child: const Icon(
                          Icons.badge_outlined,
                          color: Colors.white,
                          size: 32,
                        ),
                      ),
                      const SizedBox(height: 18),
                      Text(
                        'Registro de Secretario',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 25,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.textPrimary(context),
                        ),
                      ),
                      const SizedBox(height: 7),
                      Text(
                        'Crea tu cuenta para gestionar ventas y pedidos en vivo como operador.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: AppTheme.textMuted(context),
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 25),

                      const Text('Nombre completo', style: TextStyle(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 7),
                      TextFormField(
                        controller: _nombre,
                        textCapitalization: TextCapitalization.words,
                        decoration: _decoracion(
                          'Escribe tus nombres y apellidos',
                          Icons.person_outline,
                        ),
                        validator: (v) {
                          if (v == null || v.trim().isEmpty) {
                            return 'Ingresa tu nombre completo.';
                          }
                          if (v.trim().length < 3) {
                            return 'Escribe un nombre válido.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),

                      const Text('Número de teléfono (opcional)', style: TextStyle(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 7),
                      TextFormField(
                        controller: _telefono,
                        keyboardType: TextInputType.phone,
                        decoration: _decoracion(
                          'Ej. 099 123 4567 (opcional)',
                          Icons.phone_outlined,
                        ),
                      ),
                      const SizedBox(height: 16),

                      const Text('Correo electrónico', style: TextStyle(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 7),
                      TextFormField(
                        controller: _correo,
                        keyboardType: TextInputType.emailAddress,
                        decoration: _decoracion(
                          'ejemplo@correo.com',
                          Icons.email_outlined,
                        ),
                        validator: (v) {
                          final correo = v?.trim() ?? '';
                          if (correo.isEmpty ||
                              !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                                  .hasMatch(correo)) {
                            return 'Ingresa un correo válido.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),

                      const Text('Contraseña', style: TextStyle(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 7),
                      TextFormField(
                        controller: _contrasena,
                        obscureText: _ocultar,
                        decoration: _decoracion(
                          'Mínimo 6 caracteres y 1 símbolo (@, #, \$...)',
                          Icons.lock_outline,
                        ).copyWith(
                          suffixIcon: IconButton(
                            onPressed: () {
                              setState(() => _ocultar = !_ocultar);
                            },
                            icon: Icon(
                              _ocultar
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                            ),
                          ),
                        ),
                        validator: _validarContrasena,
                      ),
                      const SizedBox(height: 5),
                      const Text(
                        'Debe contener mínimo 6 caracteres, letras/números y al menos un carácter especial (@, #, \$, *, !).',
                        style: TextStyle(fontSize: 11, color: Colors.black54),
                      ),
                      const SizedBox(height: 16),

                      const Text('Confirmar contraseña', style: TextStyle(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 7),
                      TextFormField(
                        controller: _confirmacion,
                        obscureText: true,
                        decoration: _decoracion(
                          'Repite tu contraseña',
                          Icons.lock_reset_outlined,
                        ),
                        validator: (v) {
                          if (v != _contrasena.text) {
                            return 'Las contraseñas no coinciden.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 24),

                      SizedBox(
                        height: 52,
                        child: FilledButton(
                          onPressed: _cargando ? null : _registrar,
                          style: FilledButton.styleFrom(
                            backgroundColor: violeta,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: _cargando
                              ? const SizedBox(
                                  width: 23,
                                  height: 23,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.5,
                                    color: Colors.white,
                                  ),
                                )
                              : const Text(
                                  'Crear cuenta como secretario',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                  ),
                                ),
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Botón Registrarse como Secretario con Google
                      SizedBox(
                        height: 52,
                        child: OutlinedButton(
                          onPressed: _cargando ? null : _registrarConGoogle,
                          style: OutlinedButton.styleFrom(
                            backgroundColor: AppTheme.surface(context),
                            foregroundColor: AppTheme.textPrimary(context),
                            side: BorderSide(
                              color: AppTheme.borderOf(context),
                              width: 1.5,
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
                                  errorBuilder: (context, error, stackTrace) =>
                                      const Icon(
                                    Icons.g_mobiledata_rounded,
                                    size: 26,
                                    color: Color(0xFFDB4437),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              const Text(
                                'Registrarse con Google',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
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
      ),
    );
  }

  InputDecoration _decoracion(String texto, IconData icono) {
    return InputDecoration(
      hintText: texto,
      prefixIcon: Icon(icono, color: AppTheme.accent(context)),
      filled: true,
      fillColor: AppTheme.surfaceAlt(context),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: BorderSide(color: AppTheme.borderOf(context)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: BorderSide(color: AppTheme.borderOf(context)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: BorderSide(color: AppTheme.accent(context), width: 1.5),
      ),
    );
  }
}
