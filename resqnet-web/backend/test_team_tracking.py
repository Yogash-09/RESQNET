"""Tests for Step 5: Live team location updates, WebSocket broadcast, and recommendation recomputation."""
import os
import unittest

os.environ["RESQNET_DB"] = "sqlite:///./test_tracking.db"
if os.path.exists("test_tracking.db"):
    os.remove("test_tracking.db")

from fastapi.testclient import TestClient  # noqa: E402
from app.database import engine  # noqa: E402
from app.main import app  # noqa: E402

KEY = {"X-API-Key": "resqnet-mobile-dev-key"}


class TeamTrackingTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.client_cm = TestClient(app)
        cls.c = cls.client_cm.__enter__()

    @classmethod
    def tearDownClass(cls):
        cls.client_cm.__exit__(None, None, None)
        engine.dispose()
        if os.path.exists("test_tracking.db"):
            os.remove("test_tracking.db")

    def test_live_team_location_and_recompute(self):
        coord_tok = self.c.post("/api/auth/login", data={"username": "admin@resqnet.local", "password": "admin123"}).json()["access_token"]
        rescue_data = self.c.post("/api/auth/login", data={"username": "rescue@resqnet.local", "password": "rescue123"}).json()
        H = {"Authorization": f"Bearer {coord_tok}"}
        RH = {"Authorization": f"Bearer {rescue_data['access_token']}"}
        my_team = rescue_data["user"]["team_id"]

        # Create a flood incident at 10.660, 77.010
        inc_id = self.c.post("/api/sos", headers=KEY, json={
            "device_id": "trk-1", "type": "flood", "description": "Water rising, trapped",
            "people_affected": 3, "latitude": 10.660, "longitude": 77.010, "gps_accuracy_m": 10,
        }).json()["id"]

        # Rescue user cannot update another team's location
        self.assertEqual(
            self.c.post("/api/teams/2/location", headers=RH, json={"latitude": 10.66, "longitude": 77.01}).status_code,
            403,
        )

        # Rescue updates own team location far away -> WebSocket receives team_location & distance increases
        with self.c.websocket_connect("/ws") as ws:
            r = self.c.post(f"/api/teams/{my_team}/location", headers=RH, json={"latitude": 10.80, "longitude": 77.20})
            self.assertEqual(r.status_code, 200, r.text)
            msg = ws.receive_json()
            self.assertEqual(msg["event"], "team_location")
            self.assertEqual(msg["data"]["team_id"], my_team)

        rec = self.c.get(f"/api/incidents/{inc_id}/recommendations", headers=H).json()
        team_a = [x for x in rec if x["team_id"] == my_team]
        if team_a:
            self.assertGreater(team_a[0]["distance_km"], 20.0)


if __name__ == "__main__":
    unittest.main()
