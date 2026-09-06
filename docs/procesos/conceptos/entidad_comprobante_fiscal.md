---
tipo: entidad_dominio
modulo: Facturacion
tags:
  - dominio
  - fiscal
  - sunat
---

# 📜 Entidad de Dominio: Comprobante Fiscal SUNAT

Reglas y estructuras tributarias peruanas para emisión de Boletas de Venta Electrónicas (`03`), Facturas Electrónicas (`01`) y Notas de Venta internas.

## 🔗 Procesos que interactúan con esta entidad
- [[07_cobro_facturacion]]: Cálculo bancario de Base Gravada e IGV (18%), cifrado PII.
- [[10_comprobantes_anulacion]]: Reimpresión con leyenda duplicada y anulación fiscal.
- [[12_configuracion_empresa]]: Parametrización de RUC, razón social y series correlativas.

## 🗄️ Persistencia y Lógica
- **Fórmulas:** $\text{Gravada} = \text{round}(\text{Total}/1.18, 2)$, $\text{IGV} = \text{Total} - \text{Gravada}$.
- **Código Dart:** `CalculadorFiscal`, `ServicioCifrado`, `ServicioImpresion`.
