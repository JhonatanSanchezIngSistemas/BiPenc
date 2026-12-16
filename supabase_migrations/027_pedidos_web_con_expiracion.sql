-- 027_pedidos_web_con_expiracion.sql
-- Habilita pedidos desde catálogo web con caducidad automática de 2 horas y código corto.

BEGIN;

-- 1. Secuencia para códigos de pedido legibles (#JC-0101 en adelante)
CREATE SEQUENCE IF NOT EXISTS public.secuencia_codigo_pedido_web START 101;

-- 2. Columnas de control en order_lists
ALTER TABLE public.order_lists
  ADD COLUMN IF NOT EXISTS codigo_corto text,
  ADD COLUMN IF NOT EXISTS expira_at timestamptz,
  ADD COLUMN IF NOT EXISTS origen text DEFAULT 'TIENDA';

CREATE INDEX IF NOT EXISTS idx_order_lists_codigo_corto ON public.order_lists(codigo_corto);
CREATE INDEX IF NOT EXISTS idx_order_lists_expira_at ON public.order_lists(expira_at);

-- 3. Función RPC segura para registro desde catálogo web (anónimos o autenticados)
CREATE OR REPLACE FUNCTION public.registrar_pedido_web(
  p_cliente_nombre text,
  p_cliente_telefono text,
  p_items jsonb,
  p_total_estimado numeric,
  p_notas text DEFAULT ''
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_num int;
  v_codigo text;
  v_id uuid;
  v_expira timestamptz;
BEGIN
  -- Validaciones mínimas
  IF p_cliente_nombre IS NULL OR trim(p_cliente_nombre) = '' THEN
    RAISE EXCEPTION 'El nombre del cliente es obligatorio';
  END IF;

  IF p_items IS NULL OR jsonb_array_length(p_items) = 0 THEN
    RAISE EXCEPTION 'El pedido debe contener al menos un producto';
  END IF;

  SELECT nextval('public.secuencia_codigo_pedido_web') INTO v_num;
  v_codigo := 'JC-' || LPAD(v_num::text, 4, '0');
  v_expira := now() + interval '2 hours';

  INSERT INTO public.order_lists (
    id,
    cliente_nombre,
    cliente_telefono,
    items,
    total_estimado,
    monto_adelantado,
    estado,
    notas,
    codigo_corto,
    expira_at,
    origen,
    created_at,
    updated_at
  ) VALUES (
    gen_random_uuid(),
    trim(p_cliente_nombre),
    trim(COALESCE(p_cliente_telefono, '')),
    p_items,
    COALESCE(p_total_estimado, 0),
    0,
    'PENDIENTE',
    COALESCE(p_notas, ''),
    v_codigo,
    v_expira,
    'CATALOGO_WEB',
    now(),
    now()
  )
  RETURNING id INTO v_id;

  RETURN jsonb_build_object(
    'id', v_id,
    'codigo_corto', v_codigo,
    'expira_at', v_expira,
    'total', p_total_estimado
  );
END;
$$;

GRANT EXECUTE ON FUNCTION public.registrar_pedido_web TO anon, authenticated;

-- 4. Función de limpieza automática de pedidos caducados
CREATE OR REPLACE FUNCTION public.marcar_pedidos_expirados()
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_count integer;
BEGIN
  UPDATE public.order_lists
  SET estado = 'CANCELADO',
      updated_at = now()
  WHERE estado = 'PENDIENTE'
    AND expira_at IS NOT NULL
    AND expira_at < now();

  GET DIAGNOSTICS v_count = ROW_COUNT;
  RETURN v_count;
END;
$$;

GRANT EXECUTE ON FUNCTION public.marcar_pedidos_expirados TO authenticated;

COMMIT;
