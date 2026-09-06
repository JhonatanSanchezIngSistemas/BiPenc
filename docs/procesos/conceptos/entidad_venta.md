---
tipo: entidad_dominio
modulo: Ventas
tags:
  - dominio
  - pos
  - ventas
---

# 🛒 Entidad de Dominio: Venta e Items (`ventas` / `venta_items`)

Representa la transacción comercial atómica de mostrador. Incluye cabecera de venta, desglose fiscal e items con cantidades y precios aplicados.

## 🔗 Procesos que interactúan con esta entidad
- [[06_venta_mostrador]]: Construcción del carrito en memoria y auto-fraccionamiento.
- [[07_cobro_facturacion]]: Asignación de correlativo, desglose IGV y persistencia atómica.
- [[08_sincronizacion_offline]]: Replicación hacia PostgreSQL con RPC `insert_venta_with_items`.
- [[10_comprobantes_anulacion]]: Reimpresión y anulación con reverso de stock.

## 🗄️ Persistencia
- **SQLite Local:** `ventas_pendientes`, `venta_items`.
- **Supabase Cloud:** `public.ventas`, `public.venta_items`.
- **Código Dart:** `Venta`, `ItemCarrito`, `RepositorioVentasLocal`, `SupabaseVentas`.
