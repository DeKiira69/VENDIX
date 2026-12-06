# VENDIX — GUÍA COMPLETA DE TODAS LAS APIs IMPLEMENTADAS, CÓMO FUNCIONAN Y POR QUÉ SE ELIGIERON

**Fecha:** 3 de diciembre de 2026  
**Versión analizada:** `1.4.0+4` (`pubspec.yaml`)  
**Alcance:** Análisis directo de todo el código fuente (`lib/`, `pubspec.yaml`, `android/` y `Respaldos/VENDIX-1.3.1/supabase/`)

## 1. Resumen Rápido: ¿Qué APIs tiene VendiX y dónde están conectadas?

Actualmente, VendiX integra **11 APIs y servicios externos** que trabajan en conjunto para que la aplicación funcione de forma segura, rápida y en tiempo real:

| # | API o Servicio | ¿Para qué sirve en palabras simples? | Archivos principales donde se programa | Pantallas de la app que la usan |
|---|---|---|---|---|
| 1 | **Firebase Authentication** | Verifica quién eres al iniciar sesión o registrarte | `google_auth_service.dart`, `support_service.dart`, `client_service.dart` | `splash_screen.dart`, `login_screen.dart`, `register_*.dart`, pantallas de perfil |
| 2 | **Cloud Firestore** | Guarda y sincroniza en vivo clientes, prendas, ventas, pagos y tiendas | `id_service.dart`, `client_service.dart`, `prenda_service.dart`, `report_data_service.dart`, `invitation_code_service.dart` | Todas las pantallas de Administrador, Secretario y Cliente |
| 3 | **Google Sign-In / OAuth 2.0** | Permite entrar con un toque usando tu cuenta de Google y dar permiso a Drive | `google_auth_service.dart`, `drive_authorization_service.dart` | `login_screen.dart`, `register_*.dart`, `export_report_dialog.dart` |
| 4 | **Google Gemini API** | Es el cerebro del chatbot que responde dudas a los clientes sobre su deuda y prendas | `gemini_service.dart` | `client_chatbot_sheet.dart`, `client_home_screen.dart` |
| 5 | **Cloudinary Upload API** | Guarda en la nube las fotos de perfil para que carguen rápido en cualquier celular | `cloudinary_service.dart`, `perfil_foto_service.dart` | `admin_home_screen.dart`, `admin_profile_screen.dart`, `admin_more_screen.dart`, `client_profile_screen.dart`, `client_home_screen.dart`, `client_welcome_hub_screen.dart`, `home_screen.dart`, `more_screen.dart` |
| 6 | **Mapbox (Maps SDK + Geocoding)** | Dibuja el mapa interactivo y busca direcciones de tiendas | `store_location_map.dart`, `main.dart` | `admin_home_screen.dart`, `admin_profile_screen.dart`, `client_home_screen.dart` |
| 7 | **OpenStreetMap Nominatim API** | Ayuda a Mapbox como respaldo para traducir coordenadas GPS a calles reales | `store_location_map.dart` | `admin_home_screen.dart`, `admin_profile_screen.dart` (al elegir ubicación) |
| 8 | **QuickChart QR Code API** | Dibuja la imagen del código QR morado de la tienda sin pesar en la app | `invitation_code_service.dart`, `store_qr_dialog.dart` | `admin_more_screen.dart` |
| 9 | **Google Drive API v3** | Sube el reporte Excel del negocio al Drive del usuario y lo convierte en Google Sheets | `google_drive_service.dart`, `drive_authorization_service.dart` | `export_report_dialog.dart` (desde `admin_more_screen.dart` y `more_screen.dart`) |
| 10 | **OneSignal Push API** | Envía la notificación al celular del cliente cuando le registran una compra | `onesignal_service.dart`, `notification_config.dart`, `Respaldos/.../notificar-venta/index.ts` | `main.dart`, `client_service.dart` |
| 11 | **Supabase Edge Functions** | Servidor intermedio seguro que revisa la venta y le da permiso a OneSignal para notificar | `sale_notification_service.dart`, `notification_config.dart`, `Respaldos/.../notificar-venta/index.ts` | `quick_sales_screen.dart`, `clients_screen.dart`, `client_service.dart` |

