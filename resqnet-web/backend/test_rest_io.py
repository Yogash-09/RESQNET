"""Checks the Firestore REST layer against a mock Firestore server.  python test_rest_io.py"""
import json
import os
import tempfile
from datetime import datetime, timezone

import httpx
from cryptography.hazmat.primitives import serialization
from cryptography.hazmat.primitives.asymmetric import rsa
from jose import jwt

import firestore_bridge as fb

# throw-away service account
key = rsa.generate_private_key(public_exponent=65537, key_size=2048)
pem = key.private_bytes(serialization.Encoding.PEM, serialization.PrivateFormat.PKCS8,
                        serialization.NoEncryption()).decode()
pub = key.public_key().public_bytes(serialization.Encoding.PEM, serialization.PublicFormat.SubjectPublicKeyInfo).decode()
sa = {"project_id": "demo-proj", "client_email": "bridge@demo-proj.iam.gserviceaccount.com",
      "private_key": pem, "token_uri": "https://oauth2.googleapis.com/token"}
path = os.path.join(tempfile.mkdtemp(), "sa.json")
json.dump(sa, open(path, "w"))

calls = []


def handler(req: httpx.Request):
    url = str(req.url)
    body = json.loads(req.content) if req.content and req.headers.get("content-type", "").startswith("application/json") else None
    calls.append((req.method, url, body))
    if url == sa["token_uri"]:
        form = dict(x.split("=", 1) for x in req.content.decode().split("&"))
        claims = jwt.decode(form["assertion"].replace("%2E", "."), pub, algorithms=["RS256"],
                            audience=sa["token_uri"])
        assert claims["iss"] == sa["client_email"] and "datastore" in claims["scope"]
        return httpx.Response(200, json={"access_token": "tok123", "expires_in": 3600})
    assert req.headers["authorization"] == "Bearer tok123"
    if url.endswith(":runQuery"):
        assert body["structuredQuery"]["where"]["fieldFilter"]["value"] == {"stringValue": "Pending"}
        return httpx.Response(200, json=[
            {"document": {"name": "projects/demo-proj/databases/(default)/documents/emergency_reports/abc",
                          "fields": {"userId": {"stringValue": "u1"}, "peopleAffected": {"integerValue": "4"},
                                     "latitude": {"doubleValue": 10.65}, "locationSource": {"stringValue": "gps"},
                                     "requiredAssistance": {"arrayValue": {"values": [{"stringValue": "Boat"}]}},
                                     "status": {"stringValue": "Pending"}}}},
            {"readTime": "2026-12-07T00:00:00Z"},  # empty trailing element Firestore sometimes sends
        ])
    if "/users/u1" in url:
        return httpx.Response(200, json={"fields": {"fullName": {"stringValue": "Meena"}}})
    if "/users/" in url:
        return httpx.Response(404, json={"error": {}})
    if "/bridge_links" in url and req.method == "GET":
        return httpx.Response(200, json={"documents": [{
            "name": "projects/demo-proj/databases/(default)/documents/bridge_links/abc",
            "fields": {"incident_id": {"integerValue": "7"}, "last_status": {"stringValue": "Assigned"}}}]})
    return httpx.Response(200, json={})


io = fb.FirestoreRestIO(path, http=httpx.Client(transport=httpx.MockTransport(handler)))

# reads
reports = io.pending_reports()
assert reports == [("abc", {"userId": "u1", "peopleAffected": 4, "latitude": 10.65, "locationSource": "gps",
                            "requiredAssistance": ["Boat"], "status": "Pending"})], reports
assert io.get_user("u1") == {"fullName": "Meena"} and io.get_user("nobody") == {}
assert io.load_links() == {"abc": {"incident_id": 7, "last_status": "Assigned"}}

# writes
io.save_link("abc", {"incident_id": 7, "last_status": "Pending", "last_team": ""})
method, url, body = calls[-1]
assert method == "PATCH" and url.endswith("/bridge_links/abc")
assert body["fields"]["incident_id"] == {"integerValue": "7"}

io.write_back("abc", "Assigned", "Team A - Water Rescue")
method, url, body = calls[-1]
assert url.endswith("/documents:commit")
w0, w1 = body["writes"]
assert w0["update"]["name"].endswith("/emergency_reports/abc") and w0["currentDocument"] == {"exists": True}
assert w0["update"]["fields"] == {"status": {"stringValue": "Assigned"},
                                  "assignedTeamName": {"stringValue": "Team A - Water Rescue"}}
assert {t["fieldPath"] for t in w0["updateTransforms"]} == {"updatedAt", "statusHistory"}
hist = [t for t in w0["updateTransforms"] if t["fieldPath"] == "statusHistory"][0]["appendMissingElements"]["values"][0]
assert hist["mapValue"]["fields"]["status"] == {"stringValue": "Assigned"} and "timestampValue" in hist["mapValue"]["fields"]["at"]
assert w1["update"]["name"].endswith("/emergency_reports/abc/assignment/current")

# value encoding round-trip
sample = {"a": 1, "b": 2.5, "c": True, "d": None, "e": ["x", 2], "f": {"g": "h"}}
assert {k: fb.dec(fb.enc(v)) for k, v in sample.items()} == sample
assert fb.enc(datetime(2026, 12, 7, tzinfo=timezone.utc))["timestampValue"].startswith("2026-12-07T00:00:00")

# token is reused, not re-requested
tok_calls = sum(1 for c in calls if c[1] == sa["token_uri"])
assert tok_calls == 1, tok_calls

# key supplied as an environment variable (hosting) instead of a file
os.environ["FIREBASE_SERVICE_ACCOUNT_JSON"] = json.dumps(sa)
io2 = fb.FirestoreRestIO(http=httpx.Client(transport=httpx.MockTransport(handler)))
assert io2.project == "demo-proj" and io2.pending_reports()[0][0] == "abc"
del os.environ["FIREBASE_SERVICE_ACCOUNT_JSON"]

print("REST IO TESTS PASSED")
