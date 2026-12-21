import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/services.dart';
import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart';

import 'firebase_options.dart';
import 'screens/splash/splash_screen.dart';
import 'secrets.dart';
import 'services/chat_notification_router.dart';
import 'services/onesignal_service.dart';
import 'theme/app_theme.dart';
import 'theme/theme_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final mapboxAccessToken = const String.fromEnvironment(
    'ACCESS_TOKEN',
    defaultValue: AppSecrets.mapboxAccessToken,
  );
  if (mapboxAccessToken.isNotEmpty) {
    MapboxOptions.setAccessToken(mapboxAccessToken);
  }

  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  await ThemeController.init();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  await OneSignalService.inicializar();
  ChatNotificationRouter.iniciar();

  runApp(const VendixApp());
}

class VendixApp extends StatelessWidget {
  const VendixApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: ThemeController.mode,
      builder: (context, themeMode, _) {
        return MaterialApp(
          navigatorKey: ChatNotificationRouter.navigatorKey,
          title: 'Vendix',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          darkTheme: AppTheme.darkTheme,
          themeMode: themeMode,
          home: const SplashScreen(),
        );
      },
    );
  }
}
