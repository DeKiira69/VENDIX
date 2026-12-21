import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../services/client_service.dart';
import '../../services/support_service.dart';
import '../../services/weekly_report_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/theme_toggle_widget.dart';
import '../auth/login_screen.dart';
import 'support_request_detail_screen.dart';
import 'support_tracking_detail_screen.dart';

/// Panel principal del módulo de Soporte Técnico con dos secciones:
/// 1. Solicitudes: bandeja de validación (Pendientes, Corregir, Aprobados, Rechazados)
/// 2. Seguimiento: monitoreo semanal de ventas (ciclo de 7 días) de negocios aprobados
class SupportDashboardScreen extends StatefulWidget {
  const SupportDashboardScreen({super.key});

  @override
  State<SupportDashboardScreen> createState() => _SupportDashboardScreenState();
}

class _SupportDashboardScreenState extends State<SupportDashboardScreen> {
  // 0 = Solicitudes, 1 = Seguimiento (Reportes Semanales)
  int _seccionActiva = 0;
  // Filtro activo en Solicitudes: 'pendiente' (por defecto), 'requiere_actualizacion', 'aprobado', 'rechazado'
  String _filtroEstado = 'pendiente';
  // Filtro activo en Seguimiento: 'todos', 'atrasado', 'por_vencer', 'al_dia'
  String _filtroSeguimiento = 'todos';
  DateTime? _ultimoToqueAtras;

