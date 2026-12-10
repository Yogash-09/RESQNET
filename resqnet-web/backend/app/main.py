import csv
import io
import json
from contextlib import asynccontextmanager
from datetime import datetime, timedelta, timezone

import httpx
from fastapi import BackgroundTasks, Depends, FastAPI, HTTPException, WebSocket, WebSocketDisconnect
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import StreamingResponse
from fastapi.security import OAuth2PasswordRequestForm
from sqlalchemy import func, inspect, text
from sqlalchemy.orm import Session

from . import allocation, config
from .auth import (create_token, current_user, hash_password, mobile_key,
                   require_roles, verify_password)
from .database import Base, SessionLocal, engine, get_db
from .geo import haversine_km
from .models import (AIAssessment, Assignment, Hospital, Incident, RescueTeam,
                     Resource, Shelter, StatusHistory, User, VolunteerOffer,
                     VolunteerTask, utcnow)
from .realtime import hub
from .schemas import (AIAssessmentOut, AssignIn, HospitalIn, HospitalOut,
                      IncidentOut, RegisterIn, ResourceIn, ResourceOut,
                      ShelterCheckInOut, ShelterIn, ShelterOut, SOSIn,
                      StatusHistoryOut, StatusUpdate, TeamLocationIn, TeamOut,
                      VerifyAction, VolunteerOfferIn, VolunteerOfferOut,
                      VolunteerTaskIn, VolunteerTaskOut)
from .seed import seed
from .verification import triage_priority, verify_incident

VALID_STATUS = {"pending", "assigned", "en_route", "in_progress", "resolved", "rejected"}


def _ensure_columns():
    insp = inspect(engine)
    if "users" in insp.get_table_names():
        cols = {c["name"] for c in insp.get_columns("users")}
        if "team_id" not in cols:
            with engine.begin() as conn:
                conn.execute(text("ALTER TABLE users ADD COLUMN team_id INTEGER REFERENCES rescue_teams(id)"))
    if "incidents" in insp.get_table_names():
        cols = {c["name"] for c in insp.get_columns("incidents")}
        new_inc_cols = {
            "cluster_id": "INTEGER",
            "reported_at": "DATETIME",
            "imported_at": "DATETIME",
            "original_type": "VARCHAR(80)",
            "severity": "VARCHAR(20)",
            "injured_count": "INTEGER DEFAULT 0",
            "trapped_count": "INTEGER DEFAULT 0",
            "required_assistance": "TEXT DEFAULT '[]'",
            "address": "VARCHAR(300)",
            "location_source": "VARCHAR(20)",
            "stale": "BOOLEAN DEFAULT 0",
            "is_simulated": "BOOLEAN DEFAULT 0",
        }
        with engine.begin() as conn:
            for col, ddl in new_inc_cols.items():
                if col not in cols:
                    conn.execute(text(f"ALTER TABLE incidents ADD COLUMN {col} {ddl}"))
    if "status_history" in insp.get_table_names():
        cols = {c["name"] for c in insp.get_columns("status_history")}
        with engine.begin() as conn:
            if "action" not in cols:
                conn.execute(text("ALTER TABLE status_history ADD COLUMN action VARCHAR(40) DEFAULT 'status_change'"))
            if "actor_name" not in cols:
                conn.execute(text("ALTER TABLE status_history ADD COLUMN actor_name VARCHAR(120) DEFAULT 'System'"))
    if "ai_assessments" in insp.get_table_names():
        cols = {c["name"] for c in insp.get_columns("ai_assessments")}
        if "possible_duplicate_of" not in cols:
            with engine.begin() as conn:
                conn.execute(text("ALTER TABLE ai_assessments ADD COLUMN possible_duplicate_of INTEGER"))


@asynccontextmanager
async def lifespan(app: FastAPI):
    config.check_production_settings()
    Base.metadata.create_all(engine)
    _ensure_columns()
    with SessionLocal() as db:
        seed(db)
    yield


app = FastAPI(title="RESQNET API", version="1.0.0", lifespan=lifespan)
app.add_middleware(CORSMiddleware, allow_origins=config.CORS_ORIGINS, allow_methods=["*"], allow_headers=["*"])


def _ai_out(a: AIAssessment) -> AIAssessmentOut:
    try:
        resources = json.loads(a.required_resources or "[]")
    except ValueError:
        resources = []
    return AIAssessmentOut(
        id=a.id, incident_id=a.incident_id, category=a.category,
        suggested_priority=a.suggested_priority, required_resources=resources,
        reason=a.reason or "", is_possible_duplicate=bool(a.is_possible_duplicate),
        possible_duplicate_of=a.possible_duplicate_of,
        created_at=a.created_at,
    )


def _cluster_counts(db: Session) -> dict[int, tuple[int, int]]:
    rows = (
        db.query(
            Incident.cluster_id,
            func.count(Incident.id),
            func.count(func.distinct(Incident.device_id)),
        )
        .filter(Incident.cluster_id.isnot(None), Incident.status != "rejected")
        .group_by(Incident.cluster_id)
        .all()
    )
    return {cid: (total, distinct_dev) for cid, total, distinct_dev in rows}


