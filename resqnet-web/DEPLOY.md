# Deploying RESQNET from GitHub

Dashboard -> GitHub Pages. Backend + Firestore bridge -> Render (one free web service). AI service -> Render (second free web service, optional).

```
Phone app -> Firestore -> [Render: backend + bridge] <- dashboard on GitHub Pages
```

## 1. Put the website in the repo
The repo currently holds only the Flutter app. Add the website in a `resqnet-web/` folder:

```
RESQNET/
  lib/ android/ ...            (existing Flutter app, untouched)
  resqnet-web/
    backend/  ai_service/  frontend/
  .github/workflows/ci.yml  deploy-pages.yml  keepalive.yml
  render.yaml
```
1. Clone your repo. Copy `resqnet\backend`, `resqnet\ai_service`, `resqnet\frontend` into `resqnet-web\`.
   Do NOT copy: `node_modules`, `.venv`, `*.db`, `dist`, `serviceAccountKey.json`.
2. Copy this kit over it (`.github`, `render.yaml`, and the four files in `resqnet-web/backend`).
3. Add to the repo's `.gitignore`:
   ```
   serviceAccountKey.json
   *service-account*.json
   .env
   *.db
   .venv/
   node_modules/
   dist/
   ```
4. Before committing run `git status` and confirm no key or `.env` file is listed.
   If a key was ever committed, delete the key in Firebase Console and generate a new one.

## 2. Code changes (give the prompt in the chat to Antigravity)
Needed so the dashboard on another domain can reach the backend, and so a public site has no demo logins.
Run the backend tests and `npm run build` afterwards.

## 3. Database
Render's free disk is wiped on restart, so SQLite data disappears. Create a free PostgreSQL
database (for example at neon.tech) and copy its connection string; you will paste it as `RESQNET_DB`.

## 4. Render
1. render.com > New > Blueprint > choose the GitHub repo. It reads `render.yaml`.
2. Fill the values it asks for:
   - `RESQNET_DB`: the PostgreSQL connection string
   - `FIREBASE_SERVICE_ACCOUNT_JSON`: open `serviceAccountKey.json`, copy everything, paste it
   - `RESQNET_ADMIN_EMAIL` / `RESQNET_ADMIN_PASSWORD`: your coordinator login (use a strong password)
   - `RESQNET_AI_URL`: leave empty for now
3. After the first deploy, open `resqnet-ai`, copy its URL (https://resqnet-ai-xxxx.onrender.com),
   set it as `RESQNET_AI_URL` on `resqnet-backend`, and redeploy it.
4. Open `https://<your-backend>.onrender.com/api/health`. It should return `{"ok":true,...}`.
   In the backend's Logs you should see `bridge running: watching Firestore`.
5. If your GitHub username or Pages address differs from `yogash-09.github.io`, edit
   `RESQNET_CORS_ORIGINS` (origin only, no path).

## 5. GitHub
1. Settings > Pages > Source: **GitHub Actions**.
2. Settings > Secrets and variables > Actions > **Variables** > New repository variable:
   `RESQNET_API_URL` = `https://<your-backend>.onrender.com` (no trailing slash).
3. Actions tab > "Deploy dashboard to GitHub Pages" > Run workflow (or push to `main`).
4. Your dashboard: `https://<owner>.github.io/<repo>/`.

## 6. Test
1. Open the dashboard URL (the first load can take 30-60 s while Render wakes up) and sign in.
2. Send an SOS from the app; it should appear on the dashboard within seconds.
3. Assign a team; the app's My Reports should change.

## Limits to know
- Free Render services sleep after ~15 min idle. While asleep, the bridge is not running and
  new SOS wait in Firestore. `keepalive.yml` pings the backend every 10 min to avoid this; GitHub
  can delay scheduled runs. For the demo day, open the dashboard 5 minutes early.
- Two always-on free services exceed Render's monthly free hours; only the backend is kept awake.
  The AI service wakes on request, so the first AI suggestion can take a minute.
- The repo must be public for free GitHub Pages. Never put keys or passwords in it.
- Pages and Render are for demos. A real emergency system needs monitoring, backups and official approval.
