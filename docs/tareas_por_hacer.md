# Plan de Tareas por Hacer (Backlog de Correcciones) — BiPenc
**Fecha:** 2026-09-01  
**Estado:** Pendiente de Ejecución

Este documento organiza las tareas técnicas necesarias para subsanar los hallazgos de seguridad, transaccionalidad y arquitectura detectados en la auditoría.

---

## 🔴 Fase 1: Correcciones Críticas (P0 - Inmediato)

- [ ] **1. Reparar la deserialización y sincronización de ventas offline**
  - **Archivos:** `lib/datos/modelos/venta.dart` y `lib/servicios/supabase/supabase_sincronizacion.dart`.
  - **Acción:**
    - Crear `Venta.fromDbLocalMap(Map<String, dynamic> map)` que acepte las columnas snake_case de SQLite (`creado_at`, `documento_cliente`, `metodo_pago`).
    - Decodificar `items_json` para reconstruir `List<ItemCarrito>` con sus cantidades y presentaciones reales.
    - Asegurar que `_subirVentasPendientes()` envíe la venta completa con ítems a Supabase y actualice su estado a `SINCRONIZADO`.

- [ ] **2. Proteger la función RPC `reset_ventas()` en Supabase**
  - **Archivo:** `supabase_migrations/017_reset_ventas_rpc.sql` (crear nueva migración de parche).
  - **Acción:**
    - Añadir validación estricta de administrador: `IF NOT public.is_admin() THEN RAISE EXCEPTION 'No autorizado'; END IF;`.
    - Revocar permisos a roles no administrativos si aplica.

- [ ] **3. Conectar el descuento automático de inventario al vender**
  - **Archivos:** `lib/servicios/db_local/repositorio_ventas_local.dart` y `lib/modulos/caja/proveedor_caja.dart`.
  - **Acción:**
    - Dentro de la transacción de `guardarVentaPendienteAtomica`, invocar `RepositorioProductosLocal.descontarStockConFraccionamiento` para cada ítem del carrito.
    - Asegurar que si el producto es un paquete o unidad, descuente las unidades reales en `stock_cache` y `stock_depositos`.
    - Crear migración/trigger en Supabase para descontar `public.stocks` cuando se registre `public.venta_items`.

---

## 🟡 Fase 2: Seguridad y Autenticación (P1 - Corto Plazo)

- [ ] **4. Bloquear escalamiento de privilegios en `public.perfiles`**
  - **Archivo:** `supabase_migrations/` (nueva migración).
  - **Acción:**
    - Crear trigger `BEFORE UPDATE ON public.perfiles` que impida modificar la columna `rol` a menos que `public.is_admin()` sea verdadero.

- [ ] **5. Corregir bypass de bloqueo en `GestorSesion`**
  - **Archivo:** `lib/servicios/gestor_sesion.dart`.
  - **Acción:**
    - Modificar `desbloquear()` para que si `_biometriaSoportada()` o `_biometricoDisponible` son falsos, retorne `false` y obligue a desbloquear mediante `desbloquearConPin()`.

- [ ] **6. Unificar nombres de tablas en sincronización**
  - **Archivos:** `lib/servicios/db_local/repositorio_caja_local.dart` y `lib/servicios/servicio_supabase.dart`.
  - **Acción:**
    - Corregir el insert en `sync_queue_v2` para auditoría: usar `audit_log` con las columnas esperadas por Supabase.
    - Ajustar la consulta de correlativos en `servicio_supabase.dart` para apuntar a la tabla `correlativos` en lugar de `config_correlativos`.

---

## 🔵 Fase 3: Robustez Funcional y Arquitectura (P2 - Mediano Plazo)

- [ ] **7. Implementar soporte offline para Pedidos (`order_lists`)**
  - **Archivos:** `lib/servicios/db_local/migraciones_db_local.dart` y `lib/servicios/servicio_pedidos.dart`.
  - **Acción:**
    - Crear tabla local `pedidos_cache` en SQLite.
    - Permitir consultar pedidos cacheados y encolar creaciones en `sync_queue_v2` cuando no haya conexión.

- [ ] **8. Completar migraciones SQL faltantes**
  - **Archivo:** `supabase_migrations/` (nueva migración).
  - **Acción:**
    - Crear tabla `app_versions` con políticas de lectura pública.
    - Asegurar la creación de los buckets `productos` y `avatars` en `storage.buckets`.

- [ ] **9. Asociar ventas explícitamente al turno de caja (`caja_turno_id`)**
  - **Archivos:** `lib/servicios/db_local/migraciones_db_local.dart`, `repositorio_ventas_local.dart` y `repositorio_caja_local.dart`.
  - **Acción:**
    - Agregar columna `caja_turno_id INTEGER` a `ventas_pendientes`.
    - Vincular cada venta al turno activo en el momento de la transacción en vez de depender exclusivamente del rango de fechas.

---

## ⚪ Fase 4: Limpieza y Calidad de Código (P3)

- [ ] **10. Resolver advertencias de análisis estático (`dart analyze`)**
  - **Archivos:** `lib/modulos/administracion/`, `lib/modulos/autenticacion/`, `lib/servicios/servicio_impresion.dart`, `lib/ui/layout_principal.dart`.
  - **Acción:**
    - Corregir los 43 avisos de `use_build_context_synchronously`, reemplazar métodos deprecados (`withOpacity` -> `withValues`) y estructurar bloques `if` con llaves `{}`.
