---
id: P-01
title: "Arranque e Inicialización del Sistema"
tipo: proceso
diagrama: "[[diagramas/01_arranque_sistema.bpmn]]"
tags:
  - proceso
  - core
  - arranque
  - sqlite
---

# P-01: Arranque e Inicialización del Sistema

Splash inicial, verificación de versión mínima remota, carga de llaves criptográficas y migraciones SQLite locales.

---

## 🧭 Relaciones en el Grafo de Procesos

| Flujo | Referencia |
|---|---|
| **⬅️ Proceso Anterior** | [[00_macroproceso_global]] |
| **➡️ Proceso Siguiente** | [[02_autenticacion_sesion]] |
| **🔗 Procesos Vinculados** | [[logica_negocio_y_roadmap]] |
| **📚 Lógica Canónica** | [[logica_negocio_y_roadmap]] |

---

## 📐 Diagrama BPMN Interactivo

> [!TIP]
> Puedes abrir directamente el archivo gráfico nativo en [[diagramas/01_arranque_sistema.bpmn]] para navegar con zoom y lienzo completo.

![[diagramas/01_arranque_sistema.bpmn]]

---

## 🛠️ Especificación Técnica & Reglas
### Componentes Involucrados
- **Punto de Entrada:** [main.dart](file:///home/jhonataningesis/Documentos/Proyectos/BiPenc/BiPenc/lib/main.dart).
- **Pantalla Inicial:** [PantallaArranque](file:///home/jhonataningesis/Documentos/Proyectos/BiPenc/BiPenc/lib/modulos/arranque/pantalla_arranque.dart).
- **Capa de Persistencia:** [MigracionesDbLocal](file:///home/jhonataningesis/Documentos/Proyectos/BiPenc/BiPenc/lib/servicios/db_local/migraciones_db_local.dart).
- **Capa Remota:** `public.store_config` en [011_store_config.sql](file:///home/jhonataningesis/Documentos/Proyectos/BiPenc/BiPenc/supabase_migrations/011_store_config.sql).
