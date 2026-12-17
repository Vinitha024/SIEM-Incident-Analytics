# SIEM-Incident-Analytics

This PostgreSQL database module was developed for the AccuKnox assessment in the context of Vinitha024's [Hybrid AI SIEM Platform](https://github.com/Vinitha024/Hybrid-AI-SIEM-Platform-). It packages the incident schema, fictional examples, analytical SQL and standalone validation tests for independent review. OpenAI Codex assisted with implementation, documentation and local verification.

## Standalone PostgreSQL incident analytics

The database module runs directly through PostgreSQL and psql. It has no application
authentication or API dependency. Its six tables cover incidents, assets, categories,
analysts, assignments and status history. Severity, status and timestamps are typed
columns for reporting. JSONB stores variable incident metadata. Composite foreign
keys enforce tenant-consistent references. A partial unique index allows one current
assignment per incident. Writers must record status transitions and history together.

### Run from the repository root

Use a fresh disposable database, PostgreSQL client tools on PATH and a role allowed
to create the database and schema. Configure the host, port and user through your
usual libpq settings and use a local password file or prompt for authentication.
The following PowerShell commands create and populate the lab:

```powershell
createdb siem_incident_lab
$env:PGDATABASE = 'siem_incident_lab'
psql -X -v ON_ERROR_STOP=1 -f database/migrations/001_create_incident_schema.sql
psql -X -v ON_ERROR_STOP=1 -f database/seeds/sample_incidents.sql
psql -X -v ON_ERROR_STOP=1 -v tenant=demo -f database/analytics/incident_analytics.sql
py -3.11 -I database/tests/test_database.py
```

Stop if any command fails. Apply the migration and fictional seed once per fresh
database. The test runner uses Python's standard library and calls psql. On Unix,
set PGDATABASE with export and use python3 for the last command.

### Read the results

The [report file](database/analytics/incident_analytics.sql) groups incidents by
severity and reads the summary view for open count, resolved count and average time
from creation to resolution for currently resolved cases. Monthly reporting fills
missing UTC calendar months and uses LAG to compare consecutive months. LEFT JOINs
keep assets with zero incidents and analysts with zero current open assignments.
All queries share one read-only snapshot. The tenant parameter filters reports.
Access to direct SQL is governed by database grants. The schema has no row-level
security policies or automatic history trigger.

**Verified on PostgreSQL 19.0 and Python 3.11.** Three standalone tests passed
against a fresh lab database. They compared all report rows, checked JSONB and
chronological status history, and verified rollback after five rejected changes
covering duplicates, severity, JSONB shape, resolution consistency and a cross-tenant
asset reference. For the fictional demo tenant, the report returned one open case,
one resolved case, a one-day average resolution time and January-to-March counts
of 1, 0 and 1. This verification covers the standalone database module.
