import { useEffect, useState } from "react";
import { api, post, PlanRow } from "../api";

/** The signature feature: one plan that allocates scarce teams across ALL open incidents. */
export default function PlanModal({ onClose, onApplied }: { onClose: () => void; onApplied: () => void }) {
  const [plan, setPlan] = useState<PlanRow[] | null>(null);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");

  useEffect(() => {
    api<PlanRow[]>("/api/allocation/plan").then(setPlan).catch((e) => setError(e.message));
  }, []);

  async function applyAll() {
    if (!plan) return;
    setBusy(true);
    setError("");
    try {
      for (const row of plan) {
        if (row.team) await post("/api/assignments", { incident_id: row.incident_id, team_id: row.team.id });
      }
      onApplied();
      onClose();
    } catch (e) {
      setError((e as Error).message);
    } finally {
      setBusy(false);
    }
  }

  const colors: Record<string, string> = { critical: "text-red-400", high: "text-orange-400", medium: "text-yellow-400", low: "text-green-400" };

  return (
    <div className="fixed inset-0 z-[2000] grid place-items-center bg-black/60 p-4" onClick={onClose}>
      <div className="max-h-[85vh] w-full max-w-2xl overflow-y-auto rounded-2xl border border-slate-700 bg-slate-900 p-6" onClick={(e) => e.stopPropagation()}>
        <div className="mb-1 flex items-center justify-between">
          <h2 className="text-lg font-bold">Multi-incident resource plan</h2>
          <button onClick={onClose} className="text-slate-400">✕</button>
        </div>
        <p className="mb-4 text-xs text-slate-400">
          Teams are allocated across all pending incidents, most urgent first, so a nearby team isn't wasted on a low-priority call.
          This is a recommendation: review it, then apply.
        </p>
        {!plan && !error && <p className="text-slate-400">Calculating…</p>}
        {plan && plan.length === 0 && <p className="text-slate-400">No pending incidents to plan.</p>}
        <div className="space-y-2">
          {plan?.map((r) => (
            <div key={r.incident_id} className="rounded-lg border border-slate-800 bg-slate-950 p-3 text-sm">
              <div className="flex justify-between">
                <span>
                  <b>#{r.incident_id}</b> <span className="capitalize">{r.type}</span> ·{" "}
                  <span className={`uppercase ${colors[r.priority]}`}>{r.priority}</span>
                </span>
                <span className={r.team ? "text-sky-300" : "text-red-300"}>{r.team ? `→ ${r.team.name}` : "No team"}</span>
              </div>
              <div className="mt-1 text-xs text-slate-400">{r.reason}</div>
            </div>
          ))}
        </div>
        {error && <p className="mt-3 text-sm text-red-400">{error}</p>}
        <div className="mt-5 flex justify-end gap-2">
          <button onClick={onClose} className="rounded-lg bg-slate-800 px-4 py-2 text-sm">Cancel</button>
          <button disabled={busy || !plan?.some((r) => r.team)} onClick={applyAll}
            className="rounded-lg bg-sky-600 px-4 py-2 text-sm font-semibold hover:bg-sky-500 disabled:opacity-40">
            {busy ? "Assigning…" : "Approve & assign all"}
          </button>
        </div>
      </div>
    </div>
  );
}
