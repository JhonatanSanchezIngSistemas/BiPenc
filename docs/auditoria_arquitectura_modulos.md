# 🏛️ Auditoría Integral de Arquitectura, Módulos y Normativas — BiPenc

Este documento proporciona el desglose técnico exhaustivo de cada carpeta, archivo, clase y funcionalidad del sistema **BiPenc Diamond Edition**, evaluado bajo estándares de **Clean Architecture**, principios **SOLID** y la norma internacional de calidad de software **ISO/IEC 25010**.

---

## 📑 1. Esqueleto Detallado por Módulos y Clases

### 📦 `lib/base/` — Infraestructura Base y Tokens Globales
* **`tema.dart` (`TemaApp`)**:
  * *Responsabilidad:* Define el sistema de diseño **Obsidian Dark**, paleta de colores HSL, tipografías y estilos de tarjetas/botones Glassmorphism.
  * *SOLID:* Cumple **SRP** centralizando los tokens visuales y **OCP** permitiendo variar temas sin alterar widgets.
* **`llaves.dart`**:
  * *Responsabilidad:* Claves globales (`GlobalKey<NavigatorState>`, `scaffoldMessengerKey`) para navegación y notificaciones desacopladas del árbol de contexto.
* **`constantes/`**:
  * `categorias_producto.dart`: Enums y listas maestras de categorías del catálogo.
  * `estados_producto.dart`: Estados de ciclo de vida de inventario (Activo, Inactivo, Agotado).
  * `estados_sync.dart`: Estados de sincronización offline (Pendiente, Sincronizado, Conflicto).
  * `ids_presentacion.dart`: Identificadores estandarizados de empaques (Unidad, Caja, Blister).
  * `tipos_precio.dart`: Clasificación de precios (Público, Mayorista, Especial).

---

### 📦 `lib/datos/` — Capa de Dominio y Datos

#### `lib/datos/modelos/` (Entidades de Dominio)
* **`producto.dart` (`Producto`)**:
  * *Funcionalidad:* Modela un ítem del inventario con soporte para **fraccionamiento** (unidades contenidas por presentación), stock en tiempo real, precios mayoristas y códigos de barras.
  * *Métodos:* `deJson()`, `aJson()`, `deMapaDb()`, `aMapaDb()`, `copyWith()`.
* **`presentacion.dart` (`Presentacion`)**:
  * *Funcionalidad:* Define presentaciones de empaque secundarias (Caja x12, Paquete x50, etc.).
* **`venta.dart` (`Venta`, `DetalleVenta`)**:
  * *Funcionalidad:* Modela la transacción comercial, serie/correlativo, cliente, método de pago, desglose fiscal (Gravada, IGV, Exonerada) y lista de ítems vendidos.
* **`pedido.dart` (`Pedido`, `ItemPedido`)**:
  * *Funcionalidad:* Modela listas de pedidos físicas capturadas mediante OCR e imágenes procesadas.
* **`perfil.dart` (`PerfilUsuario`)**:
  * *Funcionalidad:* Modelo de usuario del sistema con rol (Admin, Cajero, Operario) y estado de activación.
* **`configuracion_empresa.dart` / `configuracion_negocio.dart`**:
  * *Funcionalidad:* Parámetros fiscales del emisor (RUC, Razón Social, Dirección, Ticket Header/Footer).
* **`cliente.dart` / `metodo_pago.dart`**:
  * *Funcionalidad:* Modelado de adquirentes (DNI/RUC) y formas de pago (Efectivo, Yape, Plin, Tarjeta).

#### `lib/datos/logica/` (Reglas de Negocio Puras)
* **`calculador_fiscal.dart` (`CalculadorFiscal`)**:
  * *Funcionalidad:* Algoritmo de cálculo de Base Imponible e IGV (18% Perú) con redondeo tributario a 2 decimales según directivas SUNAT.
  * *SOLID:* **SRP estricto** (cero dependencias de UI o base de datos; 100% testeable unitariamente).
* **`logica_carrito.dart`**:
  * *Funcionalidad:* Operaciones aritméticas y validación de límites de venta en memoria.

---

### 📦 `lib/servicios/` — Capa de Infraestructura, Red y Hardware

#### `lib/servicios/db_local/` (Persistencia SQLite Offline-First)
* **`migraciones_db_local.dart`**:
  * *Funcionalidad:* Control de versión de esquema local SQLite (DDL de tablas `productos`, `ventas`, `detalles_venta`, `sync_queue`, `perfiles`, etc.).
* **`repositorio_productos_local.dart`**:
  * *Funcionalidad:* CRUD y consultas FTS (búsqueda rápida) en SQLite para catálogo local.
* **`repositorio_ventas_local.dart`**:
  * *Funcionalidad:* Registro atómico de ventas offline y encolamiento en `sync_queue`.
* **`repositorio_caja_local.dart` / `repositorio_auditoria_local.dart`**:
  * *Funcionalidad:* Cierre de turnos de caja y logs de auditoría locales.

#### `lib/servicios/supabase/` (Integración Remota en la Nube)
* **`supabase_ventas.dart`**:
  * *Funcionalidad:* Envío de transacciones a Supabase mediante la función RPC atómica `insert_venta_with_items_v2()`.
* **`supabase_sincronizacion.dart`**:
  * *Funcionalidad:* Motor bidireccional que descarga cambios del catálogo y sube ventas pendientes.
