import { FormEvent, useState } from "react";
import { del, Hospital, patch, post, Resource, Shelter } from "../api";

type Props = {
  shelters: Shelter[];
  hospitals: Hospital[];
  resources: Resource[];
  onChanged: () => void;
  onClose: () => void;
};

export default function ResourcesModal({ shelters, hospitals, resources, onChanged, onClose }: Props) {
  const [tab, setTab] = useState<"shelters" | "hospitals" | "resources">("shelters");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");

  // Shelter form
  const [sName, setSName] = useState("");
  const [sCap, setSCap] = useState(100);
  const [sLat, setSLat] = useState(10.66);
  const [sLng, setSLng] = useState(77.01);

  // Hospital form
  const [hName, setHName] = useState("");
  const [hTotal, setHTotal] = useState(60);
  const [hAvail, setHAvail] = useState(25);
  const [hLat, setHLat] = useState(10.658);
  const [hLng, setHLng] = useState(77.008);

  // Resource form
  const [rName, setRName] = useState("");
  const [rCat, setRCat] = useState("boat");
  const [rQty, setRQty] = useState(5);
  const [rMin, setRMin] = useState(5);
  const [rUnit, setRUnit] = useState("units");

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

  const addShelter = (e: FormEvent) => {
    e.preventDefault();
    run(async () => {
      await post("/api/shelters", { name: sName, capacity: sCap, available_capacity: sCap, latitude: sLat, longitude: sLng });
      setSName("");
    });
  };

  const addHospital = (e: FormEvent) => {
    e.preventDefault();
    run(async () => {
      await post("/api/hospitals", { name: hName, beds_total: hTotal, beds_available: hAvail, latitude: hLat, longitude: hLng });
      setHName("");
    });
  };

  const addResource = (e: FormEvent) => {
    e.preventDefault();
    run(async () => {
      await post("/api/resources", { name: rName, category: rCat, quantity: rQty, min_threshold: rMin, unit: rUnit, location: "Pollachi Depot" });
      setRName("");
    });
  };

  return (
    <div className="fixed inset-0 z-[2000] grid place-items-center bg-black/60 p-4" onClick={onClose}>
      <div className="max-h-[85vh] w-full max-w-3xl overflow-y-auto rounded-2xl border border-slate-700 bg-slate-900 p-6" onClick={(e) => e.stopPropagation()}>
        <div className="mb-3 flex items-center justify-between">
          <h2 className="text-lg font-bold">Resources, Shelters & Hospitals</h2>
          <button onClick={onClose} className="text-slate-400 hover:text-white">✕</button>
        </div>

        <div className="mb-4 flex gap-2 border-b border-slate-800 pb-2 text-xs">
          {(["shelters", "hospitals", "resources"] as const).map((t) => (
            <button
              key={t}
              onClick={() => setTab(t)}
              className={`rounded-lg px-3 py-1.5 font-semibold capitalize ${tab === t ? "bg-sky-600 text-white" : "bg-slate-800 text-slate-300"}`}
            >
              {t}
            </button>
          ))}
        </div>

        {error && <p className="mb-3 text-xs text-red-400">{error}</p>}

        {tab === "shelters" && (
          <div className="space-y-4">
            <div className="space-y-2">
              {shelters.map((s) => {
                const used = s.capacity - s.available_capacity;
                const pct = Math.round((used / Math.max(s.capacity, 1)) * 100);
                return (
                  <div key={s.id} className="rounded-lg border border-slate-800 bg-slate-950 p-3 text-xs">
                    <div className="flex items-center justify-between">
                      <div>
                        <span className="font-semibold text-slate-100">{s.name}</span>
                        <span className="ml-2 text-slate-400">{used}/{s.capacity} occupied ({pct}%)</span>
                      </div>
                      <div className="flex items-center gap-1.5">
                        <button disabled={busy} onClick={() => run(() => post(`/api/shelters/${s.id}/checkin`, { count: 1 }))}
                          className="rounded bg-amber-600 px-2 py-1 text-[11px] font-medium hover:bg-amber-500">+1 Check-in</button>
                        <button disabled={busy} onClick={() => run(() => post(`/api/shelters/${s.id}/checkout`, { count: 1 }))}
                          className="rounded bg-emerald-700 px-2 py-1 text-[11px] font-medium hover:bg-emerald-600">-1 Check-out</button>
                        <button disabled={busy} onClick={() => run(() => del(`/api/shelters/${s.id}`))}
                          className="rounded bg-slate-800 px-2 py-1 text-[11px] text-red-300 hover:bg-red-900/60">Delete</button>
                      </div>
                    </div>
                    <div className="mt-2 h-1.5 overflow-hidden rounded bg-slate-800">
                      <div className={`h-full ${pct > 85 ? "bg-red-500" : "bg-emerald-500"}`} style={{ width: `${pct}%` }} />
                    </div>
                  </div>
                );
              })}
            </div>
            <form onSubmit={addShelter} className="grid grid-cols-2 gap-2 rounded-lg border border-slate-800 bg-slate-950 p-3 text-xs md:grid-cols-5">
              <input value={sName} onChange={(e) => setSName(e.target.value)} placeholder="Camp name" required className="col-span-2 rounded border border-slate-700 bg-slate-900 px-2 py-1.5" />
              <input type="number" value={sCap} onChange={(e) => setSCap(Number(e.target.value))} placeholder="Capacity" min={1} className="rounded border border-slate-700 bg-slate-900 px-2 py-1.5" />
              <input type="number" step="0.0001" value={sLat} onChange={(e) => setSLat(Number(e.target.value))} placeholder="Lat" className="rounded border border-slate-700 bg-slate-900 px-2 py-1.5" />
              <div className="flex gap-1">
                <input type="number" step="0.0001" value={sLng} onChange={(e) => setSLng(Number(e.target.value))} placeholder="Lng" className="w-full rounded border border-slate-700 bg-slate-900 px-2 py-1.5" />
                <button disabled={busy} className="rounded bg-sky-600 px-3 font-semibold hover:bg-sky-500">Add</button>
              </div>
            </form>
          </div>
        )}

        {tab === "hospitals" && (
          <div className="space-y-4">
            <div className="space-y-2">
              {hospitals.map((h) => (
                <div key={h.id} className="flex items-center justify-between rounded-lg border border-slate-800 bg-slate-950 p-3 text-xs">
                  <div>
                    <div className="font-semibold text-slate-100">{h.name}</div>
                    <div className="text-slate-400">{h.beds_available} / {h.beds_total} beds available</div>
                  </div>
                  <button disabled={busy} onClick={() => run(() => del(`/api/hospitals/${h.id}`))}
                    className="rounded bg-slate-800 px-2 py-1 text-[11px] text-red-300 hover:bg-red-900/60">Delete</button>
                </div>
              ))}
            </div>
            <form onSubmit={addHospital} className="grid grid-cols-2 gap-2 rounded-lg border border-slate-800 bg-slate-950 p-3 text-xs md:grid-cols-6">
              <input value={hName} onChange={(e) => setHName(e.target.value)} placeholder="Hospital name" required className="col-span-2 rounded border border-slate-700 bg-slate-900 px-2 py-1.5" />
              <input type="number" value={hTotal} onChange={(e) => setHTotal(Number(e.target.value))} placeholder="Total beds" min={1} className="rounded border border-slate-700 bg-slate-900 px-2 py-1.5" />
              <input type="number" value={hAvail} onChange={(e) => setHAvail(Number(e.target.value))} placeholder="Free beds" min={0} className="rounded border border-slate-700 bg-slate-900 px-2 py-1.5" />
              <input type="number" step="0.0001" value={hLat} onChange={(e) => setHLat(Number(e.target.value))} placeholder="Lat" className="rounded border border-slate-700 bg-slate-900 px-2 py-1.5" />
              <div className="flex gap-1">
                <input type="number" step="0.0001" value={hLng} onChange={(e) => setHLng(Number(e.target.value))} placeholder="Lng" className="w-full rounded border border-slate-700 bg-slate-900 px-2 py-1.5" />
                <button disabled={busy} className="rounded bg-sky-600 px-3 font-semibold hover:bg-sky-500">Add</button>
              </div>
            </form>
          </div>
        )}

        {tab === "resources" && (
          <div className="space-y-4">
            <div className="space-y-2">
              {resources.map((r) => {
                const shortage = r.quantity < r.min_threshold;
                return (
                  <div key={r.id} className="flex items-center justify-between rounded-lg border border-slate-800 bg-slate-950 p-3 text-xs">
                    <div>
                      <div className="flex items-center gap-2">
                        <span className="font-semibold text-slate-100">{r.name}</span>
                        <span className="rounded bg-slate-800 px-1.5 py-0.5 capitalize text-slate-300">{r.category}</span>
                        {shortage && <span className="rounded bg-red-500/20 px-1.5 py-0.5 font-semibold text-red-300">Shortage</span>}
                      </div>
                      <div className="text-slate-400">{r.quantity} {r.unit} (min {r.min_threshold}) · {r.location}</div>
                    </div>
                    <div className="flex items-center gap-1.5">
                      <button disabled={busy || r.quantity <= 0} onClick={() => run(() => patch(`/api/resources/${r.id}`, { ...r, quantity: Math.max(0, r.quantity - 1) }))}
                        className="rounded bg-slate-800 px-2 py-1 hover:bg-slate-700">-1</button>
                      <button disabled={busy} onClick={() => run(() => patch(`/api/resources/${r.id}`, { ...r, quantity: r.quantity + 1 }))}
                        className="rounded bg-slate-800 px-2 py-1 hover:bg-slate-700">+1</button>
                      <button disabled={busy} onClick={() => run(() => del(`/api/resources/${r.id}`))}
                        className="rounded bg-slate-800 px-2 py-1 text-red-300 hover:bg-red-900/60">Delete</button>
                    </div>
                  </div>
                );
              })}
            </div>
            <form onSubmit={addResource} className="grid grid-cols-2 gap-2 rounded-lg border border-slate-800 bg-slate-950 p-3 text-xs md:grid-cols-6">
              <input value={rName} onChange={(e) => setRName(e.target.value)} placeholder="Resource name" required className="col-span-2 rounded border border-slate-700 bg-slate-900 px-2 py-1.5" />
              <select value={rCat} onChange={(e) => setRCat(e.target.value)} className="rounded border border-slate-700 bg-slate-900 px-2 py-1.5">
                {["boat", "ambulance", "food", "medicine", "other"].map((c) => <option key={c} value={c}>{c}</option>)}
              </select>
              <input type="number" value={rQty} onChange={(e) => setRQty(Number(e.target.value))} placeholder="Qty" min={0} className="rounded border border-slate-700 bg-slate-900 px-2 py-1.5" />
              <input type="number" value={rMin} onChange={(e) => setRMin(Number(e.target.value))} placeholder="Min" min={0} className="rounded border border-slate-700 bg-slate-900 px-2 py-1.5" />
              <div className="flex gap-1">
                <input value={rUnit} onChange={(e) => setRUnit(e.target.value)} placeholder="Unit" className="w-full rounded border border-slate-700 bg-slate-900 px-2 py-1.5" />
                <button disabled={busy} className="rounded bg-sky-600 px-3 font-semibold hover:bg-sky-500">Add</button>
              </div>
            </form>
          </div>
        )}
      </div>
    </div>
  );
}
