import { useCallback, useEffect, useMemo, useRef, useState } from "react";
import { api, del, getToken, Hospital, Incident, post, Resource, Shelter, Stats, Team, VolunteerOffer, VolunteerTask } from "../api";
import type { User } from "../App";
import MapView, { PRIORITY_COLOR } from "./MapView";
import IncidentPanel from "./IncidentPanel";
import PlanModal from "./PlanModal";
import ResourcesModal from "./ResourcesModal";
import VolunteerPanel from "./VolunteerPanel";

type Filter = "all" | "review" | "verified" | "active" | "resolved";
type SourceFilter = "real" | "simulated" | "all";

function formatRelativeTime(iso: string): string {
  const diffSec = Math.max(0, Math.floor((Date.now() - +new Date(iso.endsWith("Z") ? iso : iso + "Z")) / 1000));
  if (diffSec < 60) return `${diffSec}s ago`;
  const min = Math.floor(diffSec / 60);
  if (min < 60) return `${min} min ago`;
  const hr = Math.floor(min / 60);
  if (hr < 24) return `${hr}h ago`;
  return `${Math.floor(hr / 24)}d ago`;
}

const FILTERS: { key: Filter; label: string }[] = [
  { key: "all", label: "All" },
  { key: "review", label: "Needs review" },
  { key: "verified", label: "Verified" },
  { key: "active", label: "In progress" },
  { key: "resolved", label: "Closed" },
];

const PRIORITY_ORDER = { critical: 0, high: 1, medium: 2, low: 3 } as const;

function playAlertBeep() {
  try {
    const Ctx = window.AudioContext || (window as unknown as { webkitAudioContext: typeof AudioContext }).webkitAudioContext;
    if (!Ctx) return;
    const ctx = new Ctx();
    const osc = ctx.createOscillator();
    const gain = ctx.createGain();
    osc.type = "sine";
    osc.frequency.value = 880;
    gain.gain.value = 0.08;
    osc.connect(gain);
    gain.connect(ctx.destination);
    osc.start();
    osc.stop(ctx.currentTime + 0.18);
  } catch {
    /* ignore audio autoplay blocks */
  }
}