def _to_naive_utc(dt: datetime | None) -> datetime | None:
    if dt is None:
        return None
    if dt.tzinfo is not None:
        return dt.astimezone(timezone.utc).replace(tzinfo=None)
    return dt


def _parse_json_list(raw: str | None) -> list[str]:
    if not raw:
        return []
    try:
        val = json.loads(raw)
        return [str(x) for x in val] if isinstance(val, list) else []
    except ValueError:
        return []


def to_out(inc: Incident, db: Session | None = None, counts: dict[int, tuple[int, int]] | None = None) -> IncidentOut:
    team = None
    team_id = None
    assignment_status = None
    active = [a for a in inc.assignments if a.status != "done"]
    if active:
        latest = active[-1]
        team = latest.team.name
        team_id = latest.team_id
        assignment_status = latest.status
    elif inc.assignments:
        latest = inc.assignments[-1]
        team = latest.team.name
        team_id = latest.team_id
        assignment_status = latest.status
    total_reports = 1
    report_count = 1
    if inc.cluster_id is not None:
        if counts is not None:
            total_reports, report_count = counts.get(inc.cluster_id, (1, 1))
        elif db is not None:
            row = (
                db.query(func.count(Incident.id), func.count(func.distinct(Incident.device_id)))
                .filter(Incident.cluster_id == inc.cluster_id, Incident.status != "rejected")
                .first()
            )
            if row:
                total_reports, report_count = (row[0] or 1), (row[1] or 1)
    severity_levels = {"low": 0, "medium": 1, "high": 2, "critical": 3}
    sev_key = (inc.severity or "").strip().lower()
    mismatch = (
        sev_key in severity_levels
        and inc.priority in severity_levels
        and abs(severity_levels[sev_key] - severity_levels[inc.priority]) >= 2
    )
    return IncidentOut(
        id=inc.id, reporter_name=inc.reporter_name, device_id=inc.device_id, phone=inc.phone,
        type=inc.type, description=inc.description or "", people_affected=inc.people_affected or 1,
        latitude=inc.latitude, longitude=inc.longitude, gps_accuracy_m=inc.gps_accuracy_m,
        media_url=inc.media_url, verification_status=inc.verification_status,
        trust_score=inc.trust_score,
        verification_reasons=[r for r in (inc.verification_reasons or "").split("\n") if r],
        duplicate_of=inc.duplicate_of, cluster_id=inc.cluster_id,
        report_count=report_count, total_reports=total_reports,
        priority=inc.priority, status=inc.status,
        created_at=inc.created_at,
        reported_at=inc.reported_at or inc.created_at,
        imported_at=inc.imported_at,
        original_type=inc.original_type,
        severity=inc.severity,
        injured_count=inc.injured_count or 0,
        trapped_count=inc.trapped_count or 0,
        required_assistance=_parse_json_list(inc.required_assistance),
        address=inc.address,
        location_source=inc.location_source,
        stale=bool(inc.stale),
        is_simulated=bool(inc.is_simulated),
        severity_mismatch=mismatch,
        assigned_team=team, assigned_team_id=team_id,
        assignment_status=assignment_status,
        ai_assessment=_ai_out(inc.ai_assessments[-1]) if inc.ai_assessments else None,
    )


def log_status(db: Session, inc: Incident, new: str, note: str = "",
               actor_name: str = "System", action: str = "status_change"):
    db.add(StatusHistory(
        incident_id=inc.id, action=action, old_status=inc.status,
        new_status=new, actor_name=actor_name, note=note,
    ))
    inc.status = new


def _user_payload(u: User) -> dict:
    return {
        "id": u.id, "name": u.name, "email": u.email, "role": u.role,
        "team_id": u.team_id, "team_name": u.team.name if u.team else None,
    }


# ------------------------------------------------------------------ auth
@app.post("/api/auth/register")
def register(body: RegisterIn, db: Session = Depends(get_db)):
    if body.role not in ("volunteer", "rescue"):
        raise HTTPException(400, "Self-registration allowed for volunteer or rescue roles only")
    if db.query(User).filter(User.email == body.email.lower()).first():
        raise HTTPException(409, "Email already registered")
    team_id = body.team_id if body.role == "rescue" else None
    if team_id is not None and not db.get(RescueTeam, team_id):
        raise HTTPException(404, "Rescue team not found")
    u = User(name=body.name, email=body.email.lower(), password_hash=hash_password(body.password),
             role=body.role, team_id=team_id)
    db.add(u)
    db.commit()
    db.refresh(u)
    return _user_payload(u)


@app.post("/api/auth/login")
def login(form: OAuth2PasswordRequestForm = Depends(), db: Session = Depends(get_db)):
    u = db.query(User).filter(User.email == form.username.lower()).first()
    if not u or not verify_password(form.password, u.password_hash):
        raise HTTPException(401, "Wrong email or password")
    return {"access_token": create_token(u), "token_type": "bearer", "user": _user_payload(u)}


@app.get("/api/auth/me")
def me(user: User = Depends(current_user)):
    return _user_payload(user)


