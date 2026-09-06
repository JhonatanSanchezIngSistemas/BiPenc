---
id: P-04
title: "Ciclo de Turnos de Caja y Arqueo"
tipo: proceso
diagrama: "[[diagramas/04_turnos_caja.bpmn]]"
tags:
  - proceso
  - caja
  - pos
  - finanzas
---

# P-04: Ciclo de Turnos de Caja y Arqueo

Apertura obligatoria de turno, cálculo de saldo teórico, conteo físico real y auditoría inmutable de descuadres.

---

## 🧭 Relaciones en el Grafo de Procesos

| Flujo | Referencia |
|---|---|
| **⬅️ Proceso Anterior** | [[02_autenticacion_sesion]] |
| **➡️ Proceso Siguiente** | [[06_venta_mostrador]] |
| **🔗 Procesos Vinculados** | [[07_cobro_facturacion]], [[10_comprobantes_anulacion]], [[logica_negocio_y_roadmap]] |
| **📚 Lógica Canónica** | [[logica_negocio_y_roadmap]] |

---

## 📐 Diagrama BPMN Interactivo

> [!TIP]
> Puedes abrir directamente el archivo gráfico nativo en [[diagramas/04_turnos_caja.bpmn]] para navegar con zoom y lienzo completo.

![[diagramas/04_turnos_caja.bpmn]]

---

## 🛠️ Especificación Técnica & Reglas
### Clases y Métodos
- **Lógica de Caja:** [RepositorioCajaLocal](file:///home/jhonataningesis/Documentos/Proyectos/BiPenc/BiPenc/lib/servicios/db_local/repositorio_caja_local.dart).
- **Gestor de Estado:** [ProveedorCaja](file:///home/jhonataningesis/Documentos/Proyectos/BiPenc/BiPenc/lib/modulos/caja/proveedor_caja.dart).
- **UI:** [PantallaCierreCaja](file:///home/jhonataningesis/Documentos/Proyectos/BiPenc/BiPenc/lib/modulos/reportes/pantalla_cierre_caja.dart).

### Fórmulas Financieras
1. **Total Efectivo en Turno:** $\sum \text{total}$ donde `metodo_pago = 'EFECTIVO'` y `creado_at >= abierto_at`.
2. **Saldo Teórico:** $\text{Monto Apertura} + \text{Ventas Efectivo}$.
3. **Diferencia de Arqueo:** $\text{Monto Cierre Real} - \text{Saldo Teórico}$.
   - Si $\text{Diferencia} < 0$: Faltante de dinero.
   - Si $\text{Diferencia} > 0$: Sobrante no justificado.
   - Ambos casos disparan automáticamente un registro en `audit_logs` y `sync_queue_v2`.
