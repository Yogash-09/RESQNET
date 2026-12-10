"""Tests for Step 3: App severity, trapped/injured counts in triage_priority, and severity_mismatch."""
import os
import unittest

os.environ["RESQNET_DB"] = "sqlite:///./test_triage.db"
if os.path.exists("test_triage.db"):
    os.remove("test_triage.db")

from fastapi.testclient import TestClient  # noqa: E402
from app.database import engine  # noqa: E402
from app.main import app  # noqa: E402

KEY = {"X-API-Key": "resqnet-mobile-dev-key"}


class TriageTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.client_cm = TestClient(app)
        cls.c = cls.client_cm.__enter__()

    @classmethod
    def tearDownClass(cls):
        cls.client_cm.__exit__(None, None, None)
        engine.dispose()
        if os.path.exists("test_triage.db"):
            os.remove("test_triage.db")

    def test_severity_and_counts_triage(self):
        tok = self.c.post("/api/auth/login", data={"username": "admin@resqnet.local", "password": "admin123"}).json()["access_token"]
        H = {"Authorization": f"Bearer {tok}"}

        # 1. Reporter says Low, but trapped_count=3 + bleeding -> critical => severity_mismatch=True
        r1 = self.c.post("/api/sos", headers=KEY, json={
            "device_id": "tr-1", "type": "medical", "severity": "Low",
            "trapped_count": 3, "injured_count": 2, "description": "People trapped and bleeding",
            "people_affected": 5, "latitude": 10.66, "longitude": 77.01, "gps_accuracy_m": 10,
        }).json()
        self.assertEqual(r1["priority"], "critical")
        inc1 = self.c.get(f"/api/incidents/{r1['id']}", headers=H).json()
        self.assertTrue(inc1["severity_mismatch"])

        # 2. Reporter says Critical -> critical, severity_mismatch=False
        r2 = self.c.post("/api/sos", headers=KEY, json={
            "device_id": "tr-2", "type": "other", "severity": "Critical",
            "description": "Urgent help needed", "latitude": 10.67, "longitude": 77.02, "gps_accuracy_m": 10,
        }).json()
        self.assertEqual(r2["priority"], "critical")
        inc2 = self.c.get(f"/api/incidents/{r2['id']}", headers=H).json()
        self.assertFalse(inc2["severity_mismatch"])


if __name__ == "__main__":
    unittest.main()
