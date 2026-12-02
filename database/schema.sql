-- =====================================================
-- ATLASFLOW — PostgreSQL Schema (Module 8)
-- =====================================================
CREATE EXTENSION IF NOT EXISTS pgcrypto;   -- for gen_random_uuid()

CREATE TABLE customers (
    id           UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name         VARCHAR(255) NOT NULL,
    email        VARCHAR(255) UNIQUE NOT NULL,
    phone        VARCHAR(50),
    region       VARCHAR(50) NOT NULL,
    created_at   TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE geographic_regions (
    id           SERIAL PRIMARY KEY,
    name         VARCHAR(50) UNIQUE NOT NULL,
    center_lat   DECIMAL(10,8) NOT NULL,
    center_lon   DECIMAL(11,8) NOT NULL,
    bbox_min_lat DECIMAL(10,8) NOT NULL,
    bbox_min_lon DECIMAL(11,8) NOT NULL,
    bbox_max_lat DECIMAL(10,8) NOT NULL,
    bbox_max_lon DECIMAL(11,8) NOT NULL
);

CREATE TABLE vehicles (
    id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    license_plate VARCHAR(20) UNIQUE NOT NULL,
    capacity_kg   DECIMAL(10,2) NOT NULL CHECK (capacity_kg > 0),
    is_available  BOOLEAN NOT NULL DEFAULT TRUE,
    created_at    TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE drivers (
    id           UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name         VARCHAR(255) NOT NULL,
    email        VARCHAR(255) UNIQUE NOT NULL,
    phone        VARCHAR(50),
    vehicle_id   UUID REFERENCES vehicles(id) ON DELETE SET NULL,
    is_available BOOLEAN NOT NULL DEFAULT TRUE,
    created_at   TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE deliveries (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    customer_id     UUID NOT NULL REFERENCES customers(id) ON DELETE RESTRICT,
    pickup_lat      DECIMAL(10,8) NOT NULL,
    pickup_lon      DECIMAL(11,8) NOT NULL,
    dest_lat        DECIMAL(10,8) NOT NULL,
    dest_lon        DECIMAL(11,8) NOT NULL,
    priority        SMALLINT NOT NULL DEFAULT 3 CHECK (priority BETWEEN 1 AND 5),
    weight_kg       DECIMAL(10,2) NOT NULL CHECK (weight_kg > 0),
    dim_length_cm   DECIMAL(10,2),
    dim_width_cm    DECIMAL(10,2),
    dim_height_cm   DECIMAL(10,2),
    window_start    TIMESTAMPTZ,
    window_end      TIMESTAMPTZ,
    status          VARCHAR(20) NOT NULL DEFAULT 'CREATED'
        CHECK (status IN ('CREATED','QUEUED','ASSIGNED','IN_TRANSIT','DELIVERED','DELAYED','CANCELLED')),
    estimated_at    TIMESTAMPTZ,
    delivered_at    TIMESTAMPTZ,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT chk_window CHECK (window_end IS NULL OR window_start IS NULL OR window_end > window_start)
);

CREATE INDEX idx_deliveries_status      ON deliveries(status);
CREATE INDEX idx_deliveries_customer    ON deliveries(customer_id);
CREATE INDEX idx_deliveries_created_at  ON deliveries(created_at DESC);
CREATE INDEX idx_deliveries_window      ON deliveries(window_start, window_end);

CREATE TABLE delivery_assignments (
    id           UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    delivery_id  UUID NOT NULL REFERENCES deliveries(id) ON DELETE CASCADE,
    vehicle_id   UUID NOT NULL REFERENCES vehicles(id) ON DELETE RESTRICT,
    driver_id    UUID NOT NULL REFERENCES drivers(id) ON DELETE RESTRICT,
    route_id     UUID,
    assigned_at  TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    completed_at TIMESTAMPTZ,
    UNIQUE (delivery_id)
);

CREATE INDEX idx_assignments_vehicle ON delivery_assignments(vehicle_id);
CREATE INDEX idx_assignments_driver  ON delivery_assignments(driver_id);

CREATE TABLE optimization_runs (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    strategy        VARCHAR(50) NOT NULL,        -- 'nearest_neighbor' | 'simulated_annealing'
    total_distance_km DECIMAL(12,3),
    deliveries_served SMALLINT,
    capacity_violations SMALLINT DEFAULT 0,
    late_deliveries SMALLINT DEFAULT 0,
    runtime_ms      INTEGER,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE routes (
    id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    optimization_run_id UUID REFERENCES optimization_runs(id) ON DELETE SET NULL,
    vehicle_id    UUID NOT NULL REFERENCES vehicles(id) ON DELETE RESTRICT,
    driver_id     UUID REFERENCES drivers(id) ON DELETE SET NULL,
    total_distance_km DECIMAL(12,3) NOT NULL,
    estimated_duration_min INTEGER,
    status        VARCHAR(20) NOT NULL DEFAULT 'PLANNED'
        CHECK (status IN ('PLANNED','ACTIVE','COMPLETED','CANCELLED')),
    created_at    TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

ALTER TABLE delivery_assignments
    ADD CONSTRAINT fk_assignment_route
    FOREIGN KEY (route_id) REFERENCES routes(id) ON DELETE SET NULL;

CREATE TABLE route_stops (
    id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    route_id      UUID NOT NULL REFERENCES routes(id) ON DELETE CASCADE,
    delivery_id   UUID NOT NULL REFERENCES deliveries(id) ON DELETE CASCADE,
    sequence_no   SMALLINT NOT NULL,
    lat           DECIMAL(10,8) NOT NULL,
    lon           DECIMAL(11,8) NOT NULL,
    eta           TIMESTAMPTZ,
    UNIQUE (route_id, sequence_no)
);

CREATE INDEX idx_route_stops_route ON route_stops(route_id, sequence_no);

CREATE TABLE vehicle_locations (
    id           BIGSERIAL PRIMARY KEY,
    vehicle_id   UUID NOT NULL REFERENCES vehicles(id) ON DELETE CASCADE,
    lat          DECIMAL(10,8) NOT NULL,
    lon          DECIMAL(11,8) NOT NULL,
    recorded_at  TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_vehicle_locations_recent
    ON vehicle_locations(vehicle_id, recorded_at DESC);

CREATE TABLE delivery_events (
    id           BIGSERIAL PRIMARY KEY,
    delivery_id  UUID NOT NULL REFERENCES deliveries(id) ON DELETE CASCADE,
    event_type   VARCHAR(50) NOT NULL,
    old_status   VARCHAR(20),
    new_status   VARCHAR(20),
    payload      JSONB,
    created_at   TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_delivery_events_delivery ON delivery_events(delivery_id, created_at DESC);
CREATE INDEX idx_delivery_events_type     ON delivery_events(event_type);
