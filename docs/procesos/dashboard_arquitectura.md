---
tipo: dashboard
tags:
  - moc
  - arquitectura
  - dashboard
---

# 🎛️ Dashboard de Procesos y Arquitectura BiPenc

Este tablero centraliza la gobernanza del sistema, el estado de cada proceso, los enlaces a sus artefactos BPMN y su cobertura técnica.

---

## 🗺️ Mapa Visual en Canvas

> [!TIP]
> Haz clic en [[BiPenc_Arquitectura.canvas]] para abrir el **Lienzo Visual Interactivo** de Obsidian con tarjetas agrupadas por color, flujo de datos y reglas de negocio.

---

## 📊 Matriz de Gobernanza de Procesos

```dataview
TABLE id AS "ID", title AS "Proceso", tags AS "Etiquetas", diagrama AS "Diagrama BPMN"
FROM "docs/procesos"
WHERE tipo = "proceso"
SORT id ASC
```

### Tabla de Respaldo Estándar

| ID | Proceso | Área / Módulo | Estado | Diagrama BPMN Nativo |
|---|---|---|---|---|
| **P-00** | [[00_macroproceso_global]] | Orquestación General | `PRODUCCIÓN` | [[diagramas/00_macroproceso_global.bpmn]] |
| **P-01** | [[01_arranque_sistema]] | Core / SQLite Engine | `PRODUCCIÓN` | [[diagramas/01_arranque_sistema.bpmn]] |
| **P-02** | [[02_autenticacion_sesion]] | Seguridad / Auth | `PRODUCCIÓN` | [[diagramas/02_autenticacion_sesion.bpmn]] |
| **P-03** | [[03_gestion_usuarios]] | Administración / RLS | `PRODUCCIÓN` | [[diagramas/03_gestion_usuarios.bpmn]] |
| **P-04** | [[04_turnos_caja]] | POS / Finanzas | `PRODUCCIÓN` | [[diagramas/04_turnos_caja.bpmn]] |
| **P-05** | [[05_registro_productos]] | Inventario Jerárquico | `PRODUCCIÓN` | [[diagramas/05_registro_productos.bpmn]] |
| **P-06** | [[06_venta_mostrador]] | POS / Fraccionamiento | `PRODUCCIÓN` | [[diagramas/06_venta_mostrador.bpmn]] |
| **P-07** | [[07_cobro_facturacion]] | Fiscalidad SUNAT / Cifrado | `PRODUCCIÓN` | [[diagramas/07_cobro_facturacion.bpmn]] |
| **P-08** | [[08_sincronizacion_offline]] | Sync Waterfall / Cloud | `PRODUCCIÓN` | [[diagramas/08_sincronizacion_offline.bpmn]] |
| **P-09** | [[09_pedidos_mayoristas]] | Preventa / Despacho | `ROADMAP_P1` | [[diagramas/09_pedidos_mayoristas.bpmn]] |
| **P-10** | [[10_comprobantes_anulacion]] | Post-Venta / Auditoría | `PRODUCCIÓN` | [[diagramas/10_comprobantes_anulacion.bpmn]] |
| **P-11** | [[11_configuracion_hardware]] | Hardware ESC/POS | `PRODUCCIÓN` | [[diagramas/11_configuracion_hardware.bpmn]] |
| **P-12** | [[12_configuracion_empresa]] | Fiscal / Empresa | `PRODUCCIÓN` | [[diagramas/12_configuracion_empresa.bpmn]] |

---

## 🏛️ Entidades de Dominio Centrales (Clusters de Conocimiento)
- [[conceptos/entidad_caja_turno|💰 Entidad Turno de Caja]]
- [[conceptos/entidad_venta|🛒 Entidad Venta e Items]]
- [[conceptos/entidad_producto_presentacion|📦 Entidad Producto y Presentaciones]]
- [[conceptos/entidad_comprobante_fiscal|📜 Entidad Comprobante Fiscal]]
- [[conceptos/entidad_sincronizacion_offline|🔄 Entidad Motor Offline-First]]
- [[logica_negocio_y_roadmap|📚 Lógica de Negocio y Roadmap Completo]]
