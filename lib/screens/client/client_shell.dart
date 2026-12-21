import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'client_home_screen.dart';
import 'client_purchases_screen.dart';
import 'client_balance_screen.dart';
import 'client_profile_screen.dart';
import 'widgets/client_chatbot_sheet.dart';
import '../../theme/app_theme.dart';

class ClientShell extends StatefulWidget {
  const ClientShell({super.key});

  @override
  State<ClientShell> createState() => _ClientShellState();
}

class _ClientShellState extends State<ClientShell> {
  int _seleccion = 0;
  DateTime? _ultimoToqueAtras;

  final List<Widget> _pantallas = const [
    ClientHomeScreen(),
    ClientPurchasesScreen(),
    ClientBalanceScreen(),
    ClientProfileScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;

        // 1. Si no estamos en Inicio, volver a la primera pestaña
        if (_seleccion != 0) {
          setState(() => _seleccion = 0);
          return;
        }

        // 2. Si ya estamos en Inicio, confirmar salida
        final ahora = DateTime.now();
        if (_ultimoToqueAtras == null ||
            ahora.difference(_ultimoToqueAtras!) > const Duration(seconds: 2)) {
          _ultimoToqueAtras = ahora;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Presiona atrás de nuevo para salir de la aplicación'),
              duration: Duration(seconds: 2),
              behavior: SnackBarBehavior.floating,
            ),
          );
          return;
        }

        // 3. Salida limpia al sistema operativo sin congelar la app
        await SystemNavigator.pop();
      },
      child: Scaffold(
        backgroundColor: AppTheme.bg(context),
        body: IndexedStack(index: _seleccion, children: _pantallas),
        floatingActionButton: _seleccion == 0 ? const ClientChatbotFAB() : null,
        bottomNavigationBar: Container(
          decoration: BoxDecoration(
            color: AppTheme.surface(context),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            border: Border(
              top: BorderSide(color: AppTheme.borderOf(context), width: 1),
            ),
            boxShadow: [
              BoxShadow(
                color: AppTheme.shadowColor(context),
                blurRadius: 16,
                offset: const Offset(0, -4),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            child: NavigationBarTheme(
              data: NavigationBarThemeData(
                height: 68,
                backgroundColor: AppTheme.surface(context),
                indicatorColor: AppTheme.accentSoft(context),
                labelTextStyle: WidgetStateProperty.resolveWith((states) {
                  final selected = states.contains(WidgetState.selected);
                  return TextStyle(
                    fontSize: 11.5,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected
                        ? AppTheme.accent(context)
                        : AppTheme.textMuted(context),
                  );
                }),
                iconTheme: WidgetStateProperty.resolveWith((states) {
                  final selected = states.contains(WidgetState.selected);
                  return IconThemeData(
                    size: 23,
                    color: selected
                        ? AppTheme.accent(context)
                        : AppTheme.textMuted(context),
                  );
                }),
              ),
              child: NavigationBar(
                selectedIndex: _seleccion,
                onDestinationSelected: (indice) {
                  setState(() => _seleccion = indice);
                },
                destinations: const [
                  NavigationDestination(
                    icon: Icon(Icons.home_outlined),
                    selectedIcon: Icon(Icons.home_rounded),
                    label: 'Inicio',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.shopping_bag_outlined),
                    selectedIcon: Icon(Icons.shopping_bag_rounded),
                    label: 'Compras',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.account_balance_wallet_outlined),
                    selectedIcon: Icon(Icons.account_balance_wallet_rounded),
                    label: 'Saldo',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.person_outline_rounded),
                    selectedIcon: Icon(Icons.person_rounded),
                    label: 'Perfil',
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
