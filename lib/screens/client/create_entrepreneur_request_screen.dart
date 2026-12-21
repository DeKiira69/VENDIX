import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../services/cloudinary_service.dart';
import '../../services/id_service.dart';
import '../../theme/app_theme.dart';

/// Formulario completo de solicitud y verificación de emprendimiento (segunda
/// página al elegir "Trabajar como emprendedor") y pantalla de corrección
/// precargada cuando Soporte Técnico solicita actualizar datos.
class CreateEntrepreneurRequestScreen extends StatefulWidget {
  final String? adminDocIdExistente;
  final Map<String, dynamic>? dataExistente;

  const CreateEntrepreneurRequestScreen({
    super.key,
    this.adminDocIdExistente,
    this.dataExistente,
  });

  bool get esCorreccion =>
      adminDocIdExistente != null && adminDocIdExistente!.trim().isNotEmpty;

  @override
  State<CreateEntrepreneurRequestScreen> createState() =>
      _CreateEntrepreneurRequestScreenState();
}

class _CreateEntrepreneurRequestScreenState
    extends State<CreateEntrepreneurRequestScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nombreNegocioCtrl = TextEditingController();
  final _cedulaCtrl = TextEditingController();
  final _descripcionCtrl = TextEditingController();
  final _picker = ImagePicker();

  static const List<String> _categoriasGiro = [
    'Venta de ropa',
    'Venta de comida',
    'Venta de zapatos',
    'Accesorios',
    'Tecnología',
    'Otros',
  ];

  String _giroSeleccionado = '';
  Uint8List? _bytesFrontal;
  Uint8List? _bytesReverso;
  String _urlFrontalExistente = '';
  String _urlReversoExistente = '';
  bool _enviando = false;
  String? _errorFotos;

  @override
  void initState() {
    super.initState();
    final data = widget.dataExistente;
    if (data != null) {
      _nombreNegocioCtrl.text =
          (data['nombreEmprendimiento'] ?? data['emprendimiento'] ?? '')
              .toString()
              .trim();
      _cedulaCtrl.text = data['cedula']?.toString().trim() ?? '';
      _giroSeleccionado = data['giroNegocio']?.toString().trim() ?? '';
      _descripcionCtrl.text =
          data['descripcionNegocio']?.toString().trim() ?? '';
      _urlFrontalExistente =
          data['cedulaFrontalUrl']?.toString().trim() ?? '';
      _urlReversoExistente =
          data['cedulaReversoUrl']?.toString().trim() ?? '';
    }
  }

  @override
  void dispose() {
    _nombreNegocioCtrl.dispose();
    _cedulaCtrl.dispose();
    _descripcionCtrl.dispose();
    super.dispose();
  }

  bool get _tieneFrontal =>
      _bytesFrontal != null || _urlFrontalExistente.isNotEmpty;

  bool get _tieneReverso =>
      _bytesReverso != null || _urlReversoExistente.isNotEmpty;

  bool get _formularioListo {
    final neg = _nombreNegocioCtrl.text.trim();
    final ced = _cedulaCtrl.text.trim();
    final desc = _descripcionCtrl.text.trim();
    return neg.length >= 2 &&
        RegExp(r'^\d{10}$').hasMatch(ced) &&
        _giroSeleccionado.isNotEmpty &&
        desc.length >= 10 &&
        _tieneFrontal &&
        _tieneReverso &&
        !_enviando;
  }

  Future<void> _seleccionarFoto({required bool esFrontal}) async {
    final fuente = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: AppTheme.surface(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppTheme.borderOf(ctx),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                esFrontal
                    ? 'Cédula · Lado frontal'
                    : 'Cédula · Lado reverso',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.textPrimary(ctx),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Asegúrate de que la foto sea clara, completa y sin reflejos.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: AppTheme.textMuted(ctx)),
              ),
              const SizedBox(height: 16),
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                tileColor: AppTheme.accentSoft(ctx),
                leading: Icon(
                  Icons.camera_alt_outlined,
                  color: AppTheme.accent(ctx),
                ),
                title: const Text(
                  'Tomar foto con la cámara',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                onTap: () => Navigator.pop(ctx, ImageSource.camera),
              ),
              const SizedBox(height: 10),
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                tileColor: AppTheme.accentSoft(ctx),
                leading: Icon(
                  Icons.photo_library_outlined,
                  color: AppTheme.accent(ctx),
                ),
                title: const Text(
                  'Elegir desde la galería',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                onTap: () => Navigator.pop(ctx, ImageSource.gallery),
              ),
            ],
          ),
        ),
      ),
    );

    if (fuente == null) return;

    try {
      // Compresión automática para evitar archivos pesados o fallos de carga
      final xfile = await _picker.pickImage(
        source: fuente,
        imageQuality: 75,
        maxWidth: 1400,
        maxHeight: 1400,
      );
      if (xfile == null) return;

      final bytes = await xfile.readAsBytes();
      if (!mounted) return;
      setState(() {
        if (esFrontal) {
          _bytesFrontal = bytes;
        } else {
          _bytesReverso = bytes;
        }
        _errorFotos = null;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('No se pudo cargar la imagen: $e'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _enviarSolicitud() async {
    FocusScope.of(context).unfocus();

    final validoCampos = _formKey.currentState?.validate() ?? false;
    String? errExtras;
    if (_giroSeleccionado.isEmpty) {
      errExtras = 'Selecciona la categoría o giro principal de tu tienda.';
    } else if (!_tieneFrontal || !_tieneReverso) {
      errExtras =
          'Debes cargar ambas fotos de tu cédula (lado frontal y lado reverso).';
    }

    setState(() => _errorFotos = errExtras);
    if (!validoCampos || errExtras != null || _enviando) return;

    setState(() => _enviando = true);

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) throw Exception('No hay sesión activa.');

      final uid = user.uid;
      final db = FirebaseFirestore.instance;
      final nombreNegocio = _nombreNegocioCtrl.text.trim();
      final cedula = _cedulaCtrl.text.trim();
      final descripcion = _descripcionCtrl.text.trim();

      // 1. Subir fotos nuevas a Cloudinary (carpeta privada lógica por usuario)
      String urlFrontal = _urlFrontalExistente;
      String urlReverso = _urlReversoExistente;
      final tsMs = DateTime.now().millisecondsSinceEpoch;

      if (_bytesFrontal != null) {
        urlFrontal = await CloudinaryService.subirImagen(
          _bytesFrontal!,
          archivoNombre: 'cedula_frontal_${uid}_$tsMs.jpg',
          folder: 'vendix/cedulas/$uid',
        );
      }
      if (_bytesReverso != null) {
        urlReverso = await CloudinaryService.subirImagen(
          _bytesReverso!,
          archivoNombre: 'cedula_reverso_${uid}_$tsMs.jpg',
          folder: 'vendix/cedulas/$uid',
        );
      }

      // 2. Leer datos actuales del usuario
      final userDoc = await db.collection('usuarios').doc(uid).get();
      final userData = userDoc.data() ?? {};
      final nombre = userData['nombre']?.toString().trim() ?? '';
      final apellido = userData['apellido']?.toString().trim() ?? '';
      final correo =
          userData['correo']?.toString().trim() ?? user.email?.trim() ?? '';
      final telefono = userData['telefono']?.toString().trim() ?? '';
      final fotoUrl =
          userData['fotoUrl']?.toString().trim() ?? user.photoURL?.trim() ?? '';

      final idAdmin = widget.esCorreccion
          ? widget.adminDocIdExistente!.trim()
          : await IdService.generarIdAdministrador('$nombre $apellido');

      final lote = db.batch();

      // 3. Guardar/actualizar en Administradores
      lote.set(
        db.collection('emprendedores').doc(idAdmin),
        {
          'id': idAdmin,
          'codigo': idAdmin,
          'uid': uid,
          'firebaseUid': uid,
          'nombre': nombre,
          'apellido': apellido,
          'nombreEmprendimiento': nombreNegocio,
          'cedula': cedula,
          'giroNegocio': _giroSeleccionado,
          'descripcionNegocio': descripcion,
          'cedulaFrontalUrl': urlFrontal,
          'cedulaReversoUrl': urlReverso,
          'correo': correo,
          'telefono': telefono,
          'fotoUrl': fotoUrl,
          'estado': false,
          'aprobado': false,
          'estado_validacion': 'pendiente',
          'validacion_politicas': false,
          'validacion_legal': false,
          'motivo_rechazo': '',
          'fecha_solicitud': FieldValue.serverTimestamp(),
          if (!widget.esCorreccion) 'creadoEn': FieldValue.serverTimestamp(),
          'actualizadoEn': FieldValue.serverTimestamp(),
          'metodo_registro': userData['metodo_registro'] ?? 'correo',
        },
        SetOptions(merge: true),
      );

      // 4. Actualizar referencia en usuarios
      lote.set(
        db.collection('usuarios').doc(uid),
        {
          'adminId': idAdmin,
          'estado_validacion': 'pendiente',
          'motivo_rechazo': '',
          'nombreEmprendimiento': nombreNegocio,
          'cedula': cedula,
          'giroNegocio': _giroSeleccionado,
          'actualizadoEn': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );

      await lote.commit();

      // 5. Escritura secundaria en tabla de auditoría validaciones_emprendimientos
      // (separada para evitar PERMISSION_DENIED si las reglas aún no la habilitan)
      try {
        final valRef = db.collection('validaciones_emprendimientos').doc(idAdmin);
        final loteVal = db.batch();
        loteVal.set(
          valRef,
          {
            'adminId': idAdmin,
            'emprendedorUid': uid,
            'nombreEmprendimiento': nombreNegocio,
            'nombreEmprendedor': '$nombre $apellido'.trim(),
            'correoEmprendedor': correo,
            'telefonoEmprendedor': telefono,
            'cedula': cedula,
            'giroNegocio': _giroSeleccionado,
            'descripcionNegocio': descripcion,
            'cedulaFrontalUrl': urlFrontal,
            'cedulaReversoUrl': urlReverso,
            'estado_validacion': 'pendiente',
            'aprobado': false,
            'validacion_politicas': false,
            'validacion_legal': false,
            'motivo_rechazo': '',
            'fecha_solicitud': FieldValue.serverTimestamp(),
          },
          SetOptions(merge: true),
        );
        loteVal.set(valRef.collection('historial').doc(), {
          'accion': widget.esCorreccion ? 'reenviado_corregido' : 'creado',
          'adminId': idAdmin,
          'emprendedorUid': uid,
          'cedula': cedula,
          'giroNegocio': _giroSeleccionado,
          'fecha_revision': FieldValue.serverTimestamp(),
        });
        await loteVal.commit();
      } catch (_) {}

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.esCorreccion
                ? 'Información actualizada y reenviada al Administrador.'
                : 'Solicitud enviada al Administrador para revisión.',
          ),
          backgroundColor: AppTheme.violet,
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 4),
        ),
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al enviar la solicitud: $e'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  Widget _buildTarjetaFoto({
    required String titulo,
    required String subtitulo,
    required Uint8List? bytes,
    required String urlExistente,
    required VoidCallback onTap,
  }) {
    final tieneFoto = bytes != null || urlExistente.isNotEmpty;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: AppTheme.cardDecoration(
        context,
        radius: 16,
        borderColor: tieneFoto
            ? AppTheme.greenOf(context).withValues(alpha: 0.5)
            : AppTheme.borderOf(context),
        borderWidth: tieneFoto ? 1.4 : 1,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                tieneFoto ? Icons.check_circle_rounded : Icons.credit_card,
                size: 20,
                color: tieneFoto ? AppTheme.greenOf(context) : AppTheme.accent(context),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      titulo,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13.5,
                        color: AppTheme.textPrimary(context),
                      ),
                    ),
                    Text(
                      subtitulo,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: AppTheme.textMuted(context),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (tieneFoto) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: AspectRatio(
                aspectRatio: 16 / 10,
                child: bytes != null
                    ? Image.memory(bytes, fit: BoxFit.cover)
                    : Image.network(
                        urlExistente,
                        fit: BoxFit.cover,
                        loadingBuilder: (_, child, progress) {
                          if (progress == null) return child;
                          return const Center(
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppTheme.violet,
                            ),
                          );
                        },
                        errorBuilder: (_, _, _) => const Center(
                          child: Icon(Icons.broken_image_outlined, size: 36),
                        ),
                      ),
              ),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _enviando ? null : onTap,
              style: OutlinedButton.styleFrom(
                foregroundColor: AppTheme.violet,
                side: const BorderSide(color: AppTheme.violet),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Cambiar foto'),
            ),
          ] else ...[
            InkWell(
              onTap: _enviando ? null : onTap,
              borderRadius: BorderRadius.circular(12),
              child: Container(
                height: 112,
                decoration: BoxDecoration(
                  color: AppTheme.accentSoft(context),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppTheme.accent(context).withValues(alpha: 0.35),
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.add_a_photo_outlined,
                      color: AppTheme.accent(context),
                      size: 30,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Subir foto (Cámara o Galería)',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.accent(context),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  InputDecoration _decoracion(String hint, IconData icono) {
    return InputDecoration(
      hintText: hint,
      prefixIcon: Icon(icono, color: AppTheme.accent(context)),
      filled: true,
      fillColor: AppTheme.surface(context),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: AppTheme.borderOf(context)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: AppTheme.borderOf(context)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: AppTheme.accent(context), width: 1.5),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final motivoAnterior =
        widget.dataExistente?['motivo_rechazo']?.toString().trim() ?? '';

    return Scaffold(
      backgroundColor: AppTheme.bg(context),
      appBar: AppBar(
        title: Text(
          widget.esCorreccion
              ? 'Actualizar información'
              : 'Registro de Emprendedor',
        ),
        backgroundColor: AppTheme.bg(context),
        foregroundColor: AppTheme.textPrimary(context),
        elevation: 0,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 6, 18, 32),
          child: Form(
            key: _formKey,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Banner si viene desde "requiere_actualizacion"
                if (widget.esCorreccion && motivoAnterior.isNotEmpty) ...[
                  Container(
                    padding: const EdgeInsets.all(14),
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: AppTheme.amberSoft(context),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppTheme.amberBorder(context)),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.warning_amber_rounded,
                          color: AppTheme.orangeOf(context),
                          size: 22,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Observación del Administrador',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                  color: AppTheme.orangeOf(context),
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                motivoAnterior,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: AppTheme.textPrimary(context),
                                  height: 1.35,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                // Encabezado informativo
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF56349D), Color(0xFF7B56C4)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: const Row(
                    children: [
                      Icon(
                        Icons.verified_user_outlined,
                        color: Colors.white,
                        size: 30,
                      ),
                      SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Verificación de Emprendimiento',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                              ),
                            ),
                            SizedBox(height: 3),
                            Text(
                              'Completa todos los datos obligatorios para que el Administrador valide tu negocio.',
                              style: TextStyle(
                                color: Color(0xE6FFFFFF),
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // 1. Nombre del emprendimiento
                Text(
                  'Nombre del emprendimiento *',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: AppTheme.textPrimary(context),
                  ),
                ),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _nombreNegocioCtrl,
                  textCapitalization: TextCapitalization.words,
                  onChanged: (_) => setState(() {}),
                  decoration: _decoracion(
                    'Ej. Boutique Bella',
                    Icons.storefront_outlined,
                  ),
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) {
                      return 'Ingresa el nombre de tu emprendimiento.';
                    }
                    if (v.trim().length < 2) {
                      return 'El nombre es demasiado corto.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                // 2. Número de cédula (10 dígitos exactos)
                Text(
                  'Número de cédula *',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: AppTheme.textPrimary(context),
                  ),
                ),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _cedulaCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(10),
                  ],
                  onChanged: (_) => setState(() {}),
                  decoration: _decoracion(
                    '10 dígitos numéricos (ej. 0912345678)',
                    Icons.badge_outlined,
                  ).copyWith(
                    counterText: '${_cedulaCtrl.text.length}/10',
                  ),
                  validator: (v) {
                    final ced = v?.trim() ?? '';
                    if (ced.isEmpty) {
                      return 'Ingresa tu número de cédula.';
                    }
                    if (!RegExp(r'^\d{10}$').hasMatch(ced)) {
                      return 'Debe contener exactamente 10 dígitos numéricos.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                // 3. Razón o giro de la tienda
                Text(
                  'Razón o giro de la tienda *',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: AppTheme.textPrimary(context),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _categoriasGiro.map((categoria) {
                    final activa = _giroSeleccionado == categoria;
                    return ChoiceChip(
                      label: Text(
                        categoria,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: activa ? Colors.white : AppTheme.textPrimary(context),
                        ),
                      ),
                      selected: activa,
                      selectedColor: AppTheme.violet,
                      backgroundColor: AppTheme.surface(context),
                      side: BorderSide(
                        color: activa ? AppTheme.violet : AppTheme.borderOf(context),
                      ),
                      onSelected: _enviando
                          ? null
                          : (_) => setState(() {
                                _giroSeleccionado = categoria;
                                _errorFotos = null;
                              }),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),

                // Descripción breve del negocio
                Text(
                  'Descripción breve del negocio *',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: AppTheme.textPrimary(context),
                  ),
                ),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _descripcionCtrl,
                  maxLines: 3,
                  minLines: 2,
                  maxLength: 240,
                  textCapitalization: TextCapitalization.sentences,
                  onChanged: (_) => setState(() {}),
                  decoration: _decoracion(
                    'Ej. Venta de ropa femenina casual y deportiva en transmisiones en vivo.',
                    Icons.description_outlined,
                  ),
                  validator: (v) {
                    final d = v?.trim() ?? '';
                    if (d.isEmpty) {
                      return 'Describe brevemente de qué trata tu negocio.';
                    }
                    if (d.length < 10) {
                      return 'Escribe al menos 10 caracteres describiendo tu negocio.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                // 4. Fotos de la cédula (Frontal y Reverso)
                Text(
                  'Fotos de tu cédula de identidad *',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: AppTheme.textPrimary(context),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Solo tú y el Administrador podrán ver estos documentos para verificar tu identidad.',
                  style: TextStyle(fontSize: 11.5, color: AppTheme.textMuted(context)),
                ),
                const SizedBox(height: 10),

                _buildTarjetaFoto(
                  titulo: 'Cédula · Lado frontal *',
                  subtitulo: 'Foto clara donde se vea tu fotografía y número de cédula',
                  bytes: _bytesFrontal,
                  urlExistente: _urlFrontalExistente,
                  onTap: () => _seleccionarFoto(esFrontal: true),
                ),
                const SizedBox(height: 12),

                _buildTarjetaFoto(
                  titulo: 'Cédula · Lado reverso *',
                  subtitulo: 'Parte posterior completa y legible',
                  bytes: _bytesReverso,
                  urlExistente: _urlReversoExistente,
                  onTap: () => _seleccionarFoto(esFrontal: false),
                ),

                if (_errorFotos != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppTheme.redSoft(context),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: AppTheme.redOf(context).withValues(alpha: 0.35),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.error_outline,
                          color: AppTheme.redOf(context),
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _errorFotos!,
                            style: TextStyle(
                              color: AppTheme.redOf(context),
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: 24),

                SizedBox(
                  height: 54,
                  child: FilledButton.icon(
                    onPressed: _enviando ? null : _enviarSolicitud,
                    style: FilledButton.styleFrom(
                      backgroundColor: _formularioListo
                          ? AppTheme.green
                          : AppTheme.violet.withValues(alpha: 0.55),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: _enviando
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.4,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.send_rounded),
                    label: Text(
                      _enviando
                          ? 'Subiendo documentos...'
                          : (widget.esCorreccion
                              ? 'Reenviar información corregida'
                              : 'Enviar solicitud a Soporte'),
                      style: const TextStyle(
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
      ),
    );
  }
}
