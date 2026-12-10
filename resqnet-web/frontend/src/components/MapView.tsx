import { useEffect, useRef } from "react";
import L from "leaflet";
import "leaflet.markercluster";
import "leaflet.markercluster/dist/MarkerCluster.Default.css";
import { CircleMarker, MapContainer, Marker, Polyline, Popup, TileLayer, useMap } from "react-leaflet";
import type { Hospital, Incident, Shelter, Team } from "../api";

export const PRIORITY_COLOR: Record<string, string> = {
  critical: "#ef4444",
  high: "#f97316",
  medium: "#eab308",
  low: "#22c55e",
};

function pulseIcon(color: string, fake: boolean, count = 1, shouldPulse = false) {
  const badge = count >= 2
    ? `<span style="position:absolute;top:-6px;right:-8px;background:#f59e0b;color:#0f172a;font-size:10px;font-weight:700;border-radius:9999px;padding:0 4px;line-height:14px">${count}</span>`
    : "";
  const dotStyle = fake
    ? "width:14px;height:14px;border-radius:9999px;border:2px dashed #94a3b8;opacity:.7"
    : "width:14px;height:14px;border-radius:9999px;border:2px solid rgba(255,255,255,0.85)";
  return L.divIcon({
    className: "",
    html: `<div style="position:relative" class="${shouldPulse ? "sos-pulse" : ""}"><div style="background:${color};${dotStyle}"></div>${badge}</div>`,
    iconSize: [18, 18],
    iconAnchor: [9, 9],
  });
}

function emojiIcon(emoji: string) {
  return L.divIcon({
    className: "",
    html: `<div style="font-size:20px;filter:drop-shadow(0 1px 2px #000)">${emoji}</div>`,
    iconSize: [24, 24],
    iconAnchor: [12, 12],
  });
}

function FlyTo({ target }: { target: Incident | null }) {
  const map = useMap();
  useEffect(() => {
    if (target) map.flyTo([target.latitude, target.longitude], Math.max(map.getZoom(), 14), { duration: 0.8 });
  }, [target?.id]); // eslint-disable-line react-hooks/exhaustive-deps
  return null;
}

function FitToIncidents({ incidents, fitTrigger }: { incidents: Incident[]; fitTrigger: number }) {
  const map = useMap();
  const didInitialFit = useRef(false);

  useEffect(() => {
    const active = incidents.filter(
      (i) => i.status !== "resolved" && i.status !== "rejected" && !(i.latitude === 0 && i.longitude === 0)
    );
    if (active.length === 0) return;
    if (!didInitialFit.current || fitTrigger > 0) {
      didInitialFit.current = true;
      const bounds = L.latLngBounds(active.map((i) => [i.latitude, i.longitude] as [number, number]));
      if (bounds.isValid()) {
        map.fitBounds(bounds, { padding: [40, 40], maxZoom: 14 });
      }
    }
  }, [incidents, fitTrigger, map]);

  return null;
}

function ClusteredIncidents({
  incidents,
  selectedId,
  onSelect,
}: {
  incidents: Incident[];
  selectedId: number | null;
  onSelect: (i: Incident) => void;
}) {
  const map = useMap();
  const onSelectRef = useRef(onSelect);
  onSelectRef.current = onSelect;

  useEffect(() => {
    const group = L.markerClusterGroup({ chunkedLoading: true, maxClusterRadius: 45 });
    for (const i of incidents) {
      const fake = i.verification_status === "suspicious";
      const shouldPulse = !fake && (i.priority === "critical" || i.priority === "high");
      const marker = L.marker([i.latitude, i.longitude], {
        icon: pulseIcon(PRIORITY_COLOR[i.priority], fake, i.report_count ?? 1, shouldPulse),
        zIndexOffset: selectedId === i.id ? 1000 : 0,
      });
      const confirmLine = (i.report_count ?? 1) >= 2
        ? `<br/><b>${i.total_reports ?? i.report_count} reports / ${i.report_count} people confirming</b>`
        : "";
      marker.bindPopup(
        `<b>#${i.id} · ${i.original_type || i.type}</b>${i.is_simulated ? " <span>[DEMO]</span>" : ""}<br/>` +
        `${i.people_affected} people · ${i.priority}${confirmLine}<br/>` +
        `Trust ${i.trust_score}/100 (${i.verification_status})`
      );
      marker.on("click", () => onSelectRef.current(i));
      group.addLayer(marker);
    }
    map.addLayer(group);
    return () => {
      map.removeLayer(group);
    };
  }, [incidents, selectedId, map]);

  return null;
}

