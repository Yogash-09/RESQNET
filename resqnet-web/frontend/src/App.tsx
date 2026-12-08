import { useEffect, useState } from "react";
import { api, getToken, setToken } from "./api";
import Login from "./components/Login";
import Dashboard from "./components/Dashboard";

export type User = {
  id: number;
  name: string;
  role: string;
  team_id?: number | null;
  team_name?: string | null;
};

export default function App() {
  const [user, setUser] = useState<User | null>(null);
  const [checking, setChecking] = useState(!!getToken());

  useEffect(() => {
    if (!getToken()) return;
    api<User>("/api/auth/me")
      .then(setUser)
      .catch(() => setToken(null))
      .finally(() => setChecking(false));
  }, []);

  if (checking) return <div className="grid h-full place-items-center text-slate-400">Loading…</div>;
  if (!user) return <Login onLogin={setUser} />;
  return (
    <Dashboard
      user={user}
      onLogout={() => {
        setToken(null);
        setUser(null);
      }}
    />
  );
}