# ------------------------------------------------------------------ SOS from the mobile app
@app.post("/api/sos", status_code=201, dependencies=[Depends(mobile_key)])
async def receive_sos(body: SOSIn, background_tasks: BackgroundTasks, db: Session = Depends(get_db)):
    """Endpoint your mobile app / Firestore bridge calls. Needs header  X-API-Key: <RESQNET_MOBILE_KEY>."""
    data = body.model_dump()
    now = utcnow()
    event_time = _to_naive_utc(data.pop("reported_at", None)) or now
    req_assist = data.pop("required_assistance", None) or []
    data["injured_count"] = data.get("injured_count") or 0
    data["trapped_count"] = data.get("trapped_count") or 0
    is_stale = (now - event_time) > timedelta(hours=config.STALE_HOURS)

    inc = Incident(
        **data,
        created_at=event_time,
        reported_at=event_time,
        imported_at=now,
        required_assistance=json.dumps(req_assist),
        stale=is_stale,
    )
    db.add(inc)
    db.flush()

    result = verify_incident(db, inc)
    inc.trust_score = result["score"]
    inc.verification_status = result["status"]
    inc.verification_reasons = "\n".join(result["reasons"])
    inc.duplicate_of = result["duplicate_of"]
    inc.cluster_id = result["cluster_id"]
    inc.priority = triage_priority(inc)
    db.add(StatusHistory(
        incident_id=inc.id, action="created", old_status="", new_status="pending",
        actor_name=inc.reporter_name or "Mobile SOS",
        note=f"SOS received ({inc.verification_status}, trust {inc.trust_score})",
    ))
    db.commit()
    db.refresh(inc)

    out = to_out(inc, db=db)
    await hub.broadcast("incident_created", out.model_dump(mode="json"))
    if inc.verification_status in ("verified", "needs_review"):
        background_tasks.add_task(_run_ai_background, inc.id)
    return {"id": inc.id, "verification_status": inc.verification_status,
            "trust_score": inc.trust_score, "priority": inc.priority, "status": inc.status}


@app.get("/api/sos/{incident_id}/status", dependencies=[Depends(mobile_key)])
def sos_status(incident_id: int, db: Session = Depends(get_db)):
    """Lets the victim's app poll for progress."""
    inc = db.get(Incident, incident_id)
    if not inc:
        raise HTTPException(404, "Not found")
    out = to_out(inc)
    return {"id": inc.id, "status": inc.status, "assigned_team": out.assigned_team}


# ------------------------------------------------------------------ incidents (dashboard)
@app.get("/api/incidents", response_model=list[IncidentOut])
def list_incidents(status: str | None = None, verification: str | None = None,
                   db: Session = Depends(get_db), user: User = Depends(current_user)):
    q = db.query(Incident)
    if user.role == "rescue":
        if not user.team_id:
            return []
        q = q.filter(Incident.assignments.any(Assignment.team_id == user.team_id))
    elif user.role == "volunteer":
        q = q.filter(Incident.verification_status == "verified", Incident.status != "rejected")
    if status:
        q = q.filter(Incident.status == status)
    if verification:
        q = q.filter(Incident.verification_status == verification)
    counts = _cluster_counts(db)
    return [to_out(i, counts=counts) for i in q.order_by(Incident.created_at.desc()).limit(500).all()]


@app.get("/api/incidents/export.csv")
def export_incidents_csv(db: Session = Depends(get_db), user: User = Depends(require_roles("coordinator"))):
    buf = io.StringIO()
    w = csv.writer(buf)
    w.writerow(["id", "created_at", "type", "priority", "status", "verification_status",
                "trust_score", "people_affected", "latitude", "longitude", "assigned_team", "description"])
    counts = _cluster_counts(db)
    for inc in db.query(Incident).order_by(Incident.created_at.desc()).all():
        out = to_out(inc, counts=counts)
        w.writerow([
            out.id, out.created_at.isoformat(), out.type, out.priority, out.status,
            out.verification_status, out.trust_score, out.people_affected,
            out.latitude, out.longitude, out.assigned_team or "", out.description,
        ])
    buf.seek(0)
    return StreamingResponse(
        iter([buf.getvalue()]),
        media_type="text/csv",
        headers={"Content-Disposition": "attachment; filename=resqnet-incidents.csv"},
    )


@app.get("/api/incidents/{incident_id}/history", response_model=list[StatusHistoryOut])
def incident_history(incident_id: int, db: Session = Depends(get_db), user: User = Depends(current_user)):
    inc = db.get(Incident, incident_id)
    if not inc:
        raise HTTPException(404, "Incident not found")
    if user.role == "rescue" and (not user.team_id or not any(a.team_id == user.team_id for a in inc.assignments)):
        raise HTTPException(403, "Incident not assigned to your team")
    return (
        db.query(StatusHistory)
        .filter(StatusHistory.incident_id == incident_id)
        .order_by(StatusHistory.updated_at.asc(), StatusHistory.id.asc())
        .all()
    )


