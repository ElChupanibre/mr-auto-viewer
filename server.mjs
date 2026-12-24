import http from 'node:http';
import https from 'node:https';
import fs from 'node:fs';
import path from 'node:path';
import os from 'node:os';
import { fileURLToPath } from 'node:url';

const ROOT = path.dirname(fileURLToPath(import.meta.url));
const HTTP_PORT = Number(process.env.PORT || 8000);
const HTTPS_PORT = Number(process.env.HTTPS_PORT || 8443);
const HOST = process.env.HOST || '0.0.0.0';

const MIME = {
  '.html': 'text/html; charset=utf-8',
  '.htm': 'text/html; charset=utf-8',
  '.js': 'text/javascript; charset=utf-8',
  '.mjs': 'text/javascript; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.json': 'application/json; charset=utf-8',
  '.map': 'application/json; charset=utf-8',
  '.png': 'image/png',
  '.jpg': 'image/jpeg',
  '.jpeg': 'image/jpeg',
  '.webp': 'image/webp',
  '.gif': 'image/gif',
  '.svg': 'image/svg+xml',
  '.ico': 'image/x-icon',
  '.glb': 'model/gltf-binary',
  '.gltf': 'model/gltf+json',
  '.bin': 'application/octet-stream',
  '.ktx2': 'image/ktx2',
  '.hdr': 'image/vnd.radiance',
  '.wasm': 'application/wasm',
  '.mp4': 'video/mp4',
  '.webm': 'video/webm',
  '.txt': 'text/plain; charset=utf-8',
  '.md': 'text/plain; charset=utf-8',
};

function send(res, status, body, headers = {}) {
  res.writeHead(status, { 'Content-Type': 'text/plain; charset=utf-8', ...headers });
  res.end(body);
}

function handler(req, res) {
  if (req.method !== 'GET' && req.method !== 'HEAD') {
    send(res, 405, 'Method Not Allowed');
    return;
  }

  let pathname = '/';
  try {
    const url = new URL(req.url, 'http://localhost');
    pathname = decodeURIComponent(url.pathname);
  } catch {
    send(res, 400, 'Bad Request');
    return;
  }

  if (pathname.includes('\0')) {
    send(res, 400, 'Bad Request');
    return;
  }
  if (pathname === '/' || pathname === '') pathname = '/index.html';

  if (process.env.LOG_REQUESTS !== '0') {
    const stamp = new Date().toLocaleTimeString('ru-RU', { hour12: false });
    console.log(`[${stamp}] ${req.socket.remoteAddress} ${req.method} ${pathname}`);
  }

  const filePath = path.normalize(path.join(ROOT, pathname));
  const rootWithSep = ROOT.endsWith(path.sep) ? ROOT : ROOT + path.sep;
  if (filePath !== ROOT && !filePath.startsWith(rootWithSep)) {
    send(res, 403, 'Forbidden');
    return;
  }

  fs.stat(filePath, (err, st) => {
    if (err || !st.isFile()) {
      send(res, 404, 'Not Found: ' + pathname);
      return;
    }

    const type = MIME[path.extname(filePath).toLowerCase()] || 'application/octet-stream';
    const headers = {
      'Content-Type': type,
      'Cache-Control': 'no-cache, no-store, must-revalidate',
      'Accept-Ranges': 'bytes',
      'Access-Control-Allow-Origin': '*',
    };

    // simple Range support (useful for big GLB / media)
    const range = req.headers.range;
    if (range) {
      const m = /^bytes=(\d*)-(\d*)$/.exec(range);
      if (m) {
        let start = m[1] === '' ? null : Number(m[1]);
        let end = m[2] === '' ? null : Number(m[2]);
        if (start === null && end !== null) {
          start = Math.max(0, st.size - end);
          end = st.size - 1;
        } else if (start !== null && end === null) {
          end = st.size - 1;
        }
        if (start === null) start = 0;
        if (end === null || end >= st.size) end = st.size - 1;
        if (start > end || start >= st.size) {
          res.writeHead(416, { 'Content-Range': `bytes */${st.size}` });
          res.end();
          return;
        }
        res.writeHead(206, {
          ...headers,
          'Content-Range': `bytes ${start}-${end}/${st.size}`,
          'Content-Length': end - start + 1,
        });
        if (req.method === 'HEAD') res.end();
        else fs.createReadStream(filePath, { start, end }).pipe(res);
        return;
      }
    }

    res.writeHead(200, { ...headers, 'Content-Length': st.size });
    if (req.method === 'HEAD') res.end();
    else fs.createReadStream(filePath).pipe(res);
  });
}

function lanAddresses() {
  const out = [];
  const nets = os.networkInterfaces();
  for (const name of Object.keys(nets)) {
    for (const ni of nets[name] || []) {
      if (ni.family === 'IPv4' && !ni.internal) out.push(ni.address);
    }
  }
  return out;
}

function listen(server, port, label) {
  return new Promise((resolve) => {
    server.on('error', (err) => {
      console.error(`[${label}] ошибка: ${err.message}`);
      resolve(false);
    });
    server.listen(port, HOST, () => {
      console.log(`[${label}] http://localhost:${port}`);
      for (const ip of lanAddresses()) console.log(`[${label}] ${label === 'https' ? 'https' : 'http'}://${ip}:${port}`);
      resolve(true);
    });
  });
}

const httpServer = http.createServer(handler);
await listen(httpServer, HTTP_PORT, 'http');

const certPath = path.join(ROOT, 'certs', 'server.crt');
const keyPath = path.join(ROOT, 'certs', 'server.key');
if (fs.existsSync(certPath) && fs.existsSync(keyPath)) {
  try {
    const httpsServer = https.createServer(
      {
        cert: fs.readFileSync(certPath),
        key: fs.readFileSync(keyPath),
      },
      handler
    );
    await listen(httpsServer, HTTPS_PORT, 'https');
  } catch (err) {
    console.error('[https] не запущен:', err.message);
  }
} else {
  console.log('[https] пропущен: нет certs/server.crt и certs/server.key');
}

console.log('\nСервер MR Viewer запущен. Для AR в шлеме откройте HTTPS-адрес (порт ' + HTTPS_PORT + ') и примите сертификат.');
console.log('Без сертификата: подключите шлем по USB и выполните adb reverse tcp:8000 tcp:8000, затем откройте http://localhost:8000 в Quest Browser.\n');
