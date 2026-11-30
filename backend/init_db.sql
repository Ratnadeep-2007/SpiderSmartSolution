-- SpiderSmart IMS: Consolidated Master Database Initialization Script
-- Target: Supabase / PostgreSQL 15+
-- Includes: Core Tables, Warehouse Management, Compliance RAG Engine, Full-Text & Vector Search, Initial Seed Data

-- 1. CLEANUP (Drop existing tables cleanly in reverse dependency order)
DROP TABLE IF EXISTS public.warehouse_bins CASCADE;
DROP TABLE IF EXISTS public.warehouse_shelves CASCADE;
DROP TABLE IF EXISTS public.warehouse_aisles CASCADE;
DROP TABLE IF EXISTS public.warehouse_zones CASCADE;
DROP TABLE IF EXISTS public.warehouses CASCADE;
DROP TABLE IF EXISTS public.compliance_queries CASCADE;
DROP TABLE IF EXISTS public.compliance_policies CASCADE;
DROP TABLE IF EXISTS public.scheduled_exports CASCADE;
DROP TABLE IF EXISTS public.auto_classification_rules CASCADE;
DROP TABLE IF EXISTS public.retention_policies CASCADE;
DROP TABLE IF EXISTS public.saved_searches CASCADE;
DROP TABLE IF EXISTS public.audit_logs CASCADE;
DROP TABLE IF EXISTS public.record_versions CASCADE;
DROP TABLE IF EXISTS public.inventory_records CASCADE;
DROP TABLE IF EXISTS public.record_type_fields CASCADE;
DROP TABLE IF EXISTS public.record_types CASCADE;
DROP TABLE IF EXISTS public.departments CASCADE;
DROP TABLE IF EXISTS public.entities CASCADE;
DROP TABLE IF EXISTS public.entity_types CASCADE;
DROP TABLE IF EXISTS public.locations CASCADE;
DROP TABLE IF EXISTS public.categories CASCADE;
DROP TABLE IF EXISTS public.tags CASCADE;
DROP TABLE IF EXISTS public.users CASCADE;

-- 2. EXTENSIONS
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS "vector";

-- 3. CORE & MASTER DATA TABLES

-- Users Table
CREATE TABLE public.users (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id TEXT UNIQUE,
    email TEXT UNIQUE NOT NULL,
    hashed_password TEXT NOT NULL,
    role TEXT NOT NULL,
    is_active BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    last_login TIMESTAMPTZ,
    expires_at TIMESTAMPTZ,
    scoped_filters JSONB
);

