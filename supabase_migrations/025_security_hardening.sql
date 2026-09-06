-- 025_security_hardening.sql
-- Refuerzo de seguridad para evitar escalamiento de privilegios y borrado no autorizado de ventas

-- 1. Hardening de reset_ventas: Exigir rol ADMIN de forma obligatoria
CREATE OR REPLACE FUNCTION public.reset_ventas()
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
  -- Validar que el usuario que ejecuta sea administrador
  IF NOT public.is_admin() THEN
    RAISE EXCEPTION 'Acceso denegado: Solo administradores pueden ejecutar el reset de ventas.'
      USING ERRCODE = '42501';
  END IF;

  -- Limpia tablas transaccionales
  IF to_regclass('public.venta_items') IS NOT NULL THEN
    TRUNCATE TABLE public.venta_items CASCADE;
  END IF;

  IF to_regclass('public.ventas') IS NOT NULL THEN
    TRUNCATE TABLE public.ventas CASCADE;
  END IF;

  IF to_regclass('public.correlativos') IS NOT NULL THEN
    UPDATE public.correlativos SET last = 0, updated_at = now();
  END IF;
END;
$$;

-- 2. Trigger para prevenir auto-escalamiento de rol en perfiles
CREATE OR REPLACE FUNCTION public.prevent_role_escalation()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
  -- Si el rol está cambiando y el usuario NO es admin, abortar
  IF NEW.rol IS DISTINCT FROM OLD.rol THEN
    IF NOT public.is_admin() THEN
      RAISE EXCEPTION 'Acceso denegado: No tienes permisos para modificar el rol de usuario.'
        USING ERRCODE = '42501';
    END IF;
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_prevent_role_escalation ON public.perfiles;
CREATE TRIGGER trg_prevent_role_escalation
BEFORE UPDATE ON public.perfiles
FOR EACH ROW
EXECUTE FUNCTION public.prevent_role_escalation();
