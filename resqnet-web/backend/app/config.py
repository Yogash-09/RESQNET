"""RESQNET configuration. Override with environment variables."""
import os

SECRET_KEY = os.getenv("RESQNET_SECRET", "change-me-in-production")
ALGORITHM = "HS256"
TOKEN_MINUTES = 60 * 12

DATABASE_URL = os.getenv("RESQNET_DB", "sqlite:///./resqnet.db")

# API key the mobile app sends in the `X-API-Key` header when posting an SOS.
MOBILE_API_KEY = os.getenv("RESQNET_MOBILE_KEY", "resqnet-mobile-dev-key")

# URL of the separate Python AI triage service.
AI_SERVICE_URL = os.getenv("RESQNET_AI_URL", "http://localhost:8001")

# Incidents older than this many hours (based on reported_at) are marked stale.
STALE_HOURS = float(os.getenv("RESQNET_STALE_HOURS", "24"))

# ---- Verification rules (tune these for your region / demo) -------------
# Service area bounding box (min_lat, min_lng, max_lat, max_lng).
# Default: Tamil Nadu + surroundings. SOS from outside is flagged.
SERVICE_AREA = (7.5, 76.0, 14.0, 81.0)

# Reject GPS fixes less accurate than this (metres).
MAX_GPS_ACCURACY_M = 500

# A device may send at most this many SOS within the window below.
RATE_LIMIT_COUNT = 3
RATE_LIMIT_WINDOW_MIN = 10

# Two reports are "duplicates" if they are within this distance and time.
DUPLICATE_RADIUS_M = 150
DUPLICATE_WINDOW_MIN = 30

# Reported GPS vs. IP-derived / cell location may differ at most this much (km).
MAX_LOCATION_MISMATCH_KM = 100

# Score thresholds (0-100). >= VERIFIED  -> auto "verified"
#                           >= REVIEW    -> "needs_review"
#                           otherwise    -> "suspicious"
SCORE_VERIFIED = 70
SCORE_REVIEW = 40

# Keywords that raise urgency when found in the description.
URGENT_KEYWORDS = [
    "trapped", "drowning", "collapsed", "bleeding", "unconscious", "fire",
    "rising water", "stuck", "injured", "pregnant", "child", "elderly",
    "landslide", "buried", "heart", "breathing",
]
SPAM_KEYWORDS = ["test", "testing", "asdf", "lorem", "prank", "just checking"]