@app.get("/api/incidents/{incident_id}", response_model=IncidentOut)
def get_incident(incident_id: int, db: Session = Depends(get_db), user: User = Depends(current_user)):
    inc = db.get(Incident, incident_id)
    if not inc:
        raise HTTPException(404, "Incident not found")
    if user.role == "rescue":
        if not user.team_id or not any(a.team_id == user.team_id for a in inc.assignments):
            raise HTTPException(403, "Incident not assigned to your team")
    elif user.role == "volunteer" and inc.verification_status != "verified":
        raise HTTPException(403, "Not accessible")
    return to_out(inc, db=db)


@app.post("/api/incidents/{incident_id}/verify", response_model=IncidentOut)
async def verify_action(incident_id: int, body: VerifyAction, db: Session = Depends(get_db),
                        user: User = Depends(require_roles("coordinator"))):
    inc = db.get(Incident, incident_id)
    if not inc:
        raise HTTPException(404, "Incident not found")
    if body.action == "verify":
        inc.verification_status = "verified"
        db.add(StatusHistory(
            incident_id=inc.id, action="verified", old_status=inc.status, new_status=inc.status,
            actor_name=user.name, note=body.note or "Confirmed real by coordinator",
        ))
    elif body.action == "reject":
        inc.verification_status = "rejected"
        log_status(db, inc, "rejected", body.note or "Rejected as fake by coordinator",
                   actor_name=user.name, action="rejected")
    else:
        raise HTTPException(400, "action must be 'verify' or 'reject'")
    db.commit()
    db.refresh(inc)
    out = to_out(inc)
    await hub.broadcast("incident_updated", out.model_dump(mode="json"))
    return out


@app.patch("/api/incidents/{incident_id}/status", response_model=IncidentOut)
async def update_status(incident_id: int, body: StatusUpdate, db: Session = Depends(get_db),
                        user: User = Depends(require_roles("coordinator", "rescue"))):
    inc = db.get(Incident, incident_id)
    if not inc:
        raise HTTPException(404, "Incident not found")
    if body.status not in VALID_STATUS:
        raise HTTPException(400, f"status must be one of {sorted(VALID_STATUS)}")
    if user.role == "rescue":
        if body.status not in ("en_route", "in_progress", "resolved"):
            raise HTTPException(403, "Rescue teams can only mark en_route, in_progress, or resolved")
        active_for_team = [a for a in inc.assignments if a.team_id == user.team_id and a.status != "done"]
        if not user.team_id or not active_for_team:
            raise HTTPException(403, "Incident is not actively assigned to your team")
        for a in active_for_team:
            if body.status in ("en_route", "in_progress"):
                a.status = body.status
    log_status(db, inc, body.status, body.note or f"Updated to {body.status}", actor_name=user.name, action="status_change")
    if body.status in ("resolved", "rejected"):
        for a in inc.assignments:
            if a.status != "done":
                a.status = "done"
                a.team.available = True
    db.commit()
    db.refresh(inc)
    out = to_out(inc)
    await hub.broadcast("incident_updated", out.model_dump(mode="json"))
    if body.status in ("resolved", "rejected"):
        await hub.broadcast("teams_changed", {})
    return out


# ------------------------------------------------------------------ teams / shelters / assignment
@app.get("/api/teams", response_model=list[TeamOut])
def teams(db: Session = Depends(get_db), user: User = Depends(current_user)):
    return db.query(RescueTeam).all()


@app.post("/api/teams/{team_id}/location", response_model=TeamOut)
async def update_team_location(team_id: int, body: TeamLocationIn, db: Session = Depends(get_db),
                               user: User = Depends(require_roles("coordinator", "rescue"))):
    team = db.get(RescueTeam, team_id)
    if not team:
        raise HTTPException(404, "Team not found")
    if user.role == "rescue" and user.team_id != team_id:
        raise HTTPException(403, "You can only update your own team's location")
    team.latitude = body.latitude
    team.longitude = body.longitude
    db.commit()
    db.refresh(team)
    await hub.broadcast("team_location", {"team_id": team.id, "latitude": team.latitude, "longitude": team.longitude})
    return team


@app.get("/api/shelters", response_model=list[ShelterOut])
def shelters(db: Session = Depends(get_db), user: User = Depends(current_user)):
    return db.query(Shelter).all()


@app.post("/api/shelters", response_model=ShelterOut, status_code=201)
async def create_shelter(body: ShelterIn, db: Session = Depends(get_db),
                         user: User = Depends(require_roles("coordinator"))):
    avail = body.available_capacity if body.available_capacity is not None else body.capacity
    s = Shelter(name=body.name, capacity=body.capacity, available_capacity=min(avail, body.capacity),
                latitude=body.latitude, longitude=body.longitude)
    db.add(s)
    db.commit()
    db.refresh(s)
    await hub.broadcast("resources_changed", {})
    return s


@app.patch("/api/shelters/{shelter_id}", response_model=ShelterOut)
async def update_shelter(shelter_id: int, body: ShelterIn, db: Session = Depends(get_db),
                         user: User = Depends(require_roles("coordinator"))):
    s = db.get(Shelter, shelter_id)
    if not s:
        raise HTTPException(404, "Shelter not found")
    s.name = body.name
    s.capacity = body.capacity
    if body.available_capacity is not None:
        s.available_capacity = min(body.available_capacity, body.capacity)
    s.latitude = body.latitude
    s.longitude = body.longitude
    db.commit()
    db.refresh(s)
    await hub.broadcast("resources_changed", {})
    return s


