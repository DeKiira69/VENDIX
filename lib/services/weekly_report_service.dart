import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/reports/report_models.dart';
import 'reports/excel_report_service.dart';
import 'reports/report_data_service.dart';
import 'reports/report_permission_service.dart';
import 'support_service.dart';

enum EstadoCicloReporte { alDia, porVencer, atrasado }

/// Estado calculado del ciclo semanal de 7 días de un emprendimiento.
class EstadoReporteSemanal {
  final EstadoCicloReporte estado;
  final int diasRestantes;
  final int diasAtraso;
  final DateTime? ultimoReporte;
  final DateTime fechaBaseCiclo;
  final DateTime proximoVencimiento;

  const EstadoReporteSemanal({
    required this.estado,
    required this.diasRestantes,
    required this.diasAtraso,
    required this.ultimoReporte,
    required this.fechaBaseCiclo,
    required this.proximoVencimiento,
  });

  String get subtituloDinamico {
    switch (estado) {
      case EstadoCicloReporte.atrasado:
        final d = diasAtraso == 1 ? '1 día' : '$diasAtraso días';
        return 'Reporte atrasado por $d • Envíalo ahora';
      case EstadoCicloReporte.porVencer:
        if (diasRestantes <= 0) {
          return 'Reporte semanal • Te toca enviarlo hoy';
        }
        return 'Reporte semanal • Falta 1 día para el próximo envío';
      case EstadoCicloReporte.alDia:
        return 'Reporte semanal • Faltan $diasRestantes días para el próximo envío';
    }
  }

  String get badgeTexto {
    switch (estado) {
      case EstadoCicloReporte.atrasado:
        return 'Atrasado ${diasAtraso}d';
      case EstadoCicloReporte.porVencer:
        return diasRestantes <= 0 ? 'Vence hoy' : 'Falta 1 día';
      case EstadoCicloReporte.alDia:
        return 'Al día (${diasRestantes}d)';
    }
  }
}

/// Resumen estructurado del periodo semanal listo para vista previa y envío.
class ResumenReporteSemanal {
  final DateTime fechaInicio;
  final DateTime fechaFin;
  final double totalVendido;
  final double totalCobrado;
  final double totalPendiente;
  final int cantidadVentas;
  final int prendasVendidas;
  final List<Map<String, dynamic>> ventasResumen;
  final ReportData reportDataCompleto;

  const ResumenReporteSemanal({
    required this.fechaInicio,
    required this.fechaFin,
    required this.totalVendido,
    required this.totalCobrado,
    required this.totalPendiente,
    required this.cantidadVentas,
    required this.prendasVendidas,
    required this.ventasResumen,
    required this.reportDataCompleto,
  });
}

/// Servicio centralizado del seguimiento semanal de ventas (ciclo de 7 días)
/// entre emprendedores aprobados y Soporte Técnico.
///
/// Reutiliza `ReportDataService` y `ExcelReportService` sin duplicar lógica.
class WeeklyReportService {
  WeeklyReportService._();

  static final FirebaseFirestore _db = FirebaseFirestore.instance;
  static const int diasCiclo = 7;

  static DateTime? _aDateTime(dynamic valor) {
    if (valor is Timestamp) return valor.toDate();
    if (valor is DateTime) return valor;
    if (valor is String && valor.isNotEmpty) return DateTime.tryParse(valor);
    return null;
  }

  /// Calcula el estado del ciclo semanal de 7 días con retrocompatibilidad:
  /// si el emprendimiento aún no tiene `ultimo_reporte_enviado`, toma su
  /// `fecha_revision`, `creadoEn` o la fecha actual.
  static EstadoReporteSemanal calcularEstadoSemanal(
    Map<String, dynamic> adminData, {
    DateTime? ahoraOverride,
  }) {
    final ahora = ahoraOverride ?? DateTime.now();
    final hoy = DateTime(ahora.year, ahora.month, ahora.day);

    final ultimoReporte = _aDateTime(adminData['ultimo_reporte_enviado']);
    final fechaBase = ultimoReporte ??
        _aDateTime(adminData['fecha_revision']) ??
        _aDateTime(adminData['creadoEn']) ??
        ahora;

    final baseDia = DateTime(fechaBase.year, fechaBase.month, fechaBase.day);
    final diasTranscurridos = hoy.difference(baseDia).inDays.clamp(0, 9999);
    final diasRestantes = diasCiclo - diasTranscurridos;
    final proximoVencimiento = baseDia.add(const Duration(days: diasCiclo));

    if (diasRestantes < 0) {
      return EstadoReporteSemanal(
        estado: EstadoCicloReporte.atrasado,
        diasRestantes: 0,
        diasAtraso: -diasRestantes,
        ultimoReporte: ultimoReporte,
        fechaBaseCiclo: fechaBase,
        proximoVencimiento: proximoVencimiento,
      );
    }

    if (diasRestantes <= 1) {
      return EstadoReporteSemanal(
        estado: EstadoCicloReporte.porVencer,
        diasRestantes: diasRestantes,
        diasAtraso: 0,
        ultimoReporte: ultimoReporte,
        fechaBaseCiclo: fechaBase,
        proximoVencimiento: proximoVencimiento,
      );
    }

    return EstadoReporteSemanal(
      estado: EstadoCicloReporte.alDia,
      diasRestantes: diasRestantes,
      diasAtraso: 0,
      ultimoReporte: ultimoReporte,
      fechaBaseCiclo: fechaBase,
      proximoVencimiento: proximoVencimiento,
    );
  }

