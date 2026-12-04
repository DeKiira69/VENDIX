import '../secrets.dart';

/// Configuración cliente para OneSignal y Supabase Edge Functions.
///
/// Puede definirse mediante `--dart-define` al compilar o en `lib/secrets.dart`.
/// IMPORTANTE: La REST API Key de OneSignal y las llaves privadas de servicio
/// NUNCA deben incluirse en el cliente Flutter; permanecen solo en Supabase Secrets.
class NotificationConfig {
  NotificationConfig._();

  static const String oneSignalAppId = String.fromEnvironment(
    'ONESIGNAL_APP_ID',
    defaultValue: AppSecrets.oneSignalAppId,
  );

  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: AppSecrets.supabaseUrl,
  );

  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: AppSecrets.supabaseAnonKey,
  );

  static const String supabaseNotificarVentaFunction = String.fromEnvironment(
    'SUPABASE_NOTIFY_SALE_FUNCTION',
    defaultValue: AppSecrets.supabaseNotificarVentaFunction,
  );

  static bool get hasOneSignalConfig => oneSignalAppId.trim().isNotEmpty;

  static Uri? get supabaseFunctionUri {
    final base = supabaseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    final fn = supabaseNotificarVentaFunction.trim();
    if (base.isEmpty || fn.isEmpty) return null;
    final parsed = Uri.tryParse('$base/functions/v1/$fn');
    if (parsed == null || !parsed.hasScheme || parsed.host.isEmpty) {
      return null;
    }
    return parsed;
  }

  static bool get hasSupabaseConfig => supabaseFunctionUri != null;
}
