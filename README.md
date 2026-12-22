<p align="center">
  <img src="https://i.ibb.co/pBgKGgPY/Gemini-Generated-Image-4f5d69e7788ed0a5.png" alt="VENDIX Logo" width="120" onerror="this.style.display='none'"/>
</p>

<h1 align="center">✨ VENDIX ✨</h1>

<p align="center">
  <strong>Plataforma Integral de Comercio en Vivo (Live Commerce) y Gestión de Ventas</strong><br>
  Optimizado para transmisiones en vivo, control de productos, comprobantes de pago, chat en tiempo real y balance multi-tienda por cliente.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Flutter-3.x-02569B?style=for-the-badge&logo=flutter&logoColor=white" alt="Flutter" />
  <img src="https://img.shields.io/badge/Dart-3.x-0175C2?style=for-the-badge&logo=dart&logoColor=white" alt="Dart" />
  <img src="https://img.shields.io/badge/Firebase-Firestore-FFCA28?style=for-the-badge&logo=firebase&logoColor=black" alt="Firestore" />
  <img src="https://img.shields.io/badge/Google-Sign_In-4285F4?style=for-the-badge&logo=google&logoColor=white" alt="Google Sign-In" />
  <img src="https://img.shields.io/badge/Cloudinary-Image_Storage-3448C5?style=for-the-badge&logo=cloudinary&logoColor=white" alt="Cloudinary" />
</p>

<p align="center">
  <a href="https://github.com/DeKiira69/VENDIX/releases/download/v1.6.2/VENDIX_release.apk">
    <img src="https://img.shields.io/badge/📲_Descargar_APK-v1.6.2-00C853?style=for-the-badge&logo=android&logoColor=white" alt="Descargar APK" />
  </a>
</p>

---

## 🆕 Novedades de la versión v1.6.2

- **Aislamiento total del Chat Multi-Tienda (`ChatService` / `ClientChatbotSheet`):** Cada conversación usa estrictamente el `adminId` de la tienda activa (`${adminId}_${clienteUid}`), evitando mezcla de mensajes al cambiar entre emprendimientos y refrescando el badge de no leídos al instante.
- **Envío confiable de mensajes y `firestore.rules` actualizadas:** Unificación del `WriteBatch` en `ChatService.enviarMensaje()`, inclusión automática del emisor en `asegurarConversacion()` y reglas de Firestore optimizadas (`allow list` estático y reducción de consultas `exists/get`) para eliminar `PERMISSION_DENIED`.
- **Buscador de chats en tiempo real y terminología «Cliente / Clientes»:** La pantalla **Mensajes de Clientes** filtra conversaciones por nombre, teléfono o mensaje y permite iniciar chats directos con clientes vinculados desde la búsqueda, unificando la terminología a *cliente / clientes* en toda la app.
- **Selector visual de tienda activa en Cliente:** Tarjetas diferenciadas en Modo Claro y Modo Oscuro (`AppTheme.accentSoft`, borde destacado, badge **«Activa»**, ícono de check), chip de `Tienda activa` en el encabezado de inicio y confirmación `SnackBar` al cambiar de tienda.

### Versión anterior (v1.6.1)

- **Modo Oscuro Integral y Selector de Tema (`ThemeController` / `ThemeModeIconButton`):** Soporte completo de tema Claro/Oscuro adaptativo (`AppTheme`) en todas las pantallas y modales (Autenticación, Administrador, Secretario, Cliente, Soporte, Chat y Reportes) con persistencia de preferencia visual y corrección global de contraste en formularios y modales de Google Sign-In.
- **Edición de dirección con mapa Mapbox en Perfil (*Datos personales*):** Integración de `StoreLocationAddressField` y selector Mapbox para fijar o editar la ubicación del emprendimiento/entrega con guardado de coordenadas (`latitudTienda` / `longitudTienda`) en Firestore.
- **Filtro estricto en *Solicitar empleo*:** Únicamente se muestran emprendimientos aprobados y activos (`estado_validacion == 'aprobado'` y `activo != false`), ocultando negocios pendientes, por corregir, rechazados, bloqueados o cancelados.
- **Integración visual sin regresiones sobre `v1.6.0`:** Mantiene intactos el aislamiento estricto de `productos` y saldos multi-tienda por `(clienteId + adminId)`, el guard de bloqueo en tiempo real (`EmprendimientoBloqueadoGuard`), los comprobantes de pago, el chat interno y la cancelación de espera.

### Versión anterior (v1.6.0)