## 2. Las Dos APIs de Geolocalización Trabajando Juntas (Mapbox + OpenStreetMap Nominatim)

Cuando el administrador entra a su perfil o panel principal para ubicar su tienda física en el mapa ([`store_location_map.dart`](file:///c:/Users/crist/Desktop/VENDIX/flutter_application_1/lib/widgets/store_location_map.dart)), no trabaja una sola API: trabajan **el GPS del teléfono (`Geolocator`) + Mapbox + OpenStreetMap Nominatim** como un equipo de relevos.

### ¿Qué hace cada una en lenguaje sencillo?
1. **Primero entra `Geolocator` (GPS del teléfono):** Pide permiso de ubicación al usuario y obtiene los números exactos de latitud y longitud donde está parado el emprendedor en ese momento.
2. **Luego entra Mapbox Maps SDK:** Con esas coordenadas, dibuja el mapa visual en pantalla (`MapWidget`) para que el emprendedor pueda ver las calles y mover el pin si su local está a media cuadra. También permite escribir una dirección (ej. *"Av. Daniel León Borja"*) y mover el mapa hacia allá usando **Mapbox Geocoding API** (`v6/forward` y respaldo `v5`).
3. **Después hay que convertir esas coordenadas en una dirección escrita legible** (por ejemplo, *"Calle Primera Constituyente y Espejo, Riobamba"*). Aquí es donde trabajan juntas las **dos APIs de geocodificación** en el método `_obtenerNombreDireccion`:
   - **Paso 1 — Mapbox Geocoding v6 (`reverse`):** VendiX le pregunta primero a Mapbox: *"¿Qué calle hay en esta latitud y longitud?"*.
   - **Paso 2 — Mapbox Geocoding v5 (`places`):** Si la v6 no encontró el dato exacto, intenta con la versión v5 de Mapbox.
   - **Paso 3 — OpenStreetMap Nominatim (`nominatim.openstreetmap.org/reverse`):** Si Mapbox falló, tardó más de 4 segundos o no tenía el nombre de esa calle secundaria, VendiX automáticamente le pregunta a **Nominatim (OpenStreetMap)** enviando las mismas coordenadas (`lat`, `lon`, `accept-language=es`).
   - **Paso 4 — Plan de emergencia sin internet:** Si ninguna respondió porque no hay señal, muestra la latitud y longitud numéricas para no bloquear al usuario.

### ¿Por qué se decidió usar dos APIs juntas?
- **Cobertura real en Ecuador y barrios locales:** Mapbox tiene mapas visuales muy fluidos y rápidos, pero en calles pequeñas, pasajes o barrios de ciudades como Riobamba a veces no tiene el nombre exacto de la calle. OpenStreetMap (Nominatim) es mantenido por la comunidad y suele tener nombres de calles locales y barrios mucho más detallados.
- **Cero fallos para el usuario:** Si una API se cae, se agota su cuota o el token de Mapbox falla en algún dispositivo, Nominatim entra al rescate en silencio y el emprendedor siempre ve su dirección escrita lista para guardar en Firebase (`Administradores`: `direccionTienda`, `latitudTienda`, `longitudTienda`).

```mermaid
flowchart TD
    A[Emprendedor abre mapa o pulsa Mi Ubicación] --> B[Geolocator lee lat/lng del GPS]
    B --> C[Mapbox SDK dibuja el mapa y el marcador]
    B --> D{¿Cómo se llama esta calle?}
    D -->|1er intento| E[Mapbox Geocoding v6 / v5]
    E -->|Responde dirección| Z[Guarda dirección y coordenadas en Firestore]
    E -->|No encontró o falló| F[2do intento: OpenStreetMap Nominatim]
    F -->|Responde display_name| Z
    F -->|Sin internet| G[Muestra coordenadas exactas]
```

## 3. ¿Por qué usar QuickChart API para el QR y NO una librería local de Flutter?

En Flutter existen librerías locales (como `qr_flutter`) que dibujan códigos QR dentro de la app sin internet. Sin embargo, para generar el QR del emprendimiento en [`invitation_code_service.dart`](file:///c:/Users/crist/Desktop/VENDIX/flutter_application_1/lib/services/invitation_code_service.dart) y [`store_qr_dialog.dart`](file:///c:/Users/crist/Desktop/VENDIX/flutter_application_1/lib/widgets/qr/store_qr_dialog.dart), **VendiX eligió QuickChart QR API (`https://quickchart.io/qr`)** por cinco razones muy concretas:

1. **No engorda el APK ni mete dependencias de generación:** Usar una API web como QuickChart permite generar el QR con una simple URL HTTPS dentro de `Image.network(...)`, sin añadir librerías ni código extra para dibujar matrices QR en el APK. *(Nota: el paquete `qr` que aparece en `pubspec.lock` entró únicamente como dependencia interna de `pdf`/`printing`, no para los QR de invitación).*
2. **Personalización instantánea y uniforme por URL:** Con solo cambiar parámetros en la URL (`dark=5936A8`, `light=FFFFFF`, `size=500`, `margin=4`, `format=png`), QuickChart devuelve siempre una imagen PNG nítida de 500x500 píxeles con el morado corporativo de VendiX, idéntica en Android, iOS y Web.
3. **Soporte nativo de alta tolerancia a errores (`ecLevel=H`) para poner el logo:** Al pedirle `ecLevel=H`, QuickChart construye el QR con ~30% de redundancia. Esto permite que `StoreQrDialog` coloque el logotipo de VendiX justo en el centro del QR sin que la cámara deje de reconocerlo, y luego use `RepaintBoundary` para descargar o compartir esa imagen compuesta.
4. **Es 100% gratis y sin configuración compleja:** QuickChart no pide API Key, no pide registro de cuenta ni tarjeta de crédito para generar QR estáticos bajo demanda.
5. **Cumplimiento académico y arquitectura limpia:** Aporta una API REST externa real y medible al ecosistema de VendiX, dejando que Firebase guarde el código (`XXX-999`) y que QuickChart haga únicamente el trabajo visual de dibujarlo. *(Para **escanear** con la cámara del cliente en `enter_code_screen.dart` sí se usa una librería local, `mobile_scanner`, porque la lectura de video en tiempo real debe ocurrir en milisegundos dentro del teléfono).*

## 4. ¿Cómo Funcionan las Notificaciones y Por Qué se Decidió Hacerlo Así?

Cuando un secretario o administrador le registra una prenda comprada a una clienta en un Live, al celular de esa clienta le llega una notificación push que dice: **"Nueva compra registrada. Hola, se ha registrado una nueva compra a tu nombre. El total que debes pagar es de $XX.XX."**

Para lograr esto intervienen **cuatro piezas**: la app Flutter (`OneSignalService` + `SaleNotificationService`), **Firebase (Auth + Firestore)**, una **Supabase Edge Function (`notificar-venta`)** y **OneSignal**.

### Paso a paso en lenguaje humano: ¿Qué pasa desde que el cliente inicia sesión hasta que le suena el celular?

1. **Cuando el cliente abre la app e inicia sesión (`onesignal_service.dart`):**
   - Al arrancar `main.dart`, `OneSignalService.inicializar()` enciende el SDK de OneSignal y le pide permiso de notificaciones al celular (obligatorio en Android 13+).
   - Apenas el usuario entra con su cuenta, `OneSignalService` le dice a OneSignal: *"Este teléfono pertenece al usuario con UID tal de Firebase"* (`OneSignal.login(uid)`). Así OneSignal sabe exactamente a qué celular escribirle cuando le pasen un UID. Cuando el usuario cierra sesión, ejecuta `OneSignal.logout()` para que no le lleguen avisos de otra cuenta.
2. **Cuando el secretario registra una venta (`quick_sales_screen.dart`, `clients_screen.dart`, `client_service.dart`):**
   - Primero guarda la compra normalmente en Cloud Firestore (`compras/VentNNN`).
   - Inmediatamente después, en segundo plano (sin trabar la pantalla ni cancelar la venta si falla el internet), `SaleNotificationService.notificarVentaRegistrada(...)` busca el UID de Firebase de esa clienta y llama por HTTPS `POST` a la función `notificar-venta` en **Supabase**, enviando el token de sesión del vendedor (`Authorization: Bearer <firebaseIdToken>`), el `clienteId`, `clienteUid` y la lista de `ventaIds`. **Ojo: el celular NUNCA envía el monto en dinero**, para que nadie pueda hacer trampa manipulando el mensaje.
3. **Lo que hace el "guardia de seguridad" en Supabase (`notificar-venta/index.ts`):**
   - Verifica que el token de Firebase del vendedor sea auténtico usando las llaves públicas de Google.
   - Consulta Cloud Firestore directamente para comprobar: (a) que las ventas sí existen, (b) que no estén canceladas, (c) que el vendedor sí sea secretario o administrador autorizado de esa tienda, y (d) suma el precio real de las prendas directamente desde la base de datos.
   - Revisa un candado anti-duplicados en la colección `notificaciones_enviadas` (y la marca `notificacionEnviada` en `compras`) para que, si el secretario tocó dos veces el botón o hubo un reintento de red, **jamás le lleguen dos notificaciones iguales al cliente**.
   - Por último, la Edge Function toma su llave secreta `ONESIGNAL_REST_API_KEY` (guardada solo en el servidor de Supabase) y le ordena a **OneSignal** (`POST https://api.onesignal.com/notifications`) enviar el push al `external_id` del cliente.

### ¿Por qué se decidió usar Supabase Edge Functions + OneSignal en lugar de hacerlo directo desde Flutter?

1. **Seguridad crítica de la clave privada:** Para ordenarle a OneSignal que envíe un push a otro usuario, se necesita la `ONESIGNAL_REST_API_KEY`. Si esa clave se hubiera puesto dentro del código Flutter, cualquier persona que descargue el APK podría extraerla y enviar notificaciones falsas o spam a todos los usuarios de VendiX. Al ponerla en una **Supabase Edge Function**, la clave secreta nunca sale del servidor.
2. **Verdad financiera en el servidor:** Al calcular el monto total desde Firestore dentro de la Edge Function y no confiar en lo que envía el teléfono, se evita que alguien modifique la petición HTTP para enviar montos falsos.
3. **Sin duplicados ni cobros fantasma:** Si la venta no se guardó en Firestore, la Edge Function la rechaza (`404`). Y si la misma venta se intenta notificar dos veces, el lock atómico en `notificaciones_enviadas` lo bloquea de forma idempotente.
4. **Simplicidad frente a Firebase Cloud Functions:** Supabase Edge Functions permite desplegar código TypeScript/Deno sin necesidad de cambiar el plan de facturación Blaze de Firebase (que exigen las Cloud Functions de Firebase), manteniendo toda la base de datos y usuarios 100% en Firebase sin duplicar tablas en Supabase.

```mermaid
sequenceDiagram
    participant Sec as Secretario (Flutter)
    participant FS as Cloud Firestore
    participant Supa as Supabase Edge Function (notificar-venta)
    participant OS as OneSignal API
    participant Cli as Celular del Cliente

    Sec->>FS: 1. Guarda compra (Vent001)
    Sec->>Supa: 2. POST con Firebase JWT + ventaIds (sin montos)
    Supa->>FS: 3. Verifica rol, tienda, ventas reales y lock anti-duplicados
    Supa->>OS: 4. POST con REST API Key secreta -> external_id = clienteUid
    OS->>Cli: 5. Push Notification ("Nueva compra registrada...")
```

## 5. Explicación Detallada de Todas las Demás APIs en Lenguaje Humano

### 5.1. Firebase Authentication
- **¿Qué hace?** Es la "puerta de entrada" de VendiX. Se encarga de crear cuentas con correo y contraseña, validar contraseñas al iniciar sesión, emitir tokens de seguridad (JWT) y mantener la sesión abierta aunque cierres la app.
- **¿Dónde vive?** En `login_screen.dart`, `register_client_screen.dart`, `register_admin_screen.dart`, `register_entrepreneur_screen.dart`, `splash_screen.dart`, `support_service.dart` y `client_service.dart`.

### 5.2. Google Sign-In / OAuth 2.0
- **¿Qué hace?** Cumple dos trabajos distintos y separados en VendiX:
  1. **Entrar a la app (`google_auth_service.dart`):** Permite que el usuario elija su cuenta de Google en un cuadro oficial, obtiene un `idToken` seguro y se lo pasa a Firebase Auth para iniciar sesión sin inventar otra contraseña.
  2. **Permiso aislado para Google Drive (`drive_authorization_service.dart`):** Cuando un admin o secretario quiere subir su reporte Excel a Google Sheets, le pide permiso únicamente para crear archivos propios (`scope: drive.file`). Así, alguien que entró a VendiX con Hotmail u otro correo puede autorizar un Gmail distinto solo para guardar su reporte, sin cerrar su sesión principal de VendiX.

### 5.3. Cloud Firestore
- **¿Qué hace?** Es la base de datos en tiempo real de toda la aplicación. Cada vez que una secretaria registra una prenda en vivo, el administrador ve subir las ventas al instante en su pantalla y la clienta ve su nuevo saldo sin tener que recargar la página.
- **¿Dónde vive?** En `id_service.dart` (genera los códigos consecutivos `cli001_`, `Vent001`, `Pago001` usando transacciones seguras en `_contadores`), `client_service.dart`, `prenda_service.dart`, `report_data_service.dart` y prácticamente todas las pantallas.

### 5.4. Google Gemini API (Asistente Virtual)
- **¿Qué hace?** Es el chatbot inteligente de la app para los clientes (`client_chatbot_sheet.dart`). Antes de responderle al usuario, `GeminiService` (`gemini_service.dart`) lee de Firestore cuánto debe la clienta, qué prendas ha comprado, qué productos tiene disponibles la tienda y cuál es su dirección/teléfono. Con toda esa información real arma un contexto y se lo pasa al modelo de Gemini, para que la IA conteste con datos reales del negocio y no invente respuestas.

### 5.5. Cloudinary Upload API
- **¿Qué hace?** Firestore guarda texto y números, pero no es ideal para guardar fotos pesadas. Cuando un usuario cambia su foto de perfil (`perfil_foto_service.dart` desde los paneles de Admin, Secretario o Cliente), la imagen se envía por `POST` a **Cloudinary** (`cloudinary_service.dart`). Cloudinary la optimiza y devuelve un enlace web seguro (`https://res.cloudinary.com/...`), y VendiX guarda solo ese enlace en Firestore (`fotos_perfil`).

### 5.6. Google Drive API v3
- **¿Qué hace?** Permite que el reporte Excel (`.xlsx`) generado localmente en el teléfono se suba directamente a la nube personal del usuario y se convierta automáticamente en una hoja de cálculo editable de Google Sheets (`google_drive_service.dart`), sin depender de plantillas compartidas ni cuentas ajenas. Está conectada en `export_report_dialog.dart`. *(Google Sheets API fue eliminada previamente y ya no se utiliza).*

## 6. Herramientas Locales del Teléfono (No son APIs Externas de Internet)

Para no confundir librerías locales con APIs web durante una exposición o revisión técnica, estas dependencias trabajan **100% dentro del teléfono** sin llamar a servidores externos:
- **`mobile_scanner` (`enter_code_screen.dart`):** Usa la cámara del celular para leer el QR en pantalla.
- **`geolocator` (`store_location_map.dart`):** Lee el chip GPS del sistema operativo.
- **`excel` (`excel_report_service.dart`), `pdf` y `printing` (`pdf_report_service.dart`):** Construyen los archivos `.xlsx` y `.pdf` localmente en el teléfono.
- **`share_plus`, `path_provider`, `url_launcher`, `image_picker`:** Usan las funciones nativas de Android/iOS para compartir por WhatsApp, guardar archivos en Descargas, abrir enlaces o abrir la galería.