@app.delete("/api/shelters/{shelter_id}")
async def delete_shelter(shelter_id: int, db: Session = Depends(get_db),
                         user: User = Depends(require_roles("coordinator"))):
    s = db.get(Shelter, shelter_id)
    if not s:
        raise HTTPException(404, "Shelter not found")
    db.delete(s)
    db.commit()
    await hub.broadcast("resources_changed", {})
    return {"ok": True}


@app.post("/api/shelters/{shelter_id}/checkin", response_model=ShelterOut)
async def shelter_checkin(shelter_id: int, body: ShelterCheckInOut, db: Session = Depends(get_db),
                          user: User = Depends(require_roles("coordinator", "volunteer"))):
    s = db.get(Shelter, shelter_id)
    if not s:
        raise HTTPException(404, "Shelter not found")
    if s.available_capacity < body.count:
        raise HTTPException(409, "Not enough free capacity in shelter")
    s.available_capacity -= body.count
    db.commit()
    db.refresh(s)
    await hub.broadcast("resources_changed", {})
    return s


@app.post("/api/shelters/{shelter_id}/checkout", response_model=ShelterOut)
async def shelter_checkout(shelter_id: int, body: ShelterCheckInOut, db: Session = Depends(get_db),
                           user: User = Depends(require_roles("coordinator", "volunteer"))):
    s = db.get(Shelter, shelter_id)
    if not s:
        raise HTTPException(404, "Shelter not found")
    s.available_capacity = min(s.capacity, s.available_capacity + body.count)
    db.commit()
    db.refresh(s)
    await hub.broadcast("resources_changed", {})
    return s


# ------------------------------------------------------------------ hospitals & resources
@app.get("/api/hospitals", response_model=list[HospitalOut])
def list_hospitals(db: Session = Depends(get_db), user: User = Depends(current_user)):
    return db.query(Hospital).all()


@app.post("/api/hospitals", response_model=HospitalOut, status_code=201)
async def create_hospital(body: HospitalIn, db: Session = Depends(get_db),
                          user: User = Depends(require_roles("coordinator"))):
    h = Hospital(**body.model_dump())
    db.add(h)
    db.commit()
    db.refresh(h)
    await hub.broadcast("resources_changed", {})
    return h


@app.patch("/api/hospitals/{hospital_id}", response_model=HospitalOut)
async def update_hospital(hospital_id: int, body: HospitalIn, db: Session = Depends(get_db),
                          user: User = Depends(require_roles("coordinator"))):
    h = db.get(Hospital, hospital_id)
    if not h:
        raise HTTPException(404, "Hospital not found")
    for k, v in body.model_dump().items():
        setattr(h, k, v)
    db.commit()
    db.refresh(h)
    await hub.broadcast("resources_changed", {})
    return h


@app.delete("/api/hospitals/{hospital_id}")
async def delete_hospital(hospital_id: int, db: Session = Depends(get_db),
                          user: User = Depends(require_roles("coordinator"))):
    h = db.get(Hospital, hospital_id)
    if not h:
        raise HTTPException(404, "Hospital not found")
    db.delete(h)
    db.commit()
    await hub.broadcast("resources_changed", {})
    return {"ok": True}


@app.get("/api/resources", response_model=list[ResourceOut])
def list_resources(db: Session = Depends(get_db), user: User = Depends(current_user)):
    return db.query(Resource).all()


@app.post("/api/resources", response_model=ResourceOut, status_code=201)
async def create_resource(body: ResourceIn, db: Session = Depends(get_db),
                          user: User = Depends(require_roles("coordinator"))):
    r = Resource(**body.model_dump())
    db.add(r)
    db.commit()
    db.refresh(r)
    await hub.broadcast("resources_changed", {})
    return r


@app.patch("/api/resources/{resource_id}", response_model=ResourceOut)
async def update_resource(resource_id: int, body: ResourceIn, db: Session = Depends(get_db),
                          user: User = Depends(require_roles("coordinator"))):
    r = db.get(Resource, resource_id)
    if not r:
        raise HTTPException(404, "Resource not found")
    for k, v in body.model_dump().items():
        setattr(r, k, v)
    db.commit()
    db.refresh(r)
    await hub.broadcast("resources_changed", {})
    return r


@app.delete("/api/resources/{resource_id}")
async def delete_resource(resource_id: int, db: Session = Depends(get_db),
                          user: User = Depends(require_roles("coordinator"))):
    r = db.get(Resource, resource_id)
    if not r:
        raise HTTPException(404, "Resource not found")
    db.delete(r)
    db.commit()
    await hub.broadcast("resources_changed", {})
    return {"ok": True}


@app.get("/api/incidents/{incident_id}/recommendations")
def recommendations(incident_id: int, db: Session = Depends(get_db),
                    user: User = Depends(require_roles("coordinator"))):
    inc = db.get(Incident, incident_id)
    if not inc:
        raise HTTPException(404, "Incident not found")
    return allocation.recommend_for_incident(db, inc)


