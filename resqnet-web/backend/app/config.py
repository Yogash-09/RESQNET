"""RESQNET configuration. Override with environment variables."""
import os

ENV = os.getenv("RESQNET_ENV", "development")
IS_PRODUCTION = ENV == "production"

SECRET_KEY = os.getenv("RESQNET_SECRET", "change-me-in-production")
ALGORITHM = "HS256"
TOKEN_MINUTES = 60 * 12

DATABASE_URL = os.getenv("RESQNET_DB", "sqlite:///./resqnet.db")
# Render/Heroku-style URLs start with postgres:// which SQLAlchemy 2 rejects.
if DATABASE_URL.startswith("postgres://"):
    DATABASE_URL = "postgresql://" + DATABASE_URL[len("postgres://"):]

# API key the mobile app sends in the `X-API-Key` header when posting an SOS.
MOBILE_API_KEY = os.getenv("RESQNET_MOBILE_KEY", "resqnet-mobile-dev-key")

# Browser origins allowed to call the API (comma separated). "*" only for local dev.
CORS_ORIGINS = [o.strip() for o in os.getenv("RESQNET_CORS_ORIGINS", "*").split(",") if o.strip()]

# Demo users (admin123 etc.) are created only when this is "1" (default: on in dev, off in production).
SEED_DEMO_USERS = os.getenv("RESQNET_SEED_DEMO_USERS", "0" if IS_PRODUCTION else "1") == "1"
# In production the first coordinator is created from these.
ADMIN_EMAIL = os.getenv("RESQNET_ADMIN_EMAIL", "")
ADMIN_PASSWORD = os.getenv("RESQNET_ADMIN_PASSWORD", "")

# Simulated disaster data: allowed in dev, off in production unless explicitly enabled.
ALLOW_SIMULATION = os.getenv("RESQNET_ALLOW_SIMULATION", "0" if IS_PRODUCTION else "1") == "1"


def check_production_settings():
    """Refuse to start in production with insecure defaults."""
    if not IS_PRODUCTION:
        return
    problems = []
    if SECRET_KEY == "change-me-in-production" or len(SECRET_KEY) < 24:
        problems.append("RESQNET_SECRET must be set to a long random value")
    if MOBILE_API_KEY == "resqnet-mobile-dev-key":
        problems.append("RESQNET_MOBILE_KEY must be changed from the default")
    if "*" in CORS_ORIGINS:
        problems.append("RESQNET_CORS_ORIGINS must list your dashboard origin, not *")
    if problems:
        raise RuntimeError("Unsafe production config: " + "; ".join(problems))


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