* **`supabase_productos.dart` / `servicio_usuarios.dart` / `servicio_configuracion.dart`**:
  * *Funcionalidad:* Endpoints remotos para inventario, perfiles RBAC y datos de empresa.

#### Hardware y Utilidades de Servicio
* **`servicio_procesamiento_imagen.dart`**: Pipeline de filtros (Binarización, Otsu, Contraste adaptativo) para fotos de listas.
* **`servicio_mlkit.dart` / `servicio_ocr.dart`**: Reconocimiento de texto y extracción de renglones con Google ML Kit.
* **`servicio_cifrado.dart`**: Encriptación AES-256 de claves y datos sensibles en reposo.
* **`servicio_impresion.dart` / `impresion/`**: Drivers ESC/POS térmicos Bluetooth/USB para tickets de 58mm y 80mm.
* **`servicio_pdf.dart`**: Generador de comprobantes PDF y reportes de cierre de turno.

---

### 📦 `lib/modulos/` — Capa de Presentación (UI + Controladores)

1. **`caja/` (`pantalla_caja.dart`, `proveedor_caja.dart`)**:
   * *Funcionalidad:* Flujo principal de venta rápida, escaneo de código de barras, selección de presentaciones fraccionadas y cobro multimoneda/billeteras digitales.
2. **`inventario/` (`pantalla_inventario.dart`, `pantalla_formulario_producto.dart`)**:
   * *Funcionalidad:* Catálogo visual con filtros por categoría, búsqueda instantánea, edición de precios y configuración de stock por empaques.
3. **`pedidos/` (`pantalla_lista_pedidos.dart`, `modal_crear_pedido.dart`)**:
   * *Funcionalidad:* Captura de fotos de listas de papel, procesamiento de imagen, OCR y conversión a pedido en borrador.
4. **`administracion/` (`pantalla_tablero_admin.dart`, `tab_productos.dart`, `tab_usuarios.dart`, `tab_carritos.dart`)**:
   * *Funcionalidad:* Centro de mando administrativo con métricas en tiempo real, gestión de cajeros y supervisión de carritos activos.
5. **`reportes/` (`pantalla_boletas.dart`, `pantalla_cierre_caja.dart`)**:
   * *Funcionalidad:* Histórico de comprobantes emitidos, reimpresión y balance de caja por turno.
6. **`ajustes/` / `configuracion/`**:
   * *Funcionalidad:* Configuración de impresoras térmicas, datos de la empresa y perfiles.
7. **`autenticacion/` (`pantalla_login.dart`)**:
   * *Funcionalidad:* Inicio de sesión seguro con Supabase Auth y validación de roles.

---

## 🎯 2. Evaluación de Principios SOLID

| Principio | Estado | Evaluación y Buenas Prácticas Aplicadas |
| :--- | :---: | :--- |
| **S - Single Responsibility** | ✅ Cumple | Clases como `CalculadorFiscal`, `ServicioCifrado` y `RepositorioVentasLocal` tienen una única responsabilidad bien acotada. |
| **O - Open/Closed** | ✅ Cumple | La arquitectura de repositorios y de impresión permite incorporar nuevos formatos o motores sin reescribir la lógica base. |
| **L - Liskov Substitution** | ✅ Cumple | Los modelos de datos y repositorios respetan los contratos esperados por la capa de presentación. |
| **I - Interface Segregation** | ✅ Cumple | Los servicios de Supabase y SQLite están divididos en módulos específicos (`supabase_ventas`, `supabase_productos`, `repositorio_caja_local`). |
| **D - Dependency Inversion** | ✅ Cumple | Las vistas no interactúan directamente con la base de datos cruda; acceden mediante repositorios y servicios intermedios. |

---

## ⚡ 3. Optimización de Consultas a la Base de Datos (Supabase & SQLite)

1. **Supabase (Nube)**:
   * **Proyección de Columnas:** Se eliminó el uso de comodines generales (`*`) en favor de selecciones explícitas de campos.
   * **Paginación y Límites:** Las consultas a listas masivas incluyen `.limit()` y filtros indexados (`eq`, `order`).
   * **Transacciones Atómicas:** Las ventas críticas y el descuento de stock se ejecutan en el servidor mediante la RPC `insert_venta_with_items_v2` con control de concurrencia y bloqueo de fila (`FOR UPDATE`).
   * **Seguridad RLS:** 25 scripts de migración aseguran aislamiento de datos por usuario/empresa.

2. **SQLite (Local)**:
   * **Índices en Columnas de Búsqueda:** Índices en `codigo_barras`, `nombre` y `estado_sync`.
   * **Transacciones en Lote:** Inserciones de múltiples productos y detalles de venta encapsuladas en `db.transaction()`.

---

## 🛡️ 4. Cumplimiento de Normativas ISO/IEC 25010

* **Adecuación Funcional:** Cobertura completa del ciclo de vida POS (Inventario ➔ Captura ➔ Venta ➔ Ticket ➔ Cierre).
* **Fiabilidad:** Arquitectura **Offline-First** que permite operar sin conexión a internet y sincronizar automáticamente al restablecerse la red.
* **Eficiencia de Desempeño:** Tiempos de respuesta inmediatos en búsquedas locales (< 15ms) mediante SQLite.
* **Seguridad:** Cifrado de credenciales con AES-256 y políticas RLS reforzadas en PostgreSQL.
* **Mantenibilidad:** Separación estricta de capas y documentación técnica estructurada.
