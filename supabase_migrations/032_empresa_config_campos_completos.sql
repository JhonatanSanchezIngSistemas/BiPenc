-- Migración 032: Completar columnas de public.empresa_config alineadas a BusinessProfile
ALTER TABLE public.empresa_config
  ADD COLUMN IF NOT EXISTS nombre_comercial text,
  ADD COLUMN IF NOT EXISTS celular text,
  ADD COLUMN IF NOT EXISTS email text,
  ADD COLUMN IF NOT EXISTS moneda text DEFAULT 'PEN',
  ADD COLUMN IF NOT EXISTS caja_enabled boolean DEFAULT true,
  ADD COLUMN IF NOT EXISTS igv_rate numeric DEFAULT 0.18;

UPDATE public.empresa_config
SET
  nombre_comercial = COALESCE(NULLIF(nombre_comercial, ''), 'Exclusividades Jean Claudio'),
  celular = COALESCE(NULLIF(celular, ''), telefono, '979 762 254'),
  moneda = COALESCE(NULLIF(moneda, ''), 'PEN'),
  caja_enabled = COALESCE(caja_enabled, true),
  igv_rate = COALESCE(igv_rate, 0.18)
WHERE id = 1;
