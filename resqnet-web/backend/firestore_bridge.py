"""RESQNET Firestore bridge: connects the Flutter app to the coordinator website.

   Flutter app --writes--> Firestore emergency_reports/{id}
        bridge polls  ----> finds status == "Pending" reports, POST /api/sos (verification + triage)
        bridge polls  <---- GET /api/sos/{id}/status (coordinator actions)
        bridge writes ----> status, assignedTeamName, statusHistory, assignment/current
                            back to the same Firestore document, so the app updates.

Uses the Firestore REST API over HTTPS (no grpc, no firebase-admin), so it also runs on
Windows PCs where Application Control blocks grpc. Needs only: httpx, python-jose (both already
in the backend's requirements).

Run (from the backend folder, backend server already running):
    $env:GOOGLE_APPLICATION_CREDENTIALS="serviceAccountKey.json"
    $env:RESQNET_API="http://localhost:8000"
    $env:RESQNET_MOBILE_KEY="resqnet-mobile-dev-key"
    python firestore_bridge.py

Internal data (trust score, reasons) is NOT written to the citizen's document.
The only extra collection is `bridge_links` (document id = report id).
"""
import json
import logging
import os
import re
import threading
import time
from datetime import datetime, timezone
from urllib.parse import quote

import httpx

log = logging.getLogger("bridge")

API = os.getenv("RESQNET_API", "http://localhost:8000").rstrip("/")
API_KEY = os.getenv("RESQNET_MOBILE_KEY", "resqnet-mobile-dev-key")
POLL_SECONDS = float(os.getenv("BRIDGE_POLL_SECONDS", "4"))

# App emergency type -> website incident type.
TYPE_MAP = {
    "flood": "flood",
    "fire": "fire",
    "medical": "medical",
    "accident": "medical",
    "building collapse": "earthquake",
    "landslide": "landslide",
}

# Website status -> text the app understands (see Emergency.statusGroup in the app).
STATUS_MAP = {
    "pending": "Pending",
    "assigned": "Assigned",
    "en_route": "In Progress",
    "in_progress": "In Progress",
    "resolved": "Resolved",
    "rejected": "Rejected",
}
CLOSED = {"Resolved", "Rejected"}


def _num(v):
    return v if isinstance(v, (int, float)) and not isinstance(v, bool) else None


def _iso(ts):
    """Firestore timestamps can carry nanoseconds; trim to microseconds so the backend can parse them."""
    if not isinstance(ts, str):
        return None
    m = re.match(r"^(.*?)(\.\d+)?Z$", ts)
    return f"{m.group(1)}{(m.group(2) or '')[:7]}Z" if m else ts


def _count(v):
    n = _num(v)
    return max(0, int(n)) if n is not None else None


def build_sos_payload(doc_id: str, data: dict, user: dict | None = None) -> dict:
    """Translate an app report document into the backend's /api/sos body."""
    user = user or {}
    lat, lng = _num(data.get("latitude")), _num(data.get("longitude"))
    has_point = lat is not None and lng is not None
    source = str(data.get("locationSource") or "").lower()
    if not has_point:
        source = "none"
    elif source not in ("gps", "manual"):
        source = "manual"

    assistance = [str(a) for a in (data.get("requiredAssistance") or [])]
    return {
        "device_id": str(data.get("userId") or doc_id),
        "reporter_name": user.get("fullName") or "Citizen",
        "phone": user.get("phone") or None,
        "type": TYPE_MAP.get(str(data.get("emergencyType", "")).strip().lower(), "other"),
        # only what the citizen wrote; severity, counts etc. travel as structured fields below
        "description": str(data.get("description") or "").strip(),
        # Address-only reports have no coordinates; 0,0 makes the website flag them for review.
        "latitude": lat if has_point else 0.0,
        "longitude": lng if has_point else 0.0,
        "gps_accuracy_m": _num(data.get("locationAccuracy")) if source == "gps" else None,
        "people_affected": max(1, int(_num(data.get("peopleAffected")) or 1)),
        # fields added in the dashboard upgrade (older backends simply ignore them)
        "reported_at": _iso(data.get("createdAt")),
        "original_type": data.get("emergencyType") or None,
        "severity": data.get("severity") or None,
        "injured_count": _count(data.get("injuredCount")),
        "trapped_count": _count(data.get("trappedCount")),
        "required_assistance": assistance or None,
        "address": data.get("address") or None,
        "location_source": source,
    }


def map_status(api_status: str) -> str:
    return STATUS_MAP.get(api_status, "Pending")


