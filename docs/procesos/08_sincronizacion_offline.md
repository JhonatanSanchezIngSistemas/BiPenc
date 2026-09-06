---
id: P-08
title: "Sincronización Offline-First (Waterfall & Daemon)"
tipo: proceso
diagrama: "[[diagramas/08_sincronizacion_offline.bpmn]]"
tags:
  - proceso
  - offline-first
  - supabase
  - sync
---

# P-08: Sincronización Offline-First (Waterfall & Daemon)

Intento síncrono rápido, persistencia offline, colas FIFO sync_queue_v2 y llamada atómica al RPC en PostgreSQL.

---

## 🧭 Relaciones en el Grafo de Procesos

| Flujo | Referencia |
|---|---|
| **⬅️ Proceso Anterior** | [[07_cobro_facturacion]] |
| **➡️ Proceso Siguiente** | Fin de Secuencia |
| **🔗 Procesos Vinculados** | [[04_turnos_caja]], [[05_registro_productos]], [[logica_negocio_y_roadmap]] |
| **📚 Lógica Canónica** | [[logica_negocio_y_roadmap]] |

---

## 📐 Diagrama BPMN Interactivo

> [!TIP]
> Puedes abrir directamente el archivo gráfico nativo en [[diagramas/08_sincronizacion_offline.bpmn]] para navegar con zoom y lienzo completo.

![[diagramas/08_sincronizacion_offline.bpmn]]

---

## 🛠️ Especificación Técnica & Reglas
### Componentes y Tablas Involucradas
- **Servicio Principal:** [ServicioSincronizacion](file:///home/jhonataningesis/Documentos/Proyectos/BiPenc/BiPenc/lib/servicios/servicio_sincronizacion.dart).
- **Capa Waterfall:** [SupabaseVentas](file:///home/jhonataningesis/Documentos/Proyectos/BiPenc/BiPenc/lib/servicios/supabase/supabase_ventas.dart).
- **Base de Datos Local:** Tablas `ventas_pendientes` (`sincronizado = 0`) y `sync_queue_v2`.
- **Base de Datos Remota:** Función PostgreSQL `public.insert_venta_with_items()` en [021_insert_venta_with_items_rpc.sql](file:///home/jhonataningesis/Documentos/Proyectos/BiPenc/BiPenc/supabase_migrations/021_insert_venta_with_items_rpc.sql).

### Algoritmo de Resiliencia
1. **Intento Inmediato (Fast Path):** En el mismo instante en que se guarda la venta en SQLite, si `internet_connection_checker` reporta conectividad, se intenta llamar al RPC. Si responde con éxito en $<3$ segundos, la venta se marca `sincronizado = 1` inmediatamente.
2. **Fallback Silencioso:** Si hay timeout o error de red, la venta permanece `sincronizado = 0`. El usuario nunca ve un error que bloquee el mostrador.
3. **Daemon Periódico (Slow Path):** Cada $N$ segundos o ante eventos de recuperación de red, procesa las transacciones en orden FIFO estricto, aplicando backoff exponencial ante fallos para evitar saturar el servidor.
