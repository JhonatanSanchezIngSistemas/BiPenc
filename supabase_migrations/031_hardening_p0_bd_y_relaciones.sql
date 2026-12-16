-- Migración 031: Hardening P0 de Base de Datos, RLS, Constraints y Relaciones
-- Resuelve: AUD-B-001, AUD-B-002, AUD-B-004, AUD-C-003, AUD-X-003 (nivel BD) y FKs por SKU

-- 1. Funciones de autorización unificadas (fuente de verdad: public.perfiles)
CREATE OR REPLACE FUNCTION public.is_admin()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.perfiles p
    WHERE p.id = auth.uid()
      AND upper(coalesce(p.estado, '')) = 'ACTIVO'
      AND upper(coalesce(p.rol, '')) IN ('ADMIN', 'SERVER')
  );
$$;

CREATE OR REPLACE FUNCTION public.es_staff_activo()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.perfiles p
    WHERE p.id = auth.uid()
      AND upper(coalesce(p.estado, '')) = 'ACTIVO'
      AND upper(coalesce(p.rol, '')) IN ('ADMIN', 'SERVER', 'VENTAS', 'USER')
  );
$$;

REVOKE ALL ON FUNCTION public.is_admin() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.is_admin() TO authenticated;
REVOKE ALL ON FUNCTION public.es_staff_activo() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.es_staff_activo() TO authenticated;

-- 2. Blindaje de public.perfiles (AUD-B-001)
ALTER TABLE public.perfiles ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS perfiles_delete_policy ON public.perfiles;
DROP POLICY IF EXISTS perfiles_insert_policy ON public.perfiles;
DROP POLICY IF EXISTS perfiles_select_policy ON public.perfiles;
DROP POLICY IF EXISTS perfiles_update_policy ON public.perfiles;
DROP POLICY IF EXISTS perfiles_update_own ON public.perfiles;

CREATE POLICY perfiles_select_propio_o_admin ON public.perfiles
  FOR SELECT TO authenticated
  USING (id = auth.uid() OR public.is_admin());

CREATE POLICY perfiles_insert_solo_admin ON public.perfiles
  FOR INSERT TO authenticated
  WITH CHECK (public.is_admin());

CREATE POLICY perfiles_delete_solo_admin ON public.perfiles
  FOR DELETE TO authenticated
  USING (public.is_admin());

CREATE POLICY perfiles_update_propio_o_admin ON public.perfiles
  FOR UPDATE TO authenticated
  USING ((id = auth.uid() AND upper(coalesce(estado, '')) = 'ACTIVO') OR public.is_admin())
  WITH CHECK ((id = auth.uid() AND upper(coalesce(estado, '')) = 'ACTIVO') OR public.is_admin());

CREATE OR REPLACE FUNCTION public.proteger_campos_sensibles_perfil()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
BEGIN
  -- Permitir cambios completos desde consola SQL / service_role o un ADMIN activo
  IF current_user IN ('postgres', 'supabase_admin', 'service_role') OR public.is_admin() THEN
    RETURN NEW;
  END IF;

  IF NEW.rol IS DISTINCT FROM OLD.rol THEN
    RAISE EXCEPTION 'No tienes permiso para modificar el rol';
  END IF;
  IF NEW.estado IS DISTINCT FROM OLD.estado THEN
    RAISE EXCEPTION 'No tienes permiso para modificar el estado de la cuenta';
  END IF;
  IF NEW.dni IS DISTINCT FROM OLD.dni THEN
    RAISE EXCEPTION 'No tienes permiso para modificar el DNI';
  END IF;
  IF NEW.pin_hash IS DISTINCT FROM OLD.pin_hash THEN
    RAISE EXCEPTION 'No tienes permiso para modificar pin_hash directamente';
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_proteger_campos_sensibles_perfil ON public.perfiles;
CREATE TRIGGER trg_proteger_campos_sensibles_perfil
  BEFORE UPDATE ON public.perfiles
  FOR EACH ROW
  EXECUTE FUNCTION public.proteger_campos_sensibles_perfil();

-- 3. Productos: política de escritura alineada a public.is_admin()
DROP POLICY IF EXISTS productos_modify_admin ON public.productos;
CREATE POLICY productos_modify_admin ON public.productos
  FOR ALL TO authenticated
  USING (public.is_admin())
  WITH CHECK (public.is_admin());

