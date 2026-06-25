# Playbooks de Operación y Respuesta a Incidentes (BiPenc POS)

Este documento define los protocolos estandarizados de resolución para los escenarios de fallo más críticos que pueden presentarse en el entorno de producción (mostrador minorista). El objetivo es garantizar la integridad operativa, la consistencia transaccional (offline-first) y la seguridad del sistema.

---

## Escenario 1: Pérdida total de internet en hora punta con acumulación en `sync_queue_v2`

**Síntomas**
- El indicador de estado de red en la interfaz del punto de venta (POS) marca "Offline".
- Las ventas continúan procesándose localmente sin errores visibles para el cajero.
- La tabla de sincronización local (`sync_queue_v2` en SQLite) muestra un incremento rápido de registros encolados pendientes de transmisión hacia Supabase.
- Posible degradación marginal en el rendimiento de lectura si la cola supera los 5,000 registros sin optimización de índices.

**Causa Probable**
- Caída del ISP (Proveedor de Servicios de Internet) local en el establecimiento.
- Falla en el hardware de red físico (router/modem desconectado o reiniciado).
- Caída o latencia extrema en los servidores de Supabase que obliga al `HttpClient` a agotar el tiempo de espera (Timeout) y retener las peticiones localmente.

**Verificación**
1. Comprobar la conexión física del dispositivo POS (cable Ethernet o señal Wi-Fi).
2. Ejecutar un ping externo (`ping 8.8.8.8`) para descartar fallos de DNS o pérdida absoluta de paquetes.
3. Consultar la tabla SQLite local: `SELECT COUNT(*) FROM sync_queue_v2 WHERE sync_status = 'pending';` para evaluar el volumen del backlog.

**Acción Correctiva**
1. **Contención:** Instruir a los operadores de caja para que continúen las ventas normales. El sistema BiPenc está diseñado con arquitectura *Offline-First* y la lógica de negocio soporta facturación sin red.
2. **Restauración de Red:** Reiniciar equipos de red locales o activar red de contingencia (ej. tethering celular 4G/5G) si la caída del ISP se prolonga.
3. **Sincronización Controlada:** Una vez restablecida la conexión, el `servicio_sincronizacion.dart` detectará automáticamente la red. *Precaución:* Si el backlog supera los 1000 registros, monitorear la consola para asegurar que la sincronización se realice por lotes (batch processing) evitando el límite de la API de Supabase o bloqueos del hilo principal de Flutter.
4. **Validación:** Verificar que el conteo en `sync_queue_v2` llegue a cero (`0`) y que los registros aparezcan correctamente insertados en Supabase.

---

## Escenario 2: Error de llave duplicada Postgres 23505 al resincronizar

**Síntomas**
- El log del sistema o la consola de Supabase (Postgres) arroja el error `duplicate key value violates unique constraint` (Error 23505).
- Registros específicos en `sync_queue_v2` se quedan atascados en un bucle de reintentos infinito, consumiendo recursos y bloqueando la sincronización de registros posteriores (Head-of-line blocking).

**Causa Probable**
- Una solicitud HTTP de sincronización (`POST` o `INSERT`) previa llegó al servidor de Supabase y fue procesada con éxito, pero la respuesta de éxito (`200 OK` / `201 Created`) no llegó de vuelta a la aplicación BiPenc debido a una interrupción abrupta de la red.
- En el siguiente intento de conexión, BiPenc asume que el registro nunca se envió y vuelve a intentar el `INSERT` del mismo ID UUID/Local, colisionando con el registro ya existente en la base de datos remota.

**Verificación**
1. Identificar el `id` o `uuid` del registro atascado en la tabla local `sync_queue_v2`.
2. Realizar una consulta en Supabase (`SELECT id FROM tabla_destino WHERE id = 'uuid_sospechoso';`).
3. Confirmar que el registro efectivamente ya existe en el servidor remoto con los datos correctos.

**Acción Correctiva**
1. **Mitigación Inmediata:** Si el registro ya existe en el servidor y es idéntico al local, marcar manualmente el registro en la cola SQLite local como completado o sincronizado: `UPDATE sync_queue_v2 SET sync_status = 'synced' WHERE id = 'uuid_sospechoso';`.
2. **Resolución a nivel de Código (Arquitectura):** Modificar la lógica del repositorio en Flutter para que en lugar de ejecutar un `INSERT` directo, utilice sentencias `UPSERT` (en Supabase `upsert()`) basándose en el UUID principal. De esta manera, si el registro existe, simplemente se actualiza de manera idempotente sin disparar el error 23505.
3. **Auditoría:** Revisar si existen transacciones huérfanas en facturas o inventario (Stock Dual) que dependan de este registro.

---

## Escenario 3: Intentos de bypass del GoRouter por inyección de URL

**Síntomas**
- Identificación de logs (en el servidor o consola local) de intentos de acceso directo a rutas protegidas (ej. `/admin/caja`, `/configuracion_avanzada`).
- (En entorno Web o Desktop manipulado) un usuario con rol "Cajero" intenta cambiar la URL en el navegador o modificar el estado de la aplicación para forzar el enrutamiento a pantallas de privilegios elevados.

**Causa Probable**
- El usuario (o un atacante interno) conoce o adivina las rutas definidas en el sistema y manipula la barra de direcciones (Web) o los argumentos de inicio (Desktop/Deep Links) para evadir el flujo de inicio de sesión o la validación de roles en la UI.
- Falta de guardias de navegación (Route Guards) a nivel del enrutador.

**Verificación**
1. Simular el escenario de ataque: Iniciar sesión con un usuario de privilegios bajos (Cajero).
2. Intentar navegar forzadamente llamando a `context.go('/admin/caja')` o inyectando la ruta en la barra de URL (si compila para Web).
3. Comprobar si la pantalla restringida se renderiza de manera exitosa o revela información sensible antes de fallar.

**Acción Correctiva**
1. **Implementar Redirect Guards:** En la configuración de `GoRouter`, establecer una función `redirect` global. Esta función debe ejecutarse en *cada* cambio de ruta.
2. **Validación de Sesión y Roles:** Dentro del `redirect`, verificar el estado del proveedor de autenticación. 
   - Si la ruta requiere autenticación y el usuario no está logueado ➡️ Redirigir a `/login`.
   - Si la ruta requiere rol `ADMIN` y el usuario actual es `CAJERO` ➡️ Redirigir a `/home` o mostrar una pantalla de `/acceso_denegado`.
3. **Arquitectura Zero-Trust en Repositorios:** Nunca confiar únicamente en el bloqueo de la UI. Asegurarse de que el acceso a datos subyacentes esté protegido por Row Level Security (RLS) en Supabase para que, incluso si el atacante logra el bypass de GoRouter, las consultas devuelvan errores `401 Unauthorized` o `403 Forbidden` al intentar leer/escribir datos protegidos.
