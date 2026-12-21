import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../services/client_service.dart';
import '../../services/invitation_code_service.dart';
import '../../theme/app_theme.dart';
import 'client_shell.dart';

/// Formatea automáticamente códigos de 6 caracteres con guion (`XXX-999`).
class _CodigoLiveFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final limpio = newValue.text
        .toUpperCase()
        .replaceAll(RegExp(r'[^A-Z0-9]'), '');
    final truncado = limpio.length > 6 ? limpio.substring(0, 6) : limpio;

    final buffer = StringBuffer();
    for (int i = 0; i < truncado.length; i++) {
      if (i == 3) buffer.write('-');
      buffer.write(truncado[i]);
    }

    final formateado = buffer.toString();
    return TextEditingValue(
      text: formateado,
      selection: TextSelection.collapsed(offset: formateado.length),
    );
  }
}

/// Pantalla de asociación a un emprendimiento mediante escaneo QR en vivo
/// o ingreso manual del Código Único (`XXX-999`).
class EnterCodeScreen extends StatefulWidget {
  final String? codigoInicial;

  const EnterCodeScreen({super.key, this.codigoInicial});

  @override
  State<EnterCodeScreen> createState() => _EnterCodeScreenState();
}

class _EnterCodeScreenState extends State<EnterCodeScreen> {
  final _codigoCtrl = TextEditingController();
  late final MobileScannerController _scannerController;

  bool _cargando = false;
  bool _procesandoQr = false;
  bool _linternaActiva = false;

  static const violeta = Color(0xFF6C4AB6);

