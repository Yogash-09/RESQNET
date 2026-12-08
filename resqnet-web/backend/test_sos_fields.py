"""Tests for Step 1: Optional Firestore bridge SOS fields, reported_at as created_at, and stale exclusion."""
import os
import unittest
from datetime import datetime, timedelta, timezone

os.environ["RESQNET_DB"] = "sqlite:///./test_sos_fields.db"
if os.path.exists("test_sos_fields.db"):
    os.remove("test_sos_fields.db")

from fastapi.testclient import TestClient  # noqa: E402
from app.database import engine  # noqa: E402
from app.main import app  # noqa: E402

KEY = {"X-API-Key": "resqnet-mobile-dev-key"}


class SOSFieldsTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.client_cm = TestClient(app)
        cls.c = cls.client_cm.__enter__()

    @classmethod
    def tearDownClass(cls):
        cls.client_cm.__exit__(None, None, None)
        engine.dispose()
        if os.path.exists("test_sos_fields.db"):
            os.remove("test_sos_fields.db")

    def test_new_optional_fields_and_stale_handling(self):
        tok = self.c.post("/api/auth/login", data={"username": "admin@resqnet.local", "password": "admin123"}).json()["access_token"]
        H = {"Authorization": f"Bearer {tok}"}

        # 1. Old payload without new fields still works
        old = self.c.post("/api/sos", headers=KEY, json={
            "device_id": "legacy-1", "type": "flood", "description": "Water rising",
            "latitude": 10.66, "longitude": 77.01, "gps_accuracy_m": 15,
        })
        self.assertEqual(old.status_code, 201, old.text)

        # 2. New payload with reported_at > 24h ago is marked stale and excluded from plan
        stale_dt = (datetime.now(timezone.utc) - timedelta(hours=30)).isoformat()
        stale_res = self.c.post("/api/sos", headers=KEY, json={
            "device_id": "bridge-1", "type": "medical", "original_type": "Accident",
            "severity": "Critical", "injured_count": 2, "trapped_count": 1,
            "required_assistance": ["Ambulance", "Rescue"],
            "address": "Pollachi Main Rd", "location_source": "gps",
            "reported_at": stale_dt, "description": "Old accident report",
            "people_affected": 3, "latitude": 10.661, "longitude": 77.011, "gps_accuracy_m": 10,
        })
        self.assertEqual(stale_res.status_code, 201, stale_res.text)
        stale_id = stale_res.json()["id"]

        inc = self.c.get(f"/api/incidents/{stale_id}", headers=H).json()
        self.assertTrue(inc["stale"])
        self.assertEqual(inc["original_type"], "Accident")
        self.assertEqual(inc["severity"], "Critical")
        self.assertEqual(inc["injured_count"], 2)
        self.assertEqual(inc["trapped_count"], 1)
        self.assertEqual(inc["required_assistance"], ["Ambulance", "Rescue"])
        self.assertEqual(inc["address"], "Pollachi Main Rd")
        self.assertEqual(inc["location_source"], "gps")

        # Stale incident must be excluded from multi-incident plan
        plan_ids = [row["incident_id"] for row in self.c.get("/api/allocation/plan", headers=H).json()]
        self.assertNotIn(stale_id, plan_ids)
        self.assertIn(old.json()["id"], plan_ids)


if __name__ == "__main__":
    unittest.main()