  Future<void> _cerrarSesion() async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Cerrar sesión',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        content: const Text(
          '¿Deseas cerrar tu sesión de Administrador?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Cerrar sesión'),
          ),
        ],
      ),
    );

    if (confirmar != true) return;

    ClientService.limpiarCache();
    await FirebaseAuth.instance.signOut();
    if (!mounted) return;

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  String _formatearFecha(dynamic valor) {
    if (valor is Timestamp) {
      final dt = valor.toDate();
      final d = dt.day.toString().padLeft(2, '0');
      final m = dt.month.toString().padLeft(2, '0');
      final y = dt.year;
      return '$d/$m/$y';
    }
    return 'Sin fecha';
  }

  DateTime _obtenerFechaOrden(Map<String, dynamic> data) {
    final ts = data['fecha_solicitud'] ?? data['creadoEn'];
    if (ts is Timestamp) return ts.toDate();
    return DateTime.fromMillisecondsSinceEpoch(0);
  }

  Widget _badgeEstado(String estado) {
    Color bg;
    Color fg;
    String texto;

    switch (estado) {
      case 'aprobado':
        bg = AppTheme.greenSoft(context);
        fg = AppTheme.greenOf(context);
        texto = 'Aprobado';
        break;
      case 'requiere_actualizacion':
        bg = AppTheme.orangeSoft(context);
        fg = AppTheme.orangeOf(context);
        texto = 'Por corregir';
        break;
      case 'rechazado':
        bg = AppTheme.redSoft(context);
        fg = AppTheme.redOf(context);
        texto = 'Rechazado';
        break;
      case 'bloqueado':
        bg = AppTheme.redSoft(context);
        fg = AppTheme.redOf(context);
        texto = 'Bloqueado';
        break;
      case 'cancelado':
        bg = AppTheme.surfaceAlt(context);
        fg = AppTheme.textMuted(context);
        texto = 'Cancelado';
        break;
      default:
        bg = AppTheme.accentSoft(context);
        fg = AppTheme.accent(context);
        texto = 'Pendiente';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        texto,
        style: TextStyle(
          color: fg,
          fontSize: 11,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _buildTabFiltro({
    required String valor,
    required String titulo,
    required int conteo,
  }) {
    final activo = _filtroEstado == valor;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _filtroEstado = valor),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
          decoration: BoxDecoration(
            color: activo ? AppTheme.surface(context) : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            boxShadow: activo
                ? [
                    BoxShadow(
                      color: AppTheme.shadowColor(context),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                titulo,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: activo
                      ? AppTheme.accent(context)
                      : AppTheme.textMuted(context),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '$conteo',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: activo
                      ? AppTheme.textPrimary(context)
                      : AppTheme.textMuted(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSeguimientoView(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> todosDocs,
  ) {
    final aprobados = todosDocs
        .where(
          (doc) =>
              SupportService.obtenerEstadoValidacion(doc.data()) == 'aprobado',
        )
        .toList();

    int cAtrasados = 0;
    int cPorVencer = 0;
    int cAlDia = 0;

    final items = aprobados.map((doc) {
      final data = doc.data();
      final est = WeeklyReportService.calcularEstadoSemanal(data);
      if (est.estado == EstadoCicloReporte.atrasado) {
        cAtrasados++;
      } else if (est.estado == EstadoCicloReporte.porVencer) {
        cPorVencer++;
      } else {
        cAlDia++;
      }
      return (doc: doc, estado: est);
    }).toList();

    items.sort((a, b) {
      int peso(EstadoCicloReporte e) {
        switch (e) {
          case EstadoCicloReporte.atrasado:
            return 0;
          case EstadoCicloReporte.porVencer:
            return 1;
          case EstadoCicloReporte.alDia:
            return 2;
        }
      }

      final cmp = peso(a.estado.estado).compareTo(peso(b.estado.estado));
      if (cmp != 0) return cmp;
      return b.estado.diasAtraso.compareTo(a.estado.diasAtraso);
    });

    final filtrados = items.where((item) {
      if (_filtroSeguimiento == 'atrasado') {
        return item.estado.estado == EstadoCicloReporte.atrasado;
      }
      if (_filtroSeguimiento == 'por_vencer') {
        return item.estado.estado == EstadoCicloReporte.porVencer;
      }
      if (_filtroSeguimiento == 'al_dia') {
        return item.estado.estado == EstadoCicloReporte.alDia;
      }
      return true;
    }).toList();

    Widget chipFiltro(String valor, String etiqueta, int conteo) {
      final activo = _filtroSeguimiento == valor;
      return Expanded(
        child: GestureDetector(
          onTap: () => setState(() => _filtroSeguimiento = valor),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 4),
            decoration: BoxDecoration(
              color: activo ? AppTheme.surface(context) : Colors.transparent,
              borderRadius: BorderRadius.circular(11),
              boxShadow: activo
                  ? [
                      BoxShadow(
                        color: AppTheme.shadowColor(context),
                        blurRadius: 5,
                        offset: const Offset(0, 2),
                      ),
                    ]
                  : null,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  etiqueta,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: activo
                        ? AppTheme.accent(context)
                        : AppTheme.textMuted(context),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '$conteo',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: activo
                        ? AppTheme.textPrimary(context)
                        : AppTheme.textMuted(context),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          child: Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: AppTheme.surfaceAlt(context),
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: AppTheme.borderOf(context)),
            ),
            child: Row(
              children: [
                chipFiltro('todos', 'Todos', items.length),
                chipFiltro('atrasado', 'Atrasados', cAtrasados),
                chipFiltro('por_vencer', 'Por vencer', cPorVencer),
                chipFiltro('al_dia', 'Al día', cAlDia),
              ],
            ),
          ),
        ),
        const SizedBox(height: 6),
        Expanded(
          child: filtrados.isEmpty
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'No hay emprendimientos en este filtro de seguimiento.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppTheme.muted, fontSize: 13),
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(18, 6, 18, 24),
                  itemCount: filtrados.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (_, index) {
                    final doc = filtrados[index].doc;
                    final data = doc.data();
                    final est = filtrados[index].estado;

                    final nombreNegocio = (data['nombreEmprendimiento'] ??
                            data['emprendimiento'] ??
                            'Emprendimiento')
                        .toString()
                        .trim();
                    final nom = data['nombre']?.toString().trim() ?? '';
                    final ape = data['apellido']?.toString().trim() ?? '';
                    final dueno = [nom, ape].where((s) => s.isNotEmpty).join(' ');
                    final giro = data['giroNegocio']?.toString().trim() ?? '';
                    final ultimoRepStr = est.ultimoReporte != null
                        ? _formatearFecha(Timestamp.fromDate(est.ultimoReporte!))
                        : 'Sin envíos aún';

                    Color badgeBg;
                    Color badgeFg;
                    switch (est.estado) {
                      case EstadoCicloReporte.atrasado:
                        badgeBg = AppTheme.redSoft(context);
                        badgeFg = AppTheme.redOf(context);
                        break;
                      case EstadoCicloReporte.porVencer:
                        badgeBg = AppTheme.orangeSoft(context);
                        badgeFg = AppTheme.orangeOf(context);
                        break;
                      case EstadoCicloReporte.alDia:
                        badgeBg = AppTheme.greenSoft(context);
                        badgeFg = AppTheme.greenOf(context);
                        break;
                    }

                    return Material(
                      color: AppTheme.surface(context),
                      borderRadius: BorderRadius.circular(18),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(18),
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => SupportTrackingDetailScreen(
                                adminId: doc.id,
                                adminDataInicial: data,
                              ),
                            ),
                          );
                        },
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: AppTheme.borderOf(context)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      nombreNegocio,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.bold,
                                        color: AppTheme.textPrimary(context),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 9,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: badgeBg,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Text(
                                      est.badgeTexto,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: badgeFg,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                [
                                  if (dueno.isNotEmpty) 'Dueño: $dueno',
                                  if (giro.isNotEmpty) giro,
                                ].join(' · '),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: AppTheme.textPrimary(context),
                                ),
                              ),
                              const SizedBox(height: 3),
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      'Último reporte: $ultimoRepStr',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: AppTheme.textMuted(context),
                                      ),
                                    ),
                                  ),
                                  if (est.estado != EstadoCicloReporte.alDia)
                                    TextButton.icon(
                                      onPressed: () async {
                                        try {
                                          await WeeklyReportService
                                              .enviarRecordatorioReporte(
                                            adminId: doc.id,
                                            adminData: data,
                                          );
                                          if (!mounted) return;
                                          ScaffoldMessenger.of(context)
                                              .showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                'Recordatorio enviado a $nombreNegocio',
                                              ),
                                              backgroundColor: AppTheme.violet,
                                              behavior:
                                                  SnackBarBehavior.floating,
                                            ),
                                          );
                                        } catch (e) {
                                          if (!mounted) return;
                                          ScaffoldMessenger.of(context)
                                              .showSnackBar(
                                            SnackBar(
                                              content: Text('Error: $e'),
                                              backgroundColor: Colors.red,
                                            ),
                                          );
                                        }
                                      },
                                      style: TextButton.styleFrom(
                                        foregroundColor:
                                            const Color(0xFFE65100),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 4,
                                        ),
                                        minimumSize: Size.zero,
                                        tapTargetSize:
                                            MaterialTapTargetSize.shrinkWrap,
                                      ),
                                      icon: const Icon(
                                        Icons.notifications_active_outlined,
                                        size: 15,
                                      ),
                                      label: const Text(
                                        'Recordar',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final usuario = FirebaseAuth.instance.currentUser;
    final correoAgente = usuario?.email?.trim().toLowerCase() ?? '';
    final nombreAgente = SupportService.nombreAgentePorCorreo(correoAgente);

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
              content: Text('Presiona atrás de nuevo para salir de VendiX'),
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
        body: SafeArea(
          child: Column(
            children: [
              // Encabezado del panel de soporte + botón visible de cerrar sesión
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 10),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF56349D), Color(0xFF7B56C4)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(
                          Icons.support_agent_rounded,
                          color: Colors.white,
                          size: 26,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'ADMINISTRADOR VENDIX',
                              style: TextStyle(
                                color: Color(0xFFE6DCFA),
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 1.1,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              nombreAgente,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              correoAgente,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Color(0xD9FFFFFF),
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 4),
                      const ThemeModeIconButton(onBrandSurface: true),
                      const SizedBox(width: 4),
                      TextButton.icon(
                        onPressed: _cerrarSesion,
                        style: TextButton.styleFrom(
                          backgroundColor: Colors.white.withValues(alpha: 0.16),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        icon: const Icon(Icons.logout_rounded, size: 16),
                        label: const Text(
                          'Salir',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Selector principal: Solicitudes vs Seguimiento Semanal
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 2, 18, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () => setState(() => _seccionActiva = 0),
                        style: FilledButton.styleFrom(
                          backgroundColor: _seccionActiva == 0
                              ? AppTheme.violet
                              : AppTheme.surface(context),
                          foregroundColor: _seccionActiva == 0
                              ? Colors.white
                              : AppTheme.textMuted(context),
                          elevation: 0,
                          side: BorderSide(
                            color: _seccionActiva == 0
                                ? AppTheme.violet
                                : AppTheme.borderOf(context),
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(13),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 11),
                        ),
                        icon: const Icon(Icons.fact_check_outlined, size: 17),
                        label: const Text(
                          'Solicitudes',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () => setState(() => _seccionActiva = 1),
                        style: FilledButton.styleFrom(
                          backgroundColor: _seccionActiva == 1
                              ? AppTheme.violet
                              : AppTheme.surface(context),
                          foregroundColor: _seccionActiva == 1
                              ? Colors.white
                              : AppTheme.textMuted(context),
                          elevation: 0,
                          side: BorderSide(
                            color: _seccionActiva == 1
                                ? AppTheme.violet
                                : AppTheme.borderOf(context),
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(13),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 11),
                        ),
                        icon: const Icon(Icons.query_stats_rounded, size: 17),
                        label: const Text(
                          'Seguimiento',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Contenido en tiempo real
              Expanded(
                child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  stream: SupportService.streamSolicitudes(),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting &&
                        !snapshot.hasData) {
                      return const Center(
                        child: CircularProgressIndicator(color: AppTheme.violet),
                      );
                    }

                    final todosDocs = (snapshot.data?.docs ?? []).where((doc) {
                      final d = doc.data();
                      final tieneNombre = (d['nombreEmprendimiento'] ??
                              d['emprendimiento'] ??
                              d['nombre'] ??
                              '')
                          .toString()
                          .trim()
                          .isNotEmpty;
                      return tieneNombre;
                    }).toList();

                    if (_seccionActiva == 1) {
                      return _buildSeguimientoView(todosDocs);
                    }

                    todosDocs.sort(
                      (a, b) => _obtenerFechaOrden(b.data())
                          .compareTo(_obtenerFechaOrden(a.data())),
                    );

                    int countPendientes = 0;
                    int countCorregir = 0;
                    int countAprobados = 0;
                    int countBloqueados = 0;
                    int countRechazados = 0;

                    for (final doc in todosDocs) {
                      final est =
                          SupportService.obtenerEstadoValidacion(doc.data());
                      if (est == 'cancelado') {
                        // Las solicitudes canceladas por el usuario se excluyen de pendientes y revisión
                        continue;
                      } else if (est == 'pendiente') {
                        countPendientes++;
                      } else if (est == 'requiere_actualizacion') {
                        countCorregir++;
                      } else if (est == 'bloqueado') {
                        countBloqueados++;
                      } else if (est == 'rechazado') {
                        countRechazados++;
                      } else {
                        countAprobados++;
                      }
                    }

                    final filtrados = todosDocs.where((doc) {
                      final est =
                          SupportService.obtenerEstadoValidacion(doc.data());
                      if (est == 'cancelado') return false;
                      return est == _filtroEstado;
                    }).toList();

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 6,
                          ),
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: AppTheme.surfaceAlt(context),
                              borderRadius: BorderRadius.circular(15),
                              border: Border.all(color: AppTheme.borderOf(context)),
                            ),
                            child: Row(
                              children: [
                                _buildTabFiltro(
                                  valor: 'pendiente',
                                  titulo: 'Pendientes',
                                  conteo: countPendientes,
                                ),
                                _buildTabFiltro(
                                  valor: 'requiere_actualizacion',
                                  titulo: 'Corregir',
                                  conteo: countCorregir,
                                ),
                                _buildTabFiltro(
                                  valor: 'aprobado',
                                  titulo: 'Aprobados',
                                  conteo: countAprobados,
                                ),
                                _buildTabFiltro(
                                  valor: 'bloqueado',
                                  titulo: 'Bloqueados',
                                  conteo: countBloqueados,
                                ),
                                _buildTabFiltro(
                                  valor: 'rechazado',
                                  titulo: 'Rechazados',
                                  conteo: countRechazados,
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Expanded(
                          child: filtrados.isEmpty
                              ? Center(
                                  child: Padding(
                                    padding: const EdgeInsets.all(28),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.inbox_outlined,
                                          size: 54,
                                          color: AppTheme.muted
                                              .withValues(alpha: 0.45),
                                        ),
                                        const SizedBox(height: 12),
                                        Text(
                                          _filtroEstado == 'pendiente'
                                              ? 'No hay solicitudes pendientes'
                                              : _filtroEstado ==
                                                      'requiere_actualizacion'
                                                  ? 'No hay solicitudes por corregir'
                                                  : _filtroEstado == 'aprobado'
                                                      ? 'No hay emprendimientos aprobados'
                                                      : _filtroEstado ==
                                                              'bloqueado'
                                                          ? 'No hay cuentas bloqueadas'
                                                          : 'No hay solicitudes rechazadas',
                                          style: TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.bold,
                                            color: AppTheme.textPrimary(context),
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          'Las nuevas solicitudes aparecerán aquí automáticamente.',
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            color: AppTheme.textMuted(context),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                )
                              : ListView.separated(
                                  padding: const EdgeInsets.fromLTRB(
                                    18,
                                    6,
                                    18,
                                    24,
                                  ),
                                  itemCount: filtrados.length,
                                  separatorBuilder: (_, _) =>
                                      const SizedBox(height: 10),
                                  itemBuilder: (context, index) {
                                    final doc = filtrados[index];
                                    final data = doc.data();
                                    final estado =
                                        SupportService.obtenerEstadoValidacion(
                                      data,
                                    );
                                    final nombreNegocio =
                                        (data['nombreEmprendimiento'] ??
                                                data['emprendimiento'] ??
                                                'Emprendimiento sin nombre')
                                            .toString()
                                            .trim();
                                    final nom =
                                        data['nombre']?.toString().trim() ?? '';
                                    final ape =
                                        data['apellido']?.toString().trim() ??
                                            '';
                                    final nombreEmprendedor = [nom, ape]
                                        .where((s) => s.isNotEmpty)
                                        .join(' ');
                                    final fecha = _formatearFecha(
                                      data['fecha_solicitud'] ??
                                          data['creadoEn'],
                                    );

                                    return Material(
                                      color: AppTheme.surface(context),
                                      borderRadius: BorderRadius.circular(18),
                                      child: InkWell(
                                        borderRadius: BorderRadius.circular(18),
                                        onTap: () {
                                          Navigator.of(context).push(
                                            MaterialPageRoute(
                                              builder: (_) =>
                                                  SupportRequestDetailScreen(
                                                adminDocId: doc.id,
                                                dataInicial: data,
                                              ),
                                            ),
                                          );
                                        },
                                        child: Container(
                                          padding: const EdgeInsets.all(15),
                                          decoration: BoxDecoration(
                                            borderRadius:
                                                BorderRadius.circular(18),
                                            border: Border.all(
                                              color: AppTheme.borderOf(context),
                                            ),
                                          ),
                                          child: Row(
                                            children: [
                                              Container(
                                                width: 44,
                                                height: 44,
                                                decoration: BoxDecoration(
                                                  color:
                                                      AppTheme.accentSoft(context),
                                                  borderRadius:
                                                      BorderRadius.circular(13),
                                                ),
                                                child: Icon(
                                                  Icons.storefront_outlined,
                                                  color: AppTheme.accent(context),
                                                  size: 22,
                                                ),
                                              ),
                                              const SizedBox(width: 12),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Row(
                                                      children: [
                                                        Expanded(
                                                          child: Text(
                                                            nombreNegocio,
                                                            maxLines: 1,
                                                            overflow:
                                                                TextOverflow
                                                                    .ellipsis,
                                                            style: TextStyle(
                                                              fontSize: 15,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .bold,
                                                              color: AppTheme
                                                                  .textPrimary(
                                                                      context),
                                                            ),
                                                          ),
                                                        ),
                                                        const SizedBox(width: 8),
                                                        _badgeEstado(estado),
                                                      ],
                                                    ),
                                                    const SizedBox(height: 4),
                                                    Text(
                                                      nombreEmprendedor
                                                              .isNotEmpty
                                                          ? 'Emprendedor: $nombreEmprendedor'
                                                          : 'Emprendedor sin nombre',
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: TextStyle(
                                                        fontSize: 12.5,
                                                        color: AppTheme
                                                            .textPrimary(context),
                                                      ),
                                                    ),
                                                    const SizedBox(height: 3),
                                                    Row(
                                                      children: [
                                                        Icon(
                                                          Icons
                                                              .calendar_today_outlined,
                                                          size: 12,
                                                          color: AppTheme
                                                              .textMuted(context),
                                                        ),
                                                        const SizedBox(width: 4),
                                                        Text(
                                                          'Solicitud: $fecha',
                                                          style: TextStyle(
                                                            fontSize: 11.5,
                                                            color: AppTheme
                                                                .textMuted(
                                                                    context),
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              const SizedBox(width: 6),
                                              Icon(
                                                Icons.chevron_right_rounded,
                                                color: AppTheme.textMuted(context),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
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
