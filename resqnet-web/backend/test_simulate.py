"""Tests for Step 7: Simulate disaster endpoint and multi-incident plan integration."""
import os
import unittest

os.environ["RESQNET_DB"] = "sqlite:///./test_simulate.db"
if os.path.exists("test_simulate.db"):
    os.remove("test_simulate.db")

from fastapi.testclient import TestClient  # noqa: E402
from app.database import engine  # noqa: E402
from app.main import app  # noqa: E402


class SimulateTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.client_cm = TestClient(app)
        cls.c = cls.client_cm.__enter__()

    @classmethod
    def tearDownClass(cls):
        cls.client_cm.__exit__(None, None, None)
        engine.dispose()
        if os.path.exists("test_simulate.db"):
            os.remove("test_simulate.db")

    def test_simulate_disaster_and_plan(self):
        tok = self.c.post("/api/auth/login", data={"username": "admin@resqnet.local", "password": "admin123"}).json()["access_token"]
        H = {"Authorization": f"Bearer {tok}"}

        vtok = self.c.post("/api/auth/login", data={"username": "volunteer@resqnet.local", "password": "volunteer123"}).json()["access_token"]
        self.assertEqual(self.c.post("/api/admin/simulate-disaster", headers={"Authorization": f"Bearer {vtok}"}).status_code, 403)

        r = self.c.post("/api/admin/simulate-disaster", headers=H)
        self.assertEqual(r.status_code, 200, r.text)
        data = r.json()
        self.assertGreaterEqual(data["created"], 10)
        self.assertLessEqual(data["created"], 15)

        plan = self.c.get("/api/allocation/plan", headers=H).json()
        self.assertGreaterEqual(len(plan), 10)

        # Simulated incidents are flagged is_simulated=True and can be cleared
        incs = self.c.get("/api/incidents", headers=H).json()
        self.assertTrue(any(i["is_simulated"] for i in incs))
        clr = self.c.delete("/api/admin/simulated", headers=H)
        self.assertEqual(clr.status_code, 200)
        self.assertEqual(clr.json()["deleted"], data["created"])
        incs_after = self.c.get("/api/incidents", headers=H).json()
        self.assertFalse(any(i["is_simulated"] for i in incs_after))


if __name__ == "__main__":
    unittest.main()
