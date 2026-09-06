---
id: P-11
title: "Configuración de Hardware (Ticketera ESC/POS)"
tipo: proceso
diagrama: "[[diagramas/11_configuracion_hardware.bpmn]]"
tags:
  - proceso
  - hardware
  - escpos
  - impresion
---

# P-11: Configuración de Hardware (Ticketera ESC/POS)

Calibración de puerto (Bluetooth/USB/Red), ancho 58mm/80mm, prueba de impresión y comando de corte.

---

## 🧭 Relaciones en el Grafo de Procesos

| Flujo | Referencia |
|---|---|
| **⬅️ Proceso Anterior** | [[00_macroproceso_global]] |
| **➡️ Proceso Siguiente** | Fin de Secuencia |
| **🔗 Procesos Vinculados** | [[07_cobro_facturacion]], [[10_comprobantes_anulacion]] |
| **📚 Lógica Canónica** | [[logica_negocio_y_roadmap]] |

---

## 📐 Diagrama BPMN Interactivo

> [!TIP]
> Puedes abrir directamente el archivo gráfico nativo en [[diagramas/11_configuracion_hardware.bpmn]] para navegar con zoom y lienzo completo.

![[diagramas/11_configuracion_hardware.bpmn]]

---

## 🛠️ Especificación Técnica & Reglas
### Componentes Involucrados
- **Pantalla UI:** `PantallaConfigImpresora` en [pantalla_config_impresora.dart](file:///home/jhonataningesis/Documentos/Proyectos/BiPenc/BiPenc/lib/modulos/ajustes/pantalla_config_impresora.dart).
- **Servicio I/O:** [ServicioImpresion](file:///home/jhonataningesis/Documentos/Proyectos/BiPenc/BiPenc/lib/servicios/servicio_impresion.dart).

### Parámetros Soportados
- **Interfaces:** Bluetooth SPP, USB Direct (Nativo Linux/Android), TCP/IP Socket (puerto estándar 9100).
- **Ancho:** 58mm (32 caracteres por línea) y 80mm (48 caracteres por línea).
- **Comandos ESC/POS:** Init (`ESC @`), Justificación (`ESC a n`), Enfatizado (`ESC E n`), Corte (`GS V m`).
