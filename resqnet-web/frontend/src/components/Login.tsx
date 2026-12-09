import { FormEvent, useState } from "react";
import { api, post, setToken } from "../api";
import type { User } from "../App";

const SHOW_DEMO = import.meta.env.VITE_SHOW_DEMO === "1";

export default function Login({ onLogin }: { onLogin: (u: User) => void }) {
  const [mode, setMode] = useState<"login" | "register">("login");
  const [name, setName] = useState("");
  const [email, setEmail] = useState(SHOW_DEMO ? "admin@resqnet.local" : "");
  const [password, setPassword] = useState(SHOW_DEMO ? "admin123" : "");
  const [error, setError] = useState("");
  const [busy, setBusy] = useState(false);

  async function submit(e: FormEvent) {
    e.preventDefault();
    setBusy(true);
    setError("");
    try {
      if (mode === "register") {
        await post("/api/auth/register", { name, email, password, role: "volunteer" });
      }
      const res = await api<{ access_token: string; user: User }>("/api/auth/login", {
        method: "POST",
        body: new URLSearchParams({ username: email, password }),
      });
      setToken(res.access_token);
      onLogin(res.user);
    } catch (err) {
      setError((err as Error).message);
    } finally {
      setBusy(false);
    }
  }

  return (
    <div className="grid h-full place-items-center bg-gradient-to-br from-slate-950 via-slate-900 to-red-950/40 p-4">
      <form onSubmit={submit} className="w-full max-w-sm space-y-4 rounded-2xl border border-slate-800 bg-slate-900/80 p-8 shadow-2xl">
        <div className="flex items-center justify-between">
          <div>
            <div className="text-2xl font-bold tracking-tight">
              RESQ<span className="text-red-500">NET</span>
            </div>
            <p className="text-sm text-slate-400">Emergency Command Centre</p>
          </div>
          <button
            type="button"
            onClick={() => {
              setError("");
              setMode(mode === "login" ? "register" : "login");
            }}
            className="text-xs text-sky-400 hover:underline"
          >
            {mode === "login" ? "Volunteer sign up" : "Back to sign in"}
          </button>
        </div>
        {mode === "register" && (
          <label className="block text-sm">
            <span className="text-slate-400">Full name</span>
            <input
              className="mt-1 w-full rounded-lg border border-slate-700 bg-slate-950 px-3 py-2 outline-none focus:border-red-500"
              value={name}
              onChange={(e) => setName(e.target.value)}
              required
            />
          </label>
        )}
        <label className="block text-sm">
          <span className="text-slate-400">Email</span>
          <input
            className="mt-1 w-full rounded-lg border border-slate-700 bg-slate-950 px-3 py-2 outline-none focus:border-red-500"
            value={email}
            onChange={(e) => setEmail(e.target.value)}
            type="email"
            required
          />
        </label>
        <label className="block text-sm">
          <span className="text-slate-400">Password</span>
          <input
            className="mt-1 w-full rounded-lg border border-slate-700 bg-slate-950 px-3 py-2 outline-none focus:border-red-500"
            value={password}
            onChange={(e) => setPassword(e.target.value)}
            type="password"
            minLength={6}
            required
          />
        </label>
        {error && <p className="text-sm text-red-400">{error}</p>}
        <button disabled={busy} className="w-full rounded-lg bg-red-600 py-2 font-semibold hover:bg-red-500 disabled:opacity-60">
          {busy ? "Please wait…" : mode === "login" ? "Sign in" : "Register as volunteer"}
        </button>
        {SHOW_DEMO && mode === "login" && (
          <div className="space-y-1.5 pt-1">
            <p className="text-[11px] text-slate-500">Quick demo fill:</p>
            <div className="flex gap-1.5 text-[11px]">
              {[
                ["Coordinator", "admin@resqnet.local", "admin123"],
                ["Rescue", "rescue@resqnet.local", "rescue123"],
                ["Volunteer", "volunteer@resqnet.local", "volunteer123"],
              ].map(([label, em, pw]) => (
                <button
                  key={label}
                  type="button"
                  onClick={() => {
                    setEmail(em);
                    setPassword(pw);
                  }}
                  className="rounded border border-slate-700 bg-slate-800/70 px-2 py-1 text-slate-300 hover:bg-slate-700"
                >
                  {label}
                </button>
              ))}
            </div>
          </div>
        )}
      </form>
    </div>
  );
}