- **Corrección de mezcla de saldos multi-tienda:** Aislamiento estricto por `(clienteId + adminId)` para que un mismo cliente vinculado a varios emprendimientos mantenga fichas, compras, pagos y saldo pendiente totalmente separados por tienda.
- **Aislamiento total de `productos` por emprendimiento (`adminId`):** Ningún producto creado en una tienda aparece en otra (catálogo, ventas rápidas, reportes y Gemini).
- **Bloqueo y desbloqueo de cuentas de Emprendedor:** Nuevo botón **«Bloquear cuenta»** / **«Desbloquear cuenta»** y filtro `Bloqueados` desde el panel de Administrador, con bloqueo en tiempo real (`EmprendimientoBloqueadoGuard`) que impide operar a emprendedor y secretarios manteniendo su acceso como Cliente.
- **Opción «Cancelar espera» para Emprendedores:** Permite cancelar voluntariamente solicitudes pendientes o por corregir conservando el acceso como Cliente para postularse de nuevo cuando se desee.
- **Renombrado de colecciones y roles:** Colecciones `Administradores` → `emprendedores` y `prendas` → `productos` (con actualización en `firestore.rules`), y unificación de roles visibles en UI y reportes (*Administrador*, *Emprendedor*, *Secretario*, *Cliente*, *Productos*).

---

## 📌 Acerca de VENDIX

**VENDIX** es una solución móvil multiplataforma diseñada para emprendedores y negocios que comercializan sus productos mediante transmisiones en vivo (TikTok Live, Facebook Live, Instagram Live) o ventas directas.

Resuelve el caos tradicional de tomar pedidos a mano en libretas o mensajes dispersos, sincronizando en **tiempo real** las ventas del live, los abonos, los comprobantes de transferencia, el chat comercial y el estado de cuenta aislado por tienda directamente con **Firebase Cloud Firestore**. Cuenta con **Modo Claro/Oscuro** adaptativo y **Modo Privacidad** para ocultar importes sensibles en pantalla.

---

## 🚀 Módulos Principales del Sistema

### 🛡️ 1. Módulo Administrador (Superadministrador / Soporte Técnico)
* **Validación de Emprendimientos:** Revisión de solicitudes con documentos de identidad, ubicación en mapa y checklist de verificación (aprobar, solicitar actualización o rechazar).
* **Bloqueo y Desbloqueo de Cuentas:** Suspensión preventiva en tiempo real (`EmprendimientoBloqueadoGuard`) que impide operar al emprendimiento y sus secretarios manteniendo intacto su acceso como Cliente.
* **Seguimiento y Reportes:** Historial de auditoría por emprendimiento y recepción de reportes semanales de supervisión.

### 👑 2. Módulo Emprendedor
* **Gestión de Operadores:** Aprobación de solicitudes laborales, administración de secretarios activos (`adminId`) y finalización de vinculación conservando el historial comercial.
* **Catálogo de Productos Aislado:** Alta, edición de precios e inventario de productos exclusivos de cada emprendimiento.
* **Comprobantes y Reportes:** Revisión con zoom de comprobantes de pago, exportación de reportes en **Excel / PDF** y respaldo en **Google Drive**.
* **Control Centralizado y Chat:** Métricas diarias/históricas, código/QR de tienda y chat en tiempo real con sus clientes.

### 💼 3. Módulo Secretario / Operador de Transmisión
* **Código y QR para el Live:** Generación automática de códigos únicos (ej. `VX-849`) y código QR para compartir en transmisiones en vivo.
* **Venta Rápida en Vivo:** Carrito reactivo para cargar productos a clientes activos en segundos.
* **Gestión de Clientes:** Registro, historial aislado por tienda, desasociación con motivo obligatorio sin borrar historial financiero y calculadora de deuda (`Total Comprado - Total Pagado`).
* **Pagos y Comprobantes:** Registro de abonos con notificación al cliente y validación de comprobantes enviados (confirmar y registrar pago, vincular a pago existente o rechazar con motivo).
* **Jornadas y Estadísticas:** Cronómetro de apertura/cierre de transmisiones, gráficas financieras y chat de atención de la tienda.

