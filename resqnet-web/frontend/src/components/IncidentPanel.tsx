import { useEffect, useState } from "react";
import { api, post, Incident, Recommendation, StatusHistoryItem } from "../api";

const VERIFY_STYLE: Record<string, string> = {
  verified: "bg-emerald-500/15 text-emerald-300 border-emerald-500/40",
  needs_review: "bg-amber-500/15 text-amber-300 border-amber-500/40",
  suspicious: "bg-red-500/15 text-red-300 border-red-500/40",
  rejected: "bg-slate-500/15 text-slate-300 border-slate-500/40",
};

type Props = {
  incident: Incident;
  canManage: boolean;
  canUpdateStatus: boolean;
  teamsVersion?: number;
  onChanged: () => void;
  onClose: () => void;
};

export default function IncidentPanel({ incident: i, canManage, canUpdateStatus, teamsVersion = 0, onChanged, onClose }: Props) {
  const [recs, setRecs] = useState<Recommendation[]>([]);
  const [history, setHistory] = useState<StatusHistoryItem[]>([]);
  const [error, setError] = useState("");
  const [busy, setBusy] = useState(false);

  useEffect(() => {
    setError("");
    api<StatusHistoryItem[]>(`/api/incidents/${i.id}/history`).then(setHistory).catch(() => setHistory([]));
    if (canManage && i.status === "pending" && i.verification_status !== "rejected") {
      api<Recommendation[]>(`/api/incidents/${i.id}/recommendations`).then(setRecs).catch(() => setRecs([]));
    } else setRecs([]);
  }, [canManage, i.id, i.status, i.verification_status, teamsVersion]);

  async function run(fn: () => Promise<unknown>) {
    setBusy(true);
    setError("");
    try {
      await fn();
      onChanged();
    } catch (e) {
      setError((e as Error).message);
    } finally {
      setBusy(false);
    }
  }

  const verify = (action: "verify" | "reject") => run(() => post(`/api/incidents/${i.id}/verify`, { action }));
  const assign = (team_id: number) => run(() => post("/api/assignments", { incident_id: i.id, team_id }));
  const analyzeAI = () => run(() => post(`/api/ai/analyze/${i.id}`, {}));
  const setStatus = (status: string) =>
    run(() => api(`/api/incidents/${i.id}/status`, { method: "PATCH", body: JSON.stringify({ status }) }));

  const scoreColor = i.trust_score >= 70 ? "bg-emerald-500" : i.trust_score >= 40 ? "bg-amber-500" : "bg-red-500";

  return (
    <div className="flex h-full flex-col overflow-y-auto">
      <div className="flex items-start justify-between border-b border-slate-800 p-4">
        <div>
          <div className="flex items-center gap-2 text-lg font-semibold capitalize">
            <span>#{i.id} · {i.original_type || i.type}</span>
            {i.is_simulated && <span className="rounded bg-amber-500/20 px-2 py-0.5 text-xs text-amber-300">DEMO</span>}
            {i.stale && <span className="rounded bg-slate-700 px-2 py-0.5 text-xs text-slate-300">Stale</span>}
          </div>
          <div className="text-xs text-slate-400">
            {new Date(i.created_at + "Z").toLocaleString()} · {i.reporter_name}
          </div>
        </div>
        <button onClick={onClose} className="rounded px-2 text-slate-400 hover:bg-slate-800">✕</button>
      </div>

      <div className="space-y-4 p-4 text-sm">
        <p className="rounded-lg bg-slate-900 p-3 text-slate-200">{i.description || <i className="text-slate-500">No description</i>}</p>

        <div className="grid grid-cols-2 gap-2 text-xs">
          <Info label="People affected" value={String(i.people_affected)} />
          <Info label="Priority (suggested)" value={i.priority} />
          <Info label="Reporter severity" value={i.severity || "—"} />
          <Info label="Injured / Trapped" value={`${i.injured_count ?? 0} / ${i.trapped_count ?? 0}`} />
          <Info label="Status" value={i.status.replace("_", " ")} />
          <Info label="Phone" value={i.phone || "—"} />
          <Info label="GPS" value={`${i.latitude.toFixed(4)}, ${i.longitude.toFixed(4)}`} />
          <Info label="GPS accuracy" value={i.gps_accuracy_m != null ? `${i.gps_accuracy_m.toFixed(0)} m` : "—"} />
        </div>
        {i.severity_mismatch && (
          <div className="rounded-lg border border-amber-500/40 bg-amber-500/15 px-3 py-2 text-xs font-medium text-amber-300">
            ⚠ Severity mismatch: reporter marked <b>{i.severity}</b> vs suggested <b>{i.priority}</b>
          </div>
        )}
        {i.assigned_team && <div className="rounded-lg border border-sky-500/40 bg-sky-500/10 p-2 text-sky-200">Assigned to {i.assigned_team}</div>}

        {/* AI assessment */}
        {(canManage || i.ai_assessment) && (
          <section className="rounded-lg border border-violet-500/30 bg-violet-950/20 p-3">
            <div className="flex items-center justify-between gap-2">
              <div>
                <h3 className="font-semibold text-violet-200">AI triage</h3>
                <p className="text-[11px] text-violet-300/80">AI suggestion, coordinator decides</p>
              </div>
              {canManage && (
                <button disabled={busy} onClick={analyzeAI}
                  className="rounded bg-violet-600 px-2.5 py-1 text-xs font-semibold text-white hover:bg-violet-500 disabled:opacity-40">
                  {i.ai_assessment ? "Re-analyze" : "Analyze"}
                </button>
              )}
            </div>
            {i.ai_assessment && (
              <div className="mt-2 space-y-1.5 text-xs">
                <div className="flex flex-wrap gap-2">
                  <span className="rounded bg-slate-800 px-2 py-0.5 capitalize text-slate-200">Category: {i.ai_assessment.category}</span>
                  <span className="rounded bg-slate-800 px-2 py-0.5 capitalize text-amber-300">Priority: {i.ai_assessment.suggested_priority}</span>
                  {i.ai_assessment.is_possible_duplicate && (
                    <span className="rounded bg-amber-500/20 px-2 py-0.5 text-amber-300">
                      {i.ai_assessment.possible_duplicate_of ? `Possible dup of #${i.ai_assessment.possible_duplicate_of}` : "Possible duplicate"}
                    </span>
                  )}
                </div>
                <div className="flex flex-wrap gap-1">
                  {i.ai_assessment.required_resources.map((res) => (
                    <span key={res} className="rounded-full bg-violet-500/20 px-2 py-0.5 text-[11px] text-violet-200">
                      {res.replace(/_/g, " ")}
                    </span>
                  ))}
                </div>
                <p className="text-slate-300">{i.ai_assessment.reason}</p>
              </div>
            )}
          </section>
        )}

        {/* verification */}
        <section>
          <div className="mb-1 flex items-center justify-between">
            <h3 className="font-semibold">Verification</h3>
            <span className={`rounded-full border px-2 py-0.5 text-xs ${VERIFY_STYLE[i.verification_status]}`}>
              {i.verification_status.replace("_", " ")}
            </span>
          </div>
          <div className="mb-2 h-2 overflow-hidden rounded bg-slate-800">
            <div className={`h-full ${scoreColor}`} style={{ width: `${i.trust_score}%` }} />
          </div>
          <div className="mb-2 text-xs text-slate-400">Trust score {i.trust_score}/100 · rule-based recommendation, you decide</div>
          <ul className="space-y-1 text-xs text-slate-300">
            {i.verification_reasons.map((r, k) => (
              <li key={k} className="flex gap-2">
                <span className={r.includes("(-") ? "text-red-400" : "text-emerald-400"}>{r.includes("(-") ? "▼" : "▲"}</span>
                {r}
              </li>
            ))}
          </ul>
          {(i.report_count ?? 1) >= 2 && (
            <div className="mt-2 rounded bg-amber-500/15 px-2 py-1 text-xs font-medium text-amber-300">
              {i.total_reports ?? i.report_count} reports / {i.report_count} people confirming (cluster #{i.cluster_id ?? i.id})
            </div>
          )}
          {i.duplicate_of && <div className="mt-1 text-xs text-amber-300">Related to report #{i.duplicate_of}</div>}

          {canManage && i.status !== "resolved" && i.verification_status !== "rejected" && (
            <div className="mt-3 flex gap-2">
              <button disabled={busy || i.verification_status === "verified"} onClick={() => verify("verify")}
                className="flex-1 rounded-lg bg-emerald-600 py-2 font-medium hover:bg-emerald-500 disabled:opacity-40">
                Confirm real
              </button>
              <button disabled={busy} onClick={() => verify("reject")}
                className="flex-1 rounded-lg bg-slate-700 py-2 font-medium hover:bg-red-600 disabled:opacity-40">
                Mark fake
              </button>
            </div>
          )}
        </section>

        {/* allocation */}
        {canManage && recs.length > 0 && (
          <section>
            <h3 className="mb-2 font-semibold">Suggested teams</h3>
            <div className="space-y-2">
              {recs.map((r, idx) => (
                <div key={r.team_id} className="rounded-lg border border-slate-800 bg-slate-900 p-3">
                  <div className="flex items-center justify-between">
                    <div className="font-medium">
                      {idx === 0 && <span className="mr-1 text-amber-400">★</span>}
                      {r.team_name}
                    </div>
                    <button disabled={busy || i.verification_status === "suspicious"} onClick={() => assign(r.team_id)}
                      className="rounded bg-sky-600 px-3 py-1 text-xs font-semibold hover:bg-sky-500 disabled:opacity-40">
                      Assign
                    </button>
                  </div>
                  <div className="mt-1 text-xs text-slate-400">{r.reason}</div>
                  {r.note && <div className="mt-1 text-xs text-amber-300">{r.note}</div>}
                </div>
              ))}
            </div>
            {i.verification_status === "suspicious" && (
              <p className="mt-2 text-xs text-red-300">Confirm the report is real before assigning a team.</p>
            )}
          </section>
        )}

        {canUpdateStatus && i.status === "assigned" && (
          <button disabled={busy} onClick={() => setStatus("en_route")} className="w-full rounded-lg bg-amber-600 py-2 font-medium hover:bg-amber-500">
            Mark en route
          </button>
        )}
        {canUpdateStatus && (i.status === "assigned" || i.status === "en_route") && (
          <button disabled={busy} onClick={() => setStatus("in_progress")} className="w-full rounded-lg bg-indigo-600 py-2 font-medium hover:bg-indigo-500">
            Mark in progress
          </button>
        )}
        {canUpdateStatus && (i.status === "assigned" || i.status === "en_route" || i.status === "in_progress") && (
          <button disabled={busy} onClick={() => setStatus("resolved")} className="w-full rounded-lg bg-emerald-700 py-2 font-medium hover:bg-emerald-600">
            Mark resolved (frees the team)
          </button>
        )}

        {/* audit timeline */}
        {history.length > 0 && (
          <section className="border-t border-slate-800 pt-3">
            <h3 className="mb-2 font-semibold">Audit timeline</h3>
            <ol className="space-y-2 border-l border-slate-700 pl-3 text-xs">
              {history.map((h) => (
                <li key={h.id} className="relative">
                  <span className="absolute -left-[17px] top-1 h-2 w-2 rounded-full bg-sky-400" />
                  <div className="flex justify-between text-slate-300">
                    <span className="font-medium capitalize">{h.action.replace("_", " ")}: {h.new_status || "—"}</span>
                    <span className="text-[10px] text-slate-500">{new Date(h.updated_at + "Z").toLocaleTimeString()}</span>
                  </div>
                  <div className="text-[11px] text-slate-400">
                    by <span className="text-slate-200">{h.actor_name}</span>
                    {h.note ? ` · ${h.note}` : ""}
                  </div>
                </li>
              ))}
            </ol>
          </section>
        )}
        {error && <p className="text-sm text-red-400">{error}</p>}
      </div>
    </div>
  );
}

function Info({ label, value }: { label: string; value: string }) {
  return (
    <div className="rounded-lg bg-slate-900 p-2">
      <div className="text-slate-500">{label}</div>
      <div className="font-medium capitalize text-slate-200">{value}</div>
    </div>
  );
}
