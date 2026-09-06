-- Supabase Schema Dump (Generated from Metadata)
-- Project: BiPenc
-- Date: 2026-04-02

-- Core Products Table
CREATE TABLE public.productos (
    sku text PRIMARY KEY,
    id uuid DEFAULT gen_random_uuid(),
    nombre text NOT NULL,
    marca text,
    categoria text,
    precio_base numeric DEFAULT 0,
    precio_mayorista numeric DEFAULT 0,
    precio_especial numeric DEFAULT 0,
    costo_cpp numeric DEFAULT 0, -- Costo Promedio Ponderado
    margen_minimo numeric DEFAULT 0.10, -- Margen mínimo (10%)
    status text DEFAULT 'ACTIVO',
    estado public.estado_producto DEFAULT 'PENDIENTE',
    created_at timestamptz DEFAULT now(),
    updated_at timestamptz DEFAULT now()
);

-- SKU Aliases (Multiple barcodes per product)
CREATE TABLE public.sku_aliases (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    sku_original text REFERENCES public.productos(sku),
    codigo_alias text UNIQUE NOT NULL,
    descripcion text,
    created_at timestamptz DEFAULT now()
);

-- Depositories (Physical locations)
CREATE TABLE public.depositos (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    nombre text UNIQUE NOT NULL,
    tipo text NOT NULL, -- 'TIENDA', 'ALMACEN', 'MERMA'
    created_at timestamptz DEFAULT now()
);

-- Multi-depository Stock
CREATE TABLE public.stocks (
    sku text REFERENCES public.productos(sku),
    deposito_id uuid REFERENCES public.depositos(id),
    cantidad integer DEFAULT 0,
    updated_at timestamptz DEFAULT now(),
    PRIMARY KEY (sku, deposito_id)
);

-- Categories (Architecture v2)
CREATE TABLE public.categories (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    name text NOT NULL,
    is_active boolean DEFAULT true,
    created_at timestamptz DEFAULT now()
);

-- Brands (Architecture v2)
CREATE TABLE public.brands (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    name text NOT NULL,
    is_active boolean DEFAULT true,
    created_at timestamptz DEFAULT now()
);

-- Product Presentations (Architecture v2)
CREATE TABLE public.product_presentations (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    product_id uuid REFERENCES public.products(id),
    sku_code text NOT NULL,
    price_1 numeric DEFAULT 0, -- Público
    price_2 numeric DEFAULT 0, -- Mayorista
    price_3 numeric DEFAULT 0, -- Distribuidor
    conversion_factor numeric DEFAULT 1,
    parent_presentation_id uuid REFERENCES public.product_presentations(id),
    is_active boolean DEFAULT true
);

-- User Profiles
CREATE TABLE public.perfiles (
    id uuid PRIMARY KEY DEFAULT auth.uid(),
    nombre text NOT NULL,
    apellido text NOT NULL,
    alias text UNIQUE NOT NULL,
    rol public.rol_usuario DEFAULT 'USER',
    pin_acceso text, -- PIN 4 dígitos
    estado text DEFAULT 'ACTIVO',
    created_at timestamptz DEFAULT now()
);

-- Sales Headers
CREATE TABLE public.ventas (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    correlativo text UNIQUE NOT NULL,
    fecha timestamptz DEFAULT now(),
    total numeric NOT NULL,
    alias_vendedor text REFERENCES public.perfiles(alias),
    tipo_comprobante_cod text CHECK (tipo_comprobante_cod IN ('01', '03')), -- 01=Factura, 03=Boleta
    estado_sunat text DEFAULT 'PENDIENTE',
    anulado boolean DEFAULT false,
    created_at timestamptz DEFAULT now()
);

-- Sales Items
CREATE TABLE public.venta_items (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    venta_id uuid REFERENCES public.ventas(id),
    producto_id text,
    presentacion_id text,
    cantidad numeric NOT NULL,
    precio_unitario numeric NOT NULL,
    subtotal numeric NOT NULL,
    precio_override numeric,
    created_at timestamptz DEFAULT now()
);
