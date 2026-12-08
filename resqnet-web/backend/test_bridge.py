"""Tests the bridge against the real backend with a fake Firestore.  python test_bridge.py"""
import os

os.environ["RESQNET_DB"] = "sqlite:///./bridge_test.db"
if os.path.exists("bridge_test.db"):
    os.remove("bridge_test.db")

import httpx  # noqa: E402
from fastapi.testclient import TestClient  # noqa: E402

import firestore_bridge as fb  # noqa: E402
from app.main import app  # noqa: E402


class FakeIO:
    def __init__(self):
        self.links, self.reports, self.watchers = {}, {}, []

    def load_links(self): return dict(self.links)
    def save_link(self, d, l): self.links[d] = dict(l)
    def get_user(self, uid): return {"fullName": "Meena", "phone": "9876500001"}
    def watch(self, cb): self.watchers.append(cb)
    def write_back(self, d, status, team): self.reports[d] = {"status": status, "assignedTeamName": team}


APP_DOC = {  # exactly the fields review_sos_screen.dart writes
    "userId": "uid-1", "emergencyType": "Flood", "severity": "Critical",
    "description": "Water entering the house", "peopleAffected": 4, "injuredCount": 0,
    "trappedCount": 4, "requiredAssistance": ["Boat", "Medical"],
    "latitude": 10.6585, "longitude": 77.0085, "locationSource": "gps", "locationAccuracy": 12.0,
    "address": "Pollachi", "status": "Pending",
}

# mapping checks
p = fb.build_sos_payload("r1", APP_DOC, {"fullName": "Meena"})
assert p["type"] == "flood" and p["people_affected"] == 4 and p["gps_accuracy_m"] == 12.0
assert p["description"] == "Water entering the house"
assert p["severity"] == "Critical" and p["trapped_count"] == 4 and p["injured_count"] == 0
assert p["required_assistance"] == ["Boat", "Medical"] and p["address"] == "Pollachi" and p["location_source"] == "gps"
assert p["original_type"] == "Flood" and p["reported_at"] is None
p3 = fb.build_sos_payload("r3", {**APP_DOC, "createdAt": "2026-12-07T13:45:00.123456789Z"})
assert p3["reported_at"] == "2026-12-07T13:45:00.123456Z", p3["reported_at"]
assert fb.build_sos_payload("r4", {**APP_DOC, "createdAt": "2026-12-07T13:45:00Z"})["reported_at"] == "2026-12-07T13:45:00Z"
p2 = fb.build_sos_payload("r2", {**APP_DOC, "latitude": None, "longitude": None, "emergencyType": "Building Collapse"})
assert p2["latitude"] == 0.0 and p2["type"] == "earthquake" and p2["location_source"] == "none"
assert fb.map_status("en_route") == "In Progress" and fb.map_status("rejected") == "Rejected"

with TestClient(app) as tc:
    # route bridge HTTP calls into the in-process app
    def make_client(self_, *a, **k):
        return None
    io = FakeIO()
    br = fb.Bridge(io)
    br.http = tc
    tc.headers.update({"X-API-Key": fb.API_KEY})

    io.watchers  # watch() not started here; call the handler directly
    br.on_report("r1", APP_DOC)
    assert "r1" in br.links, "report was not pushed"
    br.on_report("r1", APP_DOC)                         # duplicate snapshot event
    assert len(tc.get("/api/dashboard/stats", headers={"Authorization": "Bearer " + tc.post(
        "/api/auth/login", data={"username": "admin@resqnet.local", "password": "admin123"}).json()["access_token"]}).json()) and True
    tok = tc.post("/api/auth/login", data={"username": "admin@resqnet.local", "password": "admin123"}).json()["access_token"]
    H = {"Authorization": f"Bearer {tok}"}
    incs = tc.get("/api/incidents", headers=H).json()
    assert len(incs) == 1, f"duplicate incident created: {len(incs)}"
    print("pushed       ->", incs[0]["type"], incs[0]["verification_status"], incs[0]["priority"], incs[0]["reporter_name"])

    br.sync_once()
    assert "r1" not in io.reports, "no change yet, nothing should be written"

    team = tc.get(f"/api/incidents/{incs[0]['id']}/recommendations", headers=H).json()[0]
    assert tc.post("/api/assignments", headers=H, json={"incident_id": incs[0]["id"], "team_id": team["team_id"]}).status_code == 200
    br.sync_once()
    print("assigned     ->", io.reports["r1"])
    assert io.reports["r1"] == {"status": "Assigned", "assignedTeamName": team["team_name"]}

    tc.patch(f"/api/incidents/{incs[0]['id']}/status", headers=H, json={"status": "resolved"})
    br.sync_once()
    print("resolved     ->", io.reports["r1"])
    assert io.reports["r1"] == {"status": "Resolved", "assignedTeamName": team["team_name"]}

    # backend outage: report is queued and retried
    br.http = httpx.Client(base_url="http://127.0.0.1:9", timeout=1)
    assert br.push_new("r2", {**APP_DOC, "userId": "uid-2"}) is False and "r2" in br.retry
    br.http = tc
    br.sync_once()
    assert "r2" in br.links and "r2" not in br.retry
    print("retry        -> ok")

print("\nBRIDGE TESTS PASSED")
os.remove("bridge_test.db")
