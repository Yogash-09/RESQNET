"""Stale links (backend DB was reset) are dropped and Pending reports re-sent. python test_bridge_stale.py"""
import os
os.environ["RESQNET_DB"] = "sqlite:///./bridge_stale_test.db"
if os.path.exists("bridge_stale_test.db"):
    os.remove("bridge_stale_test.db")
from fastapi.testclient import TestClient
import firestore_bridge as fb
from app.main import app

class FakeIO:
    def __init__(self):
        self.links = {"old1": {"incident_id": 3, "last_status": "Pending", "last_team": ""},
                      "old2": {"incident_id": 4, "last_status": "Pending", "last_team": ""}}
        self.deleted = []
    def load_links(self): return dict(self.links)
    def save_link(self, d, l): self.links[d] = dict(l)
    def delete_link(self, d): self.deleted.append(d); self.links.pop(d, None)
    def get_user(self, uid): return {"fullName": "Meena", "phone": "9876500001"}
    def watch(self, cb): pass
    def write_back(self, d, s, t): pass

DOC = {"userId": "u", "emergencyType": "Flood", "severity": "High", "description": "water",
       "peopleAffected": 2, "latitude": 10.66, "longitude": 77.0, "locationSource": "gps",
       "locationAccuracy": 10.0, "status": "Pending"}

with TestClient(app) as tc:
    tc.headers.update({"X-API-Key": fb.API_KEY})
    io = FakeIO(); br = fb.Bridge(io); br.http = tc
    br.sync_once()                                   # backend has no incidents 3/4 -> links dropped
    assert not br.links and sorted(io.deleted) == ["old1", "old2"], (br.links, io.deleted)
    br.on_report("old1", DOC)                        # next poll: still Pending -> sent again
    assert "old1" in br.links and br.links["old1"]["incident_id"] >= 1
    br.sync_once()                                   # now resolves fine, no more drops
    assert io.deleted == ["old1", "old2"]
print("stale link OK")
