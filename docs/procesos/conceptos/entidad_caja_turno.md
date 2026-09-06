---
tipo: entidad_dominio
modulo: Caja
tags:
  - dominio
  - finanzas
  - caja
---

# 💰 Entidad de Dominio: Turno de Caja (`caja_turnos`)

La entidad que encapsula el ciclo financiero de un operador en mostrador. En BiPenc, ninguna venta ni movimiento de dinero puede existir huérfana de un turno de caja activo.

## 🔗 Procesos que interactúan con esta entidad
- [[04_turnos_caja]]: Apertura, control en vivo y conciliación/arqueo.
- [[07_cobro_facturacion]]: Acumulación de ingresos por método de pago.
- [[10_comprobantes_anulacion]]: Reverso de efectivo y egresos no programados.

## 🗄️ Persistencia
- **SQLite Local:** Tabla `caja_turnos` (`id`, `abierto_por`, `monto_apertura`, `monto_cierre_real`, `monto_teorico`, `diferencia`, `estado`, `abierto_at`, `cerrado_at`).
- **Código Dart:** `RepositorioCajaLocal`, `ProveedorCaja`.
