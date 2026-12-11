# VendiX — Arquitectura Actualizada: Bloqueo de Cuentas, Cancelación de Espera, Aislamiento Multi-Tienda y Renombrado de Colecciones/Roles

**Fecha:** 11 de diciembre de 2026  
**Verificación estática (`flutter analyze --no-pub lib/`):** `No issues found! (ran in 9.8s)`  
**Git/GitHub:** Sin comandos ejecutados (todos los cambios están únicamente en el espacio de trabajo local).

---

## 1. Tablas comparativas (Antes vs. Después)

### A. Colecciones de Cloud Firestore y Reglas (`firestore.rules`)

| Recurso | Antes | Después | Notas de protección |
| :--- | :--- | :--- | :--- |
| Emprendimientos / Dueños | `Administradores` | `emprendedores` | Incluye subcolección `emprendedores/{adminId}/reportes_semanales` |
| Catálogo comercial | `prendas` | `productos` | Mantiene IDs `PrendNNN_` en `IdService` sin alterar `_contadores` |
| Superadministrador | `soporte_tecnico` | `soporte_tecnico` | **Intacta** (protegida) |
| Auditoría de validaciones | `validaciones_emprendimientos` | `validaciones_emprendimientos` | **Intacta** (protegida) |
| Rol interno Superadmin | `rol == 'soporte_tecnico'` | `rol == 'soporte_tecnico'` | **Intacto** (protegido) |

*(Nota sobre chat y Cloud Functions: `functions/index.js` no contenía referencias a `Administradores` ni `prendas`, por lo que permaneció sin cambios; `lib/screens/client/widgets/client_chatbot_sheet.dart` y los archivos del módulo de chat tampoco se modificaron por restricción de coordinación).*

### B. Roles y Terminología Visible en UI / Reportes (Excel y PDF)

| Rol / Concepto técnico | Nombre visible Antes | Nombre visible Después |
| :--- | :--- | :--- |
| `soporte_tecnico` (`SupportService`) | *Soporte Técnico / Superadministrador* | **Administrador** (`Cristhian · Administrador`, `Susan · Administrador`, etc.) |
| Dueño de tienda (`rol: 'administrador'`) | *Administrador* | **Emprendedor** |
| Operador (`rol: 'secretario'`) | *Secretario* | **Secretario** |
| Comprador (`rol: 'cliente'`) | *Cliente* | **Cliente** |
| Artículos del catálogo (`productos`) | *Prendas* | **Productos** |

---

## 2. Soluciones implementadas por requerimiento

### Requerimiento 1 — Bloqueo y desbloqueo de cuentas de Emprendedor
- **`SupportService.bloquearEmprendimiento` y `desbloquearEmprendimiento` (`lib/services/support_service.dart`):**
  - Al bloquear: actualiza `emprendedores/{adminDocId}` y `usuarios/{emprendedorUid}` con `estado_validacion: 'bloqueado'`, `activo: false`, `estado: false`, `motivo_bloqueo`, `bloqueado_por_uid`, `bloqueado_por_nombre` y `fecha_bloqueo: FieldValue.serverTimestamp()`. Registra auditoría en `validaciones_emprendimientos/{adminDocId}/historial` y envía notificación interna (`usuarios/{uid}/notificaciones`, `tipo: 'emprendimiento_bloqueado'`) + push no bloqueante (`PushNotificationService`).
  - Al desbloquear: restaura `estado_validacion: 'aprobado'`, `activo: true`, `estado: true`, `aprobado: true`, limpia `motivo_bloqueo` y notifica (`tipo: 'emprendimiento_desbloqueado'`).
- **Panel de Administrador (`SupportDashboardScreen`, `SupportRequestDetailScreen`, `SupportTrackingDetailScreen`):**
  - Nuevo filtro **`Bloqueados`** (`'bloqueado'`) en `SupportDashboardScreen`.
  - Botones **«Bloquear cuenta»** (rojo, con `AlertDialog` de confirmación, motivo opcional y chips rápidos) y **«Desbloquear cuenta»** (verde, mostrando el motivo registrado).
- **Bloqueo efectivo en tiempo real (`lib/widgets/emprendimiento_bloqueado_view.dart`):**
  - `EmprendimientoBloqueadoGuard` envuelve `AdminHomeScreen` y `SecretaryShell` escuchando `emprendedores/{adminId}` en tiempo real; además `_entrarComoSecretario` en `ClientWelcomeHubScreen` valida si la tienda está bloqueada antes de abrir `SecretaryShell`. Si el negocio está bloqueado, impide operar, muestra el motivo y ofrece **«Volver a mi vista de Cliente»** sin pantallas rotas.

### Requerimiento 2 — Opción «Cancelar espera» para el Emprendedor
- **`SupportService.cancelarSolicitudEmprendimiento`:** Actualiza `emprendedores/{adminDocId}` con `estado_validacion: 'cancelado'`, `activo: false`, `motivo_cancelacion` y `fecha_cancelacion: FieldValue.serverTimestamp()`, devolviendo al usuario en `usuarios/{uid}` a `rol: 'cliente'` con `adminId: ''` para que conserve su acceso como Cliente y pueda postularse nuevamente más adelante.
- **Interfaces (`EntrepreneurStatusScreen` y `ClientWelcomeHubScreen`):** Botón **«Cancelar espera»** visible cuando `estado_validacion` es `'pendiente'` o `'requiere_actualizacion'`, con `AlertDialog` (*«Volver»* / *«Confirmar cancelación»* y motivo opcional). El estado `'cancelado'` se excluye de las bandejas en `SupportDashboardScreen`.

### Requerimiento 3 — Aislamiento estricto de saldos por `(clienteId + adminId)`
- **`ClientService.vincularUsuarioActualATienda`:** Implementa `fichaPerteneceATiendaActual` para no reutilizar jamás la ficha `clientes/{cliNNN}` de otro emprendimiento; cada par `(uid, adminId)` obtiene su propia ficha `clientes` y guarda `clienteDocId` en `usuarios/{uid}/mis_tiendas/{adminId}`.
- **`ClientService.clienteActual()`:** Usa `usuarios/{uid}.snapshots().asyncExpand(...)` para emitir en tiempo real la ficha `clientes` correspondiente al `adminId` y `clienteDocId` de la tienda activa.
- **`ClientService.compras(clienteId, {adminId})` y `pagos(clienteId, {adminId})`:** Filtran por `adminId` cuando se especifica (aplicado en `ClientHomeScreen`, `ClientBalanceScreen`, `ClientPurchasesScreen` y en `_SaldoTiendaBadge` de `ClientWelcomeHubScreen` para que cada tarjeta de tienda muestre su saldo exclusivo).

### Requerimiento 4 — Aislamiento total de Productos por `adminId`
- Todas las consultas y escrituras de catálogo usan la colección `productos` con filtro estricto `.where('adminId', isEqualTo: adminIdTiendaActiva)` y bloqueo de guardado si `adminId` está vacío (`PrendaService`, `clothing_prices_screen.dart`, `quick_sales_screen.dart`, `clients_screen.dart`, `report_data_service.dart`, `gemini_service.dart`).

### Requerimiento 5 — Renombrado de colecciones y roles
- Colecciones `Administradores` → `emprendedores` y `prendas` → `productos` en `firestore.rules` y en todos los servicios/pantallas de `lib/` (excepto archivos protegidos del chat).
- Etiquetas de UI y reportes actualizadas: *Soporte Técnico / Superadministrador* → **Administrador**, *Administrador (dueño)* → **Emprendedor**, *Prendas* → **Productos**.

---

## 3. Diagramas de Arquitectura (Mermaid)

### 1. Modelo Entidad-Relación de Cloud Firestore (`erDiagram`)

```mermaid
erDiagram
    usuarios ||--o{ emprendedores : "posee (uid)"
    usuarios ||--o{ mis_tiendas : "subcoleccion"
    emprendedores ||--o{ productos : "adminId"
    emprendedores ||--o{ clientes : "adminId"
    emprendedores ||--o{ secretarios : "adminId"
    emprendedores ||--o{ compras : "adminId"
    emprendedores ||--o{ pagos : "adminId"
    emprendedores ||--o{ comprobantes_pago : "adminId"
    emprendedores ||--o{ reportes_semanales : "subcoleccion"
    clientes ||--o{ compras : "clienteId + adminId"
    clientes ||--o{ pagos : "clienteId + adminId"
    clientes ||--o{ comprobantes_pago : "clienteId + adminId"
    soporte_tecnico ||--o{ validaciones_emprendimientos : "audita"
    validaciones_emprendimientos ||--o{ emprendedores : "adminId"

    emprendedores {
        string id PK
        string uid
        string nombreEmprendimiento
        string estado_validacion
        bool activo
        string motivo_bloqueo
        string motivo_cancelacion
    }
    productos {
        string id PK
        string adminId FK
        string nombre
        double precio
        bool activa
    }
    clientes {
        string id PK
        string uid
        string adminId FK
        double saldoPendiente
        bool activo
    }
```

### 2. Flujo de aislamiento de saldos multi-tienda para un mismo Cliente (`sequenceDiagram`)

```mermaid
sequenceDiagram
    actor U as Usuario Cliente (firebaseUid)
    participant Hub as ClientWelcomeHubScreen
    participant CS as ClientService
    participant FS as Cloud Firestore

    U->>Hub: Selecciona Tienda B (adminId_B)
    Hub->>FS: _SaldoTiendaBadge lee clientes(uid) + compras/pagos(adminId_B)
    Hub->>CS: vincularUsuarioActualATienda(adminId_B)
    CS->>FS: Busca ficha en clientes donde uid == U AND adminId == adminId_B
    alt No existe ficha para Tienda B
        CS->>FS: Crea nueva ficha cliNNN (adminId: adminId_B, saldo: 0.0)
    end
    CS->>FS: Actualiza usuarios/{U}.adminId = adminId_B, clienteDocId = cliNNN
    FS-->>CS: clienteActual() reacciona via asyncExpand(usuarios/{U})
    CS-->>Hub: Emite ficha exclusiva de Tienda B
    Note over Hub,FS: ClientHomeScreen, ClientBalanceScreen y ClientPurchasesScreen<br/>consultan compras(cliNNN, adminId_B) y pagos(cliNNN, adminId_B)
```

### 3. Ciclo de vida y estados del Emprendimiento (`stateDiagram-v2`)

```mermaid
stateDiagram-v2
    [*] --> pendiente : Emprendedor envia solicitud
    pendiente --> cancelado : Emprendedor pulsa "Cancelar espera"
    cancelado --> pendiente : Envia nueva solicitud
    pendiente --> requiere_actualizacion : Administrador solicita correccion
    requiere_actualizacion --> cancelado : Emprendedor pulsa "Cancelar espera"
    requiere_actualizacion --> pendiente : Emprendedor reenvia datos
    pendiente --> rechazado : Administrador rechaza con motivo
    rechazado --> pendiente : Envia nueva solicitud
    pendiente --> aprobado : Administrador aprueba (checklist)
    aprobado --> bloqueado : Administrador pulsa "Bloquear cuenta"
    bloqueado --> aprobado : Administrador pulsa "Desbloquear cuenta"
```

---

## 4. Listado completo de archivos modificados o creados

- **Reglas de seguridad:** `firestore.rules`
- **Nuevo widget de guardia:** `lib/widgets/emprendimiento_bloqueado_view.dart`
- **Servicios:** `lib/services/support_service.dart`, `lib/services/client_service.dart`, `lib/data/prenda_service.dart`, `lib/services/comprobante_service.dart`, `lib/services/gemini_service.dart`, `lib/services/google_auth_service.dart`, `lib/services/invitation_code_service.dart`, `lib/services/perfil_foto_service.dart`, `lib/services/push_notification_service.dart`, `lib/services/weekly_report_service.dart`, `lib/services/reports/report_data_service.dart`, `lib/services/reports/report_permission_service.dart`, `lib/services/reports/excel_report_service.dart`, `lib/services/reports/pdf_report_service.dart`
- **Pantallas Administrador (`soporte_tecnico`):** `lib/screens/support/support_dashboard_screen.dart`, `lib/screens/support/support_request_detail_screen.dart`, `lib/screens/support/support_tracking_detail_screen.dart`
- **Pantallas Auth / Splash:** `lib/screens/auth/login_screen.dart`, `lib/screens/auth/register_admin_screen.dart`, `lib/screens/splash/splash_screen.dart`
- **Pantallas Emprendedor / Secretario:** `lib/screens/admin/admin_home_screen.dart`, `lib/screens/admin/admin_more_screen.dart`, `lib/screens/admin/admin_profile_screen.dart`, `lib/screens/secretary/secretary_shell.dart`, `lib/screens/secretary/clients_screen.dart`, `lib/screens/secretary/more_screen.dart`, `lib/screens/secretary/quick_sales_screen.dart`
- **Pantallas Cliente:** `lib/screens/client/client_welcome_hub_screen.dart`, `lib/screens/client/entrepreneur_status_screen.dart`, `lib/screens/client/create_entrepreneur_request_screen.dart`, `lib/screens/client/enter_code_screen.dart`, `lib/screens/client/solicitud_empleo_screen.dart`, `lib/screens/client/client_home_screen.dart`, `lib/screens/client/client_balance_screen.dart`, `lib/screens/client/client_purchases_screen.dart`
