# Lógica de Negocio BiPenc y Roadmap de Próximas Mejoras

Este documento compila las **reglas inquebrantables de negocio** del sistema BiPenc (alineadas con el Manifiesto y la arquitectura de datos) y el **Roadmap Funcional** de mejoras planificadas que deben implementarse antes y durante las fases de desarrollo de software.

---

## 🏛️ 1. Lógica de Negocio Central (Reglas Canónicas)

### A. Filosofía Operativa y Arquitectura "Offline-First"
1. **Mostrador Independiente:** La venta presencial no puede depender de la disponibilidad de internet. Toda transacción de venta, cobro, arqueo e impresión se resuelve en la base de datos local SQLite.
2. **Fuente de la Verdad Transaccional:** En mostrador, SQLite es la autoridad inmediata de stock y comprobantes. Supabase actúa como repositorio central consolidado, almacén de auditoría y réplica analítica.
3. **No Bloqueo por Sincronización:** Si la conexión a la nube falla, la venta se emite normalmente con `sincronizado = 0`. El daemon en background se encarga de reintentar con backoff exponencial.

### B. Ciclo de Caja y Turnos (Financial Lifecycle)
1. **Aislamiento por Turnos:** El balance diario no se mide por horario calendario (00:00 a 23:59), sino estrictamente por el **Turno de Caja Activo** delimitado entre `abierto_at` y `cerrado_at`.
2. **Apertura Obligatoria:** No se puede iniciar el punto de venta ni emitir comprobantes si no existe un turno con `estado = 'ABIERTO'`. Es mandatorio registrar el monto inicial de sencillo.
3. **Arqueo Ciego / Declarativo:** Al cerrar turno, el cajero declara el monto físico en efectivo contado.
4. **Auditoría de Descuadre:**
   $$\text{Monto Teórico} = \text{Monto Apertura} + \sum \text{Ventas Efectivo} - \sum \text{Salidas Autorizadas}$$
   $$\text{Diferencia} = \text{Monto Cierre Real} - \text{Monto Teórico}$$
   Cualquier diferencia ($\ne 0$) genera un registro inmutable en `audit_logs` y se encola en `sync_queue_v2`.

### C. Inventario Jerárquico y Despiece Automático (Fraccionamiento)
1. **El Producto no tiene Stock:** Siguiendo el Manifiesto BiPenc, el stock nunca se asigna al registro genérico del producto. Pertenece exclusivamente a la tupla `(deposito_id, presentacion_id)`.
2. **Factores de Conversión Multiplicativos:**
   - Unidad base: Factor = 1.
   - Blíster x10: Factor = 10.
   - Caja x50: Factor = 50.
3. **Regla de Auto-Apertura (Fraccionamiento):**
   - Si el cliente solicita unidades sueltas y el stock directo es insuficiente, pero existen paquetes/cajas mayores en el depósito, el sistema ejecuta el despiece automático.
   - Resta 1 unidad a la presentación mayor en `stock_depositos`.
   - Suma el remanente en la tabla `paquetes_abiertos`.
   - Las ventas posteriores consumen prioritariamente de `paquetes_abiertos` antes de abrir otra caja.
4. **Modo Stock Dual:** Si la tienda activa `stock_habilitado = false`, permite ventas en saldo negativo emitiendo alertas visuales para negocios con reposición continua.

### D. Cobro, Facturación Fiscal SUNAT e Impresión
1. **Desglose Fiscal (Perú):**
   - Tasa de IGV canónica: 18%.
   $$\text{Base Gravada} = \text{RedondeoBancario}\left(\frac{\text{Total}}{1.18}\right)$$
   $$\text{IGV} = \text{Total} - \text{Base Gravada}$$
2. **Correlatividad Atómica:** Las series de facturación (`B001` para Boletas, `F001` para Facturas) incrementan su correlativo de manera atómica dentro de una transacción única en SQLite, evitando saltos o duplicados.
3. **Privacidad y Cifrado (PII):** Los números de documento (DNI/RUC) y nombres de clientes se cifran con **AES-256-CBC**. Para permitir búsquedas eficientes sin descifrar masivamente, se almacena un **Blind Index** calculado mediante HMAC-SHA256 determinista.
4. **Ticket Térmico ESC/POS:** Salida optimizada para 58mm y 80mm con normalización de caracteres ASCII (sin tildes incompatibles), código QR fiscal SUNAT y pulso de corte de papel.

