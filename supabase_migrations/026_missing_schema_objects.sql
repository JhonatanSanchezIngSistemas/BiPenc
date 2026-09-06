-- 026_missing_schema_objects.sql
-- Provee las tablas faltantes para OTA (app_versions), configuración de correlativos y buckets de storage.

BEGIN;

-- 1. Tabla para control de versiones y actualizaciones OTA
CREATE TABLE IF NOT EXISTS public.app_versions (
  id           uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  version_code text NOT NULL,
  version_name text,
  url_apk      text NOT NULL,
  sha256       text,
  changelog    text,
  es_critica   boolean NOT NULL DEFAULT false,
  created_at   timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_app_versions_created ON public.app_versions(created_at DESC);

ALTER TABLE public.app_versions ENABLE ROW LEVEL SECURITY;

CREATE POLICY "lectura_publica_app_versions"
  ON public.app_versions FOR SELECT
  TO authenticated, anon
  USING (true);

CREATE POLICY "admin_gestiona_app_versions"
  ON public.app_versions FOR ALL
  TO authenticated
  USING (public.is_admin())
  WITH CHECK (public.is_admin());

-- 2. Tabla de configuración de correlativos (espejo para frontend)
CREATE TABLE IF NOT EXISTS public.config_correlativos (
  id             uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  tipo_documento text NOT NULL,
  serie          text NOT NULL,
  ultimo_numero  integer NOT NULL DEFAULT 0,
  actualizado_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT uq_config_corr_tipo_serie UNIQUE (tipo_documento, serie)
);

ALTER TABLE public.config_correlativos ENABLE ROW LEVEL SECURITY;

CREATE POLICY "lectura_config_correlativos"
  ON public.config_correlativos FOR SELECT
  TO authenticated
  USING (true);

CREATE POLICY "admin_modifica_config_correlativos"
  ON public.config_correlativos FOR ALL
  TO authenticated
  USING (public.is_admin())
  WITH CHECK (public.is_admin());

-- 3. Buckets de Storage para Productos y Avatares
INSERT INTO storage.buckets (id, name, public)
VALUES 
  ('productos', 'productos', true),
  ('avatars', 'avatars', true)
ON CONFLICT (id) DO UPDATE SET public = true;

-- Políticas de Storage para Productos
CREATE POLICY "Lectura publica de imagenes de productos"
  ON storage.objects FOR SELECT
  TO authenticated, anon
  USING (bucket_id = 'productos');

CREATE POLICY "Usuarios autenticados suben imagenes de productos"
  ON storage.objects FOR INSERT
  TO authenticated
  WITH CHECK (bucket_id = 'productos');

CREATE POLICY "Usuarios autenticados actualizan imagenes de productos"
  ON storage.objects FOR UPDATE
  TO authenticated
  USING (bucket_id = 'productos');

-- Políticas de Storage para Avatares
CREATE POLICY "Lectura publica de avatares"
  ON storage.objects FOR SELECT
  TO authenticated, anon
  USING (bucket_id = 'avatars');

CREATE POLICY "Usuarios autenticados suben su avatar"
  ON storage.objects FOR INSERT
  TO authenticated
  WITH CHECK (bucket_id = 'avatars');

CREATE POLICY "Usuarios autenticados actualizan su avatar"
  ON storage.objects FOR UPDATE
  TO authenticated
  USING (bucket_id = 'avatars');

COMMIT;