  @override
  void initState() {
    super.initState();
    _scannerController = MobileScannerController(
      detectionSpeed: DetectionSpeed.noDuplicates,
      facing: CameraFacing.back,
    );

    final inicial = widget.codigoInicial;
    if (inicial != null && inicial.trim().isNotEmpty) {
      _codigoCtrl.text = InvitationCodeService.extraerCodigoDeEntrada(inicial);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _mostrarModalCodigoUnico();
      });
    }
  }

  @override
  void dispose() {
    _scannerController.dispose();
    _codigoCtrl.dispose();
    super.dispose();
  }

  Future<void> _vincularCodigo({String? codigoOverride}) async {
    FocusScope.of(context).unfocus();
    final bruto = (codigoOverride ?? _codigoCtrl.text).trim().toUpperCase();
    final codigo = InvitationCodeService.extraerCodigoDeEntrada(bruto);

    if (codigo.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Ingresa o escanea un código válido para continuar.'),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    setState(() => _cargando = true);

    try {
      final db = FirebaseFirestore.instance;
      final uid = FirebaseAuth.instance.currentUser?.uid;

      if (uid == null) throw Exception('No hay sesión activa.');

      // Validar código contra 'secretarios' y, si no existe allí, contra 'Administradores'
      final querySec = await db
          .collection('secretarios')
          .where('codigoLive', isEqualTo: codigo)
          .limit(1)
          .get();

      String adminId = '';
      String adminAuthUid = '';
      String secretarioId = '';
      String nombreEmprendimiento = '';
      String adminNombre = '';

      if (querySec.docs.isNotEmpty) {
        final dataSec = querySec.docs.first.data();
        secretarioId = querySec.docs.first.id;

        adminId = dataSec['adminId']?.toString().trim() ?? '';
        if (adminId.isEmpty && dataSec['administradorId'] != null) {
          adminId = dataSec['administradorId'].toString().trim();
        }
        if (adminId.isEmpty && secretarioId.contains('_')) {
          adminId = secretarioId.substring(secretarioId.indexOf('_') + 1).trim();
        }
        if (adminId.isEmpty) {
          final secUid =
              dataSec['clienteId']?.toString() ?? dataSec['uid']?.toString() ?? '';
          if (secUid.isNotEmpty) {
            try {
              final userDoc = await db.collection('usuarios').doc(secUid).get();
              adminId = userDoc.data()?['adminId']?.toString().trim() ?? '';
            } catch (_) {}
          }
        }

        nombreEmprendimiento =
            dataSec['nombreEmprendimiento']?.toString().trim() ?? '';
        adminNombre = dataSec['adminNombre']?.toString().trim() ?? '';
      } else {
        final queryAdmin = await db
            .collection('emprendedores')
            .where('codigoLive', isEqualTo: codigo)
            .limit(1)
            .get();

        if (queryAdmin.docs.isEmpty) {
          // Respaldo adicional: buscar en usuarios administradores por codigoLive
          final queryAdminUser = await db
              .collection('usuarios')
              .where('codigoLive', isEqualTo: codigo)
              .limit(1)
              .get();

          if (queryAdminUser.docs.isEmpty) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'Código no válido o no activo. Verifica el QR o código único.',
                  ),
                  backgroundColor: Colors.red,
                  behavior: SnackBarBehavior.floating,
                  duration: Duration(seconds: 3),
                ),
              );
              setState(() => _cargando = false);
              Future.delayed(const Duration(seconds: 2), () {
                if (mounted) _procesandoQr = false;
              });
            }
            return;
          }

          final uAdminDoc = queryAdminUser.docs.first;
          final uAdminData = uAdminDoc.data();
          adminAuthUid = uAdminDoc.id;
          adminId = uAdminData['adminId']?.toString().trim() ?? adminAuthUid;
          nombreEmprendimiento =
              uAdminData['nombreEmprendimiento']?.toString().trim() ?? '';
          final nom = uAdminData['nombre']?.toString().trim() ?? '';
          final ape = uAdminData['apellido']?.toString().trim() ?? '';
          adminNombre = [nom, ape].where((s) => s.isNotEmpty).join(' ');
        } else {
          final adminDocFound = queryAdmin.docs.first;
          final adminData = adminDocFound.data();
          adminId = adminDocFound.id;
          adminAuthUid = adminData['uid']?.toString().trim() ??
              adminData['firebaseUid']?.toString().trim() ??
              '';
          nombreEmprendimiento =
              adminData['nombreEmprendimiento']?.toString().trim() ??
              adminData['negocio']?.toString().trim() ??
              '';
          final nom = adminData['nombre']?.toString().trim() ?? '';
          final ape = adminData['apellido']?.toString().trim() ?? '';
          adminNombre = [nom, ape].where((s) => s.isNotEmpty).join(' ');
        }
      }

      if (adminId.isNotEmpty &&
          (nombreEmprendimiento.isEmpty ||
              adminNombre.isEmpty ||
              adminAuthUid.isEmpty)) {
        try {
          final adminDoc = await db.collection('emprendedores').doc(adminId).get();
          if (adminDoc.exists) {
            final adminData = adminDoc.data() ?? {};
            if (adminAuthUid.isEmpty) {
              adminAuthUid = adminData['uid']?.toString().trim() ??
                  adminData['firebaseUid']?.toString().trim() ??
                  '';
            }
            final nombreTienda = adminData['nombreEmprendimiento']?.toString().trim() ??
                adminData['negocio']?.toString().trim() ?? '';
            if (nombreEmprendimiento.isEmpty && nombreTienda.isNotEmpty) {
              nombreEmprendimiento = nombreTienda;
            }
            final nom = adminData['nombre']?.toString().trim() ?? '';
            final ape = adminData['apellido']?.toString().trim() ?? '';
            final nombreCompleto = [nom, ape].where((s) => s.isNotEmpty).join(' ');
            if (adminNombre.isEmpty && nombreCompleto.isNotEmpty) {
              adminNombre = nombreCompleto;
            }
          }
        } catch (_) {}
      }

      if (nombreEmprendimiento.isEmpty) {
        nombreEmprendimiento = 'Tienda en Vivo';
      }

      if (adminId.isNotEmpty) {
        final motivoBloqueo = await ClientService.verificarBloqueoDesasociacion(
          uid: uid,
          adminId: adminId,
        );
        if (motivoBloqueo != null) {
          if (mounted) {
            final detalle = motivoBloqueo.isNotEmpty
                ? ' Motivo: $motivoBloqueo'
                : '';
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'Tu acceso a $nombreEmprendimiento fue restringido por el administrador o equipo.$detalle',
                ),
                backgroundColor: Colors.red,
                behavior: SnackBarBehavior.floating,
                duration: const Duration(seconds: 5),
              ),
            );
            setState(() => _cargando = false);
            Future.delayed(const Duration(seconds: 2), () {
              if (mounted) _procesandoQr = false;
            });
          }
          return;
        }
      }

      await ClientService.vincularUsuarioActualATienda(
        adminId: adminId,
        adminAuthUid: adminAuthUid,
        secretarioId: secretarioId,
        codigoLive: codigo,
        nombreEmprendimiento: nombreEmprendimiento,
        adminNombre: adminNombre,
        registrarEnMisTiendas: true,
      );

      if (!mounted) return;

      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const ClientShell()),
        (route) => false,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), behavior: SnackBarBehavior.floating),
        );
        setState(() => _cargando = false);
        Future.delayed(const Duration(seconds: 2), () {
          if (mounted) _procesandoQr = false;
        });
      }
    }
  }

  void _onDetectQr(BarcodeCapture capture) {
    if (_cargando || _procesandoQr) return;
    for (final barcode in capture.barcodes) {
      final raw = barcode.rawValue?.trim() ?? '';
      if (raw.isEmpty) continue;
      final codigo = InvitationCodeService.extraerCodigoDeEntrada(raw);
      if (codigo.isEmpty) continue;

      _procesandoQr = true;
      _codigoCtrl.text = codigo;
      _vincularCodigo(codigoOverride: codigo);
      break;
    }
  }

  void _mostrarModalCodigoUnico() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.surface(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        return Padding(
          padding: EdgeInsets.fromLTRB(
            22,
            18,
            22,
            MediaQuery.of(sheetCtx).viewInsets.bottom + 22,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppTheme.borderOf(sheetCtx),
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Icon(Icons.vpn_key_outlined, color: AppTheme.accent(sheetCtx), size: 20),
                  const SizedBox(width: 8),
                  Text(
                    'Ingresar Código Único',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textPrimary(sheetCtx),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Ingresa los 6 dígitos separados por un guion (ej. ABC-234).',
                style: TextStyle(fontSize: 12.5, color: AppTheme.textMuted(sheetCtx)),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _codigoCtrl,
                autofocus: true,
                textCapitalization: TextCapitalization.characters,
                inputFormatters: [_CodigoLiveFormatter()],
                maxLength: 7,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  letterSpacing: 3.5,
                  fontSize: 24,
                  color: AppTheme.accent(sheetCtx),
                ),
                decoration: InputDecoration(
                  counterText: '',
                  hintText: 'ABC-234',
                  hintStyle: TextStyle(
                    letterSpacing: 2.5,
                    fontSize: 20,
                    color: AppTheme.textMuted(sheetCtx).withValues(alpha: 0.45),
                  ),
                  filled: true,
                  fillColor: AppTheme.accentSoft(sheetCtx),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 16,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: AppTheme.accent(sheetCtx).withValues(alpha: 0.35)),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: AppTheme.accent(sheetCtx).withValues(alpha: 0.35)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: AppTheme.accent(sheetCtx), width: 2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 50,
                child: FilledButton(
                  onPressed: _cargando
                      ? null
                      : () {
                          final texto = _codigoCtrl.text.trim().toUpperCase();
                          if (texto.length < 7 || !texto.contains('-')) {
                            ScaffoldMessenger.of(sheetCtx).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Ingresa el código completo de 6 caracteres (ej. ABC-234).',
                                ),
                                backgroundColor: Colors.red,
                                behavior: SnackBarBehavior.floating,
                              ),
                            );
                            return;
                          }
                          Navigator.pop(sheetCtx);
                          _vincularCodigo(codigoOverride: texto);
                        },
                  style: FilledButton.styleFrom(
                    backgroundColor: violeta,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: const Text(
                    'Vincular tienda',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _cerrarSesion() async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          '¿Cerrar sesión?',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        content: const Text(
          'Se cerrará tu sesión y volverás a la pantalla de inicio.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: violeta),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Cerrar sesión'),
          ),
        ],
      ),
    );

    if (confirmar != true) return;
    await FirebaseAuth.instance.signOut();
    if (!mounted) return;
    Navigator.of(context).pushNamedAndRemoveUntil('/', (route) => false);
  }

  @override
  Widget build(BuildContext context) {
    final puedeVolver = Navigator.canPop(context);
    final size = MediaQuery.of(context).size;
    final boxSize = (size.width * 0.68).clamp(210.0, 265.0);

    return PopScope(
      canPop: puedeVolver,
      child: Scaffold(
        backgroundColor: AppTheme.bg(context),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
            child: Column(
              children: [
                // Top bar limpio estilo Deuna / VendiX
                Row(
                  children: [
                    if (puedeVolver)
                      IconButton(
                        icon: Icon(
                          Icons.arrow_back_ios_new,
                          color: AppTheme.textPrimary(context),
                          size: 20,
                        ),
                        onPressed: () => Navigator.maybePop(context),
                      )
                    else
                      const SizedBox(width: 48),
                    Expanded(
                      child: Column(
                        children: [
                          Text(
                            'VendiX',
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w900,
                              color: AppTheme.accent(context),
                              letterSpacing: -0.5,
                            ),
                          ),
                          Text(
                            'Vincular emprendimiento',
                            style: TextStyle(fontSize: 12, color: AppTheme.textMuted(context)),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: Icon(
                        _linternaActiva
                            ? Icons.flash_on_rounded
                            : Icons.flash_off_rounded,
                        color: _linternaActiva
                            ? AppTheme.accent(context)
                            : AppTheme.textMuted(context),
                      ),
                      tooltip: 'Linterna',
                      onPressed: () async {
                        await _scannerController.toggleTorch();
                        if (mounted) {
                          setState(() => _linternaActiva = !_linternaActiva);
                        }
                      },
                    ),
                  ],
                ),

                const Spacer(),

                // Marco del escáner QR con esquinas moradas estilo Deuna
                SizedBox(
                  width: boxSize + 24,
                  height: boxSize + 24,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(18),
                        child: SizedBox(
                          width: boxSize,
                          height: boxSize,
                          child: MobileScanner(
                            controller: _scannerController,
                            onDetect: _onDetectQr,
                            errorBuilder: (ctx, error) {
                              return Container(
                                color: AppTheme.surfaceAlt(ctx),
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Icons.videocam_off_outlined,
                                      size: 40,
                                      color: AppTheme.accent(ctx),
                                    ),
                                    const SizedBox(height: 10),
                                    Text(
                                      'Activa el permiso de cámara o usa el botón Código Único.',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: AppTheme.textMuted(ctx),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                      IgnorePointer(
                        child: CustomPaint(
                          size: Size(boxSize + 24, boxSize + 24),
                          painter: _QrCornersPainter(color: violeta),
                        ),
                      ),
                      if (_cargando)
                        Container(
                          width: boxSize,
                          height: boxSize,
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.55),
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: const Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                CircularProgressIndicator(color: Colors.white),
                                SizedBox(height: 10),
                                Text(
                                  'Validando código...',
                                  style: TextStyle(
                                    color: Colors.white,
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

                const SizedBox(height: 18),
                Text(
                  'Escanea el código QR de la tienda 📷',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textPrimary(context),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Apunta la cámara al QR que muestra el emprendedor.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: AppTheme.textMuted(context)),
                ),

                const Spacer(),

                // Botón inferior "Código Único" estilo Deuna
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: FilledButton.icon(
                    onPressed: _cargando ? null : _mostrarModalCodigoUnico,
                    icon: const Icon(Icons.pin_outlined, size: 20),
                    label: const Text(
                      'Código Único',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: violeta,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),

                if (!puedeVolver) ...[
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: _cerrarSesion,
                    child: const Text(
                      'Cerrar sesión',
                      style: TextStyle(
                        color: Colors.redAccent,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _QrCornersPainter extends CustomPainter {
  final Color color;
  _QrCornersPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 3.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    const len = 26.0;
    final w = size.width;
    final h = size.height;

    // Arriba izquierda
    canvas.drawPath(
      Path()
        ..moveTo(0, len)
        ..lineTo(0, 0)
        ..lineTo(len, 0),
      paint,
    );
    // Arriba derecha
    canvas.drawPath(
      Path()
        ..moveTo(w - len, 0)
        ..lineTo(w, 0)
        ..lineTo(w, len),
      paint,
    );
    // Abajo izquierda
    canvas.drawPath(
      Path()
        ..moveTo(0, h - len)
        ..lineTo(0, h)
        ..lineTo(len, h),
      paint,
    );
    // Abajo derecha
    canvas.drawPath(
      Path()
        ..moveTo(w - len, h)
        ..lineTo(w, h)
        ..lineTo(w, h - len),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _QrCornersPainter oldDelegate) =>
      oldDelegate.color != color;
}
