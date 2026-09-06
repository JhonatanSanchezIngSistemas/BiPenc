---
id: P-02
title: "Autenticación, Sesión y Bloqueo por Inactividad"
tipo: proceso
diagrama: "[[diagramas/02_autenticacion_sesion.bpmn]]"
tags:
  - proceso
  - seguridad
  - auth
  - session
---

# P-02: Autenticación, Sesión y Bloqueo por Inactividad

Login online/offline, aislamiento de roles (ADMIN/CAJERO), timer de 15 minutos y desbloqueo seguro biométrico/PIN.

---

## 🧭 Relaciones en el Grafo de Procesos

| Flujo | Referencia |
|---|---|
| **⬅️ Proceso Anterior** | [[01_arranque_sistema]] |
| **➡️ Proceso Siguiente** | [[04_turnos_caja]] |
| **🔗 Procesos Vinculados** | [[03_gestion_usuarios]], [[logica_negocio_y_roadmap]] |
| **📚 Lógica Canónica** | [[logica_negocio_y_roadmap]] |

---

## 📐 Diagrama BPMN Interactivo

> [!TIP]
> Puedes abrir directamente el archivo gráfico nativo en [[diagramas/02_autenticacion_sesion.bpmn]] para navegar con zoom y lienzo completo.

![[diagramas/02_autenticacion_sesion.bpmn]]

---

## 🛠️ Especificación Técnica & Reglas
### Clases y Archivos Involucrados
- **UI:** [PantallaLogin](file:///home/jhonataningesis/Documentos/Proyectos/BiPenc/BiPenc/lib/modulos/autenticacion/pantalla_login.dart).
- **Lógica de Estado:** [GestorSesion](file:///home/jhonataningesis/Documentos/Proyectos/BiPenc/BiPenc/lib/servicios/gestor_sesion.dart).
- **Seguridad Criptográfica:** [ServicioCifrado](file:///home/jhonataningesis/Documentos/Proyectos/BiPenc/BiPenc/lib/servicios/servicio_cifrado.dart).
- **Servicio Remoto:** [ServicioSesion](file:///home/jhonataningesis/Documentos/Proyectos/BiPenc/BiPenc/lib/servicios/servicio_sesion.dart) conectando a Supabase GoTrue Auth.

### Reglas de Negocio Clave
1. **Doble Validación de Rol:** Tras autenticar en Supabase Auth, se consulta la tabla `public.perfiles`. Si el rol es `CAJERO`, las opciones de auditoría, reseteo de ventas y configuración empresarial quedan ocultas y protegidas a nivel de middleware/router.
2. **Inactividad Estricta:** Cualquier inactividad superior a 15 minutos (`_inactivityMinutes = 15`) dispara la bandera `_bloqueado = true` y oculta toda información financiera en pantalla.
3. **Validación BCrypt:** El PIN maestro administrativo no se almacena en texto plano; se valida mediante hash BCrypt con sal segura.
