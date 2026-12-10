# RESQNET Command Centre (website)

Disaster-response coordination dashboard. It receives SOS reports from the RESQNET mobile app,
scores each one as **verified / needs review / suspicious** using location rules, shows them on a
live map, suggests rescue teams, and sends status updates back to the app.

```
Flutter app ──> Firestore ──> Firestore bridge ──> FastAPI backend ──WebSocket──> React dashboard
                    ▲                                   │  └── AI triage service (priority, resources)
                    └──────── status + team name ◄──────┘
```

## What it does
- **Verification** – trust score (0–100) from GPS accuracy, service-area check, per-device rate limit, spam words, duplicates and report age. Reports from several distinct devices at one place are grouped ("5 reports / 2 people confirming").
- **AI triage** – separate service suggests category, priority (critical/high/medium/low), required resources and likely duplicates.
- **Live dashboard** – map with clustered incidents, teams, shelters, hospitals, heat map, suspicious layer; stats cards; CSV export.
- **Allocation** – team recommendations by capability and distance, and a multi-incident plan.
- **Roles** – `coordinator` (everything), `rescue` (own team's incidents, status and location), `volunteer` (offer resources, accept tasks).
- **Resources** – shelters (check-in/out), hospital beds, supply stock with shortage alerts.
- **Firestore bridge** – pulls Pending reports from the app's `emergency_reports` collection and writes back `status`, `assignedTeamName`, `statusHistory` and `assignment/current`.

## Repository layout
```
resqnet-web/
  backend/      FastAPI API, verification, allocation, Firestore bridge (run_server.py)
  ai_service/   FastAPI triage service (port 8001)
  frontend/     React 18 + TypeScript + Vite + Tailwind + Leaflet
  DEPLOY.md     step-by-step deployment notes
```
`render.yaml` and `.github/workflows/` are in the repository root.

## Run locally
Requirements: Python 3.10+, Node 18+.

**1. Backend** (port 8000)
```bash
cd backend
python -m venv .venv
.venv\Scripts\activate            # macOS/Linux: source .venv/bin/activate
pip install -r requirements.txt
uvicorn app.main:app --port 8000
```
API docs: http://localhost:8000/docs. A SQLite file is created and seeded on first start.

**2. AI service** (port 8001)
```bash
cd ai_service
pip install -r requirements.txt
uvicorn main:app --port 8001
```

**3. Frontend** (port 5173)
```bash
cd frontend
npm install
npx vite --force
```
Open http://localhost:5173. In development the demo accounts are created:

| Role | Email | Password |
|---|---|---|
| Coordinator | `admin@resqnet.local` | `admin123` |
| Rescue | `rescue@resqnet.local` | `rescue123` |
| Volunteer | `volunteer@resqnet.local` | `volunteer123` |

**4. Firestore bridge (optional locally)**
Put the Firebase service-account key in `backend/serviceAccountKey.json` (never commit it), then run `python run_server.py` instead of `uvicorn`. It starts the API and the bridge together.

**5. Try it without the app**
```bash
cd backend && python demo_sos.py
```

## Configuration
Backend environment variables:

| Variable | Purpose |
|---|---|
| `RESQNET_ENV` | `production` turns on safety checks (see below) |
| `RESQNET_SECRET` | JWT signing key, 24+ random characters |
| `RESQNET_MOBILE_KEY` | key the bridge/app sends as `X-API-Key` |
| `RESQNET_DB` | database URL (Neon PostgreSQL in production; SQLite by default) |
| `RESQNET_CORS_ORIGINS` | comma-separated dashboard origins, e.g. `https://your-app.vercel.app` |
| `RESQNET_AI_URL` | URL of the AI service |
| `RESQNET_ADMIN_EMAIL`, `RESQNET_ADMIN_PASSWORD` | coordinator account, created or repaired on every start |
| `RESQNET_SEED_DEMO_USERS` | `1` creates the demo accounts above (default on in development, off in production) |
| `RESQNET_ALLOW_SIMULATION` | enables the "Simulate disaster" buttons (off in production) |
| `FIREBASE_SERVICE_ACCOUNT_JSON` | full contents of the service-account key |
| `RESQNET_BRIDGE` | `0` disables the bridge thread |

In production the backend refuses to start if the secret or mobile key is a default value, or if CORS is `*`.

Frontend (build-time) variables: `VITE_API_URL` (backend URL, no trailing slash), `VITE_BASE` (path prefix, default `/`), `VITE_SHOW_DEMO=1` (show demo logins). See the `.env.example` files.

## Deployment
| Part | Where | Notes |
|---|---|---|
| Backend + bridge | Render web service | root `resqnet-web/backend`, build `pip install -r requirements.txt`, start `python run_server.py` |
| AI service | Render web service | root `resqnet-web/ai_service`, start `uvicorn main:app --host 0.0.0.0 --port $PORT` |
| Database | Neon PostgreSQL | unpooled connection string in `RESQNET_DB` |
| Dashboard | Vercel (root `resqnet-web/frontend`) or GitHub Pages | set `VITE_API_URL` before building |

See `DEPLOY.md` for the full steps. The free Render plan sleeps after ~15 minutes idle; the `keepalive` workflow pings `/api/health`.

## Main API endpoints
| Method | Path | Use |
|---|---|---|
| POST | `/api/sos` | new SOS (needs `X-API-Key`) |
| GET | `/api/sos/{id}/status` | status for the app (needs `X-API-Key`) |
| POST | `/api/auth/login`, `/api/auth/register` | sign in / volunteer sign-up |
| GET | `/api/incidents`, `/api/incidents/export.csv` | dashboard list and CSV |
| POST | `/api/incidents/{id}/verify` | verify or reject |
| GET | `/api/incidents/{id}/recommendations` | suggested teams |
| POST | `/api/assignments` | assign a team |
| PATCH | `/api/incidents/{id}/status` | change status |
| GET | `/api/allocation/plan` | multi-incident plan |
| WS | `/ws` | live updates |
| GET | `/api/health` | health check |

## Tests
```bash
cd backend
python smoke_test.py
python test_roles.py        # and the other test_*.py files
cd ../frontend && npm run build
```

## Security notes
- Never commit `serviceAccountKey.json`, `.env` files or database files.
- Remove the demo accounts from any public database (`DELETE FROM users WHERE email LIKE '%@resqnet.local';`).
- The `/ws` WebSocket is not authenticated yet.
