---
id: P-00
title: "Macroproceso Central BiPenc"
tipo: proceso
diagrama: "[[diagramas/00_macroproceso_global.bpmn]]"
tags:
  - proceso
  - macroproceso
  - arquitectura
---

# P-00: Macroproceso Central BiPenc

Orquestación general del ciclo comercial diario desde el inicio de jornada hasta el cierre definitivo de caja.

---

## 🧭 Relaciones en el Grafo de Procesos

| Flujo | Referencia |
|---|---|
| **⬅️ Proceso Anterior** | Punto de Inicio |
| **➡️ Proceso Siguiente** | [[01_arranque_sistema]] |
| **🔗 Procesos Vinculados** | [[02_autenticacion_sesion]], [[04_turnos_caja]], [[06_venta_mostrador]], [[07_cobro_facturacion]], [[08_sincronizacion_offline]], [[logica_negocio_y_roadmap]] |
| **📚 Lógica Canónica** | [[logica_negocio_y_roadmap]] |

---

## 📐 Diagrama BPMN Interactivo

> [!TIP]
> Puedes abrir directamente el archivo gráfico nativo en [[diagramas/00_macroproceso_global.bpmn]] para navegar con zoom y lienzo completo.

![[diagramas/00_macroproceso_global.bpmn]]

---

## 🛠️ Especificación Técnica & Reglas
### 1. Inicio de Jornada y Autenticación
- El cajero introduce sus credenciales en la terminal.
- El sistema valida la sesión contra Supabase (o caché local en modo offline) y carga los permisos del usuario desde `public.perfiles`.

### 2. Control de Turno de Caja (Puerta de Enlace)
- El sistema verifica si hay un turno abierto en la tabla `caja_turnos`.
- **Si no hay turno abierto:** Obliga a ingresar el monto inicial de sencillo en caja. No permite emitir comprobantes sin turno activo.
- **Si ya existe turno:** Permite acceso directo al mostrador de ventas.

### 3. Operación Comercial Continua
- Registro de ventas con soporte para múltiples métodos de pago (Efectivo, Tarjetas, Yape/Plin).
- El software descuenta el stock en SQLite local de forma atómica y encola la sincronización en segundo plano.

### 4. Sincronización Transparente
- El daemon de sincronización sube las ventas pendientes a Supabase cada vez que hay conectividad a internet sin interrumpir la atención.

### 5. Cierre de Caja y Arqueo
- Al finalizar el día, el operador ingresa el conteo de efectivo físico.
- El sistema calcula el saldo teórico (`Apertura + Total Efectivo`) y registra cualquier diferencia en la tabla de auditoría.