export default function Dashboard({ user, onLogout }: { user: User; onLogout: () => void }) {
  const [incidents, setIncidents] = useState<Incident[]>([]);
  const [teams, setTeams] = useState<Team[]>([]);
  const [shelters, setShelters] = useState<Shelter[]>([]);
  const [hospitals, setHospitals] = useState<Hospital[]>([]);
  const [resources, setResources] = useState<Resource[]>([]);
  const [stats, setStats] = useState<Stats | null>(null);
  const [offers, setOffers] = useState<VolunteerOffer[]>([]);
  const [tasks, setTasks] = useState<VolunteerTask[]>([]);
  const [selectedId, setSelectedId] = useState<number | null>(null);
  const [filter, setFilter] = useState<Filter>("all");
  const [sourceFilter, setSourceFilter] = useState<SourceFilter>("real");
  const [fitTrigger, setFitTrigger] = useState(0);
  const [layers, setLayers] = useState({ teams: true, shelters: true, hospitals: true, fake: true, heatmap: false });
  const [showPlan, setShowPlan] = useState(false);
  const [showResources, setShowResources] = useState(false);
  const [teamsVersion, setTeamsVersion] = useState(0);
  const [live, setLive] = useState(false);
  const [loading, setLoading] = useState(true);
  const [apiError, setApiError] = useState<string | null>(null);
  const [toast, setToast] = useState<string | null>(null);
  const [criticalAlert, setCriticalAlert] = useState(false);
  const [theme, setTheme] = useState<"dark" | "light">(() => (localStorage.getItem("resqnet_theme") === "light" ? "light" : "dark"));
  const [simBusy, setSimBusy] = useState(false);
  const canManage = user.role === "coordinator";
  const isRescue = user.role === "rescue";
  const isVolunteer = user.role === "volunteer";
  const canUpdateStatus = canManage || isRescue;

  const refresh = useCallback(async () => {
    try {
      const reqs: Promise<unknown>[] = [
        api<Incident[]>("/api/incidents"),
        api<Team[]>("/api/teams"),
        api<Shelter[]>("/api/shelters"),
        api<Hospital[]>("/api/hospitals"),
        api<Resource[]>("/api/resources"),
        api<Stats>("/api/dashboard/stats"),
      ];
      if (user.role === "volunteer" || user.role === "coordinator") {
        reqs.push(api<VolunteerOffer[]>("/api/volunteer/offers"));
        reqs.push(api<VolunteerTask[]>("/api/volunteer/tasks"));
      }
      const [i, t, s, h, r, st, vo, vt] = await Promise.all(reqs);
      setIncidents(i as Incident[]);
      setTeams(t as Team[]);
      setShelters(s as Shelter[]);
      setHospitals(h as Hospital[]);
      setResources(r as Resource[]);
      setStats(st as Stats);
      if (vo) setOffers(vo as VolunteerOffer[]);
      if (vt) setTasks(vt as VolunteerTask[]);
      setApiError(null);
    } catch (err) {
      const e = err as { status?: number; message?: string };
      if (e.status === 401) throw err;
      setApiError(e.message || "Backend API unreachable");
    } finally {
      setLoading(false);
    }
  }, [user.role]);

  useEffect(() => {
    refresh().catch((e) => e.status === 401 && onLogout());
  }, [refresh, onLogout]);

  // Live updates over WebSocket, with auto-reconnect.
  const refreshRef = useRef(refresh);
  refreshRef.current = refresh;
  useEffect(() => {
    let ws: WebSocket | null = null;
    let timer: number | undefined;
    let closed = false;
    const connect = () => {
      const proto = location.protocol === "https:" ? "wss" : "ws";
      ws = new WebSocket(`${proto}://${location.host}/ws`);
      ws.onopen = () => setLive(true);
      ws.onclose = () => {
        setLive(false);
        if (!closed) timer = window.setTimeout(connect, 2000);
      };
      ws.onmessage = (m) => {
        const msg = JSON.parse(m.data);
        if (msg.event === "team_location") {
          const { team_id, latitude, longitude } = msg.data;
          setTeams((prev) => prev.map((t) => (t.id === team_id ? { ...t, latitude, longitude } : t)));
          setTeamsVersion((v) => v + 1);
          return;
        }
        if (msg.event === "incident_created") {
          const inc: Incident = msg.data;
          const isCrit = inc.priority === "critical" && !inc.stale;
          if (isCrit) {
            playAlertBeep();
            setCriticalAlert(true);
            window.setTimeout(() => setCriticalAlert(false), 6000);
          }
          setToast(`${isCrit ? "CRITICAL " : ""}New SOS #${inc.id}: ${inc.type} · ${inc.verification_status.replace("_", " ")}`);
          window.setTimeout(() => setToast(null), 5000);
        }
        refreshRef.current().catch(() => undefined);
      };
    };
    connect();
    return () => {
      closed = true;
      window.clearTimeout(timer);
      ws?.close();
    };
  }, []);

  const sourceFiltered = useMemo(() => {
    if (sourceFilter === "real") return incidents.filter((i) => !i.is_simulated);
    if (sourceFilter === "simulated") return incidents.filter((i) => !!i.is_simulated);
    return incidents;
  }, [incidents, sourceFilter]);

  const filtered = useMemo(() => {
    const f = sourceFiltered.filter((i) => {
      switch (filter) {
        case "review": return (i.verification_status === "needs_review" || i.verification_status === "suspicious") && i.status === "pending";
        case "verified": return i.verification_status === "verified" && i.status === "pending";
        case "active": return i.status === "assigned" || i.status === "in_progress";
        case "resolved": return i.status === "resolved" || i.status === "rejected";
        default: return true;
      }
    });
    return f.sort(
      (a, b) =>
        PRIORITY_ORDER[a.priority] - PRIORITY_ORDER[b.priority] ||
        +new Date(b.created_at) - +new Date(a.created_at)
    );
  }, [sourceFiltered, filter]);

  const selected = incidents.find((i) => i.id === selectedId) ?? null;

  const routeLine = useMemo<[number, number][] | null>(() => {
    if (!isRescue || !user.team_id) return null;
    const myTeam = teams.find((t) => t.id === user.team_id);
    const target = selected ?? incidents.find((i) => i.status !== "resolved" && i.status !== "rejected") ?? null;
    if (!myTeam || !target) return null;
    return [
      [myTeam.latitude, myTeam.longitude],
      [target.latitude, target.longitude],
    ];
  }, [isRescue, user.team_id, teams, selected, incidents]);

  const sendTeamLocation = () => {
    if (!user.team_id) return;
    const myTeam = teams.find((t) => t.id === user.team_id);
    const fallbackLat = (myTeam?.latitude ?? 10.66) + 0.002;
    const fallbackLng = (myTeam?.longitude ?? 77.01) + 0.002;
    if (navigator.geolocation) {
      navigator.geolocation.getCurrentPosition(
        (pos) => post(`/api/teams/${user.team_id}/location`, { latitude: pos.coords.latitude, longitude: pos.coords.longitude }).catch(() => undefined),
        () => post(`/api/teams/${user.team_id}/location`, { latitude: fallbackLat, longitude: fallbackLng }).catch(() => undefined),
        { timeout: 3000 }
      );
    } else {
      post(`/api/teams/${user.team_id}/location`, { latitude: fallbackLat, longitude: fallbackLng }).catch(() => undefined);
    }
  };

  const exportCsv = async () => {
    const token = getToken();
    const res = await fetch("/api/incidents/export.csv", {
      headers: token ? { Authorization: `Bearer ${token}` } : {},
    });
    if (!res.ok) return;
    const blob = await res.blob();
    const url = URL.createObjectURL(blob);
    const a = document.createElement("a");
    a.href = url;
    a.download = "resqnet-incidents.csv";
    a.click();
    URL.revokeObjectURL(url);
  };

  const toggleTheme = () => {
    const next = theme === "dark" ? "light" : "dark";
    setTheme(next);
    localStorage.setItem("resqnet_theme", next);
  };

  const simulateDisaster = async () => {
    setSimBusy(true);
    try {
      await post("/api/admin/simulate-disaster", {});
      setSourceFilter("all");
      setFitTrigger((n) => n + 1);
      await refresh();
    } finally {
      setSimBusy(false);
    }
  };

  const clearSimulated = async () => {
    setSimBusy(true);
    try {
      await del("/api/admin/simulated");
      await refresh();
    } finally {
      setSimBusy(false);
    }
  };

  return (
    <div className={`flex h-full flex-col ${theme === "light" ? "bg-slate-100 text-slate-900" : "bg-slate-950 text-slate-100"}`}>
      {/* top bar */}
      <header className={`flex flex-wrap items-center justify-between gap-2 border-b px-4 py-2 ${theme === "light" ? "border-slate-300 bg-white" : "border-slate-800 bg-slate-900"}`}>
        <div className="flex items-center gap-4">
          <div className="text-lg font-bold tracking-tight">
            RESQ<span className="text-red-500">NET</span>
          </div>
          <span className={`flex items-center gap-1 text-xs ${live ? "text-emerald-400" : "text-slate-500"}`}>
            <span className={`h-2 w-2 rounded-full ${live ? "bg-emerald-400" : "bg-slate-600"}`} />
            {live ? "Live" : "Reconnecting…"}
          </span>
          <span
            className="rounded-full border border-slate-700 bg-slate-800/70 px-2.5 py-0.5 text-[11px] text-slate-300"
            title={stats?.last_incident_at ? new Date(stats.last_incident_at + "Z").toLocaleString() : "No SOS received yet"}
          >
            Bridge: {stats?.last_incident_at ? `last SOS ${formatRelativeTime(stats.last_incident_at)}` : "waiting for SOS"}
          </span>
        </div>
        <div className="flex flex-wrap items-center gap-2 text-sm">
          {canManage && (
            <>
              <button disabled={simBusy} onClick={simulateDisaster} className="rounded-lg bg-amber-600 px-3 py-1.5 text-xs font-semibold text-white hover:bg-amber-500 disabled:opacity-50">
                {simBusy ? "Simulating…" : "🌊 Simulate disaster"}
              </button>
              <button disabled={simBusy} onClick={clearSimulated} className="rounded-lg bg-slate-800 px-3 py-1.5 text-xs font-semibold text-slate-200 hover:bg-slate-700 disabled:opacity-50">
                🧹 Clear simulated data
              </button>
              <button onClick={exportCsv} className="rounded-lg bg-slate-800 px-3 py-1.5 text-xs font-semibold text-slate-100 hover:bg-slate-700">
                ⬇ Export CSV
              </button>
              <button onClick={() => setShowResources(true)} className="rounded-lg bg-slate-800 px-3 py-1.5 text-xs font-semibold text-slate-100 hover:bg-slate-700">
                🏥 Resources & Shelters
              </button>
              <button onClick={() => setShowPlan(true)} className="rounded-lg bg-sky-600 px-3 py-1.5 text-xs font-semibold text-white hover:bg-sky-500">
                ⚡ Multi-incident plan
              </button>
            </>
          )}
          {isRescue && user.team_id && (
            <button onClick={sendTeamLocation} className="rounded-lg bg-emerald-700 px-3 py-1.5 text-xs font-semibold text-white hover:bg-emerald-600">
              📍 Update my GPS
            </button>
          )}
          <button onClick={toggleTheme} title="Toggle dark/light mode" className="rounded-lg border border-slate-700 px-2 py-1 text-xs">
            {theme === "dark" ? "☀️" : "🌙"}
          </button>
          <span className="text-slate-400">
            {user.name} <span className="rounded bg-slate-800 px-1.5 py-0.5 text-xs">{user.role}</span>
            {user.team_name && <span className="ml-1 rounded bg-sky-900/60 px-1.5 py-0.5 text-xs text-sky-300">{user.team_name}</span>}
          </span>
          <button onClick={onLogout} className="text-xs text-slate-400 hover:text-white">Sign out</button>
        </div>
      </header>

      {apiError && (
        <div className="flex items-center justify-between bg-red-900/90 px-4 py-2 text-xs text-red-100">
          <span>⚠️ API connection error: {apiError}</span>
          <button onClick={() => refresh().catch(() => undefined)} className="rounded bg-red-700 px-2 py-0.5 font-semibold hover:bg-red-600">
            Retry
          </button>
        </div>
      )}

      {/* stat cards */}
      {loading && !stats && (
        <div className="grid grid-cols-2 gap-2 border-b border-slate-800 bg-slate-900/50 p-3 md:grid-cols-7">
          {Array.from({ length: 7 }).map((_, idx) => (
            <div key={idx} className="h-14 animate-pulse rounded-lg border border-slate-800 bg-slate-800/60" />
          ))}
        </div>
      )}
      {stats && (
        <div className="grid grid-cols-2 gap-2 border-b border-slate-800 bg-slate-900/50 p-3 md:grid-cols-7">
          <Stat label="Total reports" value={stats.total} />
          <Stat label="Pending" value={stats.pending} />
          <Stat label="Need review" value={stats.needs_review} tone="amber" />
          <Stat label="Critical" value={stats.critical} tone="red" />
          <Stat label="Teams free / busy" value={`${stats.teams_available} / ${stats.teams_busy}`} tone="sky" />
          <Stat label="Shelter occupancy" value={`${stats.shelter_occupancy_pct ?? 0}% (${stats.shelter_free} free)`} tone="green" />
          <Stat label="Resource shortages" value={stats.resource_shortages ?? 0} tone={(stats.resource_shortages ?? 0) > 0 ? "red" : "green"} />
        </div>
      )}

      <div className="flex min-h-0 flex-1 flex-col md:flex-row">
        {isVolunteer ? (
          <VolunteerPanel user={user} offers={offers} tasks={tasks} onChanged={refresh} />
        ) : (
          /* incident list */
          <aside className="flex max-h-60 w-full shrink-0 flex-col border-b border-slate-800 bg-slate-900/40 md:max-h-none md:w-80 md:border-b-0 md:border-r">
            {canManage && (
              <div className="space-y-1.5 border-b border-slate-800 p-2">
                <div className="flex flex-wrap gap-1">
                  {FILTERS.map((f) => (
                    <button key={f.key} onClick={() => { setFilter(f.key); setFitTrigger((n) => n + 1); }}
                      className={`rounded-full px-3 py-1 text-xs ${filter === f.key ? "bg-red-600 text-white" : "bg-slate-800 text-slate-300 hover:bg-slate-700"}`}>
                      {f.label}
                    </button>
                  ))}
                </div>
                <div className="flex items-center gap-1 text-[11px]">
                  <span className="text-slate-500">Source:</span>
                  {(["real", "simulated", "all"] as const).map((sf) => (
                    <button key={sf} onClick={() => { setSourceFilter(sf); setFitTrigger((n) => n + 1); }}
                      className={`rounded px-2 py-0.5 capitalize ${sourceFilter === sf ? "bg-sky-600 text-white" : "bg-slate-800 text-slate-300 hover:bg-slate-700"}`}>
                      {sf}
                    </button>
                  ))}
                </div>
              </div>
            )}
            {isRescue && (
              <div className="border-b border-slate-800 px-3 py-2 text-xs font-semibold text-sky-300">
                Assigned to {user.team_name || "your team"}
              </div>
            )}
            <div className="flex-1 overflow-y-auto">
              {loading && incidents.length === 0 && (
                <div className="space-y-2 p-3">
                  {Array.from({ length: 4 }).map((_, idx) => (
                    <div key={idx} className="h-20 animate-pulse rounded-lg bg-slate-800/60" />
                  ))}
                </div>
              )}
              {!loading && filtered.length === 0 && (
                <div className="p-4 text-xs text-slate-400">
                  {sourceFilter === "real"
                    ? "No real incidents match this filter. Waiting for mobile/Firestore bridge SOS, or switch Source to All."
                    : "No incidents match the current filter."}
                </div>
              )}
              {filtered.map((i) => {
                const ts = i.reported_at || i.created_at;
                const fullTs = new Date(ts.endsWith("Z") ? ts : ts + "Z").toLocaleString();
                return (
                  <button key={i.id} onClick={() => setSelectedId(i.id)}
                    className={`block w-full border-b border-slate-800 p-3 text-left hover:bg-slate-800/60 ${selectedId === i.id ? "bg-slate-800" : ""}`}>
                    <div className="flex items-center justify-between gap-1">
                      <span className="flex flex-wrap items-center gap-1.5 text-sm font-medium capitalize">
                        <span className="h-2.5 w-2.5 rounded-full" style={{ background: PRIORITY_COLOR[i.priority] }} />
                        #{i.id} {i.original_type || i.type}
                        {i.is_simulated && <span className="rounded bg-amber-500/20 px-1.5 py-0.5 text-[10px] font-semibold text-amber-300">DEMO</span>}
                        {i.stale && <span className="rounded bg-slate-700 px-1.5 py-0.5 text-[10px] text-slate-300">Stale</span>}
                      </span>
                      <Badge v={i.verification_status} />
                    </div>
                    <div className="mt-0.5 flex flex-wrap items-center gap-1.5 text-[11px] text-slate-400">
                      <span>{i.reporter_name}</span>
                      <span>·</span>
                      <span title={fullTs}>{formatRelativeTime(ts)}</span>
                      {i.severity && (
                        <span className="rounded bg-slate-800 px-1.5 py-0.5 text-[10px] text-slate-200">{i.severity}</span>
                      )}
                    </div>
                    <div className="mt-1 line-clamp-2 text-xs text-slate-400">{i.description || "No description"}</div>
                    {i.address && <div className="mt-0.5 truncate text-[11px] text-slate-500">📍 {i.address}</div>}
                    <div className="mt-1 flex flex-wrap gap-1">
                      {((i.injured_count ?? 0) > 0 || (i.trapped_count ?? 0) > 0) && (
                        <span className="rounded bg-red-500/15 px-1.5 py-0.5 text-[10px] text-red-300">
                          {i.injured_count ?? 0} injured · {i.trapped_count ?? 0} trapped
                        </span>
                      )}
                      {(i.report_count ?? 1) >= 2 && (
                        <span className="rounded bg-amber-500/15 px-1.5 py-0.5 text-[10px] font-medium text-amber-300">
                          {i.total_reports ?? i.report_count} reports / {i.report_count} people confirming
                        </span>
                      )}
                      {i.ai_assessment && (
                        <span className="rounded bg-violet-500/15 px-1.5 py-0.5 text-[10px] font-medium capitalize text-violet-300">
                          AI: {i.ai_assessment.category} · {i.ai_assessment.suggested_priority}
                        </span>
                      )}
                    </div>
                    <div className="mt-1 flex justify-between text-[11px] text-slate-500">
                      <span>{i.people_affected} people · {i.status.replace("_", " ")}</span>
                      <span>trust {i.trust_score}</span>
                    </div>
                  </button>
                );
              })}
            </div>
          </aside>
        )}

        {/* map */}
        <main className="relative min-h-[320px] min-w-0 flex-1">
          <MapView incidents={sourceFiltered} teams={teams} shelters={shelters} hospitals={hospitals} selected={selected}
            onSelect={(i) => setSelectedId(i.id)} layers={layers} routeLine={routeLine} fitTrigger={fitTrigger} />
          <div className="absolute right-3 top-3 z-[1000] space-y-1.5 rounded-lg bg-slate-900/90 p-2 text-xs text-slate-100 shadow">
            <button onClick={() => setFitTrigger((n) => n + 1)}
              className="w-full rounded bg-sky-600 px-2 py-1 text-[11px] font-semibold text-white hover:bg-sky-500">
              🔍 Zoom to incidents
            </button>
            {([["teams", "🚑 Teams"], ["shelters", "⛺ Relief camps"], ["hospitals", "🏥 Hospitals"], ["heatmap", "🔥 Heat map"], ["fake", "⚠ Suspicious"]] as const).map(([k, label]) => (
              <label key={k} className="flex cursor-pointer items-center gap-2">
                <input type="checkbox" checked={layers[k]} onChange={() => setLayers({ ...layers, [k]: !layers[k] })} />
                {label}
              </label>
            ))}
          </div>
          {toast && (
            <div className={`absolute left-1/2 top-4 z-[1000] -translate-x-1/2 rounded-lg px-4 py-2 text-sm font-semibold text-white shadow-lg ${criticalAlert ? "animate-pulse bg-red-600 ring-4 ring-red-400/50" : "bg-red-600"}`}>
              🚨 {toast}
            </div>
          )}
        </main>

        {/* detail panel */}
        {selected && !isVolunteer && (
          <aside className="max-h-96 w-full shrink-0 border-t border-slate-800 bg-slate-900 text-slate-100 md:max-h-none md:w-96 md:border-l md:border-t-0">
            <IncidentPanel incident={selected} canManage={canManage} canUpdateStatus={canUpdateStatus} teamsVersion={teamsVersion} onChanged={refresh} onClose={() => setSelectedId(null)} />
          </aside>
        )}
      </div>

      {showPlan && <PlanModal onClose={() => setShowPlan(false)} onApplied={refresh} />}
      {showResources && (
        <ResourcesModal
          shelters={shelters}
          hospitals={hospitals}
          resources={resources}
          onChanged={refresh}
          onClose={() => setShowResources(false)}
        />
      )}
    </div>
  );
}

function Stat({ label, value, tone }: { label: string; value: number | string; tone?: "amber" | "red" | "sky" | "green" }) {
  const c = { amber: "text-amber-300", red: "text-red-400", sky: "text-sky-300", green: "text-emerald-300" }[tone ?? "sky"] ?? "";
  return (
    <div className="rounded-lg border border-slate-800 bg-slate-900 px-3 py-2">
      <div className="text-[11px] uppercase tracking-wide text-slate-500">{label}</div>
      <div className={`text-xl font-bold ${tone ? c : "text-slate-100"}`}>{value}</div>
    </div>
  );
}

function Badge({ v }: { v: Incident["verification_status"] }) {
  const s = {
    verified: "bg-emerald-500/15 text-emerald-300",
    needs_review: "bg-amber-500/15 text-amber-300",
    suspicious: "bg-red-500/15 text-red-300",
    rejected: "bg-slate-500/20 text-slate-400",
  }[v];
  return <span className={`rounded-full px-2 py-0.5 text-[10px] ${s}`}>{v.replace("_", " ")}</span>;
}
