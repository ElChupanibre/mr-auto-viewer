// Minimal Chrome/Edge DevTools Protocol helper for local UI checks.
// Usage: node cdp-shot.mjs <url> <out.png> [waitExpression]
const [, , url = 'http://localhost:8000/', outPng = 'shot.png', waitExpr = ''] = process.argv;

const list = await (await fetch('http://127.0.0.1:9222/json/list')).json();
const page = list.find((t) => t.type === 'page');
if (!page) throw new Error('No page target found');
const ws = new WebSocket(page.webSocketDebuggerUrl);
await new Promise((resolve, reject) => {
  ws.addEventListener('open', resolve, { once: true });
  ws.addEventListener('error', reject, { once: true });
});

let msgId = 0;
const pending = new Map();
const logs = [];
const exceptions = [];
ws.addEventListener('message', (ev) => {
  const msg = JSON.parse(ev.data);
  if (msg.id && pending.has(msg.id)) {
    const { resolve, reject } = pending.get(msg.id);
    pending.delete(msg.id);
    if (msg.error) reject(new Error(JSON.stringify(msg.error)));
    else resolve(msg.result);
    return;
  }
  if (msg.method === 'Runtime.consoleAPICalled') {
    const text = (msg.params.args || []).map((a) => a.value ?? a.description ?? '').join(' ');
    logs.push(`[${msg.params.type}] ${text}`);
  } else if (msg.method === 'Runtime.exceptionThrown') {
    const d = msg.params.exceptionDetails;
    exceptions.push(d.exception?.description || d.text || 'unknown exception');
  } else if (msg.method === 'Log.entryAdded') {
    logs.push(`[log:${msg.params.entry.level}] ${msg.params.entry.text}`);
  }
});
const send = (method, params = {}) =>
  new Promise((resolve, reject) => {
    const id = ++msgId;
    pending.set(id, { resolve, reject });
    ws.send(JSON.stringify({ id, method, params }));
  });
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
async function evaluate(expression) {
  const r = await send('Runtime.evaluate', { expression, returnByValue: true, awaitPromise: true });
  if (r.exceptionDetails) return { error: r.exceptionDetails.exception?.description || r.exceptionDetails.text };
  return r.result?.value;
}

await send('Runtime.enable');
await send('Page.enable');
await send('Log.enable');
await send('Emulation.setDeviceMetricsOverride', { width: 1440, height: 900, deviceScaleFactor: 1, mobile: false });
await send('Page.navigate', { url });

let status = null;
const deadline = Date.now() + 40000;
while (Date.now() < deadline) {
  await sleep(400);
  const raw = await evaluate(
    `(() => { const m = window.__mr; if (!m) return null; const s = m.state; return JSON.stringify({
      ready: !s.loading && !!s.currentModel, loading: s.loading, model: s.currentEntry && s.currentEntry.id,
      paints: s.paintMaterials.length, cards: document.querySelectorAll('.model-card').length,
      secure: window.isSecureContext, hasXr: 'xr' in navigator, xrSupported: s.xrSupported,
      arDisabled: document.getElementById('arButton').disabled, arText: document.getElementById('arButton').textContent,
      banner: document.getElementById('errorBanner').textContent,
      size: m.currentModel ? (() => { const b = new (m.scene.constructor.prototype.constructor === Object ? Object : Object)(); return null; })() : null
    }); })()`
  );
  if (raw) {
    try {
      status = JSON.parse(raw);
      if (status.ready) break;
    } catch {
      status = { raw };
    }
  }
}

if (waitExpr) {
  console.log('WAIT EXPR:', waitExpr);
  const waitDeadline = Date.now() + 60000;
  while (Date.now() < waitDeadline) {
    const r = await evaluate(waitExpr);
    if (r !== true) console.log('WAIT RESULT:', JSON.stringify(r));
    if (r === true) break;
    await sleep(300);
  }
}
await sleep(1200);

const info = await evaluate(
  `(() => { const m = window.__mr; if (!m) return null; const s = m.state; const box = m.currentModel ? (window.THREE_BOX = true) : true; return JSON.stringify({
    paints: s.paintMaterials.map(p => ({ name: p.material.name, color: '#' + p.material.color.getHexString(), metalness: p.material.metalness, roughness: p.material.roughness })),
    color: s.color, finish: s.finish,
    body: { doors: s.doorNodes.length, doorsOpen: s.doorsOpen, hood: s.hoodNodes.length, hoodOpen: s.hoodOpen, trunk: s.trunkNodes.length, trunkOpen: s.trunkOpen },
    render: m.renderer.info.render, memory: m.renderer.info.memory,
    canvas: { w: m.renderer.domElement.width, h: m.renderer.domElement.height },
    cardCount: document.querySelectorAll('.model-card').length
  }); })()`
);

const shot = await send('Page.captureScreenshot', { format: 'png' });
const fs = await import('node:fs');
fs.writeFileSync(outPng, Buffer.from(shot.data, 'base64'));

console.log('STATUS', JSON.stringify(status, null, 2));
console.log('INFO', info);
console.log('LOGS', JSON.stringify(logs, null, 2));
console.log('EXCEPTIONS', JSON.stringify(exceptions, null, 2));
console.log('SAVED', outPng);
ws.close();