-- Relaciones faltantes por SKU (sin romper datos existentes)
DELETE FROM public.stocks s
WHERE NOT EXISTS (SELECT 1 FROM public.productos p WHERE p.sku = s.sku);

DELETE FROM public.producto_codigos pc
WHERE NOT EXISTS (SELECT 1 FROM public.productos p WHERE p.sku = pc.producto_sku);

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'fk_stocks_producto_sku') THEN
    ALTER TABLE public.stocks
      ADD CONSTRAINT fk_stocks_producto_sku
      FOREIGN KEY (sku) REFERENCES public.productos(sku) ON UPDATE CASCADE ON DELETE CASCADE;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'fk_producto_codigos_sku') THEN
    ALTER TABLE public.producto_codigos
      ADD CONSTRAINT fk_producto_codigos_sku
      FOREIGN KEY (producto_sku) REFERENCES public.productos(sku) ON UPDATE CASCADE ON DELETE CASCADE;
  END IF;
END$$;

-- 4. Ventas: permitir Notas de Venta ('NV' / '00') y blindar UPDATE/anulación solo a ADMIN (AUD-B-002, AUD-X-003)
ALTER TABLE public.ventas DROP CONSTRAINT IF EXISTS ventas_tipo_comprobante_cod_chk;
ALTER TABLE public.ventas
  ADD CONSTRAINT ventas_tipo_comprobante_cod_chk
  CHECK (tipo_comprobante_cod = ANY (ARRAY['00'::text, '01'::text, '03'::text, '07'::text, '08'::text, 'NV'::text]));

DROP POLICY IF EXISTS ventas_owner_policy ON public.ventas;
CREATE POLICY ventas_select_staff ON public.ventas
  FOR SELECT TO authenticated
  USING (public.es_staff_activo());

CREATE POLICY ventas_insert_staff ON public.ventas
  FOR INSERT TO authenticated
  WITH CHECK (public.es_staff_activo());

CREATE POLICY ventas_update_solo_admin ON public.ventas
  FOR UPDATE TO authenticated
  USING (public.is_admin())
  WITH CHECK (public.is_admin());

-- 5. Order Lists (Pedidos Web): permitir lectura y despacho al staff activo (AUD-C-003)
DROP POLICY IF EXISTS vendedor_ve_sus_pedidos ON public.order_lists;
CREATE POLICY vendedor_ve_sus_pedidos ON public.order_lists
  FOR SELECT TO authenticated
  USING (
    public.is_admin()
    OR (
      public.es_staff_activo()
      AND (
        alias_vendedor = (SELECT alias FROM public.perfiles WHERE id = auth.uid() LIMIT 1)
        OR upper(coalesce(origen, '')) = 'WEB'
        OR upper(coalesce(alias_vendedor, '')) IN ('WEB', 'TIENDA')
      )
    )
  );

DROP POLICY IF EXISTS vendedor_actualiza_sus_pedidos ON public.order_lists;
CREATE POLICY vendedor_actualiza_sus_pedidos ON public.order_lists
  FOR UPDATE TO authenticated
  USING (
    public.is_admin()
    OR (
      public.es_staff_activo()
      AND (
        alias_vendedor = (SELECT alias FROM public.perfiles WHERE id = auth.uid() LIMIT 1)
        OR upper(coalesce(origen, '')) = 'WEB'
        OR upper(coalesce(alias_vendedor, '')) IN ('WEB', 'TIENDA')
      )
    )
  )
  WITH CHECK (public.es_staff_activo());

-- 6. Correlativos y Auditoría (AUD-B-004)
ALTER TABLE public.correlativos ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS authenticated_can_use_correlativos ON public.correlativos;

CREATE POLICY correlativos_select_staff ON public.correlativos
  FOR SELECT TO authenticated
  USING (public.es_staff_activo());

CREATE POLICY correlativos_write_admin ON public.correlativos
  FOR ALL TO authenticated
  USING (public.is_admin())
  WITH CHECK (public.is_admin());

ALTER TABLE IF EXISTS public.audit_log ENABLE ROW LEVEL SECURITY;
ALTER TABLE IF EXISTS public.audit_logs ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS audit_log_select_admin ON public.audit_log;
CREATE POLICY audit_log_select_admin ON public.audit_log
  FOR SELECT TO authenticated
  USING (public.is_admin());

DROP POLICY IF EXISTS audit_logs_select_admin ON public.audit_logs;
CREATE POLICY audit_logs_select_admin ON public.audit_logs
  FOR SELECT TO authenticated
  USING (public.is_admin());