-- Record Types
CREATE TABLE public.record_types (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name TEXT UNIQUE NOT NULL,
    description TEXT,
    icon TEXT,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- Record Type Fields
CREATE TABLE public.record_type_fields (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    record_type_id UUID REFERENCES public.record_types(id) ON DELETE CASCADE NOT NULL,
    name TEXT NOT NULL,
    label TEXT NOT NULL,
    field_type TEXT NOT NULL,
    is_required BOOLEAN DEFAULT FALSE,
    default_value TEXT,
    validation_rules JSONB,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- Entity Types (Master Data)
CREATE TABLE public.entity_types (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name TEXT UNIQUE NOT NULL,
    is_active BOOLEAN DEFAULT TRUE
);

-- Entities (Master Data)
CREATE TABLE public.entities (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name TEXT UNIQUE NOT NULL,
    entity_code TEXT UNIQUE NOT NULL,
    entity_type_id UUID REFERENCES public.entity_types(id) ON DELETE SET NULL,
    is_active BOOLEAN DEFAULT TRUE
);

-- Departments (Master Data)
CREATE TABLE public.departments (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    entity_id UUID REFERENCES public.entities(id) ON DELETE CASCADE NOT NULL,
    name TEXT NOT NULL,
    is_active BOOLEAN DEFAULT TRUE
);

-- Locations (Master Data)
CREATE TABLE public.locations (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name TEXT UNIQUE NOT NULL,
    is_active BOOLEAN DEFAULT TRUE
);

-- Categories (Taxonomy)
CREATE TABLE public.categories (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    parent_id UUID REFERENCES public.categories(id) ON DELETE SET NULL,
    name TEXT NOT NULL,
    path TEXT,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- Retention Policies
CREATE TABLE public.retention_policies (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name TEXT UNIQUE NOT NULL,
    description TEXT,
    retention_years SMALLINT NOT NULL DEFAULT 7,
    is_active BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- Tags
CREATE TABLE public.tags (
    slug TEXT PRIMARY KEY,
    label TEXT NOT NULL,
    color TEXT,
    description TEXT,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- 4. INVENTORY & RECORDS MANAGEMENT

-- Inventory Records
CREATE TABLE public.inventory_records (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    record_type_id UUID REFERENCES public.record_types(id),
    entity_id UUID REFERENCES public.entities(id),
    department_id UUID REFERENCES public.departments(id),
    entity_type_id UUID REFERENCES public.entity_types(id),
    
    -- Cached strings for search & UI performance
    entity TEXT NOT NULL,
    entity_code VARCHAR(10) NOT NULL,
    department TEXT NOT NULL,
    location TEXT NOT NULL,
    entity_type TEXT,
    
    box_barcode VARCHAR(50) UNIQUE NOT NULL,
    file_barcode VARCHAR(50) UNIQUE NOT NULL,
    description TEXT NOT NULL,
    record_date DATE NOT NULL,
    version INTEGER DEFAULT 1,
    disposition_status TEXT DEFAULT 'ACTIVE',
    legal_hold BOOLEAN DEFAULT FALSE,
    is_active BOOLEAN DEFAULT TRUE,
    custom_fields JSONB DEFAULT '{}',
    tags TEXT[] DEFAULT '{}',
    category_id UUID REFERENCES public.categories(id),
    retention_policy_id UUID REFERENCES public.retention_policies(id),
    retention_due_date DATE,
    
    -- Vector Embedding (768-dim pgvector for semantic search)
    embedding vector(768),
    
    created_by UUID REFERENCES public.users(id),
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_by UUID REFERENCES public.users(id),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- Search Index (Full-Text Search)
ALTER TABLE public.inventory_records ADD COLUMN search_vector tsvector GENERATED ALWAYS AS (
    to_tsvector('english', coalesce(description, '') || ' ' || 
    coalesce(entity, '') || ' ' || 
    coalesce(department, '') || ' ' || 
    coalesce(entity_type, '') || ' ' || 
    coalesce(location, '') || ' ' || 
    coalesce(box_barcode, '') || ' ' || 
    coalesce(file_barcode, ''))
) STORED;

CREATE INDEX inventory_search_idx ON public.inventory_records USING GIN (search_vector);

-- Record Versions (Matches app/models/record.py RecordVersion)
CREATE TABLE public.record_versions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    record_id UUID REFERENCES public.inventory_records(id) ON DELETE CASCADE NOT NULL,
    version INTEGER NOT NULL,
    data_snapshot JSONB NOT NULL,
    created_by UUID REFERENCES public.users(id),
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- Audit Logs
CREATE TABLE public.audit_logs (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    record_id UUID,
    action TEXT NOT NULL,
    performed_by UUID REFERENCES public.users(id),
    performed_at TIMESTAMPTZ DEFAULT NOW(),
    ip_address TEXT,
    changes JSONB,
    previous_hash TEXT,
    tamper_hash TEXT NOT NULL
);

-- Saved Searches
CREATE TABLE public.saved_searches (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID REFERENCES public.users(id) ON DELETE CASCADE NOT NULL,
    name TEXT NOT NULL,
    query_params JSONB NOT NULL,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- Auto Classification Rules
CREATE TABLE public.auto_classification_rules (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name TEXT NOT NULL,
    condition JSONB NOT NULL,
    action JSONB NOT NULL,
    priority SMALLINT DEFAULT 0,
    is_active BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- Scheduled Exports
CREATE TABLE public.scheduled_exports (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID REFERENCES public.users(id) ON DELETE CASCADE NOT NULL,
    report_type VARCHAR(50) NOT NULL,
    format VARCHAR(10) NOT NULL,
    schedule_cron VARCHAR(50) NOT NULL,
    email_list JSONB DEFAULT '[]',
    is_active BOOLEAN DEFAULT TRUE,
    last_run_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- 5. WAREHOUSE MANAGEMENT SCHEMAS

CREATE TABLE public.warehouses (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name TEXT UNIQUE NOT NULL,
    address TEXT,
    is_active BOOLEAN DEFAULT TRUE
);

CREATE TABLE public.warehouse_zones (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    warehouse_id UUID REFERENCES public.warehouses(id) ON DELETE CASCADE NOT NULL,
    name TEXT NOT NULL,
    description TEXT
);

CREATE TABLE public.warehouse_aisles (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    zone_id UUID REFERENCES public.warehouse_zones(id) ON DELETE CASCADE NOT NULL,
    label TEXT NOT NULL
);

CREATE TABLE public.warehouse_shelves (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    aisle_id UUID REFERENCES public.warehouse_aisles(id) ON DELETE CASCADE NOT NULL,
    level INTEGER NOT NULL,
    max_capacity INTEGER DEFAULT 100
);

CREATE TABLE public.warehouse_bins (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    shelf_id UUID REFERENCES public.warehouse_shelves(id) ON DELETE CASCADE NOT NULL,
    bin_code TEXT UNIQUE NOT NULL,
    is_occupied BOOLEAN DEFAULT FALSE,
    record_id UUID REFERENCES public.inventory_records(id) ON DELETE SET NULL,
    pos_x FLOAT,
    pos_y FLOAT
);

-- 6. COMPLIANCE & RAG ENGINE SCHEMAS

CREATE TABLE public.compliance_policies (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    title TEXT NOT NULL,
    source TEXT,
    jurisdiction TEXT,
    category TEXT,
    applicable_record_types TEXT[],
    retention_years INTEGER,
    effective_date TEXT,
    summary TEXT,
    content TEXT NOT NULL,
    chunk_index INTEGER DEFAULT 0,
    embedding JSONB,
    is_active BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_compliance_policies_jurisdiction ON public.compliance_policies(jurisdiction);
CREATE INDEX idx_compliance_policies_category ON public.compliance_policies(category);
CREATE INDEX idx_compliance_policies_is_active ON public.compliance_policies(is_active);

CREATE TABLE public.compliance_queries (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL,
    query_text TEXT NOT NULL,
    record_type_hint TEXT,
    ai_response TEXT,
    citations JSONB,
    suggested_retention_years INTEGER,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_compliance_queries_user_id ON public.compliance_queries(user_id);
CREATE INDEX idx_compliance_queries_created_at ON public.compliance_queries(created_at DESC);

-- 7. INITIAL SEED DATA

-- Default Admin: admin@spidersmart.com / admin123
INSERT INTO public.users (email, hashed_password, role, is_active)
VALUES (
    'admin@spidersmart.com',
    '$2b$12$jE20cYhN7nmBZi.rw14T1./HZ8IcY5dHKryVYLuxreFVlgqtcMjya',
    'SYSTEM_ADMIN',
    TRUE
) ON CONFLICT (email) DO NOTHING;

-- Initial Entity Types
INSERT INTO public.entity_types (name) VALUES ('Corporate'), ('Branch'), ('Client'), ('Partner') ON CONFLICT (name) DO NOTHING;

-- Initial Entities
INSERT INTO public.entities (name, entity_code) VALUES 
('Spider Smart', '11'),
('Exprivia.IT', 'EXP'),
('Google', 'GOO')
ON CONFLICT (name) DO NOTHING;

-- Initial Departments
INSERT INTO public.departments (entity_id, name) 
SELECT id, 'Finance' FROM public.entities WHERE name = 'Spider Smart'
UNION ALL
SELECT id, 'R&D' FROM public.entities WHERE name = 'Spider Smart'
UNION ALL
SELECT id, 'IT Support' FROM public.entities WHERE name = 'Exprivia.IT'
ON CONFLICT DO NOTHING;

-- Initial Record Types
INSERT INTO public.record_types (name, description, icon) VALUES 
('Physical Box', 'Standard inventory box', 'box'),
('Individual File', 'Single document file', 'file'),
('Digital Media', 'Tapes or Hard Drives', 'database')
ON CONFLICT DO NOTHING;
