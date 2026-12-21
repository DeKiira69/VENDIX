import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../client/client_welcome_hub_screen.dart';
import '../../services/google_auth_service.dart';
import '../../services/id_service.dart';
import '../../theme/app_theme.dart';

class RegisterClientScreen extends StatefulWidget {
  const RegisterClientScreen({super.key});

  @override
  State<RegisterClientScreen> createState() => _RegisterClientScreenState();
}

class _RegisterClientScreenState extends State<RegisterClientScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nombre = TextEditingController();
  final _apellido = TextEditingController();
  final _telefono = TextEditingController();
  final _correo = TextEditingController();
  final _contrasena = TextEditingController();
  final _confirmacion = TextEditingController();

  bool _ocultar = true;
  bool _ocultarConfirmacion = true;
  bool _cargando = false;

  static const violeta = Color(0xFF6C4AB6);
  static const rosa = Color(0xFFE9A6C8);

  @override
  void dispose() {
    _nombre.dispose();
    _apellido.dispose();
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

    try {
      final db = FirebaseFirestore.instance;

      // 1. Crear usuario en Firebase Authentication
      final credencial = await FirebaseAuth.instance
          .createUserWithEmailAndPassword(
            email: _correo.text.trim(),
            password: _contrasena.text,
          );

      final usuarioCreado = credencial.user;

      if (usuarioCreado == null) {
        throw Exception('Firebase no devolvió la cuenta creada.');
      }

      final uid = usuarioCreado.uid;
      final nombre = _nombre.text.trim();
      final apellido = _apellido.text.trim();
      final nombreCompleto = '$nombre $apellido'.trim();
      final email = _correo.text.trim();
      final telefono = _telefono.text.trim();
      const direccion = '';

      try {
        await usuarioCreado.updateDisplayName(nombreCompleto);
      } catch (_) {}

      final idCliente = await IdService.generarIdCliente(nombreCompleto);

      final lote = db.batch();

      final datosCliente = {
        'id': idCliente,
        'codigo': idCliente,
        'uid': uid,
        'firebaseUid': uid,
        'nombre': nombreCompleto,
        'apellido': apellido,
        'correo': email,
        'telefono': telefono,
        'direccion': direccion,
        'adminId': '',
        'secretarioId': '',
        'codigoLive': '',
        'saldoPendiente': 0.0,
        'totalCompras': 0.0,
        'totalPagado': 0.0,
        'creadoEn': FieldValue.serverTimestamp(),
      };

      // Guardar en colección clientes con ID legible cliNNN_NombreApellido
      lote.set(db.collection('clientes').doc(idCliente), datosCliente);

      // Guardar en usuarios/{uid}
      lote.set(db.collection('usuarios').doc(uid), {
        'uid': uid,
        'firebaseUid': uid,
        'clienteDocId': idCliente,
        'codigo': idCliente,
        'nombre': nombre,
        'apellido': apellido,
        'correo': email,
        'telefono': telefono,
        'direccion': direccion,
        'rol': 'cliente',
        'adminId': '',
        'secretarioId': '',
        'codigoLive': '',
        'creadoEn': FieldValue.serverTimestamp(),
      });

      await lote.commit();

      if (!mounted) return;

      // Al registrarse, se muestra la pantalla de selección inicial (Asociarse a tienda o Solicitar empleo)
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const ClientWelcomeHubScreen()),
        (route) => false,
      );
    } on FirebaseAuthException catch (e) {
      String mensaje;

      switch (e.code) {
        case 'email-already-in-use':
          mensaje = 'Ese correo ya tiene una cuenta.';
          break;
        case 'invalid-email':
          mensaje = 'Escribe un correo electrónico válido.';
          break;
        case 'weak-password':
          mensaje = 'Usa una contraseña más segura (mínimo 6 caracteres).';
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
            content: Text('Error al registrar: $e'),
            duration: const Duration(seconds: 4),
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
    final apellidoDefecto = _apellido.text.trim().isNotEmpty
        ? _apellido.text.trim()
        : (partes.length > 1 ? partes.sublist(1).join(' ') : '');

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

                        if (!bottomCtx.mounted) return;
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
                            adminId: '',
                            secretarioId: '',
                            codigoLive: '',
                          );

                          if (!mounted) return;
                          Navigator.of(context).pushAndRemoveUntil(
                            MaterialPageRoute(
                              builder: (_) => const ClientWelcomeHubScreen(),
                            ),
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
                        'Guardar y Entrar',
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
        title: const Text('Crear cuenta'),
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
                          Icons.person_add_alt_1_rounded,
                          color: Colors.white,
                          size: 32,
                        ),
                      ),
                      const SizedBox(height: 18),
                      Text(
                        'Únete a Vendix',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 25,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.textPrimary(context),
                        ),
                      ),
                      const SizedBox(height: 7),
                      Text(
                        'Crea tu cuenta para comprar, postularte o emprender en Vendix.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: AppTheme.textMuted(context),
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 25),

                      const Text('Nombre', style: TextStyle(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 7),
                      TextFormField(
                        controller: _nombre,
                        textCapitalization: TextCapitalization.words,
                        decoration: _decoracion(
                          'Tu nombre',
                          Icons.person_outline,
                        ),
                        validator: (v) {
                          if (v == null || v.trim().isEmpty) {
                            return 'Ingresa tu nombre.';
                          }
                          if (v.trim().length < 2) {
                            return 'Escribe un nombre válido.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),

                      const Text('Apellido', style: TextStyle(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 7),
                      TextFormField(
                        controller: _apellido,
                        textCapitalization: TextCapitalization.words,
                        decoration: _decoracion(
                          'Tu apellido',
                          Icons.badge_outlined,
                        ),
                        validator: (v) {
                          if (v == null || v.trim().isEmpty) {
                            return 'Ingresa tu apellido.';
                          }
                          if (v.trim().length < 2) {
                            return 'Escribe un apellido válido.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),

                      const Text('Número de teléfono', style: TextStyle(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 7),
                      TextFormField(
                        controller: _telefono,
                        keyboardType: TextInputType.phone,
                        decoration: _decoracion(
                          'Ej. 099 123 4567',
                          Icons.phone_outlined,
                        ),
                        validator: (v) {
                          final tel = v?.trim() ?? '';
                          if (tel.isEmpty) {
                            return 'Ingresa tu número de teléfono.';
                          }
                          if (tel.replaceAll(RegExp(r'\D'), '').length < 7) {
                            return 'Ingresa un número de teléfono válido.';
                          }
                          return null;
                        },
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
                        decoration:
                            _decoracion(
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
                      Text(
                        'Debe contener mínimo 6 caracteres, letras/números y al menos un carácter especial (@, #, \$, *, !).',
                        style: TextStyle(
                          fontSize: 11,
                          color: AppTheme.textMuted(context),
                        ),
                      ),
                      const SizedBox(height: 16),

                      const Text('Confirmar contraseña', style: TextStyle(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 7),
                      TextFormField(
                        controller: _confirmacion,
                        obscureText: _ocultarConfirmacion,
                        decoration: _decoracion(
                          'Repite tu contraseña',
                          Icons.lock_reset_outlined,
                        ).copyWith(
                          suffixIcon: IconButton(
                            onPressed: () {
                              setState(
                                () => _ocultarConfirmacion =
                                    !_ocultarConfirmacion,
                              );
                            },
                            icon: Icon(
                              _ocultarConfirmacion
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                            ),
                          ),
                        ),
                        validator: (v) {
                          if (v == null || v.isEmpty) {
                            return 'Confirma tu contraseña.';
                          }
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
                                  'Crear cuenta',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                  ),
                                ),
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Botón Registrarse con Google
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
