---
tipo: entidad_dominio
modulo: Inventario
tags:
  - dominio
  - inventario
  - fraccionamiento
---

# 📦 Entidad de Dominio: Producto, Presentaciones y Depósitos

Estructura jerárquica del catálogo de BiPenc: el producto no posee stock directo; el stock reside en la combinación de `(deposito_id, presentacion_id)`.

## 🔗 Procesos que interactúan con esta entidad
- [[05_registro_productos]]: Alta de catálogo, factores de conversión y precios.
- [[06_venta_mostrador]]: Auto-fraccionamiento de cajas mayores a unidades sueltas.
- [[09_pedidos_mayoristas]]: Reserva y despacho de pedidos.
- [[10_comprobantes_anulacion]]: Devolución de existencias al almacén.

## 🗄️ Persistencia
- **SQLite Local:** `productos_cache`, `presentaciones`, `producto_codigos`, `stock_depositos`, `paquetes_abiertos`.
- **Supabase Cloud:** `public.productos`, `public.product_presentations`, `public.stocks`.
- **Código Dart:** `Producto`, `Presentacion`, `PuntoPrecio`, `RepositorioProductosLocal`.