@app.get("/api/allocation/plan")
def allocation_plan(db: Session = Depends(get_db), user: User = Depends(require_roles("coordinator"))):
    """Multi-incident plan: who should go where when several emergencies compete for teams."""
    return allocation.plan_multi_incident(db)


@app.post("/api/assignments")
async def assign(body: AssignIn, db: Session = Depends(get_db),
                 user: User = Depends(require_roles("coordinator"))):
    inc = db.get(Incident, body.incident_id)
    team = db.get(RescueTeam, body.team_id)
    if not inc or not team:
        raise HTTPException(404, "Incident or team not found")
    if inc.verification_status in ("suspicious", "rejected"):
        raise HTTPException(409, "Verify the report before assigning a team")
    if not team.available:
        raise HTTPException(409, "Team is busy")
    db.add(Assignment(incident_id=inc.id, team_id=team.id))
    team.available = False
    log_status(db, inc, "assigned", f"Assigned to {team.name}", actor_name=user.name, action="assigned")
    db.commit()
    db.refresh(inc)
    out = to_out(inc)
    await hub.broadcast("incident_updated", out.model_dump(mode="json"))
    await hub.broadcast("teams_changed", {})
    return out


def _build_ai_payload(db: Session, inc: Incident) -> dict:
    """Build non-PII payload for AI service (no names or phone numbers)."""
    ref = inc.created_at or utcnow()
    candidates = (
        db.query(Incident)
        .filter(
            Incident.id != inc.id,
            Incident.status != "rejected",
            Incident.created_at >= ref - timedelta(minutes=60),
            Incident.created_at <= ref + timedelta(minutes=60),
        )
        .all()
    )
    nearby = [
        {"id": o.id, "description": o.description or "", "lat": o.latitude, "lng": o.longitude}
        for o in candidates
        if haversine_km(inc.latitude, inc.longitude, o.latitude, o.longitude) <= 0.5
    ][:10]
    return {
        "description": inc.description or "",
        "type": inc.type,
        "original_type": inc.original_type,
        "severity": inc.severity,
        "people_affected": inc.people_affected or 1,
        "injured_count": inc.injured_count or 0,
        "trapped_count": inc.trapped_count or 0,
        "required_assistance": _parse_json_list(inc.required_assistance),
        "lat": inc.latitude,
        "lng": inc.longitude,
        "nearby_incidents": nearby,
    }


def _store_ai_result(db: Session, inc: Incident, data: dict) -> AIAssessment:
    dup_of = data.get("possible_duplicate_of") or inc.duplicate_of
    row = AIAssessment(
        incident_id=inc.id,
        category=data.get("category", inc.type),
        suggested_priority=data.get("suggested_priority", inc.priority),
        required_resources=json.dumps(data.get("required_resources", [])),
        reason=data.get("reason", ""),
        is_possible_duplicate=bool(data.get("is_possible_duplicate") or dup_of),
        possible_duplicate_of=dup_of,
    )
    db.add(row)
    db.commit()
    db.refresh(row)
    return row


async def _run_ai_background(incident_id: int):
    try:
        with SessionLocal() as db:
            inc = db.get(Incident, incident_id)
            if not inc:
                return
            payload = _build_ai_payload(db, inc)
            async with httpx.AsyncClient(timeout=3.0) as client:
                resp = await client.post(f"{config.AI_SERVICE_URL}/analyze", json=payload)
                resp.raise_for_status()
                data = resp.json()
            _store_ai_result(db, inc, data)
            db.refresh(inc)
            out = to_out(inc, db=db)
        await hub.broadcast("incident_updated", out.model_dump(mode="json"))
    except Exception:
        pass


@app.post("/api/ai/analyze/{incident_id}", response_model=AIAssessmentOut)
async def ai_analyze(incident_id: int, db: Session = Depends(get_db),
                     user: User = Depends(require_roles("coordinator"))):
    inc = db.get(Incident, incident_id)
    if not inc:
        raise HTTPException(404, "Incident not found")
    payload = _build_ai_payload(db, inc)
    try:
        async with httpx.AsyncClient(timeout=3.0) as client:
            resp = await client.post(f"{config.AI_SERVICE_URL}/analyze", json=payload)
            resp.raise_for_status()
            data = resp.json()
    except (httpx.RequestError, httpx.HTTPStatusError):
        raise HTTPException(503, "AI service is unavailable; coordinator can continue manual triage")

    row = _store_ai_result(db, inc, data)
    db.refresh(inc)
    await hub.broadcast("incident_updated", to_out(inc, db=db).model_dump(mode="json"))
    return _ai_out(row)


