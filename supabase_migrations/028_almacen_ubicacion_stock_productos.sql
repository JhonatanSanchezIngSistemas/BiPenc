-- Migración 028: Soporte para Ubicación Física de Almacén, Contenedores/Cajas, Campañas y Stock Físico
-- Proyecto: Exclusividades Jean Claudio
-- Permite captura rápida de inventario físico en bodega (Piso, Caja/Contenedor, Campaña, Stock inicial)

ALTER TABLE public.productos 
ADD COLUMN IF NOT EXISTS piso_almacen TEXT DEFAULT 'Piso 3',
ADD COLUMN IF NOT EXISTS caja_contenedor TEXT,
ADD COLUMN IF NOT EXISTS campana_temporada TEXT,
ADD COLUMN IF NOT EXISTS stock_actual INTEGER NOT NULL DEFAULT 0;

-- Índices para búsqueda veloz por ubicación y picking de almacén
CREATE INDEX IF NOT EXISTS idx_productos_caja_contenedor 
ON public.productos (caja_contenedor) 
WHERE caja_contenedor IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_productos_campana_temporada 
ON public.productos (campana_temporada) 
WHERE campana_temporada IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_productos_estado_borrador 
ON public.productos (estado) 
WHERE estado = 'BORRADOR';

COMMENT ON COLUMN public.productos.piso_almacen IS 'Nivel o piso de la tienda/almacén (ej. Piso 3, Almacén Central)';
COMMENT ON COLUMN public.productos.caja_contenedor IS 'Identificador físico de la caja o bulto (ej. Caja #12, Bulto B-04)';
COMMENT ON COLUMN public.productos.campana_temporada IS 'Campaña comercial asociada (ej. Halloween, Navidad, Verano 2026)';
COMMENT ON COLUMN public.productos.stock_actual IS 'Unidades físicas contabilizadas en inventario';
