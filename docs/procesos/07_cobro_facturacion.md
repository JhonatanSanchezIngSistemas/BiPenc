---
id: P-07
title: "Cobro, Facturación Fiscal e Impresión ESC/POS"
tipo: proceso
diagrama: "[[diagramas/07_cobro_facturacion.bpmn]]"
tags:
  - proceso
  - facturacion
  - sunat
  - fiscal
  - hardware
---

# P-07: Cobro, Facturación Fiscal e Impresión ESC/POS

Cálculo de IGV 18%, cifrado AES-256 de DNI/RUC con blind index HMAC, inserción atómica en SQLite y ticket térmico.

---

## 🧭 Relaciones en el Grafo de Procesos

| Flujo | Referencia |
|---|---|
| **⬅️ Proceso Anterior** | [[06_venta_mostrador]] |
| **➡️ Proceso Siguiente** | [[08_sincronizacion_offline]] |
| **🔗 Procesos Vinculados** | [[04_turnos_caja]], [[11_configuracion_hardware]], [[logica_negocio_y_roadmap]] |
| **📚 Lógica Canónica** | [[logica_negocio_y_roadmap]] |

---

## 📐 Diagrama BPMN Interactivo

> [!TIP]
> Puedes abrir directamente el archivo gráfico nativo en [[diagramas/07_cobro_facturacion.bpmn]] para navegar con zoom y lienzo completo.

![[diagramas/07_cobro_facturacion.bpmn]]

---

## 🛠️ Especificación Técnica & Reglas
### Desglose Fiscal ([CalculadorFiscal](file:///home/jhonataningesis/Documentos/Proyectos/BiPenc/BiPenc/lib/datos/logica/calculador_fiscal.dart))
1. $\text{Operación Gravada} = \text{RedondeoBancario}\left(\frac{\text{Total}}{1.18}\right)$.
2. $\text{IGV} = \text{Total} - \text{Operación Gravada}$.
3. $\text{Vuelto} = \text{Monto Recibido} - \text{Total}$ (solo para método Efectivo).

### Seguridad Criptográfica ([ServicioCifrado](file:///home/jhonataningesis/Documentos/Proyectos/BiPenc/BiPenc/lib/servicios/servicio_cifrado.dart))
- **AES-256-CBC:** Cifra el número de documento (`documento_cliente`) y nombre del comprador.
- **Blind Index (HMAC-SHA256):** Genera un hash determinista (`documento_cliente_hash`) que permite buscar ventas de un cliente específico sin necesidad de descifrar toda la base de datos en búsquedas indexadas.

### Impresión ESC/POS ([ServicioImpresion](file:///home/jhonataningesis/Documentos/Proyectos/BiPenc/BiPenc/lib/servicios/servicio_impresion.dart))
- Normaliza caracteres especiales (reemplaza tildes y eñes por caracteres estándar para evitar símbolos ilegibles).
- Genera código QR con la cadena fiscal estándar SUNAT: `RUC|TipoComprobante|Serie|Numero|IGV|Total|Fecha|TipoDocCliente|NumDocCliente|Hash`.
- Dispara pulso de apertura de gaveta de dinero (`ESC p 0 25 250`) y comando de corte total o parcial (`GS V 66 0`).
