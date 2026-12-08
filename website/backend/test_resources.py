"""Tests for Step 4: Shelter CRUD & check-in/out, Hospital CRUD, Resource CRUD, and stats."""
import os
import unittest

os.environ["RESQNET_DB"] = "sqlite:///./test_resources.db"
if os.path.exists("test_resources.db"):
    os.remove("test_resources.db")

from fastapi.testclient import TestClient  # noqa: E402
from app.database import engine  # noqa: E402
from app.main import app  # noqa: E402


class ResourceTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.client_cm = TestClient(app)
        cls.c = cls.client_cm.__enter__()

    @classmethod
    def tearDownClass(cls):
        cls.client_cm.__exit__(None, None, None)
        engine.dispose()
        if os.path.exists("test_resources.db"):
            os.remove("test_resources.db")

    def test_shelters_hospitals_resources_crud(self):
        tok = self.c.post("/api/auth/login", data={"username": "admin@resqnet.local", "password": "admin123"}).json()["access_token"]
        H = {"Authorization": f"Bearer {tok}"}

        # Shelter create + checkin + checkout + delete
        s = self.c.post("/api/shelters", headers=H, json={
            "name": "Temp Camp", "capacity": 10, "available_capacity": 10, "latitude": 10.66, "longitude": 77.01,
        })
        self.assertEqual(s.status_code, 201, s.text)
        sid = s.json()["id"]

        r = self.c.post(f"/api/shelters/{sid}/checkin", headers=H, json={"count": 4})
        self.assertEqual(r.status_code, 200)
        self.assertEqual(r.json()["available_capacity"], 6)

        r = self.c.post(f"/api/shelters/{sid}/checkout", headers=H, json={"count": 2})
        self.assertEqual(r.status_code, 200)
        self.assertEqual(r.json()["available_capacity"], 8)

        # Cannot check in more than available
        self.assertEqual(self.c.post(f"/api/shelters/{sid}/checkin", headers=H, json={"count": 20}).status_code, 409)
        self.assertEqual(self.c.delete(f"/api/shelters/{sid}", headers=H).status_code, 200)

        # Hospital CRUD
        h = self.c.post("/api/hospitals", headers=H, json={
            "name": "Field Hospital", "beds_total": 40, "beds_available": 15, "latitude": 10.65, "longitude": 77.00,
        })
        self.assertEqual(h.status_code, 201)
        hid = h.json()["id"]
        self.assertEqual(self.c.delete(f"/api/hospitals/{hid}", headers=H).status_code, 200)

        # Resource CRUD + shortage stat
        res = self.c.post("/api/resources", headers=H, json={
            "name": "Water Tanker", "category": "other", "quantity": 1, "min_threshold": 5, "unit": "trucks",
        })
        self.assertEqual(res.status_code, 201)
        rid = res.json()["id"]
        stats = self.c.get("/api/dashboard/stats", headers=H).json()
        self.assertGreaterEqual(stats["resource_shortages"], 1)
        self.assertIn("shelter_occupancy_pct", stats)
        self.assertEqual(self.c.delete(f"/api/resources/{rid}", headers=H).status_code, 200)

        # Volunteer cannot delete shelter
        vtok = self.c.post("/api/auth/login", data={"username": "volunteer@resqnet.local", "password": "volunteer123"}).json()["access_token"]
        self.assertEqual(self.c.post("/api/shelters", headers={"Authorization": f"Bearer {vtok}"}, json={
            "name": "Unauth", "capacity": 10, "latitude": 10.66, "longitude": 77.01,
        }).status_code, 403)


if __name__ == "__main__":
    unittest.main()
