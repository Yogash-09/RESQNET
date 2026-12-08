"""Tests for Step 6: Incident audit timeline (status_history) and CSV export."""
import os
import unittest

os.environ["RESQNET_DB"] = "sqlite:///./test_audit.db"
if os.path.exists("test_audit.db"):
    os.remove("test_audit.db")

from fastapi.testclient import TestClient  # noqa: E402
from app.database import engine  # noqa: E402
from app.main import app  # noqa: E402

KEY = {"X-API-Key": "resqnet-mobile-dev-key"}


class AuditTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.client_cm = TestClient(app)
        cls.c = cls.client_cm.__enter__()

    @classmethod
    def tearDownClass(cls):
        cls.client_cm.__exit__(None, None, None)
        engine.dispose()
        if os.path.exists("test_audit.db"):
            os.remove("test_audit.db")

    def test_audit_history_and_csv_export(self):
        tok = self.c.post("/api/auth/login", data={"username": "admin@resqnet.local", "password": "admin123"}).json()["access_token"]
        H = {"Authorization": f"Bearer {tok}"}

        inc_id = self.c.post("/api/sos", headers=KEY, json={
            "device_id": "aud-1", "reporter_name": "Kavya", "type": "medical",
            "description": "Elderly person unconscious", "people_affected": 1,
            "latitude": 10.66, "longitude": 77.01, "gps_accuracy_m": 10,
        }).json()["id"]

        self.c.post(f"/api/incidents/{inc_id}/verify", headers=H, json={"action": "verify"})
        self.c.post("/api/assignments", headers=H, json={"incident_id": inc_id, "team_id": 4})
        self.c.patch(f"/api/incidents/{inc_id}/status", headers=H, json={"status": "resolved"})

        hist = self.c.get(f"/api/incidents/{inc_id}/history", headers=H)
        self.assertEqual(hist.status_code, 200, hist.text)
        actions = [h["action"] for h in hist.json()]
        self.assertEqual(actions, ["created", "verified", "assigned", "status_change"])
        self.assertEqual(hist.json()[1]["actor_name"], "Chief Coordinator")

        csv_resp = self.c.get("/api/incidents/export.csv", headers=H)
        self.assertEqual(csv_resp.status_code, 200)
        self.assertIn("text/csv", csv_resp.headers["content-type"])
        self.assertIn("Elderly person unconscious", csv_resp.text)

        # Volunteer cannot export CSV
        vtok = self.c.post("/api/auth/login", data={"username": "volunteer@resqnet.local", "password": "volunteer123"}).json()["access_token"]
        self.assertEqual(self.c.get("/api/incidents/export.csv", headers={"Authorization": f"Bearer {vtok}"}).status_code, 403)


if __name__ == "__main__":
    unittest.main()