type Props = {
  incidents: Incident[];
  teams: Team[];
  shelters: Shelter[];
  hospitals?: Hospital[];
  selected: Incident | null;
  onSelect: (i: Incident) => void;
  layers: { teams: boolean; shelters: boolean; hospitals?: boolean; fake: boolean; heatmap?: boolean };
  routeLine?: [number, number][] | null;
  fitTrigger?: number;
};

export default function MapView({
  incidents,
  teams,
  shelters,
  hospitals = [],
  selected,
  onSelect,
  layers,
  routeLine,
  fitTrigger = 0,
}: Props) {
  const visibleIncidents = incidents
    .filter((i) => i.status !== "resolved" && i.status !== "rejected")
    .filter((i) => layers.fake || (i.verification_status !== "suspicious" && i.verification_status !== "rejected"));

  return (
    <MapContainer center={[10.66, 77.01]} zoom={12} className="h-full w-full" zoomControl>
      <TileLayer
        attribution='&copy; <a href="https://www.openstreetmap.org/copyright">OpenStreetMap</a>'
        url="https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png"
      />
      <FlyTo target={selected} />
      <FitToIncidents incidents={visibleIncidents} fitTrigger={fitTrigger} />
      <ClusteredIncidents incidents={visibleIncidents} selectedId={selected?.id ?? null} onSelect={onSelect} />

      {layers.heatmap &&
        incidents
          .filter((i) => i.status !== "resolved" && i.status !== "rejected" && i.verification_status !== "suspicious")
          .map((i) => (
            <CircleMarker
              key={`heat-${i.id}`}
              center={[i.latitude, i.longitude]}
              radius={Math.min(48, 18 + (i.people_affected || 1) * 2)}
              pathOptions={{
                stroke: false,
                fillColor: i.priority === "critical" ? "#ef4444" : i.priority === "high" ? "#f97316" : "#eab308",
                fillOpacity: 0.28,
              }}
            />
          ))}

      {selected && (
        <CircleMarker
          center={[selected.latitude, selected.longitude]}
          radius={22}
          pathOptions={{ color: "#38bdf8", weight: 2, fillOpacity: 0.05 }}
        />
      )}

      {routeLine && routeLine.length >= 2 && (
        <Polyline positions={routeLine} pathOptions={{ color: "#38bdf8", weight: 4, dashArray: "8 6" }} />
      )}

      {layers.teams &&
        teams.map((t) => (
          <Marker key={`t${t.id}`} position={[t.latitude, t.longitude]} icon={emojiIcon(t.available ? "🚑" : "⏳")}>
            <Popup>
              <b>{t.name}</b>
              <br />
              {t.capability} · capacity {t.capacity}
              <br />
              {t.available ? "Available" : "Busy"}
            </Popup>
          </Marker>
        ))}

      {layers.shelters &&
        shelters.map((s) => (
          <Marker key={`s${s.id}`} position={[s.latitude, s.longitude]} icon={emojiIcon("⛺")}>
            <Popup>
              <b>{s.name}</b>
              <br />
              Relief camp · {s.available_capacity}/{s.capacity} places free
            </Popup>
          </Marker>
        ))}

      {layers.hospitals &&
        hospitals.map((h) => (
          <Marker key={`h${h.id}`} position={[h.latitude, h.longitude]} icon={emojiIcon("🏥")}>
            <Popup>
              <b>{h.name}</b>
              <br />
              Hospital · {h.beds_available}/{h.beds_total} beds free
            </Popup>
          </Marker>
        ))}
    </MapContainer>
  );
}
