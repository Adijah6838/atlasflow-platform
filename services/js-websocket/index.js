const WebSocket = require('ws');

const wss = new WebSocket.Server({ port: 8086 });

console.log("📡 JavaScript WebSocket Gateway listening on ws://127.0.0.1:8086");

wss.on('connection', (ws) => {
    console.log('🚚 Client connected to real-time gateway');

    // Send a welcome message
    ws.send(JSON.stringify({
        type: 'CONNECTED',
        message: 'Connected to AtlasFlow real-time gateway'
    }));

    ws.on('message', (message) => {
        try {
            const data = JSON.parse(message);
            console.log('Received event:', data.event_type);

            // Broadcast the event to all connected clients
            wss.clients.forEach((client) => {
                if (client.readyState === WebSocket.OPEN) {
                    client.send(JSON.stringify({
                        event_type: data.event_type,
                        payload: data.payload,
                        timestamp: new Date().toISOString()
                    }));
                }
            });
        } catch (err) {
            console.error('Invalid message:', err.message);
        }
    });

    ws.on('close', () => {
        console.log('Client disconnected');
    });
});