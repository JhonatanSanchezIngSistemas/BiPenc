---
tipo: entidad_dominio
modulo: Sincronizacion
tags:
  - dominio
  - offline-first
  - supabase
---

# 🔄 Entidad de Dominio: Motor de Sincronización Offline-First

El subsistema responsable de la resiliencia transaccional entre SQLite local y PostgreSQL Supabase, coordinando colas FIFO y llamadas atómicas.

## 🔗 Procesos que interactúan con esta entidad
- [[08_sincronizacion_offline]]: Algoritmo Waterfall y daemon background.
- [[04_turnos_caja]]: Encolado de eventos de descuadre de caja.
- [[05_registro_productos]]: Replicación de catálogo y stock inicial.
- [[07_cobro_facturacion]]: Intento síncrono rápido y encolado de ventas.

## 🗄️ Persistencia
- **SQLite Local:** `sync_queue_v2`, `ventas_pendientes.sincronizado`.
- **Supabase Cloud:** `public.insert_venta_with_items`, `public.audit_log`.
- **Código Dart:** `ServicioSincronizacion`, `RepositorioSyncLocal`.
