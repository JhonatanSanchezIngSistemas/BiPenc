---
id: P-05
title: "Alta de Productos e Inventario Jerárquico"
tipo: proceso
diagrama: "[[diagramas/05_registro_productos.bpmn]]"
tags:
  - proceso
  - inventario
  - catalogo
  - mlkit
---

# P-05: Alta de Productos e Inventario Jerárquico

Catálogo maestro, definición de presentaciones, factores de conversión, segmentación de fotos con MLKit y stock por depósito.

---

## 🧭 Relaciones en el Grafo de Procesos

| Flujo | Referencia |
|---|---|
| **⬅️ Proceso Anterior** | [[00_macroproceso_global]] |
| **➡️ Proceso Siguiente** | [[06_venta_mostrador]] |
| **🔗 Procesos Vinculados** | [[08_sincronizacion_offline]], [[logica_negocio_y_roadmap]] |
| **📚 Lógica Canónica** | [[logica_negocio_y_roadmap]] |

---

## 📐 Diagrama BPMN Interactivo

> [!TIP]
> Puedes abrir directamente el archivo gráfico nativo en [[diagramas/05_registro_productos.bpmn]] para navegar con zoom y lienzo completo.

![[diagramas/05_registro_productos.bpmn]]

---

## 🛠️ Especificación Técnica & Reglas
### Entidades y Modelos
- [Producto](file:///home/jhonataningesis/Documentos/Proyectos/BiPenc/BiPenc/lib/datos/modelos/producto.dart): Entidad base con `id`, `skuCode`, `nombre`, `marca`, `categoria`, lista de `presentaciones`.
- [Presentacion](file:///home/jhonataningesis/Documentos/Proyectos/BiPenc/BiPenc/lib/datos/modelos/presentacion.dart): `id`, `name`, `conversionFactor` (ej. 12 para caja docena), lista de precios [PuntoPrecio](file:///home/jhonataningesis/Documentos/Proyectos/BiPenc/BiPenc/lib/datos/modelos/punto_precio.dart) (`NORMAL`, `MAYORISTA`).
- [ServicioMlkit](file:///home/jhonataningesis/Documentos/Proyectos/BiPenc/BiPenc/lib/servicios/servicio_mlkit.dart): Remueve el fondo fotográfico mediante procesamiento local en dispositivo sin requerir internet.

### Persistencia Multi-Tabla SQLite
Una sola inserción de producto alimenta atómicamente:
1. `productos_cache`: Catálogo básico.
2. `presentaciones`: Granularidades vendibles.
3. `producto_codigos`: Asocia múltiples códigos de barra a cada presentación.
4. `stock_depositos`: Registro de unidades disponibles en cada ubicación física.
