import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../screens/client/client_welcome_hub_screen.dart';
import '../services/support_service.dart';
import '../theme/app_theme.dart';

/// Guardia en tiempo real que bloquea la operación de Emprendedores y Secretarios
/// cuando el documento `emprendedores/{adminId}` tiene `estado_validacion == 'bloqueado'`.
class EmprendimientoBloqueadoGuard extends StatelessWidget {
  final String adminId;
  final Widget child;

  const EmprendimientoBloqueadoGuard({
    super.key,
    required this.adminId,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final limpio = adminId.trim();
    if (limpio.isEmpty) return child;

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('emprendedores')
          .doc(limpio)
          .snapshots(),
      builder: (context, snapshot) {
        final data = snapshot.data?.data();
        if (data != null &&
            SupportService.obtenerEstadoValidacion(data) == 'bloqueado') {
          final nombreNegocio = (data['nombreEmprendimiento'] ??
                  data['emprendimiento'] ??
                  'Este emprendimiento')
              .toString()
              .trim();
          final motivo = data['motivo_bloqueo']?.toString().trim() ?? '';

          return Scaffold(
            backgroundColor: AppTheme.background,
            body: SafeArea(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: Colors.red.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: const BoxDecoration(
                            color: Color(0xFFFDECEA),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.block_rounded,
                            color: Colors.red,
                            size: 44,
                          ),
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'Emprendimiento bloqueado',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFFB71C1C),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '$nombreNegocio se encuentra suspendido temporalmente y no permite operar hasta que el Administrador lo desbloquee.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 13.5,
                            color: AppTheme.dark,
                            height: 1.4,
                          ),
                        ),
                        if (motivo.isNotEmpty) ...[
                          const SizedBox(height: 14),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFDECEA),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              'Motivo: $motivo',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFFB71C1C),
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 22),
                        SizedBox(
                          width: double.infinity,
                          height: 48,
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: AppTheme.violet,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            onPressed: () {
                              Navigator.of(context).pushAndRemoveUntil(
                                MaterialPageRoute(
                                  builder: (_) =>
                                      const ClientWelcomeHubScreen(),
                                ),
                                (route) => false,
                              );
                            },
                            icon: const Icon(Icons.person_outline_rounded),
                            label: const Text(
                              'Volver a mi vista de Cliente',
                              style: TextStyle(fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        }
        return child;
      },
    );
  }
}
