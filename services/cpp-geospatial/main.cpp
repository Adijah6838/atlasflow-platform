#include <iostream>
#include <vector>
#include <cmath>
#include <random>
#include <iomanip>

using namespace std;
const double PI = 3.14159265358979323846;
const double EARTH_RADIUS_KM = 6371.0;

double haversine(double lat1, double lon1, double lat2, double lon2) {
    double dLat = (lat2 - lat1) * PI / 180.0;
    double dLon = (lon2 - lon1) * PI / 180.0;
    lat1 = lat1 * PI / 180.0;
    lat2 = lat2 * PI / 180.0;
    double a = sin(dLat / 2) * sin(dLat / 2) + sin(dLon / 2) * sin(dLon / 2) * cos(lat1) * cos(lat2);
    double c = 2 * atan2(sqrt(a), sqrt(1 - a));
    return EARTH_RADIUS_KM * c;
}

struct Point {
    double lat;
    double lon;
    int cluster;
};

void kMeansClustering(vector<Point>& points, int k, int max_iters = 100) {
    if (points.empty() || k <= 0) return;
    vector<Point> centroids(k);
    for (int i = 0; i < k; ++i) centroids[i] = points[i * (points.size() / k)];
    bool changed = true;
    int iter = 0;
    while (changed && iter < max_iters) {
        changed = false;
        iter++;
        for (auto& p : points) {
            double minDist = 1e9;
            int bestCluster = -1;
            for (int i = 0; i < k; ++i) {
                double dist = haversine(p.lat, p.lon, centroids[i].lat, centroids[i].lon);
                if (dist < minDist) { minDist = dist; bestCluster = i; }
            }
            if (p.cluster != bestCluster) { p.cluster = bestCluster; changed = true; }
        }
        vector<double> sumLat(k, 0.0), sumLon(k, 0.0);
        vector<int> counts(k, 0);
        for (const auto& p : points) { sumLat[p.cluster] += p.lat; sumLon[p.cluster] += p.lon; counts[p.cluster]++; }
        for (int i = 0; i < k; ++i) {
            if (counts[i] > 0) { centroids[i].lat = sumLat[i] / counts[i]; centroids[i].lon = sumLon[i] / counts[i]; }
        }
    }
}

int main() {
    vector<Point> deliveries;
    random_device rd;
    mt19937 gen(rd());
    uniform_real_distribution<> latDist(51.400, 51.600);
    uniform_real_distribution<> lonDist(-0.200, 0.100);
    for (int i = 0; i < 100; ++i) deliveries.push_back({latDist(gen), lonDist(gen), -1});

    int k = 4;
    kMeansClustering(deliveries, k);

    cout << "{\n  \"status\": \"COMPLETED\",\n  \"total_points\": " << deliveries.size() << ",\n  \"clusters\": " << k << ",\n  \"sample_distances\": [\n";
    for (int i = 0; i < 3; ++i) {
        double dist = haversine(deliveries[0].lat, deliveries[0].lon, deliveries[i+1].lat, deliveries[i+1].lon);
        cout << "    {\"from\": \"Point0\", \"to\": \"Point" << (i+1) << "\", \"distance_km\": " << fixed << setprecision(2) << dist << "}" << (i < 2 ? "," : "") << "\n";
    }
    cout << "  ],\n  \"cluster_distribution\": [";
    int clusterCounts[4] = {0, 0, 0, 0};
    for (const auto& p : deliveries) clusterCounts[p.cluster]++;
    for (int i = 0; i < k; ++i) cout << clusterCounts[i] << (i < k-1 ? ", " : "");
    cout << "]\n}\n";
    return 0;
}