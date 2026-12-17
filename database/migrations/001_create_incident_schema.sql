BEGIN;
CREATE SCHEMA incident_management;
SET LOCAL search_path TO incident_management, pg_catalog;
CREATE TABLE assets (
 tenant_id text NOT NULL, name text NOT NULL CHECK (trim(name) <> ''),
 PRIMARY KEY (tenant_id,name)
);
CREATE TABLE analysts (
 tenant_id text NOT NULL, user_id text NOT NULL CHECK (trim(user_id) <> ''),
 PRIMARY KEY (tenant_id,user_id)
);
CREATE TABLE incident_categories (
 tenant_id text NOT NULL, name text NOT NULL CHECK (trim(name) <> ''),
 PRIMARY KEY (tenant_id,name)
);
CREATE TABLE incidents (
 tenant_id text NOT NULL CHECK (trim(tenant_id) <> ''),
 id uuid DEFAULT gen_random_uuid(), code text NOT NULL CHECK (trim(code) <> ''),
 title text NOT NULL CHECK (trim(title) <> ''),
 severity text NOT NULL CHECK (severity IN ('low','medium','high','critical')),
 status text NOT NULL DEFAULT 'active' CHECK (status IN ('active','investigating','resolved')),
 asset text, category text, metadata jsonb NOT NULL DEFAULT '{}' CHECK (jsonb_typeof(metadata)='object'),
 created_at timestamptz NOT NULL DEFAULT clock_timestamp(), resolved_at timestamptz,
 PRIMARY KEY (tenant_id,id), UNIQUE (tenant_id,code),
 FOREIGN KEY (tenant_id,asset) REFERENCES assets,
 FOREIGN KEY (tenant_id,category) REFERENCES incident_categories,
 CHECK ((status='resolved') = (resolved_at IS NOT NULL)),
 CHECK (resolved_at >= created_at)
);
CREATE TABLE incident_assignments (
 tenant_id text NOT NULL, incident_id uuid NOT NULL, analyst text NOT NULL,
 assigned_at timestamptz NOT NULL DEFAULT clock_timestamp(), ended_at timestamptz,
 PRIMARY KEY (tenant_id,incident_id,assigned_at),
 FOREIGN KEY (tenant_id,incident_id) REFERENCES incidents,
 FOREIGN KEY (tenant_id,analyst) REFERENCES analysts, CHECK (ended_at >= assigned_at)
);
CREATE UNIQUE INDEX current_assignment ON incident_assignments(tenant_id,incident_id) WHERE ended_at IS NULL;
CREATE TABLE incident_status_history (
 sequence_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
 tenant_id text NOT NULL, incident_id uuid NOT NULL, status text NOT NULL CHECK (status IN ('active','investigating','resolved')),
 changed_by text NOT NULL, changed_at timestamptz NOT NULL DEFAULT clock_timestamp(),
 FOREIGN KEY (tenant_id,incident_id) REFERENCES incidents
);
CREATE INDEX incident_timeline ON incident_status_history(tenant_id,incident_id,sequence_id);
CREATE INDEX tenant_created ON incidents(tenant_id,created_at);
CREATE VIEW incident_summary AS SELECT tenant_id,
 count(*) FILTER (WHERE status <> 'resolved') AS open_total,
 count(*) FILTER (WHERE status = 'resolved') AS resolved_total,
 avg(resolved_at-created_at) AS average_resolution_time
 FROM incidents GROUP BY tenant_id;
COMMIT;
