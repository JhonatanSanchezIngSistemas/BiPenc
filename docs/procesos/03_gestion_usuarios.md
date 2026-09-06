---
id: P-03
title: "Creación e Invitación de Usuarios"
tipo: proceso
diagrama: "[[diagramas/03_gestion_usuarios.bpmn]]"
tags:
  - proceso
  - administracion
  - rls
  - usuarios
---

# P-03: Creación e Invitación de Usuarios

Alta de colaboradores mediante Supabase Edge Functions con Service Role y validación estricta de privilegios de Admin.

---

## 🧭 Relaciones en el Grafo de Procesos

| Flujo | Referencia |
|---|---|
| **⬅️ Proceso Anterior** | [[02_autenticacion_sesion]] |
| **➡️ Proceso Siguiente** | Fin de Secuencia |
| **🔗 Procesos Vinculados** | [[12_configuracion_empresa]] |
| **📚 Lógica Canónica** | [[logica_negocio_y_roadmap]] |

---

## 📐 Diagrama BPMN Interactivo

> [!TIP]
> Puedes abrir directamente el archivo gráfico nativo en [[diagramas/03_gestion_usuarios.bpmn]] para navegar con zoom y lienzo completo.

![[diagramas/03_gestion_usuarios.bpmn]]

---

## 🛠️ Especificación Técnica & Reglas
### Clases y Archivos Involucrados
- **Frontend UI:** [TabUsuarios](file:///home/jhonataningesis/Documentos/Proyectos/BiPenc/BiPenc/lib/modulos/administracion/componentes/tab_usuarios.dart) dentro de [PantallaTableroAdmin](file:///home/jhonataningesis/Documentos/Proyectos/BiPenc/BiPenc/lib/modulos/administracion/pantalla_tablero_admin.dart).
- **Backend Serviceless:** Supabase Edge Function `admin_invitar_usuario/index.ts`.
- **Base de Datos:** Tabla `public.perfiles` con políticas RLS y trigger `trg_prevent_role_escalation`.

### Reglas de Negocio y Seguridad
1. **Nunca exponer la Service Role Key:** La clave de servicio nunca reside en la app móvil/desktop. La Edge Function valida el JWT del usuario llamante y verifica `is_admin() = true` antes de utilizar privilegios de superadministrador.
2. **Hardening contra Escalamiento:** El trigger `trg_prevent_role_escalation` en [025_security_hardening.sql](file:///home/jhonataningesis/Documentos/Proyectos/BiPenc/BiPenc/supabase_migrations/025_security_hardening.sql) aborta cualquier query `UPDATE public.perfiles SET rol = 'ADMIN'` proveniente de un usuario que no sea ya un administrador acreditado.
