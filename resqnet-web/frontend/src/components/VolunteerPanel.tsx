import { FormEvent, useState } from "react";
import { post, VolunteerOffer, VolunteerTask } from "../api";
import type { User } from "../App";

type Props = {
  user: User;
  offers: VolunteerOffer[];
  tasks: VolunteerTask[];
  onChanged: () => void;
};

const RESOURCE_TYPES = ["boat", "vehicle", "food", "water", "medicine", "shelter", "other"];

export default function VolunteerPanel({ user, offers, tasks, onChanged }: Props) {
  const [resourceType, setResourceType] = useState("water");
  const [quantity, setQuantity] = useState(1);
  const [description, setDescription] = useState("");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");

  async function submitOffer(e: FormEvent) {
    e.preventDefault();
    setBusy(true);
    setError("");
    try {
      await post("/api/volunteer/offers", { resource_type: resourceType, quantity, description });
      setDescription("");
      setQuantity(1);
      onChanged();
    } catch (err) {
      setError((err as Error).message);
    } finally {
      setBusy(false);
    }
  }

  async function taskAction(id: number, action: "accept" | "complete") {
    setBusy(true);
    setError("");
    try {
      await post(`/api/volunteer/tasks/${id}/${action}`, {});
      onChanged();
    } catch (err) {
      setError((err as Error).message);
    } finally {
      setBusy(false);
    }
  }

  return (
    <aside className="flex w-96 shrink-0 flex-col overflow-y-auto border-r border-slate-800 bg-slate-900/40 p-4 space-y-5">
      <section>
        <h2 className="mb-2 text-sm font-semibold text-slate-200">Offer resources</h2>
        <form onSubmit={submitOffer} className="space-y-2 rounded-lg border border-slate-800 bg-slate-900 p-3 text-xs">
          <div className="flex gap-2">
            <select
              value={resourceType}
              onChange={(e) => setResourceType(e.target.value)}
              className="flex-1 rounded border border-slate-700 bg-slate-950 px-2 py-1.5 text-slate-200"
            >
              {RESOURCE_TYPES.map((t) => (
                <option key={t} value={t} className="capitalize">
                  {t}
                </option>
              ))}
            </select>
            <input
              type="number"
              min={1}
              max={10000}
              value={quantity}
              onChange={(e) => setQuantity(Number(e.target.value) || 1)}
              className="w-20 rounded border border-slate-700 bg-slate-950 px-2 py-1.5 text-slate-200"
              placeholder="Qty"
            />
          </div>
          <input
            value={description}
            onChange={(e) => setDescription(e.target.value)}
            placeholder="Details (e.g. 20L water cans, Pollachi)"
            className="w-full rounded border border-slate-700 bg-slate-950 px-2 py-1.5 text-slate-200"
          />
          <button disabled={busy} className="w-full rounded bg-emerald-600 py-1.5 font-semibold text-white hover:bg-emerald-500 disabled:opacity-50">
            Offer resource
          </button>
        </form>
        {offers.length > 0 && (
          <div className="mt-2 space-y-1.5">
            {offers.map((o) => (
              <div key={o.id} className="rounded border border-slate-800 bg-slate-900/80 px-2.5 py-1.5 text-xs">
                <div className="flex justify-between font-medium capitalize text-slate-200">
                  <span>{o.resource_type} × {o.quantity}</span>
                  <span className="text-emerald-400">offered</span>
                </div>
                {o.description && <div className="text-slate-400">{o.description}</div>}
              </div>
            ))}
          </div>
        )}
      </section>

      <section>
        <h2 className="mb-2 text-sm font-semibold text-slate-200">Volunteer tasks</h2>
        {error && <p className="mb-2 text-xs text-red-400">{error}</p>}
        <div className="space-y-2">
          {tasks.length === 0 && <p className="text-xs text-slate-500">No tasks available.</p>}
          {tasks.map((t) => (
            <div key={t.id} className="rounded-lg border border-slate-800 bg-slate-900 p-3 text-xs">
              <div className="flex items-start justify-between gap-2">
                <span className="font-semibold text-slate-100">{t.title}</span>
                <span className={`rounded-full px-2 py-0.5 text-[10px] ${
                  t.status === "open" ? "bg-sky-500/15 text-sky-300"
                  : t.status === "accepted" ? "bg-amber-500/15 text-amber-300"
                  : "bg-emerald-500/15 text-emerald-300"
                }`}>
                  {t.status}
                </span>
              </div>
              {t.description && <p className="mt-1 text-slate-400">{t.description}</p>}
              <div className="mt-1 text-[11px] text-slate-500">📍 {t.location}</div>
              {t.status === "open" && (
                <button disabled={busy} onClick={() => taskAction(t.id, "accept")}
                  className="mt-2 w-full rounded bg-sky-600 py-1.5 font-semibold text-white hover:bg-sky-500 disabled:opacity-50">
                  Accept task
                </button>
              )}
              {t.status === "accepted" && t.accepted_by_user_id === user.id && (
                <button disabled={busy} onClick={() => taskAction(t.id, "complete")}
                  className="mt-2 w-full rounded bg-emerald-600 py-1.5 font-semibold text-white hover:bg-emerald-500 disabled:opacity-50">
                  Mark completed
                </button>
              )}
              {t.status === "accepted" && t.accepted_by_user_id !== user.id && (
                <div className="mt-1 text-[11px] text-slate-400">Accepted by {t.accepted_by_name}</div>
              )}
            </div>
          ))}
        </div>
      </section>
    </aside>
  );
}
