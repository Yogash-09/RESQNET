"""Rule-based verification: is this SOS likely real or fake?

Every rule adds or subtracts points from a trust score that starts at 60.
The result is a *recommendation*: a human coordinator always has the final say
(verify / reject buttons in the dashboard).
"""
from datetime import timedelta

from sqlalchemy.orm import Session

from . import config
from .geo import haversine_km
from .models import Incident, utcnow


def _in_service_area(lat: float, lng: float) -> bool:
    a, b, c, d = config.SERVICE_AREA
    return a <= lat <= c and b <= lng <= d


def verify_incident(db: Session, inc: Incident) -> dict:
    score = 60
    reasons: list[str] = []
    duplicate_of = None

    # 1. Coordinates must be valid and inside the service area.
    if not (-90 <= inc.latitude <= 90 and -180 <= inc.longitude <= 180) or (
        inc.latitude == 0 and inc.longitude == 0
    ):
        score -= 60
        reasons.append("Invalid or null GPS coordinates (-60)")
    elif not _in_service_area(inc.latitude, inc.longitude):
        score -= 35
        reasons.append("Location is outside the configured service area (-35)")
    else:
        score += 10
        reasons.append("Location is inside the service area (+10)")

    # 2. GPS accuracy.
    if inc.gps_accuracy_m is not None:
        if inc.gps_accuracy_m > config.MAX_GPS_ACCURACY_M:
            score -= 15
            reasons.append(f"Poor GPS accuracy ({inc.gps_accuracy_m:.0f} m) (-15)")
        elif inc.gps_accuracy_m <= 50:
            score += 8
            reasons.append(f"Precise GPS fix ({inc.gps_accuracy_m:.0f} m) (+8)")

    # 3. GPS vs IP-derived location (catches spoofed / far-away reporters).
    if inc.ip_latitude is not None and inc.ip_longitude is not None:
        gap = haversine_km(inc.latitude, inc.longitude, inc.ip_latitude, inc.ip_longitude)
        if gap > config.MAX_LOCATION_MISMATCH_KM:
            score -= 20
            reasons.append(f"GPS is {gap:.0f} km from network location (-20)")
        else:
            score += 5
            reasons.append("GPS agrees with network location (+5)")

    # 4. Per-device rate limiting (relative to reported_at / created_at).
    ref_time = inc.created_at or utcnow()
    since = ref_time - timedelta(minutes=config.RATE_LIMIT_WINDOW_MIN)
    recent = (
        db.query(Incident)
        .filter(
            Incident.device_id == inc.device_id,
            Incident.created_at >= since,
            Incident.created_at <= ref_time,
            Incident.id != inc.id,
        )
        .count()
    )
    if recent >= config.RATE_LIMIT_COUNT:
        score -= 40
        reasons.append(f"Device sent {recent + 1} SOS in {config.RATE_LIMIT_WINDOW_MIN} min (-40)")

    # 5. Duplicate detection & clustering (same area <=150m, within +/-30m of reported_at).
    win_start = ref_time - timedelta(minutes=config.DUPLICATE_WINDOW_MIN)
    win_end = ref_time + timedelta(minutes=config.DUPLICATE_WINDOW_MIN)
    nearby = (
        db.query(Incident)
        .filter(
            Incident.created_at >= win_start,
            Incident.created_at <= win_end,
            Incident.id != inc.id,
            Incident.status != "rejected",
        )
        .order_by(Incident.id.asc())
        .all()
    )
    cluster_id = None
    other_device_match = None
    same_device_match = None
    for other in nearby:
        d_m = haversine_km(inc.latitude, inc.longitude, other.latitude, other.longitude) * 1000
        if d_m <= config.DUPLICATE_RADIUS_M:
            if cluster_id is None:
                cluster_id = other.cluster_id or other.id
                if other.cluster_id is None:
                    other.cluster_id = cluster_id
                duplicate_of = cluster_id
            if other.device_id != inc.device_id and other_device_match is None:
                other_device_match = (other.id, d_m)
            elif other.device_id == inc.device_id and same_device_match is None:
                same_device_match = other.id

    if other_device_match:
        oid, d_m = other_device_match
        score += 15
        reasons.append(f"Corroborated by another device #{oid} within {d_m:.0f} m (+15)")
    if same_device_match:
        score -= 10
        reasons.append(f"Same device already reported here (#{same_device_match}) (-10)")

    # 6. Description quality.
    text = (inc.description or "").strip().lower()
    if len(text) < 5:
        score -= 8
        reasons.append("Very short / empty description (-8)")
    if any(k in text for k in config.SPAM_KEYWORDS):
        score -= 30
        reasons.append("Looks like a test or prank message (-30)")
    if any(k in text for k in config.URGENT_KEYWORDS):
        score += 8
        reasons.append("Description contains genuine emergency details (+8)")

    # 7. Supporting evidence.
    if inc.media_url:
        score += 10
        reasons.append("Photo/video evidence attached (+10)")
    if inc.phone:
        score += 5
        reasons.append("Contact number provided (+5)")

    # 8. People affected sanity check.
    if inc.people_affected is not None and inc.people_affected > 200:
        score -= 15
        reasons.append("Implausible number of people affected (-15)")

    score = max(0, min(100, score))
    if score >= config.SCORE_VERIFIED:
        status = "verified"
    elif score >= config.SCORE_REVIEW:
        status = "needs_review"
    else:
        status = "suspicious"

    return {
        "score": score, "status": status, "reasons": reasons,
        "duplicate_of": duplicate_of, "cluster_id": cluster_id or inc.id,
    }


def triage_priority(inc: Incident) -> str:
    """Suggest a priority from app severity, trapped/injured counts, type, people affected, and keywords."""
    text = (inc.description or "").lower()
    hits = sum(1 for k in config.URGENT_KEYWORDS if k in text)
    pts = hits * 2
    pts += {"medical": 3, "fire": 3, "flood": 2, "landslide": 3, "earthquake": 3}.get(inc.type, 0)
    n = inc.people_affected or 1
    pts += 3 if n >= 10 else 2 if n >= 4 else 1 if n >= 2 else 0

    sev = (inc.severity or "").strip().lower()
    pts += {"critical": 5, "high": 3, "medium": 1, "low": 0}.get(sev, 0)
    trapped = inc.trapped_count or 0
    injured = inc.injured_count or 0
    if trapped > 0:
        pts += 4 + min(trapped, 4)
    if injured > 0:
        pts += 2 + min(injured, 4)

    if pts >= 8 or sev == "critical" or trapped >= 2:
        return "critical"
    if pts >= 5 or trapped > 0:
        return "high"
    if pts >= 3:
        return "medium"
    return "low"