class Bridge:
    def __init__(self, io, api=API, key=API_KEY):
        self.io = io
        self.http = httpx.Client(base_url=api, headers={"X-API-Key": key}, timeout=10)
        self.lock = threading.Lock()
        self.links: dict[str, dict] = io.load_links()  # report id -> {incident_id, last_status}
        self.retry: dict[str, dict] = {}                # report id -> data, waiting for backend

    # ---- app -> website
    def push_new(self, doc_id: str, data: dict) -> bool:
        with self.lock:
            if doc_id in self.links:
                return True
        try:
            payload = build_sos_payload(doc_id, data, self.io.get_user(data.get("userId")))
            r = self.http.post("/api/sos", json=payload)
            r.raise_for_status()
            incident_id = r.json()["id"]
        except Exception as e:  # backend down, bad payload: keep and retry
            log.warning("push %s failed: %s", doc_id, e)
            with self.lock:
                self.retry[doc_id] = data
            return False
        link = {"incident_id": incident_id, "last_status": "Pending", "last_team": ""}
        self.io.save_link(doc_id, link)
        with self.lock:
            self.links[doc_id] = link
            self.retry.pop(doc_id, None)
        log.info("report %s -> incident #%s", doc_id, incident_id)
        return True

    def on_report(self, doc_id: str, data: dict):
        with self.lock:
            if doc_id in self.retry:  # already queued; sync_once retries it
                return
        if str(data.get("status", "Pending")).lower() == "pending":
            self.push_new(doc_id, data)

    # ---- website -> app
    def sync_once(self):
        with self.lock:
            retry = list(self.retry.items())
            open_links = [(d, l) for d, l in self.links.items() if l["last_status"] not in CLOSED]
        for doc_id, data in retry:
            self.push_new(doc_id, data)
        for doc_id, link in open_links:
            try:
                r = self.http.get(f"/api/sos/{link['incident_id']}/status")
                r.raise_for_status()
                s = r.json()
            except httpx.HTTPStatusError as e:
                if e.response.status_code == 404:
                    # The incident no longer exists in the backend database (for example it
                    # was reset). Forget the link; a still-Pending report is sent again.
                    log.warning("incident #%s for %s not found; dropping stale link", link["incident_id"], doc_id)
                    with self.lock:
                        self.links.pop(doc_id, None)
                    try:
                        self.io.delete_link(doc_id)
                    except Exception as e2:
                        log.warning("delete link %s failed: %s", doc_id, e2)
                else:
                    log.warning("status %s failed: %s", doc_id, e)
                continue
            except Exception as e:
                log.warning("status %s failed: %s", doc_id, e)
                continue
            status = map_status(s.get("status", "pending"))
            # the website drops the team name once resolved; keep showing the last one
            team = s.get("assigned_team") or link.get("last_team", "")
            if status == link["last_status"] and team == link.get("last_team", ""):
                continue
            try:
                self.io.write_back(doc_id, status, team)
            except Exception as e:
                log.warning("write back %s failed: %s", doc_id, e)
                continue
            link.update(last_status=status, last_team=team)
            self.io.save_link(doc_id, link)
            log.info("report %s -> %s %s", doc_id, status, team)

    def run_forever(self):
        self.io.watch(self.on_report)
        log.info("bridge running: watching Firestore, polling every %ss, backend %s", POLL_SECONDS, API)
        while True:
            try:
                self.sync_once()
            except Exception:
                log.exception("sync failed")
            time.sleep(POLL_SECONDS)


# ---------------------------------------------------------------- Firestore over REST
def enc(v):
    """Python value -> Firestore REST typed value."""
    if v is None:
        return {"nullValue": None}
    if isinstance(v, bool):
        return {"booleanValue": v}
    if isinstance(v, int):
        return {"integerValue": str(v)}
    if isinstance(v, float):
        return {"doubleValue": v}
    if isinstance(v, datetime):
        return {"timestampValue": v.astimezone(timezone.utc).strftime("%Y-%m-%dT%H:%M:%S.%fZ")}
    if isinstance(v, (list, tuple)):
        return {"arrayValue": {"values": [enc(x) for x in v]}}
    if isinstance(v, dict):
        return {"mapValue": {"fields": {k: enc(x) for k, x in v.items()}}}
    return {"stringValue": str(v)}


def dec(v):
    """Firestore REST typed value -> Python value."""
    if "stringValue" in v:
        return v["stringValue"]
    if "integerValue" in v:
        return int(v["integerValue"])
    if "doubleValue" in v:
        return float(v["doubleValue"])
    if "booleanValue" in v:
        return v["booleanValue"]
    if "timestampValue" in v:
        return v["timestampValue"]
    if "arrayValue" in v:
        return [dec(x) for x in v["arrayValue"].get("values", [])]
    if "mapValue" in v:
        return {k: dec(x) for k, x in v["mapValue"].get("fields", {}).items()}
    return None


def dec_doc(doc: dict) -> dict:
    return {k: dec(x) for k, x in doc.get("fields", {}).items()}


