'use strict';
/**
 * Render edge proxy wrapper (no dependencies, Node built-ins only).
 *
 * Listens on $PORT (Render injects it). Two jobs:
 *  - Plain HTTP GET / or /healthz  -> 200 "ok"  (Render health check + keep-alive target)
 *  - WebSocket upgrade on the secret WS path -> raw-proxy the whole handshake to
 *    Xray on 127.0.0.1:$XRAY_PORT, byte for byte, so the client sees a normal 101.
 * Anything else -> 404 / socket destroyed. No logging of the secret path.
 */
const http = require('http');
const net = require('net');

const PORT = parseInt(process.env.PORT || '18080', 10);
const XRAY_PORT = parseInt(process.env.XRAY_PORT || '10000', 10);
const WS_PATH = '/' + (process.env.WS_PATH || '').replace(/^\/+/, '');

if (!process.env.WS_PATH) {
  console.error('WS_PATH env is required');
  process.exit(1);
}

const server = http.createServer((req, res) => {
  if (req.url === '/' || req.url === '/healthz') {
    res.writeHead(200, { 'Content-Type': 'text/plain' });
    res.end('ok\n');
  } else {
    res.writeHead(404, { 'Content-Type': 'text/plain' });
    res.end('not found\n');
  }
});

server.on('upgrade', (req, socket, head) => {
  if (req.url !== WS_PATH) {
    socket.destroy();
    return;
  }
  const upstream = net.connect(XRAY_PORT, '127.0.0.1', () => {
    // Replay the exact upgrade request Xray expects, then pipe raw bytes both ways.
    upstream.write(`${req.method} ${req.url} HTTP/${req.httpVersion}\r\n`);
    for (const [name, value] of Object.entries(req.headers)) {
      upstream.write(`${name}: ${value}\r\n`);
    }
    upstream.write('\r\n');
    if (head && head.length) upstream.write(head);
    socket.pipe(upstream);
    upstream.pipe(socket);
  });
  upstream.on('error', () => socket.destroy());
  socket.on('error', () => upstream.destroy());
});

server.listen(PORT, () => {
  console.log(`wrapper listening on ${PORT}, xray on 127.0.0.1:${XRAY_PORT}`);
});
