# Glosario Maestro Canónico y Diccionario Integral de Arquitectura — BiPenc
**Fuente Única y Absoluta de la Verdad (Single Source of Truth)**  
**Fecha de Actualización:** 2026-09-01  
**Cobertura:** 100% del Código Dart (`lib/`), Base de Datos SQLite, Supabase Remoto, Storage, RPCs y Servicios.

---

## 📋 Tabla de Contenidos
1. [Reglas de Oro de Unificación y Nomenclatura](#1-reglas-de-oro-de-unificación-y-nomenclatura)
2. [Diccionario Universal de Mapeo (Inglés ↔ Español Canónico)](#2-diccionario-universal-de-mapeo-inglés--español-canónico)
3. [Catálogo Exhaustivo de Modelos y Clases de Datos (`lib/datos/modelos/`)](#3-catálogo-exhaustivo-de-modelos-y-clases-de-datos)
4. [Catálogo Exhaustivo de Tablas SQLite (Local)](#4-catálogo-exhaustivo-de-tablas-sqlite-local)
5. [Catálogo Exhaustivo de Tablas Supabase (Remoto)](#5-catálogo-exhaustivo-de-tablas-supabase-remoto)
6. [Catálogo Exhaustivo de Repositorios Locales (`lib/servicios/db_local/`)](#6-catálogo-exhaustivo-de-repositorios-locales)
7. [Catálogo Exhaustivo de Servicios de Backend y Supabase (`lib/servicios/supabase/`)](#7-catálogo-exhaustivo-de-servicios-de-backend-y-supabase)
8. [Catálogo Exhaustivo de Servicios de Hardware, Cripto y Utilidades (`lib/servicios/`)](#8-catálogo-exhaustivo-de-servicios-de-hardware-cripto-y-utilidades)
9. [Catálogo Exhaustivo de Providers y Gestores de Estado](#9-catálogo-exhaustivo-de-providers-y-gestores-de-estado)
10. [Catálogo Exhaustivo de Pantallas y Rutas UI (`lib/modulos/`)](#10-catálogo-exhaustivo-de-pantallas-y-rutas-ui)
11. [Catálogo de Componentes Visuales y Modales Reutilizables (`lib/ui/`)](#11-catálogo-de-componentes-visuales-y-modales-reutilizables)
12. [Matriz de Reutilización de Funciones ("Prohibido Reinventar")](#12-matriz-de-reutilización-de-funciones)

---

## 1. Reglas de Oro de Unificación y Nomenclatura

1. **Lenguaje Canónico Único:**
   - **En Dart:** Clases en `UpperCamelCase` (ej. `Producto`, `ItemCarrito`), atributos y funciones en `lowerCamelCase` (ej. `precioUnitario`, `descontarStockConFraccionamiento`).
   - **En Base de Datos:** Tablas y columnas en `snake_case` (ej. `ventas_pendientes`, `documento_cliente`).
   - **Unificación Idiomática:** El dominio del negocio se escribe exclusivamente en **Español**. Se erradica el Spanglish en nuevos desarrollos.
2. **Principio de Reutilización Absoluta:**
   - Nadie (ni humano ni IA) puede crear un método `buscarProductoPorSku()` o `guardarVenta()` alternativo si ya existe el método canónico en este glosario.
   - Toda interacción con SQLite se hace a través de los métodos de `ServicioDbLocal` / `Repositorio*Local`.
   - Toda interacción con Supabase se hace a través de `ServicioSupabase` / `ServicioBackend`.

---

## 2. Diccionario Universal de Mapeo (Inglés ↔ Español Canónico)

Este diccionario resuelve las inconsistencias actuales entre código viejo (Spanglish) y la arquitectura limpia unificada:

| Término en Inglés / Legacy | Nombre Canónico Unificado (Dart) | Columna / Tabla SQLite | Columna / Tabla Supabase |
|---|---|---|---|
| `skuCode` / `sku` / `barcode` | `codigoSku` / `codigoBarras` | `sku` / `codigo_barras` | `sku` / `codigo_barras` |
| `name` / `nombre` | `nombre` | `nombre` | `nombre` |
| `brand` / `brands` | `marca` / `marcas` | `marca` | `marca` (o `brands`) |
| `category` / `categories` | `categoria` / `categorias` | `categoria` | `categoria` (o `categories`) |
| `price` / `price_propuesto` | `precioPropuesto` / `precioUnitario` | `precio` / `precio_unitario` | `price` / `precio_unitario` |
| `product_presentations` | `presentaciones` | `presentaciones` | `product_presentations` |
| `conversion_factor` | `factorConversion` | `factor_conversion` | `conversion_factor` |
| `order_lists` / `orderListId` | `pedidos` / `idPedido` | `pedidos_cache` / `order_list_id` | `order_lists` / `id` |
| `stocks` / `stock_cache` | `stockDepositos` / `existencias` | `stock_depositos` | `stocks` |
| `carts_live` | `carritosEnVivo` | *No aplica (memoria)* | `carts_live` |
| `synced` / `is_synced` | `estaSincronizado` | `sincronizado` (0 ó 1) | *No aplica (es la nube)* |
| `despachado` / `dispatched` | `despachado` | `despachado` (0 ó 1) | `despachado` (boolean) |
| `anulado` / `voided` | `anulado` | `anulado` (0 ó 1) | `anulado` (boolean) |
| `document_cache` | `cacheDocumentos` | `document_cache` | `document_cache` |
| `audit_log` / `audit_logs` | `registroAuditoria` | `audit_logs` | `audit_log` |
| `empresa_config` / `store_config` | `configuracionEmpresa` / `configuracionNegocio` | `empresa_config` | `empresa_config` / `store_config` |

---

## 3. Catálogo Exhaustivo de Modelos y Clases de Datos

Ubicación: `lib/datos/modelos/` y `lib/datos/logica/`

### 3.1. `Producto` (`lib/datos/modelos/producto.dart`)
* **Propósito:** Entidad central del catálogo de productos.
* **Atributos:**
  * `String id`: Identificador único (UUID o SKU).
  * `String skuCode`: Código SKU canónico o código primario.
  * `String nombre`: Nombre comercial del artículo.
  * `String marca`: Fabricante / Marca.
  * `String categoria`: Clasificación (ej: "Lápices", "Cuadernos").
  * `double precioPropuesto`: Precio de venta sugerido.
  * `String? imagenPath`: Ruta local del archivo o URL de Storage.
  * `List<Presentacion> presentaciones`: Lista de empaques vinculados.
  * `String stockStatus`: Estado (`DISPONIBLE`, `BAJO_STOCK`, `AGOTADO`).
  * `bool isFraccionable`: Si permite auto-apertura de paquetes.
  * `int localVersion`: Versión incremental para resolución de conflictos.
  * `int? totalStock`: Unidades físicas totales calculadas.
* **Métodos:**
  * `Map<String, dynamic> toMap()`: Serialización para SQLite.
  * `factory Producto.fromMap(Map<String, dynamic> map)`: Deserialización desde SQLite.
  * `factory Producto.fromSupabase(Map<String, dynamic> map)`: Mapeo desde respuesta PostgREST.

### 3.2. `Presentacion` (`lib/datos/modelos/presentacion.dart`)
* **Propósito:** Variante de venta y factor de conversión de un producto.
* **Atributos:**
  * `String id`: ID único de presentación (`unid`, `caja-12`, UUID).
  * `String skuCode`: Código específico de la presentación.
  * `String name`: Nombre visual (ej: "Unidad", "Caja x 12").
  * `dynamic conversionFactor`: Número de unidades base por paquete.
  * `List<PuntoPrecio> prices`: Lista de tarifas (`NORMAL`, `MAYORISTA`, etc.).
  * `String? parentPresentationId`: ID de la caja padre si es sub-paquete.
  * `bool isActive`: Estado de vigencia.
  * `String? barcode`: Código de barras impreso en este empaque.
* **Métodos:**
  * `double getPriceByType(String type)`: Retorna el precio según la lista.

### 3.3. `PuntoPrecio` (`lib/datos/modelos/presentacion.dart`)
* **Propósito:** Tarifa de precio por tipo de cliente.
* **Atributos:**
  * `String type`: Tipo (`NORMAL`, `MAYORISTA`, `DISTRIBUIDOR`, `ESPECIAL`).
  * `double amount`: Monto del precio en Soles (S/.).

### 3.4. `ItemCarrito` (`lib/datos/modelos/producto.dart`)
* **Propósito:** Registro de un producto agregado al carrito de compras.
* **Atributos:**
  * `Producto producto`: Instancia del producto seleccionado.
  * `Presentacion presentacion`: Empaque seleccionado.
  * `int cantidad`: Número de empaques/unidades pedidas.
  * `double? manualPriceOverride`: Precio modificado manualmente en caja.
  * `bool manualPriceLocked`: Indica si se bloqueó para evitar recálculos.
* **Getters:**
  * `double get precioActual`: Precio unitario efectivo a cobrar.
  * `double get subtotal`: `cantidad * precioActual`.
  * `int get unidadesTotales`: `cantidad * presentacion.conversionFactor`.

### 3.5. `Venta` (`lib/datos/modelos/venta.dart`)
* **Propósito:** Encabezado y detalle de una transacción finalizada.
* **Atributos:**
  * `String id`: Identificador de la venta.
  * `DateTime fecha`: Fecha y hora de emisión.
  * `TipoComprobante tipoComprobante`: `boleta`, `factura`, `notaVenta`.
  * `String documentoCliente`: DNI o RUC.
  * `String? nombreCliente`: Razón social o nombre.
  * `String? correlativo`: Código de serie y número (`B001-000123`).
  * `String serie`: Serie del emisor (`B001`, `F001`).
  * `double operacionGravada`: Base imponible (Subtotal sin IGV).
  * `double igv`: Monto de impuesto calculado (18%).
  * `double total`: Monto total liquidado.
  * `MetodoPago metodoPago`: `efectivo`, `yapePlin`, `tarjeta`.
  * `double montoRecibido`: Importe con el que pagó el cliente.
  * `double vuelto`: Saldo devuelto al cliente.
  * `List<ItemCarrito> items`: Lista de productos vendidos.
  * `int? dbId`: ID numérico autoincremental en SQLite.
  * `bool despachado`: Si la mercadería fue entregada.
  * `bool synced`: Si ya fue confirmada en Supabase.
  * `String? hashCpb`: Firma electrónica / hash de comprobante.
  * `String? orderListId`: ID del pedido origen si aplica.

### 3.6. `Pedido` (`lib/datos/modelos/pedido.dart`)
* **Propósito:** Encargo comercial o lista escolar de útiles.
* **Atributos:**
  * `String id`: UUID del pedido.
  * `String? vendedorId`: Alias del vendedor.
  * `String? responsable`: Encargado de armar el pedido.
  * `String? fotoUrl`: URL en bucket Storage `pedidos`.
  * `String estado`: `PENDIENTE`, `EN_PROCESO`, `COMPLETADO`, `CANCELADO`.
  * `List<ItemPedido> items`: Detalle de artículos anotados.
  * `double? totalEstimado`: Total aproximado presupuestado.
  * `double? adelanto`: Dinero entregado a cuenta.
  * `String? observaciones`: Indicaciones especiales.
  * `DateTime createdAt`: Fecha de registro.
  * `DateTime updatedAt`: Fecha de última modificación.

### 3.7. `ItemPedido` (`lib/datos/modelos/pedido.dart`)
* **Atributos:** `String descripcion`, `int cantidad`, `bool completado`, `double? precioUnitario`, `String? productoSku`.

### 3.8. `Perfil` (`lib/datos/modelos/perfil.dart`)
* **Propósito:** Perfil de usuario y cajero del sistema.
* **Atributos:** `String id`, `String nombre`, `String apellido`, `String alias`, `String rol`, `String? pinAcceso`, `String estado`, `String? avatarUrl`, `String? deviceId`.

### 3.9. `Cliente` (`lib/datos/modelos/cliente.dart`)
* **Propósito:** Datos de cliente validados.
* **Atributos:** `String documento`, `String nombre`, `String? direccion`.

### 3.10. `ConfiguracionEmpresa` (`lib/datos/modelos/configuracion_empresa.dart`)
* **Atributos:** `int id`, `String ruc`, `String razonSocial`, `String? direccion`, `String? telefono`, `String? email`, `String? logoUrl`, `String? pieTicket`.

### 3.11. `ConfiguracionNegocio` (`lib/datos/modelos/configuracion_negocio.dart`)
* **Atributos:** `double igvPorcentaje`, `bool stockHabilitado`, `bool modoPrueba`, `bool liveCartsEnabled`.

---

## 4. Catálogo Exhaustivo de Tablas SQLite (Local)

Definidas en `lib/servicios/db_local/migraciones_db_local.dart`.

1. **`productos_cache`**:
   - Columnas: `id TEXT PRIMARY KEY`, `sku TEXT UNIQUE`, `nombre TEXT`, `marca TEXT`, `categoria TEXT`, `precio_propuesto REAL`, `imagen_path TEXT`, `estado TEXT`, `is_fraccionable INTEGER`, `local_version INTEGER`, `stock_status TEXT`, `total_stock INTEGER`, `updated_at INTEGER`.
2. **`presentaciones`**:
   - Columnas: `id TEXT PRIMARY KEY`, `producto_id TEXT`, `sku_code TEXT`, `name TEXT`, `conversion_factor REAL`, `prices_json TEXT`, `parent_presentation_id TEXT`, `is_active INTEGER`, `barcode TEXT`.
3. **`producto_codigos`**:
   - Columnas: `id INTEGER PRIMARY KEY AUTOINCREMENT`, `codigo_barras TEXT NOT NULL`, `producto_sku TEXT NOT NULL`, `descripcion_variante TEXT`, `creado_at TEXT`, `UNIQUE(codigo_barras, producto_sku)`.
4. **`stock_depositos`**:
   - Columnas: `id INTEGER PRIMARY KEY AUTOINCREMENT`, `producto_id TEXT NOT NULL`, `deposito_id TEXT NOT NULL`, `presentacion_id TEXT NOT NULL`, `cantidad REAL NOT NULL`, `updated_at INTEGER NOT NULL`.
5. **`paquetes_abiertos`**:
   - Columnas: `id INTEGER PRIMARY KEY AUTOINCREMENT`, `producto_id TEXT NOT NULL`, `deposito_id TEXT NOT NULL`, `presentacion_origen_id TEXT NOT NULL`, `presentacion_destino_id TEXT NOT NULL`, `unidades_restantes REAL NOT NULL`, `abierto_at INTEGER NOT NULL`.
6. **`ventas_pendientes`**:
   - Columnas: `id INTEGER PRIMARY KEY AUTOINCREMENT`, `total REAL`, `subtotal REAL`, `igv REAL`, `documento_cliente TEXT`, `documento_cliente_hash TEXT`, `nombre_cliente TEXT`, `alias_vendedor TEXT`, `app_version TEXT`, `correlativo TEXT UNIQUE`, `creado_at TEXT`, `metodo_pago TEXT`, `sincronizado INTEGER DEFAULT 0`, `despachado INTEGER DEFAULT 0`, `anulado INTEGER DEFAULT 0`, `estado TEXT`, `estado_sunat TEXT`, `items_json TEXT`, `order_list_id TEXT`, `caja_turno_id INTEGER`.
7. **`venta_items`**:
   - Columnas: `id INTEGER PRIMARY KEY AUTOINCREMENT`, `venta_id INTEGER NOT NULL`, `producto_id TEXT`, `producto_nombre TEXT`, `sku TEXT`, `presentacion_id TEXT`, `presentacion_nombre TEXT`, `cantidad REAL NOT NULL`, `precio_unitario REAL NOT NULL`, `subtotal REAL NOT NULL`, `creado_at TEXT`.
8. **`caja_turnos`**:
   - Columnas: `id INTEGER PRIMARY KEY AUTOINCREMENT`, `abierto_at TEXT NOT NULL`, `cerrado_at TEXT`, `monto_apertura REAL NOT NULL`, `monto_cierre_real REAL`, `monto_teorico REAL`, `diferencia REAL`, `estado TEXT NOT NULL`, `abierto_por TEXT NOT NULL`, `cerrado_por TEXT`, `observaciones TEXT`.
9. **`print_queue`**:
   - Columnas: `id INTEGER PRIMARY KEY AUTOINCREMENT`, `venta_id INTEGER`, `payload_escpos BLOB NOT NULL`, `estado TEXT NOT NULL`, `intentos INTEGER DEFAULT 0`, `ultimo_error TEXT`, `creado_at TEXT NOT NULL`, `actualizado_at TEXT NOT NULL`.
10. **`sync_queue_v2`**:
    - Columnas: `id TEXT PRIMARY KEY`, `tabla TEXT NOT NULL`, `operacion TEXT NOT NULL`, `datos TEXT NOT NULL`, `sincronizado INTEGER DEFAULT 0`, `intentos INTEGER DEFAULT 0`, `ultimo_error TEXT`, `created_at INTEGER NOT NULL`, `synced_at INTEGER`.
11. **`document_cache`**:
    - Columnas: `numero TEXT PRIMARY KEY`, `tipo TEXT NOT NULL`, `nombre TEXT NOT NULL`, `direccion TEXT`, `cached_at INTEGER NOT NULL`, `expires_at INTEGER NOT NULL`.
12. **`clientes_cache`**:
    - Columnas: `numero TEXT PRIMARY KEY`, `nombre TEXT NOT NULL`, `direccion TEXT`, `tipo TEXT NOT NULL`, `updated_at INTEGER NOT NULL`.
13. **`empresa_config`**:
    - Columnas: `id INTEGER PRIMARY KEY`, `ruc TEXT`, `razon_social TEXT`, `direccion TEXT`, `telefono TEXT`, `email TEXT`, `logo_url TEXT`, `pie_ticket TEXT`, `updated_at INTEGER`.
14. **`config_correlativos`**:
    - Columnas: `id INTEGER PRIMARY KEY AUTOINCREMENT`, `tipo_documento TEXT NOT NULL`, `serie TEXT NOT NULL`, `ultimo_correlativo INTEGER NOT NULL`, `actualizado_at TEXT NOT NULL`.
15. **`audit_logs`**:
    - Columnas: `id INTEGER PRIMARY KEY AUTOINCREMENT`, `accion TEXT NOT NULL`, `usuario TEXT NOT NULL`, `detalle TEXT`, `created_at INTEGER NOT NULL`.
16. **`monitoreo_api`**:
    - Columnas: `id INTEGER PRIMARY KEY AUTOINCREMENT`, `metodo TEXT NOT NULL`, `latencia REAL NOT NULL`, `exito INTEGER NOT NULL`, `created_at INTEGER NOT NULL`.

---

## 5. Catálogo Exhaustivo de Tablas Supabase (Remoto)

Esquema PostgreSQL en `supabase_migrations/`.

1. **`public.productos`**: `id uuid`, `sku text UNIQUE`, `nombre text`, `marca text`, `categoria text`, `precio_propuesto numeric`, `imagen_url text`, `estado text`, `created_at timestamptz`, `updated_at timestamptz`.
2. **`public.product_presentations`**: `id uuid`, `product_id uuid`, `sku_code text UNIQUE`, `name text`, `price_1 numeric`, `price_2 numeric`, `price_3 numeric`, `conversion_factor numeric`, `parent_presentation_id uuid`, `is_active boolean`.
3. **`public.producto_codigos`**: `id bigint`, `codigo_barras text`, `producto_sku text`, `descripcion_variante text`, `created_at timestamptz`.
4. **`public.stocks`**: `id uuid`, `producto_id uuid`, `deposito_id uuid`, `cantidad numeric`, `presentation_id uuid`, `created_at timestamptz`.
5. **`public.depositos`**: `id uuid`, `nombre text`, `direccion text`, `is_active boolean`.
6. **`public.ventas`**: `id uuid PRIMARY KEY`, `correlativo text UNIQUE`, `serie text`, `tipo_comprobante_cod text`, `fecha timestamptz`, `total numeric`, `subtotal numeric`, `operacion_gravada numeric`, `igv numeric`, `nombre_cliente text`, `dni_cliente text`, `documento_cliente text`, `alias_vendedor text`, `metodo_pago text`, `despachado boolean`, `anulado boolean`, `anulado_motivo text`, `anulado_por text`, `order_list_id uuid`, `items jsonb`.
7. **`public.venta_items`**: `id uuid PRIMARY KEY`, `venta_id uuid REFERENCES public.ventas(id)`, `producto_id text`, `presentacion_id text`, `cantidad numeric`, `precio_unitario numeric`, `subtotal numeric`, `precio_override numeric`, `created_at timestamptz`.
8. **`public.perfiles`**: `id uuid PRIMARY KEY REFERENCES auth.users(id)`, `nombre text`, `apellido text`, `alias text UNIQUE`, `rol public.rol_usuario`, `pin_acceso text`, `estado text`, `avatar_url text`, `device_id text`.
9. **`public.order_lists`**: `id uuid PRIMARY KEY`, `vendedor_id text`, `responsable text`, `foto_url text`, `estado text`, `items jsonb`, `total_estimado numeric`, `adelanto numeric`, `observaciones text`, `created_at timestamptz`, `updated_at timestamptz`.
10. **`public.correlativos`**: `scope text PRIMARY KEY`, `last bigint NOT NULL`, `updated_at timestamptz`.
11. **`public.store_config`**: `id integer PRIMARY KEY`, `stock_habilitado boolean`, `live_carts_enabled boolean`, `modo_prueba boolean`, `iva_rate numeric`, `updated_at timestamptz`.
12. **`public.empresa_config`**: `id integer PRIMARY KEY`, `ruc text`, `razon_social text`, `direccion text`, `telefono text`, `email text`, `logo_url text`, `pie_ticket text`, `updated_at timestamptz`.
13. **`public.document_cache`**: `numero text PRIMARY KEY`, `tipo text`, `nombre text`, `direccion text`, `cached_at bigint`, `expires_at bigint`.
14. **`public.carts_live`**: `seller_alias text PRIMARY KEY`, `payload jsonb`, `updated_at timestamptz`.
15. **`public.audit_log`**: `id bigserial PRIMARY KEY`, `schema_name text`, `table_name text`, `operation text`, `record jsonb`, `changed_by text`, `changed_at timestamptz`.
16. **`public.app_versions`**: `id bigserial PRIMARY KEY`, `version_code text`, `url_apk text`, `sha256_apk text`, `es_obligatoria boolean`, `notas_cambio text`, `created_at timestamptz`.

---

## 6. Catálogo Exhaustivo de Repositorios Locales

Ubicación: `lib/servicios/db_local/`

### 6.1. `RepositorioVentasLocal`
* `Future<({int ventaId, String correlativo})> guardarVentaPendienteAtomica(...)`: Inserta cabecera y detalle de venta atómicamente con cálculo de correlativo transaccional.
* `Future<List<Map<String, dynamic>>> obtenerVentasPendientes()`: Consulta y bloquea en estado `SINCRONIZANDO` las ventas que no se han subido.
* `Future<void> marcarVentaSincronizada(int id)`: Pasa la venta a estado `OK` y `sincronizado = 1`.
* `Future<void> registrarErrorSincronizacion(int id, String error)`: Marca la venta en `ERROR` registrando el mensaje.
* `Future<List<Map<String, dynamic>>> getUltimasVentas({int limit, bool includeAnuladas})`: Historial de ventas para la pantalla de boletas.
* `Future<bool> anularVentaLocal({required String correlativo, required String motivo, required String aliasUsuario})`: Anula la venta y encola acción en `sync_queue_v2`.

### 6.2. `RepositorioProductosLocal`
* `Future<List<Producto>> buscarLocal(String query)`: Búsqueda flexible por nombre, SKU o marca en SQLite.
* `Future<List<Producto>> buscarPorCodigoBarras(String codigo)`: Búsqueda en la tabla puente `producto_codigos`.
* `Future<void> upsertProductos(List<Producto> productos)`: Inserta o actualiza lote de productos y presentaciones.
* `Future<void> descontarStockConFraccionamiento({required String productoId, required String presentacionId, required double cantidadVendida, required String depositoId})`: Descuenta unidades físicas y realiza auto-apertura de paquetes mayores si no hay unidades sueltas.

### 6.3. `RepositorioCajaLocal`
* `Future<Map<String, dynamic>?> obtenerTurnoCajaAbierto()`: Retorna el turno actual con estado `ABIERTO`.
* `Future<int> abrirTurnoCaja({required double montoApertura, required String aliasUsuario})`: Registra nueva apertura.
* `Future<Map<String, dynamic>> obtenerResumenTurnoActual()`: Calcula ventas en efectivo, Yape/Plin, tarjeta y total general del turno.
* `Future<bool> cerrarTurnoCaja({required int turnoId, required double montoCierreReal, required String aliasUsuario, String? observaciones})`: Cierra el turno, calcula descuadre y genera log de auditoría.

### 6.4. `RepositorioDocumentosLocal`
* `Future<Map<String, dynamic>?> getCachedDocument(String numero)`: Recupera documento cifrado validando blind index HMAC.
* `Future<void> saveDocumentCache(...)`: Guarda DNI/RUC con fecha de expiración.
* `Future<void> upsertClienteCache(...)`: Guarda en la agenda rápida de clientes.

### 6.5. `RepositorioConfigLocal`
* `Future<Map<String, dynamic>?> getEmpresaConfig()`: Lee configuración fiscal de la empresa.
* `Future<void> guardarEmpresaConfig(Map<String, dynamic> values)`: Guarda datos de la empresa.
* `Future<List<Map<String, dynamic>>> getAllCorrelativos()`: Lista contadores de serie locales.

### 6.6. `RepositorioSyncLocal`
* `Future<void> insertarEnSyncQueueV2({required String id, required String tabla, required String operacion, required String datosJson})`: Encola una operación offline.
* `Future<List<Map<String, dynamic>>> obtenerSyncQueueV2Pendiente()`: Lista operaciones pendientes de sincronización.
* `Future<void> marcarSyncQueueV2Sincronizado(String id)`: Marca operación como despachada.
* `Future<void> registrarIntentoSyncQueueV2(String id, String error)`: Incrementa reintentos y actualiza error.

---

## 7. Catálogo Exhaustivo de Servicios de Backend y Supabase

Ubicación: `lib/servicios/supabase/` y `lib/servicios/servicio_supabase.dart`

1. **`ServicioSupabase` / `ServicioBackend`:**
   * `Future<(bool, String?)> insertarVentaWaterfall(Venta venta)`: Envía venta a Supabase llamando a la RPC `insert_venta_with_items`.
   * `Future<List<Producto>> buscarProductos(String query)`: Consulta catálogo remoto por coincidencia de texto.
   * `Future<List<Producto>> buscarPorCodigoRemoto(String codigo)`: Consulta códigos vinculados en `producto_codigos`.
   * `Future<bool> anularVentaEnNube(...)`: Invoca actualización de estado `anulado = true` en Supabase.
   * `Future<String?> subirFotoProducto(String sku, File file)`: Sube imagen a Storage `productos`.
   * `Future<String?> subirAvatar(String userId, File file)`: Sube imagen a Storage `avatars`.
2. **`ServicioPedidos` (`lib/servicios/servicio_pedidos.dart`):**
   * `Future<List<Pedido>> getPedidos({String? estado, int limit})`: Consulta bandeja de encargos.
   * `Future<Pedido?> getPedidoById(String id)`: Obtiene detalle de un pedido.
   * `Future<String?> crearPedido(Pedido pedido, {File? imagenFile})`: Inserta pedido y sube foto a Storage `pedidos`.
   * `Future<bool> actualizarEstadoPedido(String id, String nuevoEstado)`: Cambia estado de preparación.
   * `Future<bool> asociarVentaAPedido(String pedidoId, String correlativoVenta)`: Vincula la boleta al pedido.
3. **`ServicioUsuarios` (`lib/servicios/supabase/servicio_usuarios.dart`):**
   * `Future<List<Perfil>> listarUsuarios()`: Lista los usuarios registrados en `perfiles`.
   * `Future<bool> invitarUsuario({required String email, required String nombre, required String apellido, required String alias, required String rol})`: Ejecuta Edge Function `admin_invitar_usuario`.

---

## 8. Catálogo Exhaustivo de Servicios de Hardware, Cripto y Utilidades

Ubicación: `lib/servicios/`

1. **`ServicioCifrado` (`servicio_cifrado.dart`):**
   * `init()`: Carga/Genera llave AES-256 de 32 bytes y llave HMAC en `FlutterSecureStorage`.
   * `String encriptar(String plaintext)`: Retorna `iv_base64.ciphertext_base64`.
   * `String desencriptar(String encrypted)`: Descifra texto validando IV.
   * `String blindIndex(String value)`: Genera hash HMAC-SHA256 para indexación ciega de DNI/RUC.
2. **`ServicioSeguridad` (`servicio_seguridad.dart`):**
   * `validarAccesoAdministrador(String password)`: Comprueba hash BCrypt de la contraseña admin.
   * `cambiarClaveAdministrador(String nuevaClave)`: Genera nuevo hash BCrypt (12 rounds).
   * `bool validarPin(String pinSuministrado, String? pinCorrecto)`: Compara PIN de 4 dígitos.
3. **`GestorSesion` (`gestor_sesion.dart`):**
   * `registrarActividad()`: Resetea timer de inactividad (15 min).
   * `desbloquear()`: Solicita huella digital con `LocalAuthentication`.
   * `desbloquearConPin(String pin)`: Desbloquea con clave admin en caso de fallo de huella.
4. **`ServicioBusquedaDocumento` (`servicio_busqueda_documento.dart`):**
   * `Future<ResultadoBusquedaDocumento> lookup(String numero)`: Orquestador de búsqueda en 4 niveles (RAM, SQLite, Supabase, API `apis.net.pe`).
5. **`ServicioImpresion` (`servicio_impresion.dart`):**
   * `imprimirTicketVenta(Venta venta)`: Genera buffer ESC-POS para impresoras térmicas de 58mm/80mm y envía por Bluetooth (`PrintBluetoothThermal`).
   * `normalizeForEscPos(String text)`: Limpia tildes, ñ, comillas raras y caracteres especiales que corrompen impresoras térmicas.
6. **`ColaImpresion` (`cola_impresion.dart`):**
   * `encolarTicket(Venta venta)`: Persiste ticket binario en `print_queue` si la impresora está apagada.
   * `procesarCola()`: Despacha tickets pendientes tan pronto la impresora vuelve a estar disponible.
7. **`ServicioProcesamientoImagen` (`servicio_procesamiento_imagen.dart`):**
   * `procesarFotoProducto(String imagePath)`: Pipeline de eliminación de reflejos (glare removal), contraste y nitidez.
8. **`ServicioMlkit` (`servicio_mlkit.dart`):**
   * `segmentarFondoLocal(String imagePath)`: Elimina el fondo de una foto dejando transparente el contorno del producto.
9. **`ServicioPdf` (`servicio_pdf.dart`):**
   * `generarPdfBoleta(Venta venta, ConfiguracionEmpresa empresa)`: Genera documento PDF estándar para compartir o imprimir en hoja A4/A5.
10. **`ServicioActualizacion` (`servicio_actualizacion.dart`):**
    * `checkForUpdate()`: Compara versión de `PackageInfo` contra `app_versions` en Supabase.
    * `validateUpdate(data)`: Valida URL HTTPS y hash SHA256 del APK.
11. **`RegistroApp` (`lib/utilidades/registro_app.dart`):**
    * `debug(msg, {tag})`, `info(msg, {tag})`, `warning(msg, {tag})`, `error(msg, {tag, error, stackTrace})`, `critical(msg, {tag, error, stackTrace})`: Logger centralizado de la aplicación.

---

## 9. Catálogo Exhaustivo de Providers y Gestores de Estado

### 9.1. `ProveedorCaja` (`lib/modulos/caja/proveedor_caja.dart`)
* **Estado:**
  * `items`: Lista de ítems en la pestaña actual de venta.
  * `totalCobrar`, `operacionGravada`, `igv`: Totales fiscales.
  * `metodoPago`: `MetodoPago.efectivo`, `MetodoPago.yapePlin`, `MetodoPago.tarjeta`.
  * `montoRecibido`, `vuelto`: Control de pagos en efectivo.
  * `canCheckout`: Habilitador de botón de cobro.
  * `carritoActivoIndex`: Índice de cliente en espera (0 a 4).
* **Acciones:**
  * `agregarProducto(Producto, {cantidad, presentacion})`: Añade al carrito.
  * `agregarProductoGenerico({nombre, precio})`: Crea ítem libre.
  * `actualizarCantidad(index, delta)`: Modifica cantidades.
  * `setPrecioManual(index, precio)`: Override de precio en mostrador.
  * `procesarVenta(...)`: Guarda local atómico e inicia cascada a la nube.
  * `vaciarCarrito()`: Limpia la cuenta actual.

---

## 10. Catálogo Exhaustivo de Pantallas y Rutas UI

| Ruta GoRouter | Clase Widget | Archivo | Rol Mínimo |
|---|---|---|---|
| `/splash` | `PantallaArranque` | `modulos/arranque/pantalla_arranque.dart` | Público |
| `/login` | `PantallaLogin` | `modulos/autenticacion/pantalla_login.dart` | Público |
| `/` | `PantallaInicio` | `modulos/inicio/pantalla_inicio.dart` | Vendedor |
| `/pos` | `PantallaCaja` | `modulos/caja/pantalla_caja.dart` | Vendedor |
| `/inventario` | `PantallaInventario` | `modulos/inventario/pantalla_inventario.dart` | Vendedor |
| `/inventario/nuevo` | `PantallaFormularioProducto` | `modulos/inventario/pantalla_formulario_producto.dart` | Vendedor |
| `/inventario/editar`| `PantallaFormularioProducto` | `modulos/inventario/pantalla_formulario_producto.dart` | Vendedor |
| `/pedidos` | `PantallaListaPedidos` | `modulos/pedidos/pantalla_lista_pedidos.dart` | Vendedor |
| `/cierre_caja` | `PantallaCierreCaja` | `modulos/reportes/pantalla_cierre_caja.dart` | Vendedor |
| `/boletas` | `PantallaBoletas` | `modulos/reportes/pantalla_boletas.dart` | Vendedor |
| `/settings` | `PantallaAjustes` | `modulos/ajustes/pantalla_ajustes.dart` | Vendedor |
| `/settings/printer`| `PantallaConfigImpresora` | `modulos/ajustes/pantalla_config_impresora.dart` | Vendedor |
| `/settings/profile`| `PantallaPerfil` | `modulos/ajustes/pantalla_perfil.dart` | Autenticado |
| `/settings/empresa`| `PantallaConfigEmpresa` | `modulos/ajustes/pantalla_config_empresa.dart` | Admin |
| `/settings/correlativos`| `PantallaCorrelativos` | `modulos/ajustes/pantalla_correlativos.dart` | Admin |
| `/config_dashboard`| `PantallaPanelConfiguracion`| `modulos/ajustes/pantalla_panel_configuracion.dart`| Vendedor |
| `/config/negocio` | `PantallaConfiguracionNegocio`| `modulos/configuracion/pantalla_configuracion_negocio.dart`| Vendedor |
| `/admin/dashboard` | `PantallaTableroAdmin` | `modulos/administracion/pantalla_tablero_admin.dart` | **Admin** |

---

## 11. Catálogo de Componentes Visuales y Modales Reutilizables

Ubicación: `lib/ui/` y `lib/modulos/*/componentes/`

1. **`GuardiaSesion` (`ui/guardia_sesion.dart`):** Envoltorio que detecta toques en pantalla y despliega la pantalla de bloqueo por inactividad.
2. **`LayoutPrincipal` (`ui/layout_principal.dart`):** Barra lateral de navegación adaptativa (Desktop/Tablet/Móvil).
3. **`IndicadorConectividad` (`ui/indicador_conectividad.dart`):** Chip visual que indica si el sistema está online o en modo SQLite.
4. **`IndicadorEstadoImpresora` (`ui/indicador_estado_impresora.dart`):** Icono de estado de conexión Bluetooth térmica.
5. **`PanelCobro` (`modulos/caja/componentes/panel_cobro.dart`):** Modal de cobro, teclado numérico de pago y confirmación de venta.
6. **`SeccionEscaneo` (`modulos/caja/componentes/seccion_escaneo.dart`):** Caja de texto con auto-foco y botón para escáner continuo.
7. **`HojaVincularCodigo` (`modulos/caja/componentes/hoja_vincular_codigo.dart`):** Modal que permite asociar un código de barras nuevo a un producto existente en caliente.
8. **`ModalCrearPedido` (`modulos/pedidos/componentes/modal_crear_pedido.dart`):** Formulario para registrar un encargo con foto de lista escolar.
9. **`ModalDetallePedido` (`modulos/pedidos/componentes/modal_detalle_pedido.dart`):** Visor de fotos, OCR y botón para pasar pedido directamente a la caja (`PantallaCaja`).

---

## 12. Matriz de Reutilización de Funciones

| Necesidad de la Aplicación | Función Canónica Obligatoria a Utilizar | Ubicación de la Función |
|---|---|---|
| **Buscar producto localmente** | `ServicioDbLocal.buscarLocal(query)` | `lib/servicios/servicio_db_local.dart` |
| **Buscar por código de barras** | `ServicioDbLocal.buscarPorCodigoBarras(codigo)` | `lib/servicios/servicio_db_local.dart` |
| **Descontar inventario físico** | `RepositorioProductosLocal.descontarStockConFraccionamiento(...)` | `lib/servicios/db_local/repositorio_productos_local.dart` |
| **Registrar venta en SQLite** | `ServicioDbLocal.guardarVentaPendienteAtomica(...)` | `lib/servicios/servicio_db_local.dart` |
| **Consultar DNI / RUC** | `ServicioBusquedaDocumento().lookup(numero)` | `lib/servicios/servicio_busqueda_documento.dart` |
| **Imprimir comprobante** | `ServicioImpresion.imprimirTicketVenta(venta)` | `lib/servicios/servicio_impresion.dart` |
| **Cifrar dato sensible** | `ServicioCifrado().encriptar(texto)` | `lib/servicios/servicio_cifrado.dart` |
| **Descifrar dato sensible** | `ServicioCifrado().desencriptar(cifrado)` | `lib/servicios/servicio_cifrado.dart` |
| **Validar clave de Administrador**| `ServicioSeguridad().validarAccesoAdministrador(pin)`| `lib/servicios/servicio_seguridad.dart` |
| **Obtener resumen de caja** | `RepositorioCajaLocal.obtenerResumenTurnoActual()` | `lib/servicios/db_local/repositorio_caja_local.dart` |
| **Encolar cambio offline** | `RepositorioSyncLocal.insertarEnSyncQueueV2(...)` | `lib/servicios/db_local/repositorio_sync_local.dart` |
| **Registrar log en consola** | `RegistroApp.info(...) / RegistroApp.error(...)` | `lib/utilidades/registro_app.dart` |
