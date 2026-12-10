"""Smart rescue-team allocation.

Single incident: rank available teams by capability match, distance and capacity.
Multi incident (the signature feature): greedily assign the scarcest teams to the
most urgent incidents so one nearby team isn't wasted on a low-priority call.
"""
from sqlalchemy.orm import Session

from .geo import haversine_km
from .models import Incident, RescueTeam

PRIORITY_WEIGHT = {"critical": 4, "high": 3, "medium": 2, "low": 1}

# Which team capability suits which incident type.
CAPABILITY_FOR = {
    "flood": {"flood": 1.0, "evacuation": 0.6, "general": 0.4},
    "medical": {"medical": 1.0, "general": 0.4},
    "fire": {"fire": 1.0, "general": 0.4},
    "evacuation": {"evacuation": 1.0, "flood": 0.6, "general": 0.5},
    "landslide": {"general": 0.8, "evacuation": 0.6, "medical": 0.4},
    "earthquake": {"general": 0.8, "medical": 0.6, "evacuation": 0.6},
    "other": {"general": 1.0},
}


def score_team(inc: Incident, team: RescueTeam) -> dict:
    dist = haversine_km(inc.latitude, inc.longitude, team.latitude, team.longitude)
    cap = CAPABILITY_FOR.get(inc.type, CAPABILITY_FOR["other"]).get(team.capability, 0.1)
    distance_score = 1 / (1 + dist)             # closer is better
    capacity_score = min(team.capacity / max(inc.people_affected or 1, 1), 1.0)
    total = 0.5 * cap + 0.35 * distance_score * 3 + 0.15 * capacity_score
    return {
        "team_id": team.id,
        "team_name": team.name,
        "capability": team.capability,
        "distance_km": round(dist, 2),
        "capability_match": cap,
        "score": round(total, 3),
    }


def recommend_for_incident(db: Session, inc: Incident, limit: int = 3) -> list[dict]:
    teams = db.query(RescueTeam).filter(RescueTeam.available.is_(True)).all()
    ranked = sorted((score_team(inc, t) for t in teams), key=lambda r: -r["score"])[:limit]
    busy = db.query(RescueTeam).filter(RescueTeam.available.is_(False)).all()
    for r in ranked:
        r["reason"] = (
            f"{r['capability']} team, {r['distance_km']} km away, available"
            + (" - capability matches incident type" if r["capability_match"] >= 1.0 else "")
        )
    # Explain why a closer-but-busy team was skipped.
    if ranked and busy:
        closest_busy = min(busy, key=lambda t: haversine_km(inc.latitude, inc.longitude, t.latitude, t.longitude))
        d = haversine_km(inc.latitude, inc.longitude, closest_busy.latitude, closest_busy.longitude)
        if d < ranked[0]["distance_km"]:
            ranked[0]["note"] = f"{closest_busy.name} is closer ({d:.1f} km) but currently busy"
    return ranked


def plan_multi_incident(db: Session) -> list[dict]:
    """Return a proposed assignment plan across all open, non-suspicious incidents."""
    incidents = (
        db.query(Incident)
        .filter(
            Incident.status == "pending",
            Incident.verification_status.in_(["verified", "needs_review"]),
            Incident.stale.is_(False),
        )
        .all()
    )
    incidents.sort(key=lambda i: (-PRIORITY_WEIGHT.get(i.priority, 1), -(i.people_affected or 1)))
    free = {t.id: t for t in db.query(RescueTeam).filter(RescueTeam.available.is_(True)).all()}

    plan = []
    for inc in incidents:
        if not free:
            plan.append({"incident_id": inc.id, "priority": inc.priority, "type": inc.type,
                         "team": None, "reason": "No free teams left - queue or request mutual aid"})
            continue
        best = max((score_team(inc, t) for t in free.values()), key=lambda r: r["score"])
        free.pop(best["team_id"])
        plan.append({
            "incident_id": inc.id, "priority": inc.priority, "type": inc.type,
            "team": {"id": best["team_id"], "name": best["team_name"]},
            "distance_km": best["distance_km"],
            "reason": f"{best['team_name']} ({best['capability']}) is the best remaining match, {best['distance_km']} km away",
        })
    return plan