### E. Pedidos Mayoristas (`order_lists`)
1. Los pedidos preventa se registran con estados progresivos: `PENDIENTE` $\rightarrow$ `EN_PREPARACION` $\rightarrow$ `COMPLETADO`.
2. Al cobrar en caja, el pedido se importa al carrito activo asociando el `order_list_id` para trazabilidad.

---

## 🚀 2. Próximas Cosas a Agregar (Roadmap Funcional)

A continuación se listan las mejoras identificadas en la auditoría que deben implementarse a nivel funcional y de arquitectura:

### 🔴 Fase 1: Correcciones Críticas de Datos y Consistencia (P0)
- [ ] **Persistencia Explícita de `producto_id`:** En SQLite `ventas_pendientes.items_json` y en `ItemCarrito.fromJson`, garantizar que el identificador del producto y de la presentación viajen explícitamente para que la sincronización con Supabase no inserte items huérfanos con `producto_id = NULL`.
- [ ] **Unificación de Configuración Empresarial:** Eliminar la referencia a la tabla no existente `perfil_negocio` en [ServicioConfiguracion](file:///home/jhonataningesis/Documentos/Proyectos/BiPenc/BiPenc/lib/servicios/supabase/servicio_configuracion.dart) y estandarizar el uso de `public.empresa_config`.
- [ ] **Corrección del Descuento de Stock en RPC Cloud:** Modificar [021_insert_venta_with_items_rpc.sql](file:///home/jhonataningesis/Documentos/Proyectos/BiPenc/BiPenc/supabase_migrations/021_insert_venta_with_items_rpc.sql) para que el descuento en la nube reste de `public.stocks` usando la presentación y factor de conversión, respetando el Manifiesto BiPenc.

### 🟡 Fase 2: Trazabilidad y Seguridad Transaccional (P1)
- [ ] **Vinculación Explícita de Venta a Turno (`caja_turno_id`):** Agregar la columna foránea `caja_turno_id` tanto en `ventas_pendientes` (SQLite) como en `public.ventas` (Supabase). Esto elimina el cálculo heurístico por timestamp y blinda la trazabilidad contable.
- [ ] **Soporte Offline Completo para Pedidos Mayoristas:** Crear las tablas locales `order_lists` y `order_list_items` en SQLite para permitir que los preventistas tomen pedidos en almacén o mostrador aun cuando se caiga la conexión a internet.
- [ ] **Aplicación de Hardening en Producción:** Ejecutar y consolidar la migración [025_security_hardening.sql](file:///home/jhonataningesis/Documentos/Proyectos/BiPenc/BiPenc/supabase_migrations/025_security_hardening.sql) que exige rol `ADMIN` para la función `reset_ventas()`.

### 🟢 Fase 3: Capacidades Avanzadas de Operación (P2)
- [ ] **Gestión de Múltiples Depósitos / Almacenes:** Ampliar el selector de depósito en la pantalla de caja para permitir vender desde "Almacén Principal", "Mostrador" o "Bodega Secundaria".
- [ ] **Control de Devoluciones y Notas de Crédito:** Flujo formal para emitir notas de crédito electrónicas vinculadas a la boleta/factura original al anular una venta.
- [ ] **Alertas de Stock Crítico y Sugerencia de Compras:** Notificación automática en el tablero administrativo cuando las presentaciones menores alcancen el umbral de reorden.
- [ ] **Exportación Fiscal y Reportes Contables:** Generación de resúmenes de ventas en Excel / PDF agrupados por turno o rango de fechas para el contador.

---

## 📌 Guía de Consulta de Diagramas de Proceso

Para ver el flujo paso a paso de cada uno de estos conceptos, consulta los diagramas BPMN en Obsidian:
- **Flujo General:** [00_macroproceso_global.md](./00_macroproceso_global.md)
- **Arranque e Inicio:** [01_arranque_sistema.md](./01_arranque_sistema.md)
- **Seguridad y Sesión:** [02_autenticacion_sesion.md](./02_autenticacion_sesion.md)
- **Turnos y Arqueo:** [04_turnos_caja.md](./04_turnos_caja.md)
- **Catálogo y Presentaciones:** [05_registro_productos.md](./05_registro_productos.md)
- **Ventas y Fraccionamiento:** [06_venta_mostrador.md](./06_venta_mostrador.md)
- **Facturación e Impresión:** [07_cobro_facturacion.md](./07_cobro_facturacion.md)
- **Sincronización:** [08_sincronizacion_offline.md](./08_sincronizacion_offline.md)
