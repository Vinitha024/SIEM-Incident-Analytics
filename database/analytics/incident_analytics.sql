-- Run with psql -v tenant=demo -f database/analytics/incident_analytics.sql.
-- Each report uses the same read-only snapshot.
BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY;
SET LOCAL search_path TO incident_management, pg_catalog;
-- Count incidents at each observed severity.
SELECT severity, count(*) AS incidents FROM incidents
WHERE tenant_id = :'tenant' GROUP BY severity ORDER BY incidents DESC, severity;

-- FILTER partitions current cases by status. AVG ignores open cases' NULL duration.
SELECT open_total, resolved_total, average_resolution_time FROM incident_summary
WHERE tenant_id = :'tenant';

-- Include quiet months between the first and last recorded incident.
-- LAG compares adjacent calendar months. The first month has no predecessor.
WITH monthly AS (
 SELECT date_trunc('month',created_at AT TIME ZONE 'UTC') AS month, count(*) AS total
 FROM incidents WHERE tenant_id = :'tenant' GROUP BY 1
), calendar AS (
 SELECT generate_series(min(month),max(month),interval '1 month') AS month FROM monthly
), totals AS (
 SELECT month, coalesce(total,0) AS total FROM calendar LEFT JOIN monthly USING(month)
)
SELECT month,total,total-lag(total) OVER (ORDER BY month) AS monthly_change
FROM totals ORDER BY month;

-- Keep inventoried assets with zero incidents. Count matched IDs only.
SELECT a.name,count(i.id) AS incidents FROM assets a LEFT JOIN incidents i
 ON (i.tenant_id,i.asset)=(a.tenant_id,a.name)
WHERE a.tenant_id=:'tenant' GROUP BY a.name ORDER BY incidents DESC,a.name;

-- Count open incidents currently assigned to each analyst, including idle analysts.
SELECT a.user_id,count(i.id) AS open_cases FROM analysts a
LEFT JOIN incident_assignments s ON (s.tenant_id,s.analyst)=(a.tenant_id,a.user_id) AND s.ended_at IS NULL
LEFT JOIN incidents i ON (i.tenant_id,i.id)=(s.tenant_id,s.incident_id) AND i.status <> 'resolved'
WHERE a.tenant_id=:'tenant' GROUP BY a.user_id ORDER BY open_cases DESC,a.user_id;
COMMIT;
