from fastapi import FastAPI, HTTPException
from fastapi.responses import PlainTextResponse
import pandas as pd
import numpy as np
import random
from datetime import datetime, timedelta

app = FastAPI(title="ATLASFLOW Python Analytics")

# Generate synthetic dataset of 5,000 delivery records
def generate_dataset():
    np.random.seed(42) # For reproducibility
    n = 5000
    
    regions = ['North', 'South', 'East', 'West', 'Central']
    statuses = ['DELIVERED', 'DELAYED', 'IN_TRANSIT', 'CANCELLED']
    drivers = [f"DRV-{i:03d}" for i in range(1, 51)] # 50 drivers
    
    data = {
        "delivery_id": [f"DEL-{i:05d}" for i in range(1, n+1)],
        "region": np.random.choice(regions, n),
        "driver_id": np.random.choice(drivers, n),
        "status": np.random.choice(statuses, n, p=[0.7, 0.15, 0.1, 0.05]),
        "distance_km": np.random.uniform(1.0, 45.0, n).round(2),
        "duration_mins": np.random.uniform(10.0, 120.0, n).round(2),
        "timestamp": [datetime.now() - timedelta(days=random.randint(0, 30), hours=random.randint(0, 23)) for _ in range(n)]
    }
    
    df = pd.DataFrame(data)
    # Add some synthetic delays based on distance
    df.loc[df['status'] == 'DELAYED', 'duration_mins'] += 30
    return df

# Load dataset into memory
df_deliveries = generate_dataset()

@app.get("/health")
def health():
    return {"status": "ok", "service": "python-analytics"}

@app.get("/api/analytics/overview")
def get_overview():
    total_deliveries = len(df_deliveries)
    delivered = len(df_deliveries[df_deliveries['status'] == 'DELIVERED'])
    delayed = len(df_deliveries[df_deliveries['status'] == 'DELAYED'])
    avg_distance = df_deliveries['distance_km'].mean()
    avg_duration = df_deliveries['duration_mins'].mean()
    
    success_rate = (delivered / total_deliveries) * 100 if total_deliveries > 0 else 0

    return {
        "total_deliveries": total_deliveries,
        "delivered": delivered,
        "delayed": delayed,
        "avg_distance_km": round(avg_distance, 2),
        "avg_duration_mins": round(avg_duration, 2),
        "success_rate_percentage": round(success_rate, 2)
    }

@app.get("/api/analytics/regions")
def get_regions():
    region_stats = df_deliveries.groupby('region').agg(
        total_deliveries=('delivery_id', 'count'),
        avg_distance=('distance_km', 'mean'),
        delayed_count=('status', lambda x: (x == 'DELAYED').sum())
    ).reset_index()
    
    result = []
    for _, row in region_stats.iterrows():
        result.append({
            "region": row['region'],
            "total_deliveries": int(row['total_deliveries']),
            "avg_distance_km": round(row['avg_distance'], 2),
            "delayed_percentage": round((row['delayed_count'] / row['total_deliveries']) * 100, 2)
        })
    return result

@app.get("/api/analytics/drivers")
def get_drivers():
    driver_stats = df_deliveries.groupby('driver_id').agg(
        total_deliveries=('delivery_id', 'count'),
        success_count=('status', lambda x: (x == 'DELIVERED').sum()),
        total_distance=('distance_km', 'sum')
    ).reset_index()
    
    driver_stats['success_rate'] = (driver_stats['success_count'] / driver_stats['total_deliveries']) * 100
    top_drivers = driver_stats.sort_values(by='success_rate', ascending=False).head(10)
    
    return top_drivers[['driver_id', 'total_deliveries', 'success_rate', 'total_distance']].to_dict(orient='records')

@app.get("/api/analytics/export", response_class=PlainTextResponse)
def export_csv():
    csv_data = df_deliveries.to_csv(index=False)
    return PlainTextResponse(
        content=csv_data, 
        headers={"Content-Disposition": "attachment; filename=atlasflow_deliveries.csv"}
    )