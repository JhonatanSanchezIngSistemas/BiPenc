-- Migración 029: Soporte de Login por DNI / Alias y Email en Perfiles
-- Proyecto: Exclusividades Jean Claudio (OmniRetail Suite)

ALTER TABLE public.perfiles
  ADD COLUMN IF NOT EXISTS dni text,
  ADD COLUMN IF NOT EXISTS email text;

CREATE UNIQUE INDEX IF NOT EXISTS perfiles_dni_uidx
  ON public.perfiles (dni)
  WHERE dni IS NOT NULL AND dni <> '';

-- Sincronizar emails desde auth.users hacia public.perfiles cuando falten
UPDATE public.perfiles p
SET email = u.email
FROM auth.users u
WHERE p.id = u.id
  AND (p.email IS NULL OR p.email = '');

-- Función RPC segura para resolver DNI o alias -> correo de autenticación
CREATE OR REPLACE FUNCTION public.resolver_email_por_dni(p_identificador text)
RETURNS text
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_clean text := trim(coalesce(p_identificador, ''));
  v_email text;
BEGIN
  IF v_clean = '' THEN
    RETURN NULL;
  END IF;

  SELECT coalesce(nullif(p.email, ''), u.email)
    INTO v_email
  FROM public.perfiles p
  LEFT JOIN auth.users u ON u.id = p.id
  WHERE upper(coalesce(p.estado, '')) = 'ACTIVO'
    AND (
      p.dni = v_clean
      OR lower(p.alias) = lower(v_clean)
      OR lower(split_part(coalesce(nullif(p.email, ''), u.email), '@', 1)) = lower(v_clean)
    )
  LIMIT 1;

  RETURN v_email;
END;
$$;

REVOKE ALL ON FUNCTION public.resolver_email_por_dni(text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.resolver_email_por_dni(text) TO anon, authenticated;
