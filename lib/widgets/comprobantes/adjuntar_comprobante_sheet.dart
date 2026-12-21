import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../services/comprobante_service.dart';
import '../../theme/app_theme.dart';

/// Modal inferior para que el cliente adjunte un comprobante de pago
/// (tanto en Flujo A vinculado a un `pagoId` como en Flujo B informando un nuevo abono).
class AdjuntarComprobanteSheet extends StatefulWidget {
  final String adminId;
  final String nombreEmprendimiento;
  final String clienteId;
  final String clienteUid;
  final String clienteNombre;
  final String pagoIdPreseleccionado;
  final double? montoPreseleccionado;

  const AdjuntarComprobanteSheet({
    super.key,
    required this.adminId,
    required this.nombreEmprendimiento,
    required this.clienteId,
    required this.clienteUid,
    required this.clienteNombre,
    this.pagoIdPreseleccionado = '',
    this.montoPreseleccionado,
  });

  static Future<bool?> mostrar(
    BuildContext context, {
    required String adminId,
    required String nombreEmprendimiento,
    required String clienteId,
    required String clienteUid,
    required String clienteNombre,
    String pagoIdPreseleccionado = '',
    double? montoPreseleccionado,
  }) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AdjuntarComprobanteSheet(
        adminId: adminId,
        nombreEmprendimiento: nombreEmprendimiento,
        clienteId: clienteId,
        clienteUid: clienteUid,
        clienteNombre: clienteNombre,
        pagoIdPreseleccionado: pagoIdPreseleccionado,
        montoPreseleccionado: montoPreseleccionado,
      ),
    );
  }

  @override
  State<AdjuntarComprobanteSheet> createState() =>
      _AdjuntarComprobanteSheetState();
}

class _AdjuntarComprobanteSheetState extends State<AdjuntarComprobanteSheet> {
  final _formKey = GlobalKey<FormState>();
  final _montoCtrl = TextEditingController();
  final _observacionCtrl = TextEditingController();
  final _picker = ImagePicker();

  String _metodoPago = ComprobanteService.metodosPago.first;
  Uint8List? _imagenBytes;
  String? _errorImagen;
  bool _enviando = false;

  @override
  void initState() {
    super.initState();
    if (widget.montoPreseleccionado != null && widget.montoPreseleccionado! > 0) {
      _montoCtrl.text = widget.montoPreseleccionado!.toStringAsFixed(2);
    }
  }

  @override
  void dispose() {
    _montoCtrl.dispose();
    _observacionCtrl.dispose();
    super.dispose();
  }

  Future<void> _seleccionarImagen(ImageSource source) async {
    try {
      final file = await _picker.pickImage(
        source: source,
        imageQuality: 75,
        maxWidth: 1400,
        maxHeight: 1400,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      setState(() {
        _imagenBytes = bytes;
        _errorImagen = null;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('No se pudo cargar la imagen: $e'),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _abrirSelectorOrigenImagen() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: AppTheme.surface(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Fotografía del comprobante',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.textPrimary(ctx),
                ),
              ),
              const SizedBox(height: 14),
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                tileColor: AppTheme.accentSoft(ctx),
                leading: Icon(
                  Icons.camera_alt_outlined,
                  color: AppTheme.accent(ctx),
                ),
                title: Text(
                  'Tomar foto con la cámara',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textPrimary(ctx),
                  ),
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
                title: Text(
                  'Elegir desde la galería',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textPrimary(ctx),
                  ),
                ),
                onTap: () => Navigator.pop(ctx, ImageSource.gallery),
              ),
            ],
          ),
        ),
      ),
    );

    if (source != null) {
      await _seleccionarImagen(source);
    }
  }

  Future<void> _enviar() async {
    FocusScope.of(context).unfocus();
    final valido = _formKey.currentState?.validate() ?? false;
    if (_imagenBytes == null) {
      setState(() {
        _errorImagen = 'Adjunta la fotografía o captura del comprobante.';
      });
    }
    if (!valido || _imagenBytes == null || _enviando) return;

    final monto =
        double.tryParse(_montoCtrl.text.trim().replaceAll(',', '.')) ?? 0.0;

    setState(() => _enviando = true);
    try {
      await ComprobanteService.subirComprobante(
        imagenBytes: _imagenBytes!,
        adminId: widget.adminId,
        nombreEmprendimiento: widget.nombreEmprendimiento,
        clienteId: widget.clienteId,
        clienteUid: widget.clienteUid,
        clienteNombre: widget.clienteNombre,
        monto: monto,
        metodoPago: _metodoPago,
        observacion: _observacionCtrl.text.trim(),
        pagoId: widget.pagoIdPreseleccionado,
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Comprobante enviado correctamente para verificación.'),
          backgroundColor: AppTheme.green,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al enviar comprobante: $e'),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.9,
      ),
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 14,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      decoration: BoxDecoration(
        color: AppTheme.surface(context),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Adjuntar comprobante',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textPrimary(context),
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: _enviando ? null : () => Navigator.pop(context),
                    icon: Icon(
                      Icons.close_rounded,
                      color: AppTheme.textMuted(context),
                    ),
                  ),
                ],
              ),
              if (widget.pagoIdPreseleccionado.isNotEmpty) ...[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  margin: const EdgeInsets.only(bottom: 10),
                  decoration: BoxDecoration(
                    color: AppTheme.greenSoft(context),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    'Respaldo para el pago ${widget.pagoIdPreseleccionado}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.greenOf(context),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 6),
              // Selector de fotografía del comprobante
              InkWell(
                onTap: _enviando ? null : _abrirSelectorOrigenImagen,
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceAlt(context),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: _errorImagen != null
                          ? Colors.red
                          : AppTheme.accent(context).withValues(alpha: 0.45),
                      width: 1.4,
                    ),
                  ),
                  child: _imagenBytes != null
                      ? Column(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Image.memory(
                                _imagenBytes!,
                                height: 150,
                                width: double.infinity,
                                fit: BoxFit.cover,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Toca para cambiar la fotografía',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.accent(context),
                              ),
                            ),
                          ],
                        )
                      : Column(
                          children: [
                            Icon(
                              Icons.add_photo_alternate_outlined,
                              color: AppTheme.accent(context),
                              size: 32,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Fotografía del comprobante',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.textPrimary(context),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Cámara o galería del dispositivo',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppTheme.textMuted(context),
                              ),
                            ),
                          ],
                        ),
                ),
              ),
              if (_errorImagen != null) ...[
                const SizedBox(height: 6),
                Text(
                  _errorImagen!,
                  style: const TextStyle(
                    color: Colors.red,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const SizedBox(height: 16),

              // Monto pagado
              Text(
                'Monto pagado (\$)',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textPrimary(context),
                ),
              ),
              const SizedBox(height: 6),
              TextFormField(
                controller: _montoCtrl,
                enabled: !_enviando,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  hintText: '25.00',
                  prefixText: '\$ ',
                  filled: true,
                  fillColor: AppTheme.surfaceAlt(context),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: AppTheme.borderOf(context)),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: AppTheme.borderOf(context)),
                  ),
                ),
                validator: (v) {
                  final val = double.tryParse(
                    (v ?? '').trim().replaceAll(',', '.'),
                  );
                  if (val == null || val <= 0) {
                    return 'Ingresa un monto válido mayor a cero.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // Método de pago
              Text(
                'Método de pago',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textPrimary(context),
                ),
              ),
              const SizedBox(height: 6),
              ...ComprobanteService.metodosPago.map((metodo) {
                final seleccionado = _metodoPago == metodo;
                return InkWell(
                  onTap: _enviando
                      ? null
                      : () => setState(() => _metodoPago = metodo),
                  borderRadius: BorderRadius.circular(10),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        Icon(
                          seleccionado
                              ? Icons.radio_button_checked
                              : Icons.radio_button_off,
                          size: 20,
                          color: seleccionado
                              ? AppTheme.accent(context)
                              : AppTheme.textMuted(context),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          metodo,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: seleccionado
                                ? FontWeight.w600
                                : FontWeight.normal,
                            color: AppTheme.textPrimary(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
              const SizedBox(height: 12),

              // Observación opcional
              Text(
                'Observación (opcional)',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textPrimary(context),
                ),
              ),
              const SizedBox(height: 6),
              TextFormField(
                controller: _observacionCtrl,
                enabled: !_enviando,
                maxLines: 2,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  hintText: 'Información adicional del pago...',
                  filled: true,
                  fillColor: AppTheme.surfaceAlt(context),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: AppTheme.borderOf(context)),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: AppTheme.borderOf(context)),
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Banner informativo
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppTheme.accentSoft(context),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'El emprendimiento deberá verificar el pago antes de actualizar tu saldo.',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppTheme.accent(context),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(height: 16),

              SizedBox(
                height: 50,
                child: FilledButton(
                  onPressed: _enviando ? null : _enviar,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppTheme.violet,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: _enviando
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.3,
                            color: Colors.white,
                          ),
                        )
                      : const Text(
                          'Enviar comprobante',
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
  }
}
