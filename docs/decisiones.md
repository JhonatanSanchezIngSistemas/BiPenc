# Registro de Decisiones Técnicas — `pos_app`

## 2026-12-07 — Unificación de Base de Datos en `jazokfxovhefkclpiwnm`
- **Contexto:** La tienda web (`catalogo_web`) ya tenía 74 productos reales cargados en `jazokfxovhefkclpiwnm` con `id bigint` autoincremental.
- **Decisión:** Conservar `jazokfxovhefkclpiwnm` como única BD de producción/pruebas para Web y POS. Se aplicaron las migraciones `001` a `028` mediante `ALTER TABLE public.productos ADD COLUMN IF NOT EXISTS ...` sin destruir filas existentes, rellenando `sku = 'JC-' || id` y `precio_base = precio` donde faltaban.
- **Impacto / Deuda detectada:** `productos.id` es `bigint` en PostgreSQL, mientras `pos_app` genera IDs tipo `'JC-12345'` en offline. Al sincronizar un producto nuevo desde `pos_app` (`saveFullProduct`), se debe omitir `id` no numérico y hacer `upsert` por `sku`.
- **Usuarios de QA:** Creados 6 usuarios (2 `ADMIN`, 2 `VENTAS`, 2 `SERVER`) en `auth.users` + `public.perfiles`, todos verificados con `LOGIN_HTTP: 200`.