  /// Construye el resumen del periodo semanal reutilizando `ReportDataService`.
  static Future<ResumenReporteSemanal> construirResumenPeriodo({
    required String adminId,
    required String nombreEmprendimiento,
    required String nombreUsuario,
    DateTime? ultimoReporte,
  }) async {
    final permiso = ReportPermissionResult(
      autorizado: true,
      rol: ReportRole.administrador,
      adminId: adminId,
      nombreEmprendimiento: nombreEmprendimiento,
      nombreUsuario: nombreUsuario,
    );

    final reportData = await ReportDataService.recopilarDatos(permiso: permiso);
    final ahora = DateTime.now();
    final fechaInicio = ultimoReporte ?? ahora.subtract(const Duration(days: diasCiclo));

    final ventasPeriodo = reportData.ventas
        .where((v) => !v.fecha.isBefore(fechaInicio) && !v.fecha.isAfter(ahora))
        .toList();
    final pagosPeriodo = reportData.pagos
        .where((p) => !p.fecha.isBefore(fechaInicio) && !p.fecha.isAfter(ahora))
        .toList();

    double totalVendido = 0;
    int prendasVendidas = 0;
    for (final v in ventasPeriodo) {
      totalVendido += v.subtotal;
      prendasVendidas += v.cantidad;
    }

    double totalCobrado = 0;
    for (final p in pagosPeriodo) {
      totalCobrado += p.monto;
    }

    final totalPendiente =
        (totalVendido - totalCobrado).clamp(0.0, double.infinity);

    final ventasResumen = ventasPeriodo.take(100).map((v) {
      return <String, dynamic>{
        'id': v.id,
        'codigo': v.codigo,
        'fecha': Timestamp.fromDate(v.fecha),
        'clienteNombre': v.clienteNombre,
        'prendaNombre': v.prendaNombre,
        'cantidad': v.cantidad,
        'subtotal': v.subtotal,
      };
    }).toList();

    return ResumenReporteSemanal(
      fechaInicio: fechaInicio,
      fechaFin: ahora,
      totalVendido: totalVendido,
      totalCobrado: totalCobrado,
      totalPendiente: totalPendiente,
      cantidadVentas: ventasPeriodo.length,
      prendasVendidas: prendasVendidas,
      ventasResumen: ventasResumen,
      reportDataCompleto: reportData,
    );
  }

