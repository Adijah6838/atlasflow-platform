package main

import (
"encoding/json"
"fmt"
"math"
"math/rand"
"net/http"
"time"
)

type Location struct {
ID  string  `json:"id"`
Lat float64 `json:"lat"`
Lon float64 `json:"lon"`
}

type RouteRequest struct {
Depot      Location   `json:"depot"`
Deliveries []Location `json:"deliveries"`
Strategy   string     `json:"strategy"`
}

type RouteResponse struct {
Status          string   `json:"status"`
Strategy        string   `json:"strategy"`
OptimizedRoute  []string `json:"optimized_route"`
TotalDistanceKm float64  `json:"total_distance_km"`
ExecutionTimeMs int64    `json:"execution_time_ms"`
}

func haversine(lat1, lon1, lat2, lon2 float64) float64 {
const R = 6371.0
dLat := (lat2 - lat1) * math.Pi / 180.0
dLon := (lon2 - lon1) * math.Pi / 180.0
lat1 = lat1 * math.Pi / 180.0
lat2 = lat2 * math.Pi / 180.0
a := math.Sin(dLat/2)*math.Sin(dLat/2) + math.Sin(dLon/2)*math.Sin(dLon/2)*math.Cos(lat1)*math.Cos(lat2)
c := 2 * math.Atan2(math.Sqrt(a), math.Sqrt(1-a))
return R * c
}

func nearestNeighbor(depot Location, deliveries []Location) ([]string, float64) {
unvisited := make([]Location, len(deliveries))
copy(unvisited, deliveries)
current := depot
var route []string
totalDist := 0.0
for len(unvisited) > 0 {
bestIdx := 0
minDist := math.MaxFloat64
for i, d := range unvisited {
dist := haversine(current.Lat, current.Lon, d.Lat, d.Lon)
if dist < minDist { minDist = dist; bestIdx = i }
}
current = unvisited[bestIdx]
route = append(route, current.ID)
totalDist += minDist
unvisited = append(unvisited[:bestIdx], unvisited[bestIdx+1:]...)
}
totalDist += haversine(current.Lat, current.Lon, depot.Lat, depot.Lon)
return route, totalDist
}

func simulatedAnnealing(depot Location, deliveries []Location) ([]string, float64) {
bestRoute, bestDist := nearestNeighbor(depot, deliveries)
locMap := make(map[string]Location)
for _, d := range deliveries { locMap[d.ID] = d }
currentRoute := make([]string, len(bestRoute))
copy(currentRoute, bestRoute)
currentDist := bestDist
temp := 100.0
coolingRate := 0.99

for i := 0; i < 1000; i++ {
newRoute := make([]string, len(currentRoute))
copy(newRoute, currentRoute)
r1 := rand.Intn(len(newRoute))
r2 := rand.Intn(len(newRoute))
newRoute[r1], newRoute[r2] = newRoute[r2], newRoute[r1]
newDist := 0.0
prev := depot
for _, id := range newRoute {
next := locMap[id]
newDist += haversine(prev.Lat, prev.Lon, next.Lat, next.Lon)
prev = next
}
newDist += haversine(prev.Lat, prev.Lon, depot.Lat, depot.Lon)
if newDist < currentDist || math.Exp((currentDist-newDist)/temp) > rand.Float64() {
currentRoute = newRoute
currentDist = newDist
if newDist < bestDist {
bestRoute = make([]string, len(newRoute))
copy(bestRoute, newRoute)
bestDist = newDist
}
}
temp *= coolingRate
}
return bestRoute, bestDist
}

func optimizeHandler(w http.ResponseWriter, r *http.Request) {
var req RouteRequest
if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
http.Error(w, "Invalid request payload", http.StatusBadRequest)
return
}
start := time.Now()
var route []string
var dist float64
if req.Strategy == "nearest_neighbor" {
route, dist = nearestNeighbor(req.Depot, req.Deliveries)
} else {
route, dist = simulatedAnnealing(req.Depot, req.Deliveries)
}
resp := RouteResponse{Status: "COMPLETED", Strategy: req.Strategy, OptimizedRoute: route, TotalDistanceKm: math.Round(dist*100) / 100, ExecutionTimeMs: time.Since(start).Milliseconds()}
w.Header().Set("Content-Type", "application/json")
json.NewEncoder(w).Encode(resp)
}

func main() {
http.HandleFunc("/api/routes/optimize", optimizeHandler)
http.HandleFunc("/health", func(w http.ResponseWriter, r *http.Request) { fmt.Fprintf(w, `{"status": "ok"}`) })
fmt.Println("🚚 Go Route Engine listening on http://127.0.0.1:8084")
http.ListenAndServe(":8084", nil)
}