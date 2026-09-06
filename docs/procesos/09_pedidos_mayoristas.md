---
id: P-09
title: "Gestión de Pedidos Mayoristas (Order Lists)"
tipo: proceso
diagrama: "[[diagramas/09_pedidos_mayoristas.bpmn]]"
tags:
  - proceso
  - pedidos
  - mayorista
  - comercial
---

# P-09: Gestión de Pedidos Mayoristas (Order Lists)

Preventa mayorista, estados de preparación y liquidación directa en el mostrador del POS vinculando order_list_id.

---

## 🧭 Relaciones en el Grafo de Procesos

| Flujo | Referencia |
|---|---|
| **⬅️ Proceso Anterior** | [[05_registro_productos]] |
| **➡️ Proceso Siguiente** | [[06_venta_mostrador]] |
| **🔗 Procesos Vinculados** | [[07_cobro_facturacion]] |
| **📚 Lógica Canónica** | [[logica_negocio_y_roadmap]] |

---

## 📐 Diagrama BPMN Interactivo

> [!TIP]
> Puedes abrir directamente el archivo gráfico nativo en [[diagramas/09_pedidos_mayoristas.bpmn]] para navegar con zoom y lienzo completo.

![[diagramas/09_pedidos_mayoristas.bpmn]]

---

## 🛠️ Especificación Técnica & Reglas
### Componentes Involucrados
- **Frontend UI:** [PantallaListaPedidos](file:///home/jhonataningesis/Documentos/Proyectos/BiPenc/BiPenc/lib/modulos/pedidos/pantalla_lista_pedidos.dart) y `modal_crear_pedido.dart`.
- **Servicio Remoto:** [ServicioPedidos](file:///home/jhonataningesis/Documentos/Proyectos/BiPenc/BiPenc/lib/servicios/servicio_pedidos.dart).
- **Triggers de Base de Datos:** `trg_mark_order_completed` en [018_link_pedido_venta.sql](file:///home/jhonataningesis/Documentos/Proyectos/BiPenc/BiPenc/supabase_migrations/018_link_pedido_venta.sql).

### Vinculación y Ciclo de Vida
1. Al confirmarse un pedido, se almacena en `public.order_lists` con `status = 'PENDING'` y su payload de items (`jsonb`).
2. Al pulsar **"Cobrar en Caja"**, los items del pedido se inyectan en el carrito activo de [PantallaCaja](file:///home/jhonataningesis/Documentos/Proyectos/BiPenc/BiPenc/lib/modulos/caja/pantalla_caja.dart), guardando el `order_list_id`.
3. Al insertarse la venta en `public.ventas` con dicho `order_list_id`, el trigger de PostgreSQL ejecuta:
   ```sql
   UPDATE public.order_lists 
   SET status = 'COMPLETED', updated_at = now() 
   WHERE id = NEW.order_list_id;
   ```
