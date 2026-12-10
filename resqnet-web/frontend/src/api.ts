export type AIAssessment = {
  id: number;
  incident_id: number;
  category: string;
  suggested_priority: string;
  required_resources: string[];
  reason: string;
  is_possible_duplicate: boolean;
  possible_duplicate_of?: number | null;
  created_at: string;
};

export type Incident = {
  id: number;
  reporter_name: string;
  device_id: string;
  phone: string | null;
  type: string;
  description: string;
  people_affected: number;
  latitude: number;
  longitude: number;
  gps_accuracy_m: number | null;
  media_url: string | null;
  verification_status: "verified" | "needs_review" | "suspicious" | "rejected";
  trust_score: number;
  verification_reasons: string[];
  duplicate_of: number | null;
  cluster_id?: number | null;
  report_count?: number;
  total_reports?: number;
  priority: "critical" | "high" | "medium" | "low";
  status: "pending" | "assigned" | "en_route" | "in_progress" | "resolved" | "rejected";
  created_at: string;
  reported_at?: string | null;
  imported_at?: string | null;
  original_type?: string | null;
  severity?: string | null;
  injured_count?: number;
  trapped_count?: number;
  required_assistance?: string[];
  address?: string | null;
  location_source?: string | null;
  stale?: boolean;
  is_simulated?: boolean;
  severity_mismatch?: boolean;
  assigned_team: string | null;
  assigned_team_id?: number | null;
  assignment_status?: string | null;
  ai_assessment?: AIAssessment | null;
};

export type VolunteerOffer = {
  id: number;
  user_id: number;
  volunteer_name: string;
  resource_type: string;
  description: string;
  quantity: number;
  available: boolean;
  created_at: string;
};

export type VolunteerTask = {
  id: number;
  title: string;
  description: string;
  location: string;
  status: "open" | "accepted" | "completed";
  accepted_by_user_id: number | null;
  accepted_by_name: string | null;
  created_at: string;
};

export type Team = {
  id: number;
  name: string;
  capability: string;
  capacity: number;
  available: boolean;
  latitude: number;
  longitude: number;
};

export type Shelter = {
  id: number;
  name: string;
  capacity: number;
  available_capacity: number;
  latitude: number;
  longitude: number;
};

export type Recommendation = {
  team_id: number;
  team_name: string;
  capability: string;
  distance_km: number;
  score: number;
  reason: string;
  note?: string;
};

export type PlanRow = {
  incident_id: number;
  priority: string;
  type: string;
  team: { id: number; name: string } | null;
  distance_km?: number;
  reason: string;
};

export type Hospital = {
  id: number;
  name: string;
  beds_total: number;
  beds_available: number;
  latitude: number;
  longitude: number;
};

export type Resource = {
  id: number;
  name: string;
  category: string;
  quantity: number;
  min_threshold: number;
  unit: string;
  location: string;
};

export type StatusHistoryItem = {
  id: number;
  incident_id: number;
  action: string;
  old_status: string | null;
  new_status: string | null;
  actor_name: string;
  note: string;
  updated_at: string;
};

export type Stats = {
  total: number;
  pending: number;
  needs_review: number;
  critical: number;
  resolved: number;
  teams_available: number;
  teams_busy: number;
  shelters: number;
  shelter_free: number;
  shelter_occupancy_pct?: number;
  resource_shortages?: number;
  last_incident_at?: string | null;
};

// Backend URL. Empty in local dev (Vite proxies /api and /ws); set VITE_API_URL when deployed.
export const API_BASE: string = (import.meta.env.VITE_API_URL || "").replace(/\/+$/, "");
export const wsUrl = (path: string) =>
  API_BASE
    ? `${API_BASE.replace(/^http/, "ws")}${path}`
    : `${location.protocol === "https:" ? "wss" : "ws"}://${location.host}${path}`;

const TOKEN_KEY = "resqnet_token";
export const getToken = () => localStorage.getItem(TOKEN_KEY);
export const setToken = (t: string | null) =>
  t ? localStorage.setItem(TOKEN_KEY, t) : localStorage.removeItem(TOKEN_KEY);

export class ApiError extends Error {
  constructor(public status: number, message: string) {
    super(message);
  }
}

export async function api<T>(path: string, init: RequestInit = {}): Promise<T> {
  const headers: Record<string, string> = { ...(init.headers as Record<string, string>) };
  const token = getToken();
  if (token) headers.Authorization = `Bearer ${token}`;
  if (init.body && !(init.body instanceof URLSearchParams)) headers["Content-Type"] = "application/json";
  const res = await fetch(`${API_BASE}${path}`, { ...init, headers });
  if (!res.ok) {
    let msg = res.statusText;
    try {
      const j = await res.json();
      msg = typeof j.detail === "string" ? j.detail : JSON.stringify(j.detail);
    } catch {
      /* ignore */
    }
    throw new ApiError(res.status, msg);
  }
  return res.json();
}

export const post = <T,>(path: string, body: unknown) =>
  api<T>(path, { method: "POST", body: JSON.stringify(body) });

export const patch = <T,>(path: string, body: unknown) =>
  api<T>(path, { method: "PATCH", body: JSON.stringify(body) });

export const del = <T,>(path: string) =>
  api<T>(path, { method: "DELETE" });
