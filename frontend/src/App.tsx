import { useState, useEffect, useMemo, useRef } from 'react';
import { MapContainer, TileLayer, Marker, Popup } from 'react-leaflet';
import 'leaflet/dist/leaflet.css';
import L from 'leaflet';

import iconUrl from 'leaflet/dist/images/marker-icon.png';
import iconShadow from 'leaflet/dist/images/marker-shadow.png';
const DefaultIcon = L.icon({ iconUrl, shadowUrl: iconShadow, iconSize: [25, 41], iconAnchor: [12, 41] });
L.Marker.prototype.options.icon = DefaultIcon;

type Vehicle = {
  id: string;
  lat: number;
  lon: number;
  status: string;
  updatedAt: number;
};

const SEED: Vehicle[] = [
  { id: 'V-001', lat: 51.5074, lon: -0.1278, status: 'EN_ROUTE', updatedAt: Date.now() },
  { id: 'V-002', lat: 51.5200, lon: -0.1000, status: 'IDLE',     updatedAt: Date.now() },
];

export default function App() {
  const [vehicles, setVehicles] = useState<Vehicle[]>(SEED);
  const [wsStatus, setWsStatus] = useState<'connecting' | 'open' | 'closed'>('connecting');
  const [lastEvent, setLastEvent] = useState<string>('—');
  const seenIds = useRef<Set<string>>(new Set());

  useEffect(() => {
    let socket: WebSocket | null = null;
    let retry: ReturnType<typeof setTimeout> | null = null;

    const connect = () => {
      setWsStatus('connecting');
      socket = new WebSocket('ws://127.0.0.1:8086');

      socket.onopen = () => setWsStatus('open');
      socket.onclose = () => {
        setWsStatus('closed');
        retry = setTimeout(connect, 3000); // auto-reconnect
      };
      socket.onerror = () => socket?.close();

      socket.onmessage = (ev) => {
        try {
          const data = JSON.parse(ev.data);
          const dedupeKey = `${data.event_type}:${data.payload?.delivery_id ?? ''}:${data.payload?.status ?? ''}`;
          if (seenIds.current.has(dedupeKey)) return;
          seenIds.current.add(dedupeKey);

          setLastEvent(`${data.event_type} @ ${new Date().toLocaleTimeString()}`);

          if (data.event_type === 'DELIVERY_STATUS_CHANGE') {
            const p = data.payload ?? {};
            const vid = p.vehicle_id ?? `V-${p.delivery_id ?? 'NEW'}`;
            const lat = Number(p.vehicle_lat ?? 51.5074);
            const lon = Number(p.vehicle_lon ?? -0.1278);
            setVehicles((prev) => {
              const exists = prev.find((v) => v.id === vid);
              const next: Vehicle = { id: vid, lat, lon, status: p.status ?? 'IN_TRANSIT', updatedAt: Date.now() };
              return exists ? prev.map((v) => (v.id === vid ? next : v)) : [...prev, next];
            });
          }
        } catch (e) {
          console.warn('bad event', e);
        }
      };
    };

    connect();
    return () => {
      if (retry) clearTimeout(retry);
      socket?.close();
    };
  }, []);

  const badge = useMemo(() => {
    const color = wsStatus === 'open' ? '#22c55e' : wsStatus === 'connecting' ? '#eab308' : '#ef4444';
    return (
      <span style={{ background: color, padding: '2px 10px', borderRadius: 12, fontSize: 12, color: 'white' }}>
        WS {wsStatus}
      </span>
    );
  }, [wsStatus]);

  return (
    <div style={{ height: '100vh', display: 'flex', flexDirection: 'column', fontFamily: 'system-ui' }}>
      <header style={{ padding: 16, background: '#0f172a', color: 'white', display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
        <div>
          <h1 style={{ margin: 0, fontSize: 20 }}>ATLASFLOW Operations Dashboard</h1>
          <p style={{ margin: 0, fontSize: 12, color: '#94a3b8' }}>Live fleet tracking • {vehicles.length} vehicles • last event: {lastEvent}</p>
        </div>
        {badge}
      </header>
      <div style={{ flex: 1 }}>
        <MapContainer center={[51.5074, -0.1278]} zoom={12} style={{ height: '100%', width: '100%' }}>
          <TileLayer
  attribution="&copy; CartoDB"
  url="https://{s}.basemaps.cartocdn.com/rastertiles/voyager/{z}/{x}/{y}{r}.png"
/>
          {vehicles.map((v) => (
            <Marker key={v.id} position={[v.lat, v.lon]}>
              <Popup>
                <b>{v.id}</b>
                <br />Status: {v.status}
                <br />Updated: {new Date(v.updatedAt).toLocaleTimeString()}
              </Popup>
            </Marker>
          ))}
        </MapContainer>
      </div>
    </div>
  );
}