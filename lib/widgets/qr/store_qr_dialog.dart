import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../models/administrador_model.dart';
import '../../services/invitation_code_service.dart';
import '../../theme/app_theme.dart';
import '../vendix_logo.dart';

/// Diálogo que muestra el código QR oficial del emprendimiento usando
/// la API gratuita de QuickChart y la identidad visual de VendiX,
/// permitiendo además descargarlo como PNG y compartirlo.
class StoreQrDialog extends StatefulWidget {
  final AdministradorModel admin;

  const StoreQrDialog({super.key, required this.admin});

  static Future<void> mostrar(
    BuildContext context, {
    required AdministradorModel admin,
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) => StoreQrDialog(admin: admin),
    );
  }

  @override
  State<StoreQrDialog> createState() => _StoreQrDialogState();
}

class _StoreQrDialogState extends State<StoreQrDialog> {
  final GlobalKey _qrBoundaryKey = GlobalKey();

  late Future<String> _codigoFuture;
  int _reloadKey = 0;
  bool _qrImagenCargada = false;
  bool _qrImagenError = false;
  bool _exportando = false;

  @override
  void initState() {
    super.initState();
    _codigoFuture = InvitationCodeService.obtenerOGenerarCodigoAdmin(
      widget.admin.id,
    );
  }

  void _reintentar() {
    setState(() {
      _reloadKey++;
      _qrImagenCargada = false;
      _qrImagenError = false;
      _codigoFuture = InvitationCodeService.obtenerOGenerarCodigoAdmin(
        widget.admin.id,
      );
    });
  }

  String _nombreTiendaVisible() {
    if (widget.admin.nombreEmprendimiento.trim().isNotEmpty) {
      return widget.admin.nombreEmprendimiento.trim();
    }
    if (widget.admin.nombreCompleto.trim().isNotEmpty) {
      return widget.admin.nombreCompleto.trim();
    }
    return 'Mi_Emprendimiento';
  }

