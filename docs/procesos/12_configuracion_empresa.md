---
id: P-12
title: "Configuración Empresarial, Series SUNAT y Reseteo"
tipo: proceso
diagrama: "[[diagramas/12_configuracion_empresa.bpmn]]"
tags:
  - proceso
  - configuracion
  - empresa
  - sunat
---

# P-12: Configuración Empresarial, Series SUNAT y Reseteo

Datos fiscales de cabecera de ticket, logotipo en Cloud Storage, series de correlativos y reseteo blindado.

---

## 🧭 Relaciones en el Grafo de Procesos

| Flujo | Referencia |
|---|---|
| **⬅️ Proceso Anterior** | [[00_macroproceso_global]] |
| **➡️ Proceso Siguiente** | Fin de Secuencia |
| **🔗 Procesos Vinculados** | [[03_gestion_usuarios]], [[07_cobro_facturacion]] |
| **📚 Lógica Canónica** | [[logica_negocio_y_roadmap]] |

---

## 📐 Diagrama BPMN Interactivo

> [!TIP]
> Puedes abrir directamente el archivo gráfico nativo en [[diagramas/12_configuracion_empresa.bpmn]] para navegar con zoom y lienzo completo.

![[diagramas/12_configuracion_empresa.bpmn]]

---

## 🛠️ Especificación Técnica & Reglas
### Componentes Involucrados
- **Pantalla UI:** [PantallaConfiguracionNegocio](file:///home/jhonataningesis/Documentos/Proyectos/BiPenc/BiPenc/lib/modulos/configuracion/pantalla_configuracion_negocio.dart) y [PantallaCorrelativos](file:///home/jhonataningesis/Documentos/Proyectos/BiPenc/BiPenc/lib/modulos/ajustes/pantalla_correlativos.dart).
- **Tablas Remotas:** `public.empresa_config` ([016_create_empresa_config.sql](file:///home/jhonataningesis/Documentos/Proyectos/BiPenc/BiPenc/supabase_migrations/016_create_empresa_config.sql)) y `public.correlativos` ([002_indexes_constraints.sql](file:///home/jhonataningesis/Documentos/Proyectos/BiPenc/BiPenc/supabase_migrations/002_indexes_constraints.sql)).
- **Reseteo Transaccional:** Función `public.reset_ventas()` endurecida con verificación de rol `is_admin() = true` en [025_security_hardening.sql](file:///home/jhonataningesis/Documentos/Proyectos/BiPenc/BiPenc/supabase_migrations/025_security_hardening.sql).
