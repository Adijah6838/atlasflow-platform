const WebSocket = require('ws');
const ws = new WebSocket('ws://127.0.0.1:8086');

ws.on('open', () => {
    console.log('✅ Connected to Gateway');
    ws.send(JSON.stringify({
        event_type: 'DELIVERY_STATUS_CHANGE',
        payload: { delivery_id: 'DEL-001', status: 'IN_TRANSIT', vehicle_lat: 51.5074, vehicle_lon: -0.1278 }
    }));
    setTimeout(() => { ws.close(); process.exit(0); }, 1000);
});

ws.on('message', (msg) => console.log('Received broadcast:', msg.toString()));