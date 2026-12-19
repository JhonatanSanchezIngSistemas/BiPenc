# Auditoría Integral BiPenc — Estado Actual, Base de Datos y Pendientes

**Fecha:** 2026-12-19  
**Rama / Commit base:** `feat/asistente-ia-modal` (`b00bd18` + 17 archivos modificados sin commitear)  
**Versión en código (`pubspec.yaml`):** `2.0.0+24`  
**Versión instalada en Samsung A36 (`SM_A366E`):** `2.0.0+23` (`versionCode=2023`, `lastUpdateTime=2026-12-19 16:33:12`)

---

## 1. Resumen Ejecutivo: Qué se cumplió vs. Qué falta

| Punto auditado | Estado | Evidencia / Detalle |
| :--- | :--- | :--- |
| **Versión incremental (`+N`) en script** | **Cumplido** | `compilar_bipenc.sh` incrementa `CURRENT_BUILD + 1` en `pubspec.yaml` en cada build. |
| **Versión visible en Inicio y Perfil** | **Cumplido** | `pantalla_inicio.dart` y `pantalla_perfil.dart` muestran `version+buildNumber` vía `PackageInfo`. |
| **Instalación `2.0.0+24` en Samsung A36** | **Pendiente** | El A36 conectado por ADB (`a36xq`) sigue en **`2.0.0+23` (`versionCode=2023`)**. El APK `2.0.0+24` está compilado (`dic 19 17:02`), falta instalarlo. |
| **Instalación obligatoria (OTA / Force Update)** | **Listo en app / Pendiente publicar** | `ServicioActualizacion` lee `app_versions` (`es_critica`/`obligatoria`). En Supabase la última publicada es `1.1.9+21`. Falta subir APK y registrar fila `2.0.0+N` cuando des la orden. |
| **Nombre "Comprobantes de pago"** | **Cumplido** | Cambiado en `menu_lateral.dart`, `layout_principal.dart` y `pantalla_boletas.dart` (solo falta texto vacío `'No hay boletas para mostrar'`). |
| **Escáner de tickets (previsualizar y validar)** | **Parcial** | Escanea código y abre vista previa de texto si está en el historial cargado; **falta** panel de validación explícita (estado SUNAT/anulado/RUC/monto) y búsqueda remota directa si no está en caché. |
| **Reabrir en caja todo comprobante + anulación** | **Parcial** | Habilitado para NV, Boleta y Factura (`acciones_boleta.dart`). **Falta** preguntar si anular o solo duplicar (hoy anula antes de cobrar), y **falta** flujo SUNAT correcto para Boleta aceptada y Nota de Crédito (`07`). |
| **Atendido por primer nombre (no alias)** | **No realizado** | Sigue usando `alias` (`CELESTE`, `JHONATAN`, `CYPANAQUEC`) en `ServicioImpresion.obtenerAliasVendedor()` y `UsuariosRepository`. Además **falta** el perfil de **Ariana** en Supabase. |
| **León centrado en ticket térmico** | **Parcial / Por verificar en ticketera** | Envía `ESC a 1` (`0x1B 0x61 0x01`) con imagen de `168px` (`80mm`). Algunas ticketeras ignoran `ESC a 1` en `GS v 0` si no lleva padding a `576px`. |
| **Correlativos y reinicio en enero 2027** | **Parcial** | `config_correlativos` sincroniza `B001`, `F001`, `NV01`, `BC01`, `FC01`. La UI solo edita `03` y `01` (no `NV01`) y no hay asistente/regla automatizada de cambio de año 2027. |
| **Consulta RUC/DNI SUNAT** | **Aclarado** | **No** consulta directo a SUNAT desde el celular: usa caché (RAM/SQLite/Supabase) → Edge Function `consultar-documento` → fallback `api.apis.net.pe/v1`. |

---

## 2. Verificación en Samsung A36 y Actualización Obligatoria

- **Dispositivo conectado (`adb devices -l`):** `adb-RFCY327NSEY-h8ET1Q._adb-tls-connect._tcp` (`SM_A366E`, `a36xq`).
- **Paquete instalado (`com.jhonatan.bipenc`):**
  - `versionCode=2023`, `versionName=2.0.0`, `lastUpdateTime=2026-12-19 16:33:12`.
  - El APK `bipenc/build/app/outputs/flutter-apk/app-arm64-v8a-release.apk` (`46 MB`, generado `dic 19 17:02`) corresponde a `2.0.0+24`, pero **aún no está instalado** en el A36.
- **Cómo se obliga la instalación (OTA) cuando des la orden:**
  - `ServicioActualizacion` (`lib/servicios/servicio_actualizacion.dart`) consulta `public.app_versions` en Supabase usando `es_critica` / `obligatoria`, `version_code`, `url_apk` y `sha256`.
  - Actualmente en Supabase la última versión en `app_versions` es `1.1.9+21` (`es_critica: true`).
  - Cuando indiques que es versión estable para todos los celulares: se compila, se sube el APK a `https://bipenc.jjgsdev.me/` y se inserta la fila en `app_versions` con `es_critica = true` y su `sha256`.

---

## 3. Auditoría de Base de Datos (Supabase)

### 3.1 `perfiles` (4 usuarios activos)
| Nombre registrado | Apellido | Alias actual | Rol | Estado |
| :--- | :--- | :--- | :--- | :--- |
| `Adriano` | `Farro Sampen` | `ADRIANO` | `ADMIN` | `ACTIVO` |
| `CELESTE DEL MILAGRO` | `YPANAQUE COBEÑAS` | `CELESTE` | `ADMIN` | `ACTIVO` |
| `Jhonatan Jesus` | `Gamarra Sanchez` | `JHONATAN` | `ADMIN` | `ACTIVO` |
| `RODRIGO SEBASTIAN` | `IPANAQUE YARLEQUE` | `RODRIGO` | `VENTAS` | `ACTIVO` |

- **Observaciones:**
  1. **Ariana** no figura en `perfiles` todavía.
  2. Para que en tickets/previews salga `Celeste`, `Jhonatan`, `Rodrigo`, `Adriano`, `Ariana`, debe extraerse el **primer nombre** de `perfiles.nombre` en formato título (no `alias` ni fallback de correo como `CYPANAQUEC`).

### 3.2 `config_correlativos`
| Tipo (`tipo_documento`) | Serie | `ultimo_numero` | Última actualización |
| :--- | :--- | :--- | :--- |
| `03` (Boleta) | `B001` | `1` | `2026-12-19 15:56 UTC` |
| `01` (Factura) | `F001` | `12` | `2026-12-17 21:36 UTC` |
| `NV` (Nota de Venta) | `NV01` | `22` | `2026-12-19 17:20 UTC` |
| `07` (NC Boleta) | `BC01` | `0` | `2026-12-17 19:22 UTC` |
| `07` (NC Factura) | `FC01` | `0` | `2026-12-17 19:22 UTC` |

### 3.3 `ventas` (24 registros totales)
- **Facturas (`01`):** `F001-00001` (`anulado=true`, `estado_sunat=ANULADO`), `F001-00006`, `00007`, `00009`, `00010`, `00011`, `00012` (`estado_sunat=aceptado`, `anulado=false`). *(Números `00002..00005` y `00008` no existen en `ventas`, pero el correlativo va en `12`).*
- **Boletas (`03`):** `B001-00001` (`estado_sunat=aceptado`, `anulado=false`, `S/ 67.50`, `CELESTE`).
- **Notas de Venta (`NV`):** `NV01-00007` a `NV01-00022` (`estado_sunat=no_aplica`, `anulado=false`).
- **Anomalía menor detectada:** `NV01-00022` tiene `alias_vendedor = 'CYPANAQUEC'` (tomado del correo al fallar o faltar lectura de perfil) en lugar de `CELESTE` / `Celeste`.

---

## 4. Detalle de Puntos Pendientes y Recomendaciones Técnicas

### 4.1 Primer nombre en "Atendido"
- Actualizar `ServicioImpresion.obtenerAliasVendedor()` y `UsuariosRepository.obtenerAliasVendedorActual()` para resolver el primer token de `perfiles.nombre` capitalizado (`Celeste`, `Jhonatan`, `Rodrigo`, `Adriano`, `Ariana`) y eliminar el `.toUpperCase()` forzado en `impresion_preview.dart`.
- Corregir históricamente `NV01-00022` (`CYPANAQUEC` → `Celeste`) si se desea uniformidad en `ventas`, y crear el usuario/perfil de **Ariana**.

### 4.2 Reabrir en Caja (Nota de Venta vs. Boleta / Factura SUNAT)
- **Nota de Venta (`NV`):** Permitir elegir en el diálogo entre *"Solo copiar a Caja"* o *"Anular anterior y reabrir"* (idealmente anular al confirmar la nueva emisión, o mantener confirmación explícita).
- **Boleta (`03`) y Factura (`01`) electrónicas aceptadas en SUNAT:**
  - En SUNAT **no** se debe anular solo localmente.
  - Si es **Factura (`01`)** aceptada del mismo día/plazo: requiere Comunicación de Baja (`RA`) o **Nota de Crédito (`07`, `FC01`)**.
  - Si es **Boleta (`03`)** aceptada: requiere Resumen Diario de Baja (`RC`) o **Nota de Crédito (`07`, `BC01`)**.
  - Mientras no se emita Nota de Crédito o Baja SUNAT oficial, el botón de reabrir en Boleta/Factura debe advertir y ofrecer copiar ítems como nueva venta o iniciar baja/NC según corresponda.

### 4.3 León centrado en ticketera térmica
- `ImpresionImagen.generarFranjasLogo` usa `168px` (80mm) con `ESC a 1` (`0x1B 0x61 0x01`). Si en tu impresora sigue saliendo a la izquierda, se debe generar el raster a `576px` de ancho con `offsetX = (576 - logoW) ~/ 2` (centrado por píxeles) para no depender del comando `ESC a 1` en modo raster.

### 4.4 Escáner y validación en "Comprobantes de pago"
- Agregar una tarjeta/modal de **Validación de Comprobante** tras escanear el QR/código que muestre:
  - Estado claro: **VÁLIDO / ACEPTADO SUNAT**, **CONTROL INTERNO (NV)**, **PENDIENTE SUNAT** o **ANULADO**.
  - Emisor, correlativo, cliente, total, fecha, vendedor y botón directo a **Vista previa / Reimprimir / PDF**.
  - Fallback de consulta directa a Supabase por `correlativo` cuando no esté en los últimos registros cargados en memoria.
- Actualizar el texto vacío en `pantalla_boletas.dart` de `'No hay boletas para mostrar'` a `'No hay comprobantes para mostrar'`.

### 4.5 Correlativos y reinicio en enero 2027
- **Boletas y Facturas SUNAT:** Al existir `B001-00001` y `F001-00001..00012` ya aceptadas en SUNAT, **no se puede** reiniciar `B001`/`F001` a `0` en 2027 (SUNAT rechaza correlativos duplicados en la misma serie). Lo correcto es cambiar a una nueva serie (`B002` / `F002` o `B271` / `F271`) que inicia en `0` (`00001`).
- **Notas de Venta (`NV`):** Sí pueden reiniciarse a `0` (o cambiar a `NV02`/`NV27`) el 1 de enero de 2027. Se recomienda agregar la tarjeta de `NV` en `pantalla_correlativos.dart` y un botón/asistente de **"Cierre de Año 2027"** (protegido por PIN Admin) para crear las series `B002`/`F002` y reiniciar `NV`.

### 4.6 Fuente de consulta RUC / DNI
- Confirmado en `lib/servicios/servicio_busqueda_documento.dart`:
  1. Caché local (RAM + SQLite) y caché compartida en Supabase (`document_cache`).
  2. Supabase Edge Function **`consultar-documento`**.
  3. Fallback directo a **`https://api.apis.net.pe/v1/ruc`** y **`/v1/dni`** (requiere `APIS_NET_PE_TOKEN`).
- No consume web scraping directo de SUNAT desde el dispositivo móvil.
