"""Run after migration and sample load. Requires Python 3 and psql on PATH."""
from pathlib import Path
import subprocess
import unittest

DATABASE = Path(__file__).resolve().parents[1]


def psql(*args, sql=None):
    return subprocess.run(
        ["psql", "-XqAt", "-v", "ON_ERROR_STOP=1", *args],
        input=sql, capture_output=True, text=True,
    )


class IncidentDatabaseTests(unittest.TestCase):
    def test_report_file(self):
        result = psql("-v", "tenant=demo", "-f", str(DATABASE / "analytics/incident_analytics.sql"))
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(result.stdout.splitlines(), [
            "high|1", "low|1", "1|1|1 day",
            "2025-01-01 00:00:00|1|", "2025-02-01 00:00:00|0|-1",
            "2025-03-01 00:00:00|1|1", "lab-host|2", "spare-host|0",
            "analyst-a|1", "analyst-b|0",
        ])

    def test_history_and_metadata(self):
        result = psql(sql="""
            SELECT h.status,i.metadata->>'sensor'
            FROM incident_management.incidents i
            JOIN incident_management.incident_status_history h
              ON (h.tenant_id,h.incident_id)=(i.tenant_id,i.id)
            WHERE i.tenant_id='demo' AND i.code='LAB-1'
            ORDER BY h.changed_at,h.sequence_id;
        """)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(result.stdout.splitlines(), ["active|simulated","resolved|simulated"])

    def test_constraints_roll_back_transaction(self):
        invalid = [
            ("23505", "UPDATE incidents SET code='LAB-2'"),
            ("23514", "UPDATE incidents SET severity='unknown'"),
            ("23514", "UPDATE incidents SET metadata='[]'"),
            ("23514", "UPDATE incidents SET resolved_at=NULL"),
            ("23503", "UPDATE incidents SET asset='other-host'"),
        ]
        for state, change in invalid:
            with self.subTest(change=change):
                result = psql("-v", "VERBOSITY=verbose", sql=f"""
                    BEGIN;
                    SET LOCAL search_path TO incident_management, pg_catalog;
                    INSERT INTO assets VALUES ('demo','rollback-probe');
                    {change} WHERE tenant_id='demo' AND code='LAB-1';
                    ROLLBACK;
                """)
                self.assertNotEqual(result.returncode, 0)
                self.assertIn(state, result.stderr)
                probe = psql(sql="SELECT count(*) FROM incident_management.assets "
                                 "WHERE tenant_id='demo' AND name='rollback-probe';")
                self.assertEqual(probe.returncode, 0, probe.stderr)
                self.assertEqual(probe.stdout.strip(), "0")


if __name__ == "__main__":
    unittest.main(verbosity=2)
