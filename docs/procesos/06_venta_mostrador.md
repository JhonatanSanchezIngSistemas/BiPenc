---
id: P-06
title: "Venta en Mostrador y Fraccionamiento Automático"
tipo: proceso
diagrama: "[[diagramas/06_venta_mostrador.bpmn]]"
tags:
  - proceso
  - pos
  - ventas
  - fraccionamiento
---

# P-06: Venta en Mostrador y Fraccionamiento Automático

Escaneo, carritos múltiples, auto-apertura (despiece) de paquetes mayores y control de saldo de paquetes abiertos.

---

## 🧭 Relaciones en el Grafo de Procesos

| Flujo | Referencia |
|---|---|
| **⬅️ Proceso Anterior** | [[04_turnos_caja]] |
| **➡️ Proceso Siguiente** | [[07_cobro_facturacion]] |
| **🔗 Procesos Vinculados** | [[05_registro_productos]], [[09_pedidos_mayoristas]], [[logica_negocio_y_roadmap]] |
| **📚 Lógica Canónica** | [[logica_negocio_y_roadmap]] |

---

## 📐 Diagrama BPMN Interactivo

> [!TIP]
> Puedes abrir directamente el archivo gráfico nativo en [[diagramas/06_venta_mostrador.bpmn]] para navegar con zoom y lienzo completo.

![[diagramas/06_venta_mostrador.bpmn]]

---

## 🛠️ Especificación Técnica & Reglas
### Mecanismo de Fraccionamiento
- **Método:** `RepositorioProductosLocal.descontarStockConFraccionamientoTxn()` en [repositorio_productos_local.dart](file:///home/jhonataningesis/Documentos/Proyectos/BiPenc/BiPenc/lib/servicios/db_local/repositorio_productos_local.dart).
- **Ejemplo:** Si se solicita vender 3 lápices sueltos pero en estantería hay 0 unidades y 2 cajas de 12 unidades:
  1. Abre 1 caja (descuenta 1 caja en `stock_depositos`).
  2. Crea un registro en `paquetes_abiertos` con `cantidad_restante = 9` (12 - 3).
  3. Despacha 3 unidades al carrito con costo y precio unitario exactos.
  4. La próxima venta de unidades sueltas consumirá directamente de `paquetes_abiertos` antes de requerir abrir una nueva caja.
