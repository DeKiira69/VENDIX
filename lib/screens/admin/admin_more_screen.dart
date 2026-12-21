import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import '../../theme/app_theme.dart';
import '../../theme/theme_controller.dart';
import '../../models/administrador_model.dart';
import '../../services/client_service.dart';
import '../../services/comprobante_service.dart';
import '../../services/push_notification_service.dart';
import '../secretary/clothing_prices_screen.dart';
import '../secretary/payments_screen.dart';
import '../auth/login_screen.dart';
import '../../services/perfil_foto_service.dart';
import '../../firebase_options.dart';
import '../../widgets/qr/store_qr_dialog.dart';
import '../../widgets/reports/export_report_dialog.dart';
import '../../widgets/reports/send_weekly_report_dialog.dart';
import '../../services/weekly_report_service.dart';
import 'revisar_comprobantes_screen.dart';

/// Pantalla "Más opciones" del admin – Figma fiel.
///
/// Muestra la tarjeta del administrador, la gestión de secretarios
/// (separando solicitudes Pendientes de Aprobación del Equipo Activo)
/// y accesos rápidos a Prendas, Pagos y Configuración.
class AdminMoreScreen extends StatelessWidget {
  final AdministradorModel admin;
  final VoidCallback? onVolver;

  const AdminMoreScreen({super.key, required this.admin, this.onVolver});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.bg(context),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 30),
          children: [
            // ─── Top bar ───
            Row(
              children: [
                if (onVolver != null || Navigator.canPop(context)) ...[
                  InkWell(
                    onTap: () {
                      if (onVolver != null) {
                        onVolver!();
                      } else if (Navigator.canPop(context)) {
                        Navigator.maybePop(context);
                      }
                    },
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppTheme.accentSoft(context),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        Icons.arrow_back_ios_new,
                        size: 16,
                        color: AppTheme.accent(context),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'PANEL DE EMPRENDEDOR',
                        style: TextStyle(
                          color: AppTheme.accent(context),
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.2,
                        ),
                      ),
                      Text(
                        'Más opciones',
                        style: TextStyle(
                          color: AppTheme.textPrimary(context),
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // ─── Admin Card ───
            Container(
              padding: const EdgeInsets.all(17),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF56349D), Color(0xFF7650BC)],
                ),
                borderRadius: BorderRadius.circular(19),
              ),
              child: Row(
                children: [
                  StreamBuilder<String?>(
                    stream: PerfilFotoService.fotoStream(admin.id),
                    builder: (context, fotoSnap) {
                      final foto = fotoSnap.data;
                      if (foto != null && foto.isNotEmpty) {
                        return CircleAvatar(
                          radius: 24,
                          backgroundColor: const Color(0x55FFFFFF),
                          backgroundImage: NetworkImage(foto),
                        );
                      }
                      return CircleAvatar(
                        radius: 24,
                        backgroundColor: const Color(0x55FFFFFF),
                        child: Text(
                          admin.iniciales,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          admin.nombreCompleto.isEmpty
                              ? 'Emprendedor'
                              : admin.nombreCompleto,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          admin.correo.isEmpty
                              ? 'admin@vendix.com'
                              : admin.correo,
                          style: const TextStyle(
                            color: Color(0xCCFFFFFF),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0x33000000),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.verified,
                          color: Color(0xFFF39C12),
                          size: 13,
                        ),
                        SizedBox(width: 4),
                        Text(
                          'Admin',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),

            // ─── Sección "Gestionar Secretarios" (con Pendientes y Aprobación) ───
            _SecretariosSection(admin: admin),

            const SizedBox(height: 26),

            // ─── Acciones rápidas ───
            Text(
              'Acciones rápidas',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: AppTheme.textPrimary(context),
              ),
            ),
            const SizedBox(height: 10),

            _buildActionCard(
              context,
              icon: Icons.checkroom_outlined,
              iconBg: AppTheme.accentSoft(context),
              iconColor: AppTheme.accent(context),
              title: 'Gestionar productos',
              subtitle: 'Editar catálogo, códigos y precios oficiales',
              destination: const ClothingPricesScreen(),
            ),
            const SizedBox(height: 8),

            _buildActionCard(
              context,
              icon: Icons.payments_outlined,
              iconBg: AppTheme.greenSoft(context),
              iconColor: AppTheme.greenOf(context),
              title: 'Gestión de pagos',
              subtitle: 'Revisar abonos, verificar transferencias y saldos',
              destination: const PaymentsScreen(),
            ),
            const SizedBox(height: 8),

            StreamBuilder<int>(
              stream: ComprobanteService.streamPendientesCountTienda(admin.id),
              initialData: 0,
              builder: (context, snapPendientes) {
                final pendientes = snapPendientes.data ?? 0;
                return _buildActionCard(
                  context,
                  icon: Icons.receipt_long_rounded,
                  iconBg: AppTheme.accentSoft(context),
                  iconColor: AppTheme.accent(context),
                  title: pendientes > 0
                      ? 'Comprobantes de pago ($pendientes pendientes)'
                      : 'Comprobantes de pago',
                  subtitle: 'Verificar transferencias y respaldos de clientes',
                  destination: RevisarComprobantesScreen(adminId: admin.id),
                );
              },
            ),
            const SizedBox(height: 8),

            _buildActionCard(
              context,
              icon: Icons.table_chart_rounded,
              iconBg: AppTheme.accentSoft(context),
              iconColor: AppTheme.accent(context),
              title: 'Exportar reportes comerciales',
              subtitle: 'Descargar Excel (.xlsx) o exportar a Google Sheets',
              onTap: () => ExportReportDialog.mostrar(context, adminIdManual: admin.id),
            ),
            const SizedBox(height: 8),

            // ─── Enviar reporte semanal a Soporte Técnico (ciclo de 7 días) ───
            StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
              stream: FirebaseFirestore.instance
                  .collection('emprendedores')
                  .doc(admin.id)
                  .snapshots(),
              builder: (context, snapAdmin) {
                final adminData = snapAdmin.data?.data() ?? <String, dynamic>{};
                final estadoSemanal =
                    WeeklyReportService.calcularEstadoSemanal(adminData);

                Color badgeBg;
                Color badgeFg;
                Color iconBg;
                Color iconColor;

                switch (estadoSemanal.estado) {
                  case EstadoCicloReporte.atrasado:
                    badgeBg = AppTheme.redSoft(context);
                    badgeFg = AppTheme.redOf(context);
                    iconBg = AppTheme.redSoft(context);
                    iconColor = AppTheme.redOf(context);
                    break;
                  case EstadoCicloReporte.porVencer:
                    badgeBg = AppTheme.orangeSoft(context);
                    badgeFg = AppTheme.orangeOf(context);
                    iconBg = AppTheme.orangeSoft(context);
                    iconColor = AppTheme.orangeOf(context);
                    break;
                  case EstadoCicloReporte.alDia:
                    badgeBg = AppTheme.greenSoft(context);
                    badgeFg = AppTheme.greenOf(context);
                    iconBg = AppTheme.accentSoft(context);
                    iconColor = AppTheme.accent(context);
                    break;
                }

                return GestureDetector(
                  onTap: () => SendWeeklyReportDialog.mostrar(
                    context,
                    admin: admin,
                    adminData: adminData,
                  ),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: AppTheme.cardDecoration(context, radius: 14),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: iconBg,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            Icons.send_time_extension_rounded,
                            color: iconColor,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      'Enviar reporte a soporte',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13,
                                        color: AppTheme.textPrimary(context),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: badgeBg,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Text(
                                      estadoSemanal.badgeTexto,
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                        color: badgeFg,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                estadoSemanal.subtituloDinamico,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: AppTheme.textMuted(context),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          Icons.arrow_forward_ios,
                          size: 14,
                          color: AppTheme.textMuted(context),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 8),

            _buildActionCard(
              context,
              icon: Icons.qr_code_2_rounded,
              iconBg: AppTheme.accentSoft(context),
              iconColor: AppTheme.accent(context),
              title: 'Código QR del emprendimiento',
              subtitle: 'Mostrar y compartir invitación para clientes',
              onTap: () => StoreQrDialog.mostrar(context, admin: admin),
            ),
            const SizedBox(height: 26),

            // ─── Ajustes de la cuenta ───
            Text(
              'Ajustes de la cuenta',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: AppTheme.textPrimary(context),
              ),
            ),
            const SizedBox(height: 10),

            Container(
              decoration: AppTheme.cardDecoration(context, radius: 14),
              child: Column(
                children: [
                  ValueListenableBuilder<ThemeMode>(
                    valueListenable: ThemeController.mode,
                    builder: (context, mode, _) {
                      final isDark = mode == ThemeMode.dark;
                      return ListTile(
                        leading: Icon(
                          isDark
                              ? Icons.dark_mode_rounded
                              : Icons.light_mode_rounded,
                          color: AppTheme.accent(context),
                        ),
                        title: const Text(
                          'Tema y apariencia',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          isDark
                              ? 'Modo oscuro activado'
                              : 'Modo claro activado',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppTheme.textMuted(context),
                          ),
                        ),
                        trailing: Switch(
                          value: isDark,
                          onChanged: (_) => ThemeController.toggle(),
                        ),
                        onTap: ThemeController.toggle,
                      );
                    },
                  ),
                  const Divider(height: 1, indent: 56, endIndent: 16),
                  ListTile(
                    leading: const Icon(Icons.logout, color: Colors.redAccent),
                    title: const Text(
                      'Cerrar sesión',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Colors.redAccent,
                      ),
                    ),
                    onTap: () {
                      showDialog(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          title: const Text('Cerrar sesión'),
                          content: const Text(
                            '¿Estás seguro de que deseas salir del panel de administración?',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(ctx),
                              child: const Text('Cancelar'),
                            ),
                            FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: Colors.redAccent,
                              ),
                              onPressed: () async {
                                Navigator.pop(ctx);
                                await FirebaseAuth.instance.signOut();
                                ClientService.limpiarCache();
                                if (!context.mounted) return;
                                Navigator.pushAndRemoveUntil(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => const LoginScreen(),
                                  ),
                                  (route) => false,
                                );
                              },
                              child: const Text('Salir'),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionCard(
    BuildContext context, {
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    required String title,
    required String subtitle,
    Widget? destination,
    VoidCallback? onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap ??
          () {
            if (destination != null) {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => destination),
              );
            }
          },
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: AppTheme.cardDecoration(context, radius: 14),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: iconColor, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textPrimary(context),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(fontSize: 11, color: AppTheme.textMuted(context)),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.arrow_forward_ios,
              size: 14,
              color: AppTheme.textMuted(context),
            ),
          ],
        ),
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════
//  Sección "Gestionar Secretarios" con pestaña de Pendientes
// ══════════════════════════════════════════════════════════════
class _SecretariosSection extends StatefulWidget {
  final AdministradorModel admin;
  const _SecretariosSection({required this.admin});

  @override
  State<_SecretariosSection> createState() => _SecretariosSectionState();
}

class _SecretariosSectionState extends State<_SecretariosSection> {
  // 0 = Activos / Equipo, 1 = En Pendiente
  int _tabSeleccionada = 0;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ─── Título + botón Registrar ───
        Row(
          children: [
            Expanded(
              child: Text(
                'Gestionar secretarios',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.textPrimary(context),
                ),
              ),
            ),
            GestureDetector(
              onTap: () => _mostrarRegistroSecretario(context),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.add_circle_outline,
                    size: 16,
                    color: AppTheme.accent(context),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'Registrar',
                    style: TextStyle(
                      color: AppTheme.accent(context),
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // ─── Selector de pestañas: Equipo / En Pendiente ───
        StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance
              .collection('secretarios')
              .where('adminId', isEqualTo: widget.admin.id)
              .snapshots(),
          builder: (context, snapshot) {
            int countPendientes = 0;
            int countActivos = 0;

            if (snapshot.hasData) {
              for (var doc in snapshot.data!.docs) {
                final d = doc.data() as Map<String, dynamic>;
                final estadoSol = d['estado_solicitud']
                    ?.toString()
                    .toLowerCase();
                final aprobado = d['aprobado'];
                final esInactivoDefinitivo = estadoSol == 'finalizado' ||
                    estadoSol == 'rechazado' ||
                    estadoSol == 'renunciado';
                if (esInactivoDefinitivo) continue;

                if (estadoSol == 'pendiente' ||
                    (d['estado'] == false && aprobado != true)) {
                  countPendientes++;
                } else if (aprobado == true || d['estado'] == true) {
                  countActivos++;
                }
              }
            }

            return Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: AppTheme.surfaceAlt(context),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.borderOf(context)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() => _tabSeleccionada = 0),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          color: _tabSeleccionada == 0
                              ? AppTheme.surface(context)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(10),
                          boxShadow: _tabSeleccionada == 0
                              ? [
                                  BoxShadow(
                                    color: AppTheme.shadowColor(context),
                                    blurRadius: 4,
                                  ),
                                ]
                              : null,
                        ),
                        child: Center(
                          child: Text(
                            'Activos ($countActivos)',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: _tabSeleccionada == 0
                                  ? AppTheme.accent(context)
                                  : AppTheme.textMuted(context),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() => _tabSeleccionada = 1),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          color: _tabSeleccionada == 1
                              ? AppTheme.surface(context)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(10),
                          boxShadow: _tabSeleccionada == 1
                              ? [
                                  BoxShadow(
                                    color: AppTheme.shadowColor(context),
                                    blurRadius: 4,
                                  ),
                                ]
                              : null,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              'En pendiente',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: _tabSeleccionada == 1
                                    ? AppTheme.orangeOf(context)
                                    : AppTheme.textMuted(context),
                              ),
                            ),
                            if (countPendientes > 0) ...[
                              const SizedBox(width: 5),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 1,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFE67E22),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  '$countPendientes',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 12),

        // ─── Lista en tiempo real según la pestaña seleccionada ───
        StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance
              .collection('secretarios')
              .where('adminId', isEqualTo: widget.admin.id)
              .snapshots(),
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Text(
                'Error: ${snapshot.error}',
                style: const TextStyle(color: Colors.red, fontSize: 12),
              );
            }

            if (snapshot.connectionState == ConnectionState.waiting &&
                !snapshot.hasData) {
              return const Center(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: CircularProgressIndicator(),
                ),
              );
            }

            final allDocs = snapshot.data?.docs ?? [];

            // Filtrar según pestaña
            final filteredDocs = allDocs.where((doc) {
              final d = doc.data() as Map<String, dynamic>;
              final estadoSol = d['estado_solicitud']?.toString().toLowerCase();
              final aprobado = d['aprobado'];
              final esInactivoDefinitivo = estadoSol == 'finalizado' ||
                  estadoSol == 'rechazado' ||
                  estadoSol == 'renunciado';
              if (esInactivoDefinitivo) return false;

              final esPendiente =
                  estadoSol == 'pendiente' ||
                  (d['estado'] == false && aprobado != true);

              if (_tabSeleccionada == 1) {
                return esPendiente;
              } else {
                return !esPendiente;
              }
            }).toList()
              ..sort((a, b) {
                final da = (a.data() as Map<String, dynamic>)['fecha_registro'];
                final db = (b.data() as Map<String, dynamic>)['fecha_registro'];
                final ta = da is Timestamp
                    ? da.millisecondsSinceEpoch
                    : (da is DateTime ? da.millisecondsSinceEpoch : 0);
                final tb = db is Timestamp
                    ? db.millisecondsSinceEpoch
                    : (db is DateTime ? db.millisecondsSinceEpoch : 0);
                return tb.compareTo(ta);
              });

            if (filteredDocs.isEmpty) {
              return Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  vertical: 22,
                  horizontal: 16,
                ),
                decoration: AppTheme.cardDecoration(context, radius: 14),
                child: Column(
                  children: [
                    Icon(
                      _tabSeleccionada == 1
                          ? Icons.pending_actions_rounded
                          : Icons.people_outline,
                      size: 32,
                      color: AppTheme.textMuted(context),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _tabSeleccionada == 1
                          ? 'No hay solicitudes pendientes de aprobación'
                          : 'Aún no hay secretarios activos',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AppTheme.textMuted(context),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              );
            }

            return Column(
              children: filteredDocs.map((doc) {
                final data = doc.data() as Map<String, dynamic>;
                final docId = doc.id;
                final nombre = (data['nombre'] ?? 'Sin nombre').toString();
                final telefono = (data['telefono'] ?? '').toString();
                final correo = (data['correo'] ?? '').toString();
                final direccion = (data['direccion'] ?? '').toString();
                final iniciales = _getIniciales(nombre);

                // En la pestaña "En Pendiente"
                if (_tabSeleccionada == 1) {
                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(12),
                    decoration: AppTheme.cardDecoration(
                      context,
                      radius: 14,
                      borderColor: AppTheme.amberBorder(context),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            CircleAvatar(
                              radius: 19,
                              backgroundColor: AppTheme.orangeSoft(context),
                              child: Text(
                                iniciales,
                                style: TextStyle(
                                  color: AppTheme.orangeOf(context),
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    nombre,
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                      color: AppTheme.textPrimary(context),
                                    ),
                                  ),
                                  Text(
                                    correo,
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: AppTheme.textMuted(context),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: AppTheme.orangeSoft(context),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                'En Pendiente',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.orangeOf(context),
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (telefono.isNotEmpty || direccion.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              if (telefono.isNotEmpty) ...[
                                const Icon(
                                  Icons.phone_outlined,
                                  size: 12,
                                  color: AppTheme.muted,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  telefono,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AppTheme.muted,
                                  ),
                                ),
                                const SizedBox(width: 12),
                              ],
                              if (direccion.isNotEmpty) ...[
                                const Icon(
                                  Icons.location_on_outlined,
                                  size: 12,
                                  color: AppTheme.muted,
                                ),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    direccion,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: AppTheme.muted,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: Colors.redAccent,
                                  side: const BorderSide(
                                    color: Color(0xFFFFCDD2),
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 8,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                                onPressed: () =>
                                    _rechazarSecretario(context, docId, data),
                                child: const Text(
                                  'Rechazar',
                                  style: TextStyle(fontSize: 12),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: const Color(0xFF27AE60),
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 8,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                                onPressed: () =>
                                    _aprobarSecretario(context, docId, data),
                                icon: const Icon(Icons.check, size: 14),
                                label: const Text(
                                  'Aprobar',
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
                    ),
                  );
                }

                // En la pestaña "Activos"
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  decoration: AppTheme.cardDecoration(context, radius: 14),
                  child: Column(
                    children: [
                      ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 2,
                        ),
                        leading: CircleAvatar(
                          radius: 19,
                          backgroundColor: AppTheme.accentSoft(context),
                          child: Text(
                            iniciales,
                            style: TextStyle(
                              color: AppTheme.accent(context),
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        title: Text(
                          nombre,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.textPrimary(context),
                          ),
                        ),
                        subtitle: Text(
                          telefono.isNotEmpty ? telefono : correo,
                          style: TextStyle(
                            fontSize: 11,
                            color: AppTheme.textMuted(context),
                          ),
                        ),
                        trailing: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.greenSoft(context),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.circle, size: 6, color: AppTheme.greenOf(context)),
                              const SizedBox(width: 4),
                              Text(
                                'Activo',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.greenOf(context),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      Divider(height: 1, color: AppTheme.borderOf(context)),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          onPressed: () => _finalizarVinculacionSecretario(
                            context,
                            docId,
                            data,
                          ),
                          style: TextButton.styleFrom(
                            foregroundColor: Colors.redAccent,
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 4,
                            ),
                          ),
                          icon: const Icon(
                            Icons.person_remove_outlined,
                            size: 15,
                          ),
                          label: const Text(
                            'Finalizar vinculación',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }

  String _getIniciales(String nombre) {
    final partes = nombre
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (partes.isEmpty) return '?';
    return partes.take(2).map((p) => p[0]).join().toUpperCase();
  }

  Future<void> _aprobarSecretario(
    BuildContext context,
    String docId,
    Map<String, dynamic> data,
  ) async {
    try {
      final db = FirebaseFirestore.instance;
      final lote = db.batch();
      final adminId = widget.admin.id;

      // Actualizar el documento principal del secretario
      lote.update(db.collection('secretarios').doc(docId), {
        'estado': true,
        'aprobado': true,
        'estado_solicitud': 'aprobado',
        'fecha_aprobacion': FieldValue.serverTimestamp(),
        'adminId': adminId,
      });

      // Si tiene UID asociado, actualizar mis_empleos del usuario
      final targetUid = data['uid']?.toString() ?? data['clienteId']?.toString();
      if (targetUid != null && targetUid.isNotEmpty) {
        // Actualizar en la subcolección mis_empleos del usuario
        lote.set(
          db.collection('usuarios').doc(targetUid).collection('mis_empleos').doc(adminId),
          {
            'adminId': adminId,
            'adminNombre': data['adminNombre'] ?? '',
            'nombreEmprendimiento': data['nombreEmprendimiento'] ?? '',
            'estado': 'aprobado',
            'aprobado': true,
            'fecha_aprobacion': FieldValue.serverTimestamp(),
          },
          SetOptions(merge: true),
        );

        // Actualizar el documento del usuario siempre que sea aprobado,
        // sin sobrescribir adminId/secretarioId si ya tiene otro empleo activo.
        final userDocRef = db.collection('usuarios').doc(targetUid);
        final userDoc = await userDocRef.get();
        if (userDoc.exists) {
          final userData = userDoc.data() ?? {};
          final rolActual = userData['rol']?.toString().toLowerCase();
          final updatesUsuario = <String, dynamic>{
            'aprobado': true,
            'estado': 'aprobado',
          };
          if (rolActual == 'cliente' || rolActual == null || rolActual.isEmpty) {
            updatesUsuario['rol'] = 'secretaria';
            updatesUsuario['adminId'] = adminId;
            updatesUsuario['secretarioId'] = docId;
          } else if ((userData['adminId']?.toString().trim() ?? '').isEmpty) {
            updatesUsuario['adminId'] = adminId;
            updatesUsuario['secretarioId'] = docId;
          }
          lote.update(userDocRef, updatesUsuario);
        }
      }

      await lote.commit();

      if (targetUid != null && targetUid.isNotEmpty) {
        try {
          await PushNotificationService.notificarSecretarioAprobado(
            secretarioUid: targetUid,
            adminId: adminId,
            nombreEmprendimiento:
                data['nombreEmprendimiento']?.toString().trim().isNotEmpty ==
                        true
                    ? data['nombreEmprendimiento'].toString().trim()
                    : widget.admin.nombreEmprendimiento,
          );
        } catch (_) {}
      }

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${data['nombre'] ?? 'Secretario'} ha sido aprobado con éxito.',
            ),
            backgroundColor: const Color(0xFF27AE60),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Error al aprobar: $e')));
      }
    }
  }

  Future<void> _rechazarSecretario(
    BuildContext context,
    String docId,
    Map<String, dynamic> data,
  ) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rechazar solicitud'),
        content: Text(
          '¿Deseas rechazar la cuenta de ${data['nombre'] ?? 'este usuario'}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Rechazar'),
          ),
        ],
      ),
    );

    if (confirmar != true) return;

    try {
      final db = FirebaseFirestore.instance;
      final batch = db.batch();

      batch.update(db.collection('secretarios').doc(docId), {
        'estado': false,
        'aprobado': false,
        'estado_solicitud': 'rechazado',
      });

      // Actualizar mis_empleos del usuario
      final targetUid = data['uid']?.toString() ?? data['clienteId']?.toString();
      final adminId = data['adminId']?.toString() ?? widget.admin.id;
      if (targetUid != null && targetUid.isNotEmpty) {
        batch.set(
          db.collection('usuarios').doc(targetUid).collection('mis_empleos').doc(adminId),
          {
            'estado': 'rechazado',
            'aprobado': false,
          },
          SetOptions(merge: true),
        );
      }

      await batch.commit();

      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Solicitud rechazada.')));
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    }
  }

  Future<void> _finalizarVinculacionSecretario(
    BuildContext context,
    String docId,
    Map<String, dynamic> data,
  ) async {
    final nombreSecretario = data['nombre']?.toString().trim() ?? 'Secretario';
    final nombreEmprendimiento =
        (data['nombreEmprendimiento']?.toString().trim().isNotEmpty == true)
            ? data['nombreEmprendimiento'].toString().trim()
            : widget.admin.nombreEmprendimiento;
    final motivoCtrl = TextEditingController();

    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Finalizar vinculación laboral',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '$nombreSecretario perderá acceso operativo a $nombreEmprendimiento de inmediato, pero se conservará su historial de ventas y cobros registrados.',
              style: const TextStyle(fontSize: 13, height: 1.4),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: motivoCtrl,
              maxLines: 2,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: 'Motivo (opcional)',
                hintText: 'Ej. Fin de temporada o cambio de equipo',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Finalizar vinculación'),
          ),
        ],
      ),
    );

    final motivo = motivoCtrl.text.trim();
    Future.delayed(const Duration(milliseconds: 300), motivoCtrl.dispose);

    if (confirmar != true) return;

    try {
      final db = FirebaseFirestore.instance;
      final adminId = widget.admin.id;
      final lote = db.batch();

      lote.set(
        db.collection('secretarios').doc(docId),
        {
          'estado': false,
          'aprobado': false,
          'estado_solicitud': 'finalizado',
          'motivo_baja': motivo,
          'fecha_baja': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );

      final targetUid =
          (data['uid'] ?? data['clienteId'] ?? data['firebaseUid'] ?? '')
              .toString()
              .trim();

      if (targetUid.isNotEmpty) {
        lote.set(
          db
              .collection('usuarios')
              .doc(targetUid)
              .collection('mis_empleos')
              .doc(adminId),
          {
            'estado': false,
            'aprobado': false,
            'estado_solicitud': 'finalizado',
            'motivo_baja': motivo,
            'fecha_baja': FieldValue.serverTimestamp(),
          },
          SetOptions(merge: true),
        );

        final otrosEmpleosSnap = await db
            .collection('secretarios')
            .where('clienteId', isEqualTo: targetUid)
            .get();
        final tieneOtrosActivos = otrosEmpleosSnap.docs.any((d) {
          if (d.id == docId) return false;
          final ed = d.data();
          final estSol = ed['estado_solicitud']?.toString().toLowerCase() ?? '';
          return (ed['estado'] == true || ed['aprobado'] == true) &&
              estSol != 'finalizado' &&
              estSol != 'renunciado' &&
              estSol != 'rechazado';
        });

        final userDoc = await db.collection('usuarios').doc(targetUid).get();
        if (userDoc.exists && !tieneOtrosActivos) {
          final uData = userDoc.data() ?? {};
          final rolActual = uData['rol']?.toString().toLowerCase() ?? '';
          final uAdminId = uData['adminId']?.toString().trim() ?? '';
          if ((rolActual == 'secretaria' || rolActual == 'secretario') &&
              (uAdminId == adminId || uAdminId.isEmpty)) {
            lote.set(
              userDoc.reference,
              {
                'rol': 'cliente',
                'adminId': '',
                'secretarioId': '',
              },
              SetOptions(merge: true),
            );
          }
        }
      }

      await lote.commit();

      if (targetUid.isNotEmpty) {
        try {
          await db
              .collection('usuarios')
              .doc(targetUid)
              .collection('notificaciones')
              .add({
            'tipo': 'vinculacion_finalizada',
            'estado': 'finalizado',
            'adminId': adminId,
            'titulo': 'Actualización de vinculación',
            'mensaje': motivo.isNotEmpty
                ? 'Tu participación como secretario(a) en $nombreEmprendimiento ha finalizado. Motivo: $motivo'
                : 'Tu participación como secretario(a) en $nombreEmprendimiento ha finalizado.',
            'motivo': motivo,
            'leida': false,
            'creadoEn': FieldValue.serverTimestamp(),
          });
        } catch (_) {}

        try {
          await PushNotificationService.notificarVinculacionFinalizada(
            secretarioUid: targetUid,
            adminId: adminId,
            nombreEmprendimiento: nombreEmprendimiento,
          );
        } catch (_) {}
      }

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Vinculación de $nombreSecretario finalizada correctamente.',
            ),
            backgroundColor: AppTheme.violet,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al finalizar vinculación: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _mostrarRegistroSecretario(BuildContext context) {
    final nombreController = TextEditingController();
    final telefonoController = TextEditingController();
    final correoController = TextEditingController();
    final direccionController = TextEditingController();
    final contrasenaController = TextEditingController();
    final formKey = GlobalKey<FormState>();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (bottomSheetContext) {
        return Container(
          decoration: BoxDecoration(
            color: AppTheme.surface(bottomSheetContext),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 14,
            bottom: MediaQuery.of(bottomSheetContext).viewInsets.bottom + 24,
          ),
          child: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppTheme.borderOf(bottomSheetContext),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'NUEVO SECRETARIO',
                    style: TextStyle(
                      fontSize: 10,
                      letterSpacing: 1.2,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.accent(bottomSheetContext),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Registrar miembro del equipo',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textPrimary(bottomSheetContext),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppTheme.accentSoft(bottomSheetContext),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.people_outline,
                          color: AppTheme.accent(bottomSheetContext),
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Acceso directo autorizado',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                  color: AppTheme.accent(bottomSheetContext),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Al registrarlo directamente desde aquí, el secretario quedará Activo y aprobado de inmediato.',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: AppTheme.textMuted(bottomSheetContext),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Campos del formulario
                  const Text(
                    'Nombre completo',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 6),
                  TextFormField(
                    controller: nombreController,
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(
                      hintText: 'Ej. Luis Andrade',
                      filled: true,
                      fillColor: AppTheme.surfaceAlt(bottomSheetContext),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                    ),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'Ingresa el nombre'
                        : null,
                  ),
                  const SizedBox(height: 14),

                  const Text(
                    'Número de teléfono',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 6),
                  TextFormField(
                    controller: telefonoController,
                    keyboardType: TextInputType.phone,
                    decoration: InputDecoration(
                      hintText: '099 000 0000',
                      filled: true,
                      fillColor: AppTheme.surfaceAlt(bottomSheetContext),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  const Text(
                    'Dirección',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 6),
                  TextFormField(
                    controller: direccionController,
                    decoration: InputDecoration(
                      hintText: 'Dirección (opcional)',
                      filled: true,
                      fillColor: AppTheme.surfaceAlt(bottomSheetContext),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  const Text(
                    'Correo para iniciar sesión',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 6),
                  TextFormField(
                    controller: correoController,
                    keyboardType: TextInputType.emailAddress,
                    decoration: InputDecoration(
                      hintText: 'luis@vendix.com',
                      filled: true,
                      fillColor: AppTheme.surfaceAlt(bottomSheetContext),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                    ),
                    validator: (v) => (v == null || !v.contains('@'))
                        ? 'Ingresa un correo válido'
                        : null,
                  ),
                  const SizedBox(height: 14),

                  const Text(
                    'Contraseña temporal',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 6),
                  TextFormField(
                    controller: contrasenaController,
                    obscureText: true,
                    decoration: InputDecoration(
                      hintText: 'Mínimo 6 caracteres y 1 símbolo (@, #, \$...)',
                      filled: true,
                      fillColor: AppTheme.surfaceAlt(bottomSheetContext),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                    ),
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) {
                        return 'Ingresa una contraseña temporal.';
                      }
                      if (v.length < 6) {
                        return 'Usa al menos 6 caracteres.';
                      }
                      if (!RegExp(r'[a-zA-Z0-9]').hasMatch(v)) {
                        return 'Debe incluir caracteres alfanuméricos.';
                      }
                      if (!RegExp(r'[^a-zA-Z0-9]').hasMatch(v)) {
                        return 'Debe incluir al menos un carácter especial (ej. @, #, \$, *, !).';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 20),

                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppTheme.violet,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: () async {
                        if (!formKey.currentState!.validate()) return;

                        FirebaseApp? appSecundaria;
                        UserCredential? credencial;
                        var perfilGuardado = false;
                        try {
                          appSecundaria = await Firebase.initializeApp(
                            name:
                                'registro-secretario-${DateTime.now().microsecondsSinceEpoch}',
                            options: DefaultFirebaseOptions.currentPlatform,
                          );
                          final authSecundario = FirebaseAuth.instanceFor(
                            app: appSecundaria,
                          );
                          credencial = await authSecundario
                              .createUserWithEmailAndPassword(
                                email: correoController.text.trim(),
                                password: contrasenaController.text,
                              );
                          final usuarioCreado = credencial.user;
                          if (usuarioCreado == null) {
                            throw Exception(
                              'Firebase no devolvió la cuenta creada.',
                            );
                          }

                          final db = FirebaseFirestore.instance;
                          final lote = db.batch();
                          final correo = correoController.text
                              .trim()
                              .toLowerCase();
                          final nombre = nombreController.text.trim();
                          final telefono = telefonoController.text.trim();
                          final direccion = direccionController.text.trim();
                          final adminId = widget.admin.id;
                          final fecha = FieldValue.serverTimestamp();

                          lote.set(
                            db.collection('secretarios').doc(usuarioCreado.uid),
                            {
                              'uid': usuarioCreado.uid,
                              'clienteId': usuarioCreado.uid,
                              'nombre': nombre,
                              'telefono': telefono,
                              'correo': correo,
                              'direccion': direccion,
                              'rol': 'secretaria',
                              'estado': true,
                              'aprobado': true,
                              'estado_solicitud': 'aprobado',
                              'fecha_registro': fecha,
                              'fecha_aprobacion': fecha,
                              'adminId': adminId,
                              'metodo_registro': 'administrador',
                            },
                          );
                          lote.set(
                            db.collection('usuarios').doc(usuarioCreado.uid),
                            {
                              'uid': usuarioCreado.uid,
                              'nombre': nombre,
                              'telefono': telefono,
                              'correo': correo,
                              'direccion': direccion,
                              'rol': 'secretaria',
                              'estado': 'activo',
                              'aprobado': true,
                              'fecha_registro': fecha,
                              'fecha_aprobacion': fecha,
                              'adminId': adminId,
                              'metodo_registro': 'administrador',
                            },
                          );
                          await lote.commit();
                          perfilGuardado = true;

                          await authSecundario.signOut();
                          if (bottomSheetContext.mounted) {
                            Navigator.pop(bottomSheetContext);
                          }
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Cuenta de secretario creada y vinculada a tu tienda.',
                                ),
                                backgroundColor: AppTheme.green,
                              ),
                            );
                          }
                        } catch (e) {
                          // Si Firestore falla después de crear la cuenta, eliminarla
                          // para evitar dejar una cuenta sin perfil de secretario.
                          if (!perfilGuardado &&
                              appSecundaria != null &&
                              credencial?.user != null) {
                            try {
                              await FirebaseAuth.instanceFor(app: appSecundaria)
                                  .currentUser
                                  ?.delete();
                            } catch (_) {}
                          }
                          final mensaje =
                              e is FirebaseAuthException &&
                                  e.code == 'email-already-in-use'
                              ? 'Ese correo ya tiene una cuenta. Usa otro correo.'
                              : 'No se pudo crear la cuenta del secretario: $e';
                          if (bottomSheetContext.mounted) {
                            ScaffoldMessenger.of(bottomSheetContext)
                                .showSnackBar(SnackBar(content: Text(mensaje)));
                          }
                        } finally {
                          if (appSecundaria != null) {
                            try {
                              await appSecundaria.delete();
                            } catch (_) {}
                          }
                        }
                      },
                      icon: const Icon(Icons.check, size: 18),
                      label: const Text(
                        'Registrar secretario',
                        style: TextStyle(fontWeight: FontWeight.bold),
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
}
