---
id: P-10
title: "Historial de Comprobantes, Reimpresión y Anulaciones"
tipo: proceso
diagrama: "[[diagramas/10_comprobantes_anulacion.bpmn]]"
tags:
  - proceso
  - postventa
  - anulaciones
  - auditoria
---

# P-10: Historial de Comprobantes, Reimpresión y Anulaciones

Reimpresión de ticket con marca duplicada y anulación transaccional con reverso de stock y trazabilidad en audit_logs.

---

## 🧭 Relaciones en el Grafo de Procesos

| Flujo | Referencia |
|---|---|
| **⬅️ Proceso Anterior** | [[07_cobro_facturacion]] |
| **➡️ Proceso Siguiente** | Fin de Secuencia |
| **🔗 Procesos Vinculados** | [[04_turnos_caja]], [[05_registro_productos]] |
| **📚 Lógica Canónica** | [[logica_negocio_y_roadmap]] |

---

## 📐 Diagrama BPMN Interactivo

> [!TIP]
> Puedes abrir directamente el archivo gráfico nativo en [[diagramas/10_comprobantes_anulacion.bpmn]] para navegar con zoom y lienzo completo.

![[diagramas/10_comprobantes_anulacion.bpmn]]

---

## 🛠️ Especificación Técnica & Reglas
### Componentes Involucrados
- **Frontend UI:** [PantallaBoletas](file:///home/jhonataningesis/Documentos/Proyectos/BiPenc/BiPenc/lib/modulos/reportes/pantalla_boletas.dart).
- **Lógica Local:** `RepositorioVentasLocal.anularVentaLocal()` en [repositorio_ventas_local.dart](file:///home/jhonataningesis/Documentos/Proyectos/BiPenc/BiPenc/lib/servicios/db_local/repositorio_ventas_local.dart).
- **Hardware:** [ServicioImpresion](file:///home/jhonataningesis/Documentos/Proyectos/BiPenc/BiPenc/lib/servicios/servicio_impresion.dart).

### Integridad de Datos en Anulación
La anulación local se ejecuta estrictamente dentro de una transacción SQLite:
1. Lee los `venta_items` de la venta seleccionada.
2. Suma nuevamente las cantidades físicas devueltas a `stock_depositos`.
3. Si la venta consumió un paquete abierto, actualiza `paquetes_abiertos`.
4. Marca en `ventas_pendientes`: `anulado = 1`, `anulado_motivo = motivo`, `anulado_por = aliasUsuario`, `anulado_at = ISO8601`.
5. Inserta un evento de auditoría en `audit_logs` con `accion = 'ANULACION_VENTA'`.