  String _construirNombreArchivoQr() {
    final base = _nombreTiendaVisible()
        .replaceAll(RegExp(r'[áàäâã]', caseSensitive: false), 'a')
        .replaceAll(RegExp(r'[éèëê]', caseSensitive: false), 'e')
        .replaceAll(RegExp(r'[íìïî]', caseSensitive: false), 'i')
        .replaceAll(RegExp(r'[óòöôõ]', caseSensitive: false), 'o')
        .replaceAll(RegExp(r'[úùüû]', caseSensitive: false), 'u')
        .replaceAll(RegExp(r'[ñ]', caseSensitive: false), 'n')
        .replaceAll(RegExp(r'[^a-zA-Z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    final limpio = base.isEmpty ? 'Emprendimiento' : base;
    return 'VendiX_QR_$limpio.png';
  }

  Future<Uint8List?> _capturarQrPngBytes() async {
    if (!_qrImagenCargada || _qrImagenError) {
      _mostrarSnack(
        'Espera a que el código QR termine de cargar antes de exportarlo.',
        esError: true,
      );
      return null;
    }

    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return null;

    final boundaryContext = _qrBoundaryKey.currentContext;
    if (boundaryContext == null || !boundaryContext.mounted) {
      _mostrarSnack('No se pudo preparar la imagen del QR.', esError: true);
      return null;
    }

    final renderObject = boundaryContext.findRenderObject();
    if (renderObject is! RenderRepaintBoundary) {
      _mostrarSnack('No se pudo capturar el código QR.', esError: true);
      return null;
    }

    final ui.Image image = await renderObject.toImage(pixelRatio: 3.0);
    final ByteData? byteData = await image.toByteData(
      format: ui.ImageByteFormat.png,
    );
    image.dispose();

    if (byteData == null) {
      _mostrarSnack('No se pudo codificar el PNG del QR.', esError: true);
      return null;
    }

    return byteData.buffer.asUint8List();
  }

  Future<File> _guardarEnDispositivo(Uint8List bytes, String nombreArchivo) async {
    if (Platform.isAndroid) {
      try {
        final downloadsDir = Directory('/storage/emulated/0/Download');
        if (await downloadsDir.exists()) {
          final file = File('${downloadsDir.path}/$nombreArchivo');
          await file.writeAsBytes(bytes, flush: true);
          return file;
        }
      } catch (_) {
        // Fallback seguro a almacenamiento propio de la app en Android 10+
      }
    }

    final appDir = await getApplicationDocumentsDirectory();
    final file = File('${appDir.path}/$nombreArchivo');
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  Future<void> _descargarQr() async {
    if (_exportando) return;
    setState(() => _exportando = true);

    try {
      final bytes = await _capturarQrPngBytes();
      if (bytes == null || !mounted) return;

      final nombreArchivo = _construirNombreArchivoQr();
      final archivo = await _guardarEnDispositivo(bytes, nombreArchivo);
      if (!mounted) return;

      final enDescargas = archivo.path.contains('/Download/');
      _mostrarSnack(
        enDescargas
            ? 'QR guardado en Descargas: $nombreArchivo'
            : 'QR guardado en el dispositivo: $nombreArchivo',
      );
    } catch (e) {
      if (mounted) {
        _mostrarSnack('Error al guardar el QR: $e', esError: true);
      }
    } finally {
      if (mounted) setState(() => _exportando = false);
    }
  }

  Future<void> _compartirQr(String codigo) async {
    if (_exportando) return;
    setState(() => _exportando = true);

    try {
      final bytes = await _capturarQrPngBytes();
      if (bytes == null || !mounted) return;

      final tempDir = await getTemporaryDirectory();
      final nombreArchivo = _construirNombreArchivoQr();
      final file = File('${tempDir.path}/$nombreArchivo');
      await file.writeAsBytes(bytes, flush: true);
      if (!mounted) return;

      final nombreTienda = _nombreTiendaVisible();
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'image/png')],
          text:
              'Escanea este código QR para unirte a $nombreTienda en VendiX (Código: $codigo)',
          subject: 'Código QR VendiX - $nombreTienda',
        ),
      );
    } catch (e) {
      if (mounted) {
        _mostrarSnack('Error al compartir el QR: $e', esError: true);
      }
    } finally {
      if (mounted) setState(() => _exportando = false);
    }
  }

  void _mostrarMenuContextualQr(String codigo) {
    if (_exportando || !_qrImagenCargada || _qrImagenError) return;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppTheme.surface(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: AppTheme.borderOf(sheetCtx),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 10),
              ListTile(
                leading: Icon(
                  Icons.download_rounded,
                  color: AppTheme.accent(sheetCtx),
                ),
                title: const Text(
                  'Descargar QR (PNG)',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: const Text(
                  'Guardar imagen con el logotipo de VendiX',
                  style: TextStyle(fontSize: 12),
                ),
                onTap: () {
                  Navigator.pop(sheetCtx);
                  _descargarQr();
                },
              ),
              ListTile(
                leading: Icon(
                  Icons.share_rounded,
                  color: AppTheme.accent(sheetCtx),
                ),
                title: const Text(
                  'Compartir QR',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: const Text(
                  'Enviar por WhatsApp, Telegram o redes sociales',
                  style: TextStyle(fontSize: 12),
                ),
                onTap: () {
                  Navigator.pop(sheetCtx);
                  _compartirQr(codigo);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _mostrarSnack(String mensaje, {bool esError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(mensaje),
        backgroundColor: esError ? Colors.redAccent : AppTheme.green,
        duration: const Duration(seconds: 3),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final nombreTienda = _nombreTiendaVisible();

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
      child: Container(
        decoration: BoxDecoration(
          color: AppTheme.surface(context),
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: AppTheme.shadowColor(context),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: Stack(
            children: [
              // Marca de agua muy tenue con el logo de VendiX (no afecta el QR)
              Positioned(
                right: -28,
                bottom: -24,
                child: IgnorePointer(
                  child: Opacity(
                    opacity: 0.045,
                    child: const VendixLogo(
                      size: 165,
                      showText: false,
                      animateEntrance: false,
                      continuousLoop: false,
                    ),
                  ),
                ),
              ),
              Positioned(
                left: -30,
                top: -20,
                child: IgnorePointer(
                  child: Opacity(
                    opacity: 0.035,
                    child: const VendixLogo(
                      size: 115,
                      showText: false,
                      animateEntrance: false,
                      continuousLoop: false,
                    ),
                  ),
                ),
              ),

              SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
                child: FutureBuilder<String>(
                  future: _codigoFuture,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const SizedBox(
                        height: 310,
                        child: Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              CircularProgressIndicator(color: AppTheme.violet),
                              SizedBox(height: 12),
                              Text(
                                'Cargando código del emprendimiento...',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: AppTheme.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }

                    if (snapshot.hasError ||
                        !snapshot.hasData ||
                        snapshot.data!.isEmpty) {
                      return SizedBox(
                        height: 260,
                        child: Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.error_outline,
                                color: Colors.redAccent,
                                size: 40,
                              ),
                              const SizedBox(height: 10),
                              Text(
                                'No se pudo obtener el código de invitación.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.textPrimary(context),
                                ),
                              ),
                              const SizedBox(height: 12),
                              FilledButton.icon(
                                onPressed: _reintentar,
                                icon: const Icon(Icons.refresh, size: 18),
                                label: const Text('Reintentar'),
                                style: FilledButton.styleFrom(
                                  backgroundColor: AppTheme.violet,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }

                    final codigo = snapshot.data!;
                    final qrUrl = InvitationCodeService.construirUrlQrQuickChart(
                      codigo,
                    );

                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: AppTheme.accentSoft(context),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.qr_code_2_rounded,
                                    size: 14,
                                    color: AppTheme.accent(context),
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    'INVITACIÓN VENDIX',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                      letterSpacing: 0.9,
                                      color: AppTheme.accent(context),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Spacer(),
                            IconButton(
                              onPressed: () => Navigator.of(context).pop(),
                              icon: const Icon(Icons.close_rounded, size: 20),
                              color: AppTheme.textMuted(context),
                              visualDensity: VisualDensity.compact,
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          nombreTienda,
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.textPrimary(context),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Comparte este QR para que tus clientes se asocien a tu tienda.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12,
                            color: AppTheme.textMuted(context),
                          ),
                        ),
                        const SizedBox(height: 14),

                        // Tarjeta exportable del QR (fondo blanco sólido + QR morado + logo central)
                        GestureDetector(
                          onTap: () => _mostrarMenuContextualQr(codigo),
                          child: Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: AppTheme.violet.withValues(alpha: 0.18),
                                width: 1.5,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.05),
                                  blurRadius: 12,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: RepaintBoundary(
                              key: _qrBoundaryKey,
                              child: Container(
                                color: Colors.white,
                                padding: const EdgeInsets.all(10),
                                child: SizedBox(
                                  width: 220,
                                  height: 220,
                                  child: Stack(
                                    alignment: Alignment.center,
                                    children: [
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(8),
                                        child: Image.network(
                                          qrUrl,
                                          key: ValueKey('qr_${codigo}_$_reloadKey'),
                                          width: 220,
                                          height: 220,
                                          fit: BoxFit.contain,
                                          frameBuilder: (
                                            ctx,
                                            child,
                                            frame,
                                            wasSync,
                                          ) {
                                            if (frame != null &&
                                                !_qrImagenCargada) {
                                              WidgetsBinding.instance
                                                  .addPostFrameCallback((_) {
                                                if (mounted) {
                                                  setState(() {
                                                    _qrImagenCargada = true;
                                                    _qrImagenError = false;
                                                  });
                                                }
                                              });
                                            }
                                            return child;
                                          },
                                          loadingBuilder: (ctx, child, progress) {
                                            if (progress == null) return child;
                                            return const Center(
                                              child: CircularProgressIndicator(
                                                color: AppTheme.violet,
                                              ),
                                            );
                                          },
                                          errorBuilder: (ctx, err, stack) {
                                            if (!_qrImagenError) {
                                              WidgetsBinding.instance
                                                  .addPostFrameCallback((_) {
                                                if (mounted) {
                                                  setState(() {
                                                    _qrImagenError = true;
                                                    _qrImagenCargada = false;
                                                  });
                                                }
                                              });
                                            }
                                            return Column(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                              children: [
                                                const Icon(
                                                  Icons.wifi_off_rounded,
                                                  size: 36,
                                                  color: AppTheme.muted,
                                                ),
                                                const SizedBox(height: 8),
                                                const Text(
                                                  'Sin conexión para cargar el QR',
                                                  textAlign: TextAlign.center,
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    color: AppTheme.muted,
                                                  ),
                                                ),
                                                TextButton(
                                                  onPressed: _reintentar,
                                                  child: const Text('Reintentar'),
                                                ),
                                              ],
                                            );
                                          },
                                        ),
                                      ),
                                      // Logo central moderado con margen blanco protector
                                      Container(
                                        padding: const EdgeInsets.all(5),
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius:
                                              BorderRadius.circular(13),
                                          boxShadow: [
                                            BoxShadow(
                                              color: Colors.black.withValues(
                                                alpha: 0.08,
                                              ),
                                              blurRadius: 6,
                                            ),
                                          ],
                                        ),
                                        child: const VendixLogo(
                                          size: 38,
                                          showText: false,
                                          animateEntrance: false,
                                          continuousLoop: false,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),

                        const SizedBox(height: 12),

                        // Código en texto copiable debajo del QR
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 9,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.surfaceAlt(context),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: AppTheme.accent(context).withValues(alpha: 0.24),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'CÓDIGO DE INVITACIÓN',
                                    style: TextStyle(
                                      fontSize: 9,
                                      fontWeight: FontWeight.bold,
                                      letterSpacing: 0.9,
                                      color: AppTheme.textMuted(context),
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    codigo,
                                    style: TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.bold,
                                      letterSpacing: 2.2,
                                      color: AppTheme.accent(context),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(width: 14),
                              IconButton.filledTonal(
                                onPressed: () {
                                  Clipboard.setData(
                                    ClipboardData(text: codigo),
                                  );
                                  _mostrarSnack(
                                    'Código copiado al portapapeles',
                                  );
                                },
                                icon: const Icon(Icons.copy_rounded, size: 18),
                                tooltip: 'Copiar código',
                                style: IconButton.styleFrom(
                                  backgroundColor: AppTheme.accentSoft(context),
                                  foregroundColor: AppTheme.accent(context),
                                ),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 14),

                        // Acciones compactas: Descargar QR y Compartir QR
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: (_exportando || !_qrImagenCargada)
                                    ? null
                                    : _descargarQr,
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: AppTheme.violet,
                                  side: BorderSide(
                                    color: AppTheme.violet.withValues(alpha: 0.4),
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 11,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                icon: _exportando
                                    ? const SizedBox(
                                        width: 15,
                                        height: 15,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: AppTheme.violet,
                                        ),
                                      )
                                    : const Icon(
                                        Icons.download_rounded,
                                        size: 18,
                                      ),
                                label: const Text(
                                  'Descargar',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: FilledButton.icon(
                                onPressed: (_exportando || !_qrImagenCargada)
                                    ? null
                                    : () => _compartirQr(codigo),
                                style: FilledButton.styleFrom(
                                  backgroundColor: AppTheme.violet,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 11,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                icon: const Icon(
                                  Icons.share_rounded,
                                  size: 18,
                                ),
                                label: const Text(
                                  'Compartir',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