  /// Guarda el reporte semanal en Firestore, actualiza `ultimo_reporte_enviado`
  /// y reinicia automáticamente el contador de 7 días.
  static Future<String> enviarReporteSemanal({
    required String adminId,
    required String nombreEmprendimiento,
    required String nombreEmprendedor,
    required ResumenReporteSemanal resumen,
    String notas = '',
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw Exception('No hay sesión activa.');

    final ahora = DateTime.now();
    final reporteId = 'rep_${ahora.millisecondsSinceEpoch}';
    final proximoVence = ahora.add(const Duration(days: diasCiclo));

    final payloadReporte = <String, dynamic>{
      'id': reporteId,
      'adminId': adminId,
      'emprendedorUid': user.uid,
      'nombreEmprendimiento': nombreEmprendimiento,
      'nombreEmprendedor': nombreEmprendedor,
      'fecha_inicio': Timestamp.fromDate(resumen.fechaInicio),
      'fecha_fin': Timestamp.fromDate(resumen.fechaFin),
      'total_vendido': resumen.totalVendido,
      'total_cobrado': resumen.totalCobrado,
      'total_pendiente': resumen.totalPendiente,
      'cantidad_ventas': resumen.cantidadVentas,
      'prendas_vendidas': resumen.prendasVendidas,
      'notas': notas.trim(),
      'ventas_resumen': resumen.ventasResumen,
      'revisado': false,
      'revisado_por': '',
      'revisado_por_nombre': '',
      'fecha_revision': null,
      'enviado_en': FieldValue.serverTimestamp(),
    };

    // 1. Actualizar Administradores/{adminId} (siempre permitido)
    await _db.collection('Administradores').doc(adminId).set({
      'ultimo_reporte_enviado': FieldValue.serverTimestamp(),
      'proximo_reporte_vence': Timestamp.fromDate(proximoVence),
      'ultimo_reporte_id': reporteId,
      'ultimo_reporte_total': resumen.totalVendido,
      'ultimo_reporte_ventas': resumen.cantidadVentas,
      'ultimo_reporte_cobrado': resumen.totalCobrado,
      'ultimo_reporte_pendiente': resumen.totalPendiente,
      'ultimo_reporte_revisado': false,
    }, SetOptions(merge: true));

    // 2. Guardar reporte estructurado en subcolección Administradores/{adminId}/reportes_semanales
    try {
      await _db
          .collection('Administradores')
          .doc(adminId)
          .collection('reportes_semanales')
          .doc(reporteId)
          .set(payloadReporte);
    } catch (_) {
      // Respaldo dentro del propio documento si las reglas aún no habilitan subcolecciones
      final respaldo = Map<String, dynamic>.from(payloadReporte)
        ..['enviado_en'] = Timestamp.fromDate(ahora);
      await _db.collection('Administradores').doc(adminId).set({
        'reportes_semanales_respaldo': FieldValue.arrayUnion([respaldo]),
      }, SetOptions(merge: true));
    }

    return reporteId;
  }

  /// Stream de reportes semanales de un emprendimiento (ordenados del más reciente al más antiguo).
  static Stream<QuerySnapshot<Map<String, dynamic>>> streamReportesDeTienda(
    String adminId,
  ) {
    return _db
        .collection('Administradores')
        .doc(adminId)
        .collection('reportes_semanales')
        .snapshots();
  }

  /// Marca un reporte semanal como revisado por el agente de Soporte Técnico actual.
  static Future<void> marcarReporteRevisado({
    required String adminId,
    required String reporteId,
  }) async {
    final agente = FirebaseAuth.instance.currentUser;
    if (agente == null || !SupportService.esCorreoSoporte(agente.email)) {
      throw Exception('No tienes permisos de Soporte Técnico.');
    }

    final correoAgente = agente.email!.trim().toLowerCase();
    final nombreAgente = SupportService.nombreAgentePorCorreo(correoAgente);

    try {
      await _db
          .collection('Administradores')
          .doc(adminId)
          .collection('reportes_semanales')
          .doc(reporteId)
          .set({
        'revisado': true,
        'revisado_por': correoAgente,
        'revisado_por_uid': agente.uid,
        'revisado_por_nombre': nombreAgente,
        'fecha_revision': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (_) {}

    await _db.collection('Administradores').doc(adminId).set({
      'ultimo_reporte_revisado': true,
      'ultimo_reporte_revisado_por': correoAgente,
      'ultimo_reporte_fecha_revision': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /// Envía una notificación interna de recordatorio al emprendedor.
  static Future<void> enviarRecordatorioReporte({
    required String adminId,
    required Map<String, dynamic> adminData,
  }) async {
    final agente = FirebaseAuth.instance.currentUser;
    if (agente == null || !SupportService.esCorreoSoporte(agente.email)) {
      throw Exception('No tienes permisos de Soporte Técnico.');
    }

    final correoAgente = agente.email!.trim().toLowerCase();
    final emprendedorUid =
        (adminData['uid'] ?? adminData['firebaseUid'] ?? '').toString().trim();

    const mensaje =
        'Recordatorio de Soporte: Tu reporte semanal de ventas está pendiente. Por favor envíalo desde la sección Secretarios.';

    // Guardar marca del último recordatorio en Administradores
    await _db.collection('Administradores').doc(adminId).set({
      'ultimo_recordatorio_reporte': FieldValue.serverTimestamp(),
      'ultimo_recordatorio_por': correoAgente,
      'mensaje_recordatorio_reporte': mensaje,
    }, SetOptions(merge: true));

    // Guardar notificación interna en usuarios/{uid}/notificaciones
    if (emprendedorUid.isNotEmpty) {
      try {
        await _db
            .collection('usuarios')
            .doc(emprendedorUid)
            .collection('notificaciones')
            .add({
          'tipo': 'recordatorio_reporte_semanal',
          'estado': 'recordatorio',
          'adminId': adminId,
          'titulo': 'Recordatorio: Reporte semanal de ventas',
          'mensaje': mensaje,
          'motivo': mensaje,
          'revisado_por': correoAgente,
          'leida': false,
          'creadoEn': FieldValue.serverTimestamp(),
        });
      } catch (_) {}
    }
  }

  /// Regenera y comparte el reporte comercial en Excel (.xlsx) reutilizando
  /// `ReportDataService` y `ExcelReportService`.
  static Future<void> descargarExcelEmprendimiento({
    required String adminId,
    required String nombreEmprendimiento,
    required String nombreAgente,
  }) async {
    final permiso = ReportPermissionResult(
      autorizado: true,
      rol: ReportRole.administrador,
      adminId: adminId,
      nombreEmprendimiento: nombreEmprendimiento,
      nombreUsuario: nombreAgente,
    );
    final data = await ReportDataService.recopilarDatos(permiso: permiso);
    final bytes = await ExcelReportService.generarArchivoExcel(data);
    final slug = nombreEmprendimiento
        .replaceAll(RegExp(r'[^a-zA-Z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    final nombreArchivo =
        'VendiX_Semanal_${slug.isNotEmpty ? slug : adminId}_${DateTime.now().millisecondsSinceEpoch}.xlsx';
    await ExcelReportService.guardarYCompartirLocalmente(
      bytes: bytes,
      nombreArchivo: nombreArchivo,
    );
  }
}
