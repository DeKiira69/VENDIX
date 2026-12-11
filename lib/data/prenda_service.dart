import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/prenda_model.dart';
import '../services/client_service.dart';
import '../services/id_service.dart';

class PrendaService {
  final CollectionReference _prendasRef =
      FirebaseFirestore.instance.collection('productos');

  String _resolverAdminId(String? adminId) {
    final directo = adminId?.trim() ?? '';
    if (directo.isNotEmpty) return directo;
    return ClientService.activeAdminId.trim();
  }

  // Stream en tiempo real del catálogo aislado estrictamente por emprendimiento (adminId)
  Stream<List<PrendaModel>> getPrendasStream({String? adminId}) {
    final targetAdminId = _resolverAdminId(adminId);
    if (targetAdminId.isEmpty) {
      return Stream.value(const []);
    }
    return _prendasRef
        .where('adminId', isEqualTo: targetAdminId)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs
          .map((doc) => PrendaModel.fromFirestore(doc))
          .toList();
    });
  }

  // Agregar nuevo producto a Firestore con ID consecutivo legible: PrendNNN_NombreProducto
  Future<String> agregarPrenda({
    required String nombre,
    required double precio,
    int stock = 0,
    String? adminId,
  }) async {
    final adminIdFinal = _resolverAdminId(adminId);
    if (adminIdFinal.isEmpty) {
      throw ArgumentError(
        'No se pudo identificar el emprendimiento activo para guardar el producto.',
      );
    }

    final idPrenda = await IdService.generarIdPrenda(nombre);

    await _prendasRef.doc(idPrenda).set({
      'id': idPrenda,
      'codigo': idPrenda,
      'adminId': adminIdFinal,
      'nombre': nombre.trim(),
      'precio': precio,
      'activa': true,
      'stock': stock,
      'fecha_creacion': FieldValue.serverTimestamp(),
    });

    return idPrenda;
  }

  // Editar producto existente
  Future<void> actualizarPrenda({
    required String id,
    required String nombre,
    required double precio,
    bool? activa,
    int? stock,
    String? adminId,
  }) async {
    final adminIdFinal = _resolverAdminId(adminId);
    if (adminIdFinal.isEmpty) {
      throw ArgumentError(
        'No se pudo identificar el emprendimiento activo para actualizar el producto.',
      );
    }

    final Map<String, dynamic> datos = {
      'adminId': adminIdFinal,
      'nombre': nombre.trim(),
      'precio': precio,
    };
    if (activa != null) datos['activa'] = activa;
    if (stock != null) datos['stock'] = stock;

    await _prendasRef.doc(id).update(datos);
  }

  // Cambiar estado activa/inactiva
  Future<void> toggleActiva(String id, bool valorActual) async {
    await _prendasRef.doc(id).update({'activa': !valorActual});
  }

  // Eliminar prenda
  Future<void> eliminarPrenda(String id) async {
    await _prendasRef.doc(id).delete();
  }
}
