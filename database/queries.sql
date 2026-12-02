-- =====================================================
-- ATLASFLOW — Required Queries (Module 8)
-- =====================================================

-- 1. Top-performing drivers (most completed deliveries)
SELECT d.id, d.name,
       COUNT(da.id) FILTER (WHERE da.completed_at IS NOT NULL) AS completed_deliveries,
       COUNT(da.id) AS total_assignments
FROM drivers d
LEFT JOIN delivery_assignments da ON da.driver_id = d.id
GROUP BY d.id, d.name
ORDER BY completed_deliveries DESC, total_assignments DESC
LIMIT 10;

-- 2. Most delayed geographic regions
SELECT c.region,
       COUNT(*) FILTER (WHERE del.status = 'DELAYED') AS delayed_count,
       COUNT(*) AS total_count,
       ROUND(100.0 * COUNT(*) FILTER (WHERE del.status = 'DELAYED') / NULLIF(COUNT(*),0), 2) AS pct_delayed
FROM deliveries del
JOIN customers c ON c.id = del.customer_id
GROUP BY c.region
ORDER BY pct_delayed DESC NULLS LAST;

-- 3. Vehicle utilization
SELECT v.id, v.license_plate, v.capacity_kg,
       COUNT(da.id) AS assignments,
       COALESCE(SUM(del.weight_kg), 0) AS total_weight_kg,
       ROUND(100.0 * COUNT(da.id) FILTER (WHERE da.completed_at IS NOT NULL) / NULLIF(COUNT(da.id),0), 2) AS completion_pct
FROM vehicles v
LEFT JOIN delivery_assignments da ON da.vehicle_id = v.id
LEFT JOIN deliveries del ON del.id = da.delivery_id
GROUP BY v.id, v.license_plate, v.capacity_kg
ORDER BY assignments DESC;

-- 4. Average delivery duration (from creation to delivery)
SELECT ROUND(AVG(EXTRACT(EPOCH FROM (delivered_at - created_at)) / 60.0)::numeric, 2) AS avg_minutes
FROM deliveries
WHERE delivered_at IS NOT NULL;

-- 5. Daily delivery volume (last 30 days)
SELECT DATE(created_at) AS day, COUNT(*) AS deliveries_created,
       COUNT(*) FILTER (WHERE status = 'DELIVERED') AS delivered
FROM deliveries
WHERE created_at >= NOW() - INTERVAL '30 days'
GROUP BY DATE(created_at)
ORDER BY day DESC;

-- 6. Routes with the highest distance
SELECT r.id, v.license_plate, r.total_distance_km,
       r.estimated_duration_min, r.status,
       COUNT(rs.id) AS stop_count
FROM routes r
JOIN vehicles v ON v.id = r.vehicle_id
LEFT JOIN route_stops rs ON rs.route_id = r.id
GROUP BY r.id, v.license_plate, r.total_distance_km, r.estimated_duration_min, r.status
ORDER BY r.total_distance_km DESC
LIMIT 20;

-- 7. Deliveries that missed their time window
SELECT del.id, del.status, del.window_end, del.delivered_at,
       EXTRACT(EPOCH FROM (del.delivered_at - del.window_end)) / 60.0 AS minutes_late
FROM deliveries del
WHERE del.window_end IS NOT NULL
  AND (
        (del.status = 'DELIVERED' AND del.delivered_at > del.window_end)
     OR (del.status IN ('CREATED','QUEUED','ASSIGNED','IN_TRANSIT') AND del.window_end < NOW())
  )
ORDER BY minutes_late DESC NULLS LAST;
