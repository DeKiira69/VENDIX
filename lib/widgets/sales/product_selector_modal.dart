import 'package:flutter/material.dart';

import '../../models/prenda_model.dart';
import '../../theme/app_theme.dart';

/// Modal inferior reutilizable para búsqueda y selección múltiple de productos
/// durante el registro de ventas (compatible con Administrador y Secretario).
class ProductSelectorModal extends StatefulWidget {
  final List<PrendaModel> productos;
  final Set<String> idsSeleccionadosIniciales;
  final Map<String, String> imagenesPorId;

  const ProductSelectorModal({
    super.key,
    required this.productos,
    required this.idsSeleccionadosIniciales,
    this.imagenesPorId = const {},
  });

  /// Abre el selector modal y devuelve el conjunto de IDs confirmados,
  /// o `null` si el usuario cierra el modal sin confirmar.
  static Future<Set<String>?> mostrar(
    BuildContext context, {
    required List<PrendaModel> productos,
    required Set<String> idsSeleccionadosIniciales,
    Map<String, String> imagenesPorId = const {},
  }) {
    return showModalBottomSheet<Set<String>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ProductSelectorModal(
        productos: productos,
        idsSeleccionadosIniciales: idsSeleccionadosIniciales,
        imagenesPorId: imagenesPorId,
      ),
    );
  }

  @override
  State<ProductSelectorModal> createState() => _ProductSelectorModalState();
}

class _ProductSelectorModalState extends State<ProductSelectorModal> {
  final TextEditingController _busquedaCtrl = TextEditingController();
  late final Set<String> _seleccionados;
  String _filtro = '';

  @override
  void initState() {
    super.initState();
    _seleccionados = Set<String>.from(widget.idsSeleccionadosIniciales);
    _busquedaCtrl.addListener(() {
      final nuevoFiltro = _busquedaCtrl.text.trim().toLowerCase();
      if (nuevoFiltro != _filtro && mounted) {
        setState(() => _filtro = nuevoFiltro);
      }
    });
  }

  @override
  void dispose() {
    _busquedaCtrl.dispose();
    super.dispose();
  }

  void _toggleProducto(String productoId) {
    setState(() {
      if (_seleccionados.contains(productoId)) {
        _seleccionados.remove(productoId);
      } else {
        _seleccionados.add(productoId);
      }
    });
  }

  Widget _buildImagenProducto(String productoId) {
    final url = widget.imagenesPorId[productoId]?.trim() ?? '';
    if (url.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Image.network(
          url,
          width: 48,
          height: 48,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => _buildPlaceholderImagen(context),
        ),
      );
    }
    return _buildPlaceholderImagen(context);
  }

  Widget _buildPlaceholderImagen(BuildContext context) {
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: AppTheme.accentSoft(context),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(
        Icons.checkroom_outlined,
        color: AppTheme.accent(context),
        size: 22,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final maxHeight = media.size.height * 0.85;

    final filtrados = widget.productos.where((p) {
      if (_filtro.isEmpty) return true;
      return p.nombre.toLowerCase().contains(_filtro);
    }).toList();

    return Padding(
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: Container(
        constraints: BoxConstraints(maxHeight: maxHeight),
        decoration: BoxDecoration(
          color: AppTheme.surface(context),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppTheme.borderOf(context),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 10, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Seleccionar productos',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textPrimary(context),
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.accentSoft(context),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      '${_seleccionados.length} selec.',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.accent(context),
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: Icon(Icons.close, color: AppTheme.textMuted(context)),
                    tooltip: 'Cerrar',
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: TextField(
                controller: _busquedaCtrl,
                decoration: InputDecoration(
                  hintText: 'Buscar producto por nombre...',
                  prefixIcon: Icon(Icons.search, color: AppTheme.accent(context)),
                  suffixIcon: _filtro.isNotEmpty
                      ? IconButton(
                          onPressed: () => _busquedaCtrl.clear(),
                          icon: const Icon(Icons.close, size: 18),
                        )
                      : null,
                  filled: true,
                  fillColor: AppTheme.surfaceAlt(context),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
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
                    borderSide: BorderSide(
                      color: AppTheme.accent(context),
                      width: 1.5,
                    ),
                  ),
                ),
              ),
            ),
            const Divider(height: 1),
            Flexible(
              child: widget.productos.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(28),
                      child: Center(
                        child: Text(
                          'No hay productos activos en el catálogo.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: AppTheme.muted, fontSize: 13),
                        ),
                      ),
                    )
                  : filtrados.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(28),
                      child: Center(
                        child: Text(
                          'No se encontraron productos para "$_filtro".',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: AppTheme.muted,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                      shrinkWrap: true,
                      itemCount: filtrados.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final prenda = filtrados[index];
                        final seleccionado = _seleccionados.contains(prenda.id);

                        return Material(
                          color: seleccionado
                              ? AppTheme.accentSoft(context)
                              : AppTheme.surfaceAlt(context),
                          borderRadius: BorderRadius.circular(14),
                          child: InkWell(
                            onTap: () => _toggleProducto(prenda.id),
                            borderRadius: BorderRadius.circular(14),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: seleccionado
                                      ? AppTheme.accent(context)
                                      : AppTheme.borderOf(context),
                                  width: seleccionado ? 1.4 : 1,
                                ),
                              ),
                              child: Row(
                                children: [
                                  _buildImagenProducto(prenda.id),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          prenda.nombre,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                            color: AppTheme.textPrimary(context),
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Wrap(
                                          spacing: 8,
                                          runSpacing: 4,
                                          crossAxisAlignment:
                                              WrapCrossAlignment.center,
                                          children: [
                                            Text(
                                              '\$${prenda.precio.toStringAsFixed(2)}',
                                              style: TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.bold,
                                                color: AppTheme.accent(context),
                                              ),
                                            ),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 7,
                                                    vertical: 2,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: AppTheme.surface(context),
                                                borderRadius:
                                                    BorderRadius.circular(6),
                                              ),
                                              child: Text(
                                                'Stock: ${prenda.stock}',
                                                style: TextStyle(
                                                  fontSize: 10,
                                                  color: AppTheme.textMuted(
                                                    context,
                                                  ),
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                  Checkbox(
                                    value: seleccionado,
                                    activeColor: AppTheme.violet,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(5),
                                    ),
                                    onChanged: (_) => _toggleProducto(prenda.id),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            ),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
              decoration: BoxDecoration(
                color: AppTheme.surface(context),
                border: Border(
                  top: BorderSide(color: AppTheme.borderOf(context)),
                ),
              ),
              child: SafeArea(
                top: false,
                child: SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: FilledButton.icon(
                    onPressed: () {
                      Navigator.pop(context, Set<String>.from(_seleccionados));
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.violet,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: const Icon(Icons.check_rounded, size: 18),
                    label: Text(
                      _seleccionados.isEmpty
                          ? 'Confirmar selección'
                          : 'Confirmar selección (${_seleccionados.length})',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
