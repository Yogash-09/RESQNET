"""Quick end-to-end check:  python smoke_test.py"""
import os

os.environ["RESQNET_DB"] = "sqlite:///./smoke_test.db"
if os.path.exists("smoke_test.db"):
    os.remove("smoke_test.db")

from fastapi.testclient import TestClient  # noqa: E402

from app.main import app  # noqa: E402

KEY = {"X-API-Key": "resqnet-mobile-dev-key"}

with TestClient(app) as c:
    # real-looking SOS in Pollachi
    r = c.post("/api/sos", headers=KEY, json={
        "device_id": "dev-1", "type": "flood", "description": "Four people trapped inside house, rising water",
        "people_affected": 4, "latitude": 10.658, "longitude": 77.008, "gps_accuracy_m": 12,
        "phone": "9999999999"})
    print("real SOS     ->", r.status_code, r.json())
    assert r.json()["verification_status"] == "verified", r.json()

    # fake: coordinates 0,0
    r = c.post("/api/sos", headers=KEY, json={
        "device_id": "dev-2", "type": "other", "description": "test", "latitude": 0, "longitude": 0})
    print("null island  ->", r.json())
    assert r.json()["verification_status"] == "suspicious"

    # fake: far outside service area (London)
    r = c.post("/api/sos", headers=KEY, json={
        "device_id": "dev-3", "type": "medical", "description": "asdf", "latitude": 51.5, "longitude": -0.12})
    print("outside area ->", r.json())
    assert r.json()["verification_status"] == "suspicious"

    # spam: same device 5x
    for i in range(5):
        r = c.post("/api/sos", headers=KEY, json={
            "device_id": "spammer", "description": "help", "latitude": 10.7 + i * 0.01, "longitude": 77.0})
    print("spam 5th     ->", r.json())
    assert r.json()["verification_status"] != "verified"

    # missing API key is rejected
    assert c.post("/api/sos", json={"device_id": "x", "latitude": 10, "longitude": 77}).status_code == 401

    # login + dashboard calls
    tok = c.post("/api/auth/login", data={"username": "admin@resqnet.local", "password": "admin123"}).json()["access_token"]
    H = {"Authorization": f"Bearer {tok}"}
    incs = c.get("/api/incidents", headers=H).json()
    print("incidents    ->", len(incs))
    first = [i for i in incs if i["verification_status"] == "verified"][-1]

    rec = c.get(f"/api/incidents/{first['id']}/recommendations", headers=H).json()
    print("recommend    ->", [(x["team_name"], x["distance_km"]) for x in rec], rec[0].get("note"))
    assert rec[0]["team_name"].startswith("Team A")

    a = c.post("/api/assignments", headers=H, json={"incident_id": first["id"], "team_id": rec[0]["team_id"]})
    assert a.status_code == 200 and a.json()["status"] == "assigned", a.text

    # suspicious reports cannot be assigned
    bad = [i for i in incs if i["verification_status"] == "suspicious"][0]
    assert c.post("/api/assignments", headers=H, json={"incident_id": bad["id"], "team_id": 2}).status_code == 409

    print("plan         ->", c.get("/api/allocation/plan", headers=H).json()[:2])
    print("stats        ->", c.get("/api/dashboard/stats", headers=H).json())

    # volunteer cannot assign
    vt = c.post("/api/auth/login", data={"username": "volunteer@resqnet.local", "password": "volunteer123"}).json()["access_token"]
    assert c.post("/api/assignments", headers={"Authorization": f"Bearer {vt}"},
                  json={"incident_id": first["id"], "team_id": 2}).status_code == 403

    # websocket receives new SOS
    with c.websocket_connect("/ws") as ws:
        c.post("/api/sos", headers=KEY, json={"device_id": "dev-9", "type": "fire", "description": "fire in shop",
                                               "latitude": 10.65, "longitude": 77.02})
        print("ws event     ->", ws.receive_json()["event"])

print("\nALL CHECKS PASSED")
from app.database import engine  # noqa: E402
engine.dispose()
os.remove("smoke_test.db")