class FirestoreRestIO:
    """All Firestore access lives here so the logic above can be tested with a fake."""

    SCOPE = "https://www.googleapis.com/auth/datastore"

    def __init__(self, key_path=None, http=None, poll=POLL_SECONDS):
        raw = os.getenv("FIREBASE_SERVICE_ACCOUNT_JSON")  # hosting platforms: paste the key as a secret
        if raw and not key_path:
            self.sa = json.loads(raw)
        else:
            key_path = key_path or os.getenv("GOOGLE_APPLICATION_CREDENTIALS", "serviceAccountKey.json")
            with open(key_path, encoding="utf-8") as f:
                self.sa = json.load(f)
        self.project = self.sa["project_id"]
        self.http = http or httpx.Client(timeout=20)
        self.poll = poll
        self.root = f"projects/{self.project}/databases/(default)/documents"
        self.base = f"https://firestore.googleapis.com/v1/{self.root}"
        self._token, self._exp = None, 0.0

    # -- auth: service-account JWT exchanged for an access token (no google libraries needed)
    def _headers(self):
        if not self._token or time.time() > self._exp - 60:
            from jose import jwt

            now = int(time.time())
            assertion = jwt.encode(
                {"iss": self.sa["client_email"], "scope": self.SCOPE, "aud": self.sa["token_uri"],
                 "iat": now, "exp": now + 3600},
                self.sa["private_key"], algorithm="RS256")
            r = self.http.post(self.sa["token_uri"], data={
                "grant_type": "urn:ietf:params:oauth:grant-type:jwt-bearer", "assertion": assertion})
            self._check(r, "auth")
            body = r.json()
            self._token, self._exp = body["access_token"], time.time() + int(body.get("expires_in", 3600))
        return {"Authorization": f"Bearer {self._token}"}

    @staticmethod
    def _check(r, what):
        if r.status_code >= 400:
            raise RuntimeError(f"Firestore {what} failed ({r.status_code}): {r.text[:300]}")

    def _doc_name(self, path):
        return f"{self.root}/{path}"

    # -- reads
    def load_links(self):
        out, token = {}, None
        while True:
            params = {"pageSize": 300, **({"pageToken": token} if token else {})}
            r = self.http.get(f"{self.base}/bridge_links", params=params, headers=self._headers())
            if r.status_code == 404:
                return out
            self._check(r, "load_links")
            body = r.json()
            for d in body.get("documents", []):
                out[d["name"].rsplit("/", 1)[-1]] = dec_doc(d)
            token = body.get("nextPageToken")
            if not token:
                return out

    def get_user(self, uid):
        if not uid:
            return {}
        r = self.http.get(f"{self.base}/users/{quote(str(uid), safe='')}", headers=self._headers())
        if r.status_code == 404:
            return {}
        self._check(r, "get_user")
        return dec_doc(r.json())

    def pending_reports(self):
        body = {"structuredQuery": {
            "from": [{"collectionId": "emergency_reports"}],
            "where": {"fieldFilter": {"field": {"fieldPath": "status"}, "op": "EQUAL",
                                      "value": {"stringValue": "Pending"}}},
        }}
        r = self.http.post(f"{self.base}:runQuery", json=body, headers=self._headers())
        self._check(r, "query")
        return [(i["document"]["name"].rsplit("/", 1)[-1], dec_doc(i["document"]))
                for i in r.json() if "document" in i]

    def watch(self, callback):
        """Poll for new Pending reports in a background thread."""
        def loop():
            while True:
                try:
                    for doc_id, data in self.pending_reports():
                        callback(doc_id, data)
                except Exception as e:
                    log.warning("watch failed: %s", e)
                time.sleep(self.poll)

        threading.Thread(target=loop, daemon=True, name="firestore-watch").start()

    # -- writes
    def save_link(self, doc_id, link):
        r = self.http.patch(f"{self.base}/bridge_links/{quote(doc_id, safe='')}",
                            json={"fields": {k: enc(v) for k, v in link.items()}}, headers=self._headers())
        self._check(r, "save_link")

    def delete_link(self, doc_id):
        r = self.http.delete(f"{self.base}/bridge_links/{quote(doc_id, safe='')}", headers=self._headers())
        if r.status_code != 404:
            self._check(r, "delete_link")

    def write_back(self, doc_id, status, team):
        now = datetime.now(timezone.utc)
        report = self._doc_name(f"emergency_reports/{doc_id}")
        fields = {"status": enc(status)}
        mask = ["status"]
        if team:
            fields["assignedTeamName"] = enc(team)
            mask.append("assignedTeamName")
        writes = [{
            "update": {"name": report, "fields": fields},
            "updateMask": {"fieldPaths": mask},
            "updateTransforms": [
                {"fieldPath": "updatedAt", "setToServerValue": "REQUEST_TIME"},
                {"fieldPath": "statusHistory", "appendMissingElements": {
                    "values": [enc({"status": status, "at": now})]}},
            ],
            "currentDocument": {"exists": True},
        }]
        if team:
            writes.append({
                "update": {"name": f"{report}/assignment/current",
                           "fields": {"teamName": enc(team), "assignmentStatus": enc(status)}},
                "updateMask": {"fieldPaths": ["teamName", "assignmentStatus"]},
                "updateTransforms": [{"fieldPath": "updatedAt", "setToServerValue": "REQUEST_TIME"}],
            })
        r = self.http.post(f"{self.base}:commit", json={"writes": writes}, headers=self._headers())
        self._check(r, "write_back")


if __name__ == "__main__":
    logging.basicConfig(level=logging.INFO, format="%(asctime)s %(message)s")
    logging.getLogger("httpx").setLevel(logging.WARNING)  # hide one log line per HTTP call
    Bridge(FirestoreRestIO()).run_forever()