@app.get("/api/dashboard/stats")
def stats(db: Session = Depends(get_db), user: User = Depends(current_user)):
    inc = db.query(Incident)
    all_shelters = db.query(Shelter).all()
    total_cap = sum(s.capacity for s in all_shelters)
    free_cap = sum(s.available_capacity for s in all_shelters)
    occ_pct = round(((total_cap - free_cap) / total_cap) * 100) if total_cap > 0 else 0
    shortages = db.query(Resource).filter(Resource.quantity < Resource.min_threshold).count()
    last_inc = db.query(func.max(Incident.imported_at)).scalar() or db.query(func.max(Incident.created_at)).scalar()
    return {
        "total": inc.count(),
        "pending": inc.filter(Incident.status == "pending").count(),
        "needs_review": inc.filter(Incident.verification_status.in_(["needs_review", "suspicious"]),
                                   Incident.status != "rejected").count(),
        "critical": inc.filter(Incident.priority == "critical", Incident.status.notin_(["resolved", "rejected"])).count(),
        "resolved": inc.filter(Incident.status == "resolved").count(),
        "teams_available": db.query(RescueTeam).filter(RescueTeam.available.is_(True)).count(),
        "teams_busy": db.query(RescueTeam).filter(RescueTeam.available.is_(False)).count(),
        "shelters": len(all_shelters),
        "shelter_free": free_cap,
        "shelter_occupancy_pct": occ_pct,
        "resource_shortages": shortages,
        "last_incident_at": last_inc.isoformat() if last_inc else None,
    }


# ------------------------------------------------------------------ volunteer
def _offer_out(o: VolunteerOffer) -> VolunteerOfferOut:
    return VolunteerOfferOut(
        id=o.id, user_id=o.user_id, volunteer_name=o.user.name if o.user else "Volunteer",
        resource_type=o.resource_type, description=o.description or "",
        quantity=o.quantity, available=o.available, created_at=o.created_at,
    )


def _task_out(t: VolunteerTask) -> VolunteerTaskOut:
    return VolunteerTaskOut(
        id=t.id, title=t.title, description=t.description or "", location=t.location,
        status=t.status, accepted_by_user_id=t.accepted_by_user_id,
        accepted_by_name=t.accepted_by.name if t.accepted_by else None,
        created_at=t.created_at,
    )


@app.get("/api/volunteer/offers", response_model=list[VolunteerOfferOut])
def list_volunteer_offers(db: Session = Depends(get_db), user: User = Depends(current_user)):
    q = db.query(VolunteerOffer).order_by(VolunteerOffer.created_at.desc())
    if user.role == "volunteer":
        q = q.filter(VolunteerOffer.user_id == user.id)
    return [_offer_out(o) for o in q.all()]


@app.post("/api/volunteer/offers", response_model=VolunteerOfferOut, status_code=201)
async def create_volunteer_offer(body: VolunteerOfferIn, db: Session = Depends(get_db),
                                 user: User = Depends(require_roles("volunteer", "coordinator"))):
    offer = VolunteerOffer(user_id=user.id, resource_type=body.resource_type,
                           description=body.description, quantity=body.quantity)
    db.add(offer)
    db.commit()
    db.refresh(offer)
    out = _offer_out(offer)
    await hub.broadcast("volunteer_updated", out.model_dump(mode="json"))
    return out


@app.get("/api/volunteer/tasks", response_model=list[VolunteerTaskOut])
def list_volunteer_tasks(db: Session = Depends(get_db), user: User = Depends(current_user)):
    return [_task_out(t) for t in db.query(VolunteerTask).order_by(VolunteerTask.created_at.desc()).all()]


@app.post("/api/volunteer/tasks", response_model=VolunteerTaskOut, status_code=201)
async def create_volunteer_task(body: VolunteerTaskIn, db: Session = Depends(get_db),
                                user: User = Depends(require_roles("coordinator"))):
    task = VolunteerTask(title=body.title, description=body.description, location=body.location)
    db.add(task)
    db.commit()
    db.refresh(task)
    out = _task_out(task)
    await hub.broadcast("volunteer_updated", out.model_dump(mode="json"))
    return out


@app.post("/api/volunteer/tasks/{task_id}/accept", response_model=VolunteerTaskOut)
async def accept_volunteer_task(task_id: int, db: Session = Depends(get_db),
                                user: User = Depends(require_roles("volunteer"))):
    task = db.get(VolunteerTask, task_id)
    if not task:
        raise HTTPException(404, "Task not found")
    if task.status != "open":
        raise HTTPException(409, "Task is already accepted or completed")
    task.status = "accepted"
    task.accepted_by_user_id = user.id
    db.commit()
    db.refresh(task)
    out = _task_out(task)
    await hub.broadcast("volunteer_updated", out.model_dump(mode="json"))
    return out


@app.post("/api/volunteer/tasks/{task_id}/complete", response_model=VolunteerTaskOut)
async def complete_volunteer_task(task_id: int, db: Session = Depends(get_db),
                                  user: User = Depends(require_roles("volunteer", "coordinator"))):
    task = db.get(VolunteerTask, task_id)
    if not task:
        raise HTTPException(404, "Task not found")
    if task.status != "accepted":
        raise HTTPException(409, "Task must be accepted before completing")
    if user.role == "volunteer" and task.accepted_by_user_id != user.id:
        raise HTTPException(403, "Only the volunteer who accepted this task can complete it")
    task.status = "completed"
    db.commit()
    db.refresh(task)
    out = _task_out(task)
    await hub.broadcast("volunteer_updated", out.model_dump(mode="json"))
    return out


@app.post("/api/admin/simulate-disaster")
async def simulate_disaster(db: Session = Depends(get_db),
                            user: User = Depends(require_roles("coordinator"))):
    """Seed 12 realistic flood-scenario incidents around Pollachi for live demo."""
    if not config.ALLOW_SIMULATION:
        raise HTTPException(status_code=403, detail="Simulation is disabled on this server")
    scenarios = [
        ("Arun", "flood", "Family trapped on roof, rising water in Mahalingapuram", 5, 10.6590, 77.0090, 12),
        ("Priya", "flood", "வெள்ளம் வீட்டிற்குள் தண்ணீர் வருகிறது, குழந்தை சிக்கியுள்ளது", 4, 10.6620, 77.0120, 15),
        ("Karthik", "medical", "Elderly patient unconscious near Bus Stand, needs ambulance", 2, 10.6575, 77.0065, 10),
        ("Lakshmi", "evacuation", "18 residents stranded at Vadakkipalayam school", 18, 10.6480, 77.0220, 20),
        ("Ramesh", "fire", "Transformer short-circuit fire near Market Road", 3, 10.6540, 77.0150, 14),
        ("Meena", "flood", "Water entered ground floor, pregnant woman needs rescue", 3, 10.6670, 77.0020, 10),
        ("Suresh", "evacuation", "Bridge submerged near Aliyar road, 9 people stuck", 9, 10.6350, 77.0340, 18),
        ("Divya", "medical", "Child injured with bleeding leg in flood debris", 2, 10.6710, 76.9950, 12),
        ("Vikram", "flood", "बाढ़ का पानी बढ़ रहा है, मदद चाहिए", 6, 10.6510, 77.0280, 15),
        ("Anitha", "landslide", "Mudslide blocked road near foothills, 4 people trapped", 4, 10.6250, 77.0450, 25),
        ("Mani", "flood", "Drinking water shortage and power outage in relief lane", 12, 10.6640, 77.0190, 20),
        ("Nisha", "other", "Tree fallen on house roof, elderly couple stuck inside", 2, 10.6690, 77.0070, 16),
    ]
    created_ids = []
    for idx, (name, itype, desc, people, lat, lng, acc) in enumerate(scenarios):
        inc = Incident(
            reporter_name=name, device_id=f"sim-pollachi-{idx + 1}", phone=f"98765001{idx:02d}",
            type=itype, description=desc, people_affected=people,
            latitude=lat, longitude=lng, gps_accuracy_m=acc,
            is_simulated=True,
        )
        db.add(inc)
        db.flush()
        res = verify_incident(db, inc)
        inc.trust_score = res["score"]
        inc.verification_status = res["status"]
        inc.verification_reasons = "\n".join(res["reasons"])
        inc.duplicate_of = res["duplicate_of"]
        inc.cluster_id = res["cluster_id"]
        inc.priority = triage_priority(inc)
        db.add(StatusHistory(
            incident_id=inc.id, action="created", old_status="", new_status="pending",
            actor_name=f"Simulator ({user.name})",
            note=f"Simulated Pollachi flood SOS ({inc.verification_status})",
        ))
        created_ids.append(inc.id)
    db.commit()
    for inc_id in created_ids:
        inc = db.get(Incident, inc_id)
        if inc:
            await hub.broadcast("incident_created", to_out(inc, db=db).model_dump(mode="json"))
    return {"created": len(created_ids), "ids": created_ids}


@app.delete("/api/admin/simulated")
async def clear_simulated(db: Session = Depends(get_db),
                          user: User = Depends(require_roles("coordinator"))):
    """Remove all simulated incidents and free any teams assigned to them."""
    sim_ids = [r[0] for r in db.query(Incident.id).filter(Incident.is_simulated.is_(True)).all()]
    if sim_ids:
        for a in db.query(Assignment).filter(Assignment.incident_id.in_(sim_ids)).all():
            if a.status != "done" and a.team:
                a.team.available = True
        db.query(Assignment).filter(Assignment.incident_id.in_(sim_ids)).delete(synchronize_session=False)
        db.query(StatusHistory).filter(StatusHistory.incident_id.in_(sim_ids)).delete(synchronize_session=False)
        db.query(AIAssessment).filter(AIAssessment.incident_id.in_(sim_ids)).delete(synchronize_session=False)
        db.query(Incident).filter(Incident.id.in_(sim_ids)).delete(synchronize_session=False)
        db.commit()
    await hub.broadcast("teams_changed", {})
    return {"deleted": len(sim_ids)}


# ------------------------------------------------------------------ realtime
@app.websocket("/ws")
async def ws(websocket: WebSocket):
    await hub.connect(websocket)
    try:
        while True:
            await websocket.receive_text()  # keep-alive; clients don't need to send anything
    except WebSocketDisconnect:
        hub.disconnect(websocket)


@app.get("/api/health")
def health():
    return {"ok": True, "service_area": config.SERVICE_AREA}