### 🛍️ 4. Módulo Cliente
* **Hub de Bienvenida Multi-Tienda:** Portal central donde el usuario puede asociarse a múltiples emprendimientos por código o QR (con saldo pendiente independiente por tienda), postularse como secretario o solicitar crear su propio emprendimiento (con opción **«Cancelar espera»**).
* **Ficha Financiera y Privacidad:** Visualización de compras, abonos y saldo pendiente aislado por tienda, con interruptor de **Modo Privacidad** para ocultar montos.
* **Mis Comprobantes (Doble Flujo):** Subida de recibos de transferencia/depósito a Cloudinary para pagos ya registrados o por verificar, con seguimiento de estado (`Pendiente`, `Confirmado`, `Rechazado`).
* **Chat Interno y Asistente Gemini AI:** Chat comercial en tiempo real con el emprendedor/secretarios de la tienda activa y chatbot integrado con Gemini AI sobre productos y datos de la tienda.
* **Autenticación y Notificaciones:** Acceso con correo/contraseña o **Google Sign-In**, avatar en Cloudinary y notificaciones push (OneSignal) e internas.

---

## 🔄 Flujo de Vinculación y Venta en Vivo

```text
   [ Administrador (Soporte Técnico) ]
                   │
                   ▼ (Valida y aprueba el emprendimiento)
           [ Emprendedor ]
                   │
                   ▼ (Aprueba y vincula con adminId)
        [ Secretario / Operador ]
                   │
                   ▼ (Comparte código único o QR del Live)
            [ Cuenta de Cliente ]
                   │
                   ▼ (Enlazada con saldo y catálogo aislados por tienda)
   [ Compras, Comprobantes y Chat en Vivo ]
```

---

## 🛠️ Tecnologías y Librerías Utilizadas

* **Framework:** [Flutter](https://flutter.dev/) (SDK 3.x) & [Dart](https://dart.dev/) (Null-Safety)
* **Autenticación y Base de Datos:** Firebase Auth (Email/Password & Google Sign-In) y Cloud Firestore
* **Almacenamiento Multimedia:** Cloudinary REST API (avatares, cédulas y comprobantes de pago)
* **IA, Mapas y Notificaciones:** Google Gemini AI (`google_generative_ai`), Mapbox (`mapbox_maps_flutter`), OneSignal + Supabase Edge Functions (`functions/`)
* **Reportes y Utilidades:** Excel (`excel`), PDF (`pdf` / `printing`), QR (`mobile_scanner`), Google Drive API
* **Estilos y Temas:** Material 3 personalizado (`AppTheme` + `ThemeController` con soporte de **Modo Claro y Modo Oscuro**)

---

## 📂 Estructura del Proyecto

```text
flutter_application_1/
├── lib/
│   ├── data/                 # Servicios de datos (productos)
│   ├── models/               # Modelos tipados (Emprendedor, Producto, Chat, etc.)
│   ├── screens/
│   │   ├── admin/            # Panel de emprendedor, secretarios y revisión de comprobantes
│   │   ├── auth/             # Login y registros unificados
│   │   ├── chat/             # Lista y detalle de chats internos de tienda
│   │   ├── client/           # Hub multi-tienda, home, saldo, compras, comprobantes y perfil
│   │   ├── secretary/        # Venta rápida, clientes, pagos, jornadas, catálogo y métricas
│   │   └── support/          # Panel de Administrador / Soporte Técnico (validación y bloqueo)
│   ├── services/             # Servicios Firebase, Google Auth, Cloudinary, Comprobantes, Chat, Reportes, Gemini y Push
│   ├── theme/                # AppTheme y ThemeController (Modo Claro / Modo Oscuro)
│   ├── widgets/              # Modales de venta, comprobantes, reportes, QR, mapas y guards
│   └── main.dart             # Punto de entrada de la aplicación
├── functions/                # Edge Functions (Supabase / OneSignal)
├── firestore.rules           # Reglas de seguridad de Cloud Firestore
├── artefacts/                # Bitácoras arquitectónicas y manual técnico
└── README.md                 # Esta documentación
```

---

## 💻 Instalación y Configuración Local

### 1. Clonar el repositorio
```bash
git clone https://github.com/DeKiira69/VENDIX.git
cd VENDIX/flutter_application_1
```

### 2. Instalar dependencias
```bash
flutter pub get
```

### 3. Ejecutar análisis de calidad
```bash
dart analyze lib/
# Resultado esperado: No issues found! (0 errores)
```

### 4. Ejecutar la aplicación
```bash
flutter run
```

---

## 📄 Licencia y Créditos

Desarrollado para la gestión moderna del comercio digital y transmisiones en vivo.  
**Autor:** [DeKiira69](https://github.com/DeKiira69) 
Todos los derechos reservados © 2026.
