"""Tests for Step 2: Distinct-device corroboration & reported_at-based clustering."""
import os
import unittest
from datetime import datetime, timedelta, timezone

os.environ["RESQNET_DB"] = "sqlite:///./test_clustering.db"
if os.path.exists("test_clustering.db"):
    os.remove("test_clustering.db")

from fastapi.testclient import TestClient  # noqa: E402
from app.database import engine  # noqa: E402
from app.main import app  # noqa: E402

KEY = {"X-API-Key": "resqnet-mobile-dev-key"}


class ClusteringTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.client_cm = TestClient(app)
        cls.c = cls.client_cm.__enter__()

    @classmethod
    def tearDownClass(cls):
        cls.client_cm.__exit__(None, None, None)
        engine.dispose()
        if os.path.exists("test_clustering.db"):
            os.remove("test_clustering.db")

    def test_cluster_and_device_trust(self):
        # 1. 3 reports from 3 devices within 2 minutes and 100m MUST cluster
        base_t = datetime.now(timezone.utc) - timedelta(minutes=5)
        ids_3 = []
        for idx in range(3):
            res = self.c.post("/api/sos", headers=KEY, json={
                "device_id": f"dev-cluster-{idx}", "type": "flood",
                "description": "Water rising in street",
                "people_affected": 3,
                "latitude": 10.6600 + idx * 0.0002,
                "longitude": 77.0100 + idx * 0.0002,
                "gps_accuracy_m": 15,
                "reported_at": (base_t + timedelta(seconds=idx * 40)).isoformat(),
            }).json()
            ids_3.append(res)
        self.assertGreater(ids_3[1]["trust_score"], ids_3[0]["trust_score"])

        # 2. Same device repeating at a second spot -> lower trust, report_count (distinct devices) == 1
        s1 = self.c.post("/api/sos", headers=KEY, json={
            "device_id": "phone-C", "type": "flood", "description": "Water rising in street",
            "people_affected": 3, "latitude": 10.6750, "longitude": 77.0250, "gps_accuracy_m": 15,
        }).json()
        s2 = self.c.post("/api/sos", headers=KEY, json={
            "device_id": "phone-C", "type": "flood", "description": "Water rising in street",
            "people_affected": 3, "latitude": 10.6751, "longitude": 77.0251, "gps_accuracy_m": 15,
        }).json()
        self.assertLess(s2["trust_score"], s1["trust_score"])

        # 3. 5 reports from 2 devices imported at the same moment but with reported_at days apart must NOT cluster
        apart_ids = []
        for idx in range(5):
            r = self.c.post("/api/sos", headers=KEY, json={
                "device_id": f"dev-apart-{idx % 2}", "type": "flood",
                "description": "Historical flood report",
                "people_affected": 2, "latitude": 10.6900, "longitude": 77.0400, "gps_accuracy_m": 12,
                "reported_at": (base_t - timedelta(days=idx * 2)).isoformat(),
            }).json()
            apart_ids.append(r["id"])

        tok = self.c.post("/api/auth/login", data={"username": "admin@resqnet.local", "password": "admin123"}).json()["access_token"]
        incs = self.c.get("/api/incidents", headers={"Authorization": f"Bearer {tok}"}).json()
        by_id = {i["id"]: i for i in incs}

        # 3-device cluster
        self.assertEqual(len({by_id[r["id"]]["cluster_id"] for r in ids_3}), 1)
        self.assertEqual(by_id[ids_3[0]["id"]]["report_count"], 3)
        self.assertEqual(by_id[ids_3[0]["id"]]["total_reports"], 3)

        # Same-device repeat: 2 rows, 1 distinct device
        self.assertEqual(by_id[s1["id"]]["cluster_id"], by_id[s2["id"]]["cluster_id"])
        self.assertEqual(by_id[s1["id"]]["report_count"], 1)
        self.assertEqual(by_id[s1["id"]]["total_reports"], 2)

        # Days-apart reports: 5 distinct clusters, each report_count == 1
        self.assertEqual(len({by_id[iid]["cluster_id"] for iid in apart_ids}), 5)
        for iid in apart_ids:
            self.assertEqual(by_id[iid]["report_count"], 1)


if __name__ == "__main__":
    unittest.main()
