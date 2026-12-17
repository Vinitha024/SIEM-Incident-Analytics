-- Fictional fixtures for a disposable assessment database. Load once.
BEGIN;
SET LOCAL search_path TO incident_management, pg_catalog;
INSERT INTO assets VALUES ('demo','lab-host'), ('demo','spare-host'), ('other','other-host');
INSERT INTO analysts VALUES ('demo','analyst-a'), ('demo','analyst-b');
INSERT INTO incident_categories VALUES ('demo','lab-observation');
INSERT INTO incidents
 (tenant_id,code,title,severity,status,asset,category,metadata,created_at,resolved_at)
VALUES
 ('demo','LAB-1','Fictional sensor alert','high','resolved','lab-host','lab-observation',
  '{"sensor":"simulated"}','2025-01-02 12:00Z','2025-01-03 12:00Z'),
 ('demo','LAB-2','Fictional inventory alert','low','active','lab-host','lab-observation',
  '{}','2025-03-02 12:00Z',NULL),
 ('other','LAB-1','Fictional second tenant case','critical','active','other-host',NULL,
  '{}','2025-02-01 12:00Z',NULL);

INSERT INTO incident_assignments (tenant_id,incident_id,analyst,assigned_at)
SELECT tenant_id,id,'analyst-a',created_at FROM incidents
WHERE tenant_id='demo' AND code IN ('LAB-1','LAB-2');
INSERT INTO incident_status_history (tenant_id,incident_id,status,changed_by,changed_at)
SELECT tenant_id,id,'active','fixture-loader',created_at FROM incidents
WHERE (tenant_id,code) IN (('demo','LAB-1'),('demo','LAB-2'),('other','LAB-1'));
INSERT INTO incident_status_history (tenant_id,incident_id,status,changed_by,changed_at)
SELECT tenant_id,id,'resolved','analyst-a',resolved_at FROM incidents
WHERE tenant_id='demo' AND code='LAB-1';
COMMIT;
