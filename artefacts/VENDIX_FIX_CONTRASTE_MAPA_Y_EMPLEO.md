# VendiX — Correcciones de Contraste (Modo Oscuro), Mapa Mapbox en Perfil y Filtro de Empleos

## 1. Resumen Ejecutivo

Tras las pruebas en dispositivo físico posteriores a la integración del Modo Oscuro (`v1.6.1`), se corrigieron tres incidencias clave en el espacio de trabajo local sin alterar la lógica de aislamiento (`adminId` / `emprendedores` / `productos`), el modo privacidad, los comprobantes de pago ni el guard de bloqueo (`EmprendimientoBloqueadoGuard`). El análisis estático finalizó limpio (`flutter analyze --no-pub lib/` → `No issues found!`).

## 2. Corrección 1: Texto Invisible y Contraste Global en Modo Oscuro

### 2.1. Causa detectada
Los modales inferiores de completar datos tras iniciar sesión con Google mantenían fondos fijos blancos (`Colors.white` / `0xFFFAF8FC`), bordes claros (`0xFFECE6F2`) y etiquetas sin color explícito, provocando que en Modo Oscuro el texto del tema (blanco) resultara invisible sobre el fondo blanco del modal.

### 2.2. Archivos corregidos
- `lib/screens/auth/login_screen.dart` (modal *"Completa tus datos personales"* y limpieza de constantes no usadas `texto` / `textoSecundario`).
- `lib/screens/auth/register_client_screen.dart` (modal *"Completa tus datos personales"*).
- `lib/screens/auth/register_admin_screen.dart` (modal *"Completa tus datos de Emprendedor"*).
- `lib/screens/auth/register_entrepreneur_screen.dart` (modal *"Completa tus datos de Secretario"*).
- `lib/screens/client/create_entrepreneur_request_screen.dart` (alerta de error de fotos adaptada a `AppTheme.redSoft` y `AppTheme.redOf`).
- `lib/screens/client/client_profile_screen.dart` (textos secundarios, botones cancelar y avatares del selector de tienda adaptados a `AppTheme.*`).
- `lib/screens/secretary/home_screen.dart` y `lib/screens/secretary/more_screen.dart` (avatares del selector de tienda adaptados a `AppTheme.accentSoft` / `AppTheme.accent`).
- `lib/screens/support/support_dashboard_screen.dart` y `lib/screens/support/support_request_detail_screen.dart` (badges de estado de validación y ciclo de reportes adaptados a `AppTheme.*Soft` / `AppTheme.*Of`).

## 3. Corrección 2: Edición de Dirección con Mapa Mapbox en *"Datos personales"*

- `lib/widgets/store_location_map.dart`: se amplió `StoreLocationAddressField` con soporte para `enabled`, `maxLines`, actualización reactiva de `initialLocation` y color de texto adaptativo al tema activo.
- `lib/screens/client/client_profile_screen.dart`: en `_FormularioDatosPersonalesModal`:
  - La etiqueta cambia dinámicamente a **«Dirección del emprendimiento»** si el usuario posee un documento en `emprendedores` (o **«Dirección de entrega»** si es solo cliente).
  - Se reemplazó el campo de texto plano por `StoreLocationAddressField` más un botón explícito **«Seleccionar / Editar ubicación en el mapa»** que abre `StoreLocationPickerPage` (Mapbox) y muestra las coordenadas fijadas.
  - Al guardar, sincroniza `direccion`, `direccionTienda`, `latitud`, `longitud`, `latitudTienda` y `longitudTienda` en `clientes`, `usuarios` y `emprendedores` (cuando aplica).
- `lib/services/client_service.dart`: `actualizarCliente` acepta ahora los parámetros opcionales `latitud` y `longitud` (retrocompatible) y los persiste en `clientes` y `usuarios`.
- `lib/screens/admin/admin_profile_screen.dart`: etiqueta actualizada a **«Dirección del local / emprendimiento (opcional)»**.

## 4. Corrección 3: Filtro Estricto de Emprendimientos Aprobados en *"Solicitar empleo"*

- `lib/screens/client/solicitud_empleo_screen.dart`: se incorporó el filtro `_esEmprendimientoAprobadoYActivo(Map<String, dynamic> d)` sobre el stream de `emprendedores`:
  - Exige `activo != false` y `estado != false`.
  - Excluye explícitamente `estado_validacion` en `{'pendiente', 'requiere_actualizacion', 'rechazado', 'bloqueado', 'cancelado'}`.
  - Permite únicamente `estado_validacion == 'aprobado'` (y retrocompatibilidad cuando `estado_validacion` está vacío y `aprobado == true`).
  - Actualiza el mensaje vacío cuando no hay emprendimientos aprobados disponibles.

## 5. Verificación Técnica

- Comando ejecutado: `flutter analyze --no-pub lib/`
- Resultado: **`No issues found!`** (`0` errores, `0` advertencias, `5.7s`).
- Estado de Git/GitHub: sin cambios en Git ni compilación de APK hasta finalizar pruebas en dispositivo físico.
