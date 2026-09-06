# Arquitectura de Procesos de Negocio — BiPenc POS & Inventario

Este directorio contiene la especificación formal de todos los flujos y procesos del sistema **BiPenc**, modelados bajo el estándar **BPMN 2.0** para su visualización y análisis interactivo en **Obsidian** (utilizando el plugin `bpmn.io` / `obsidian-bpmn-plugin`).

> [!IMPORTANT]
> **Documento Estratégico:** Antes de modificar cualquier flujo o código, consulta [[logica_negocio_y_roadmap]] para conocer las reglas canónicas inquebrantables de negocio y las fases de desarrollo planificadas.

---

## 📂 Organización de Archivos (Separación Limpia)

Los procesos están desacoplados para optimizar el **Grafo de Obsidian** y la lectura:
- 📁 **`diagramas/`**: Archivos `.bpmn` nativos (XML puro estándar BPMN 2.0 calibrados con cuadrícula matemática `bpmn-auto-layout`).
- 📄 **`*.md`**: Notas conceptuales con Frontmatter YAML, etiquetas temáticas (`tags`), enlaces bidireccionales (`[[wikilinks]]`), especificación técnica de base de datos/código y el visor interactivo incrustado mediante `![[diagramas/nombre.bpmn]]`.

---

## 🗺️ Mapa de Procesos y Conexiones

| ID | Proceso / Subproceso | Categoría | Enlace Nota | Diagrama BPMN Nativo |
|---|---|---|---|---|
| **P-00** | **Macroproceso Central BiPenc** | Orquestación | [[00_macroproceso_global]] | [[diagramas/00_macroproceso_global.bpmn]] |
| **P-01** | **Arranque e Inicialización del Sistema** | Sistema / Core | [[01_arranque_sistema]] | [[diagramas/01_arranque_sistema.bpmn]] |
| **P-02** | **Autenticación, Sesión y Bloqueo por Inactividad** | Seguridad | [[02_autenticacion_sesion]] | [[diagramas/02_autenticacion_sesion.bpmn]] |
| **P-03** | **Gestión e Invitación de Usuarios (Admin)** | Administración | [[03_gestion_usuarios]] | [[diagramas/03_gestion_usuarios.bpmn]] |
| **P-04** | **Ciclo de Turnos de Caja (Apertura, Arqueo, Cierre)** | Operación POS | [[04_turnos_caja]] | [[diagramas/04_turnos_caja.bpmn]] |
| **P-05** | **Alta y Gestión de Productos (Presentaciones y Stock)** | Inventario | [[05_registro_productos]] | [[diagramas/05_registro_productos.bpmn]] |
| **P-06** | **Venta en Mostrador, Carritos y Fraccionamiento** | Operación POS | [[06_venta_mostrador]] | [[diagramas/06_venta_mostrador.bpmn]] |
| **P-07** | **Cobro, Desglose Fiscal e Impresión ESC/POS** | Facturación | [[07_cobro_facturacion]] | [[diagramas/07_cobro_facturacion.bpmn]] |
| **P-08** | **Sincronización Offline-First (Waterfall & Daemon)** | Integración Cloud | [[08_sincronizacion_offline]] | [[diagramas/08_sincronizacion_offline.bpmn]] |
| **P-09** | **Gestión de Pedidos Mayoristas (Order Lists)** | Comercial | [[09_pedidos_mayoristas]] | [[diagramas/09_pedidos_mayoristas.bpmn]] |
| **P-10** | **Historial de Boletas, Reimpresión y Anulaciones** | Post-Venta | [[10_comprobantes_anulacion]] | [[diagramas/10_comprobantes_anulacion.bpmn]] |
| **P-11** | **Configuración de Hardware (Ticketera e Impresora)** | Hardware / I/O | [[11_configuracion_hardware]] | [[diagramas/11_configuracion_hardware.bpmn]] |
| **P-12** | **Configuración Empresarial, Series SUNAT y Reseteo** | Configuración | [[12_configuracion_empresa]] | [[diagramas/12_configuracion_empresa.bpmn]] |

---

## 🕸️ Cómo explorar en la Vista de Grafo de Obsidian (Graph View)

1. Abre Obsidian y presiona `Ctrl + G` (o haz clic en el ícono de **Vista de Grafo** en la barra lateral).
2. Verás a [[00_macroproceso_global]] y [[logica_negocio_y_roadmap]] como nodos centrales (**Hubs**).
3. Cada proceso está interconectado con su predecesor (`⬅️`), su sucesor (`➡️`) y sus dependencias técnicas (`🔗`).
4. Puedes filtrar por etiquetas en el grafo:
   - `#pos`: Resalta el ciclo de mostrador (Caja, Venta, Cobro, Comprobantes).
   - `#seguridad`: Resalta Autenticación, Bloqueo de sesión y Gestión de usuarios.
   - `#inventario`: Resalta Registro de productos, Despiece/Fraccionamiento y Almacenes.
   - `#offline-first`: Resalta la resiliencia entre SQLite y Supabase Cloud.
