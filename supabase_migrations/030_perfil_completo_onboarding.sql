-- Migración 030: Campos completos de perfil para onboarding obligatorio
-- Proyecto: Exclusividades Jean Claudio (OmniRetail Suite)

ALTER TABLE public.perfiles
  ADD COLUMN IF NOT EXISTS fecha_nacimiento date,
  ADD COLUMN IF NOT EXISTS telefono text,
  ADD COLUMN IF NOT EXISTS foto_url text,
  ADD COLUMN IF NOT EXISTS device_id text,
  ADD COLUMN IF NOT EXISTS perfil_completado boolean NOT NULL DEFAULT false;

-- Política RLS explícita para que cada usuario autenticado pueda actualizar su propio perfil
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'perfiles' AND policyname = 'perfiles_update_own'
  ) THEN
    CREATE POLICY perfiles_update_own ON public.perfiles
      FOR UPDATE TO authenticated
      USING (auth.uid() = id)
      WITH CHECK (auth.uid() = id);
  END IF;
END$$;
