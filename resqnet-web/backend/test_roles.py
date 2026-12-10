"""Backend tests for Step 1: Role-based permissions, team_id, rescue status flow, and volunteer endpoints."""
import os
import unittest

os.environ["RESQNET_DB"] = "sqlite:///./test_roles.db"
if os.path.exists("test_roles.db"):
    os.remove("test_roles.db")

from fastapi.testclient import TestClient  # noqa: E402
from app.database import engine  # noqa: E402
from app.main import app  # noqa: E402

KEY = {"X-API-Key": "resqnet-mobile-dev-key"}


class RoleTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.client_cm = TestClient(app)
        cls.c = cls.client_cm.__enter__()

    @classmethod
    def tearDownClass(cls):
        cls.client_cm.__exit__(None, None, None)
        engine.dispose()
        if os.path.exists("test_roles.db"):
            os.remove("test_roles.db")

    def _login(self, email: str, password: str) -> tuple[dict, dict]:
        r = self.c.post("/api/auth/login", data={"username": email, "password": password})
        self.assertEqual(r.status_code, 200, r.text)
        data = r.json()
        return {"Authorization": f"Bearer {data['access_token']}"}, data["user"]

    def test_rescue_and_volunteer_flows(self):
        coord_h, coord_u = self._login("admin@resqnet.local", "admin123")
        rescue_h, rescue_u = self._login("rescue@resqnet.local", "rescue123")
        self.assertEqual(coord_u["role"], "coordinator")
        self.assertEqual(rescue_u["role"], "rescue")
        self.assertIsNotNone(rescue_u["team_id"])

        # Create two verified SOS incidents
        inc1 = self.c.post("/api/sos", headers=KEY, json={
            "device_id": "rtest-1", "type": "flood", "description": "People trapped in water",
            "people_affected": 3, "latitude": 10.66, "longitude": 77.01, "gps_accuracy_m": 10, "phone": "9876543210",
        }).json()["id"]
        inc2 = self.c.post("/api/sos", headers=KEY, json={
            "device_id": "rtest-2", "type": "fire", "description": "Fire in shop, people injured",
            "people_affected": 2, "latitude": 10.65, "longitude": 77.02, "gps_accuracy_m": 10, "phone": "9876543211",
        }).json()["id"]

        # Assign inc1 to rescue user's team, inc2 to another team (id 5 = Team E - Fire)
        r = self.c.post("/api/assignments", headers=coord_h, json={"incident_id": inc1, "team_id": rescue_u["team_id"]})
        self.assertEqual(r.status_code, 200, r.text)
        r = self.c.post("/api/assignments", headers=coord_h, json={"incident_id": inc2, "team_id": 5})
        self.assertEqual(r.status_code, 200, r.text)

        # Rescue user sees ONLY inc1
        rescue_list = self.c.get("/api/incidents", headers=rescue_h).json()
        self.assertEqual([i["id"] for i in rescue_list], [inc1])
        self.assertEqual(self.c.get(f"/api/incidents/{inc2}", headers=rescue_h).status_code, 403)
        self.assertEqual(self.c.get(f"/api/incidents/{inc1}/recommendations", headers=rescue_h).status_code, 403)

        # Rescue cannot reject or update unassigned incident
        self.assertEqual(
            self.c.patch(f"/api/incidents/{inc1}/status", headers=rescue_h, json={"status": "rejected"}).status_code,
            403,
        )
        self.assertEqual(
            self.c.patch(f"/api/incidents/{inc2}/status", headers=rescue_h, json={"status": "en_route"}).status_code,
            403,
        )

        # Rescue marks en_route -> in_progress -> resolved
        for st in ("en_route", "in_progress", "resolved"):
            res = self.c.patch(f"/api/incidents/{inc1}/status", headers=rescue_h, json={"status": st})
            self.assertEqual(res.status_code, 200, res.text)
            self.assertEqual(res.json()["status"], st)

        # Volunteer registration, offer, accept & complete task
        reg = self.c.post("/api/auth/register", json={
            "name": "New Vol", "email": "newvol@resqnet.local", "password": "password123", "role": "volunteer",
        })
        self.assertEqual(reg.status_code, 200, reg.text)
        vol1_h, _ = self._login("newvol@resqnet.local", "password123")
        vol2_h, _ = self._login("volunteer@resqnet.local", "volunteer123")

        offer = self.c.post("/api/volunteer/offers", headers=vol1_h, json={
            "resource_type": "boat", "quantity": 2, "description": "Inflatable boats",
        })
        self.assertEqual(offer.status_code, 201, offer.text)

        tasks = self.c.get("/api/volunteer/tasks", headers=vol1_h).json()
        self.assertGreaterEqual(len(tasks), 1)
        tid = tasks[0]["id"]
        self.assertEqual(self.c.post(f"/api/volunteer/tasks/{tid}/accept", headers=vol1_h).status_code, 200)
        # Another volunteer cannot complete someone else's task
        self.assertEqual(self.c.post(f"/api/volunteer/tasks/{tid}/complete", headers=vol2_h).status_code, 403)
        self.assertEqual(self.c.post(f"/api/volunteer/tasks/{tid}/complete", headers=vol1_h).status_code, 200)


if __name__ == "__main__":
    unittest.main()
