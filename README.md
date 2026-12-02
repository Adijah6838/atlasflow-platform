# ATLASFLOW - Advanced Geospatial Logistics Platform

## Startup Order
1. **Database**: Initialize PostgreSQL using `database/schema.sql`. Load queries from `database/queries.sql`.
2. **Go Route Engine**: `cd services/go-route-engine && go run main.go` (Port 8080)
3. **Java Rules**: `cd services/java-rules && ./mvnw spring-boot:run` (Port 8081)
4. **C++ Geospatial**: `cd services/cpp-geospatial && ./build.sh` (Called via CLI/library)
5. **Python Analytics**: `cd services/python-analytics && uvicorn main:app --reload` (Port 8000)
6. **JS WebSocket Gateway**: `cd services/js-websocket && node server.js` (Port 8086)
7. **React Frontend**: `cd frontend && npm run dev` (Port 5173)

## Architecture
The React frontend communicates with backend services via REST (Python/Go/Java) and WebSockets (Node.js) for real-time vehicle tracking. PostgreSQL serves as the single source of truth.