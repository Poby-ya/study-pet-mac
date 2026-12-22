// A stand-in for the Firebase Realtime Database REST API, for testing sharing on one
// machine without a Firebase project: GET/PUT/PATCH/DELETE on <path>.json, streaming GET
// (server-sent events) and {".sv":"timestamp"} or, in a PATCH, {".sv":{"increment":n}}. No rules, no auth, memory only.
//
//   node tools/mock-firebase.js            # listens on http://127.0.0.1:8790
//   invite: http://127.0.0.1:8790/rooms/<16+ lowercase letters or digits>
const http = require('http');
const crypto = require('crypto');

const port = Number(process.env.PORT || 8790);
let root = null;
const listeners = new Set();
let failNext = "";

const valueAt = (keys) => keys.reduce((node, key) => (node && typeof node === 'object' ? node[key] ?? null : null), root);
// Conditional requests as Firebase answers them (X-Firebase-ETag, if-match, 412 with the current value and tag).
const tagOf = (keys) => crypto.createHash('sha1').update(JSON.stringify(valueAt(keys))).digest('base64');

function resolve(value) {
  if (value && typeof value === 'object') {
    if (value['.sv'] === 'timestamp') return Date.now();
    for (const key of Object.keys(value)) value[key] = resolve(value[key]);
  }
  return value;
}

function setAt(keys, value) {
  if (keys.length === 0) { root = value; return; }
  if (!root || typeof root !== 'object') root = {};
  let node = root;
  for (const key of keys.slice(0, -1)) {
    if (!node[key] || typeof node[key] !== 'object') node[key] = {};
    node = node[key];
  }
  const last = keys[keys.length - 1];
  if (value === null) delete node[last]; else node[last] = value;
}

function send(res, path, data, event = 'put') {
  res.write(`event: ${event}\ndata: ${JSON.stringify({ path, data })}\n\n`);
}

// Tell every listener whose subtree the write touched, the way Firebase does.
function notify(keys) {
  for (const { keys: at, res } of listeners) {
    if (keys.length >= at.length && at.every((k, i) => keys[i] === k)) {
      send(res, '/' + keys.slice(at.length).join('/'), valueAt(keys));
    } else if (keys.every((k, i) => at[i] === k)) {
      send(res, '/', valueAt(at));
    }
  }
}

// A PATCH reaches each listener as one `patch` event with every changed path in it (checked against the emulator).
function notifyPatch(keys, changed) {
  for (const { keys: at, res } of listeners) {
    if (changed.some(path => path.length < at.length && path.every((k, i) => at[i] === k))) { send(res, '/', valueAt(at)); continue; }
    const inside = changed.filter(path => at.every((k, i) => path[i] === k)), from = Math.max(at.length, keys.length);
    if (inside.some(path => path.length === at.length)) send(res, '/', valueAt(at));
    else if (inside.length) send(res, '/' + keys.slice(at.length).join('/'), Object.fromEntries(inside.map(path => [path.slice(from).join('/'), valueAt(path)])), 'patch');
  }
}

http.createServer((req, res) => {
  const url = new URL(req.url, 'http://local');
  const keys = url.pathname.replace(/\.json$/, '').split('/').filter(Boolean);
  if (req.method === 'GET' && (req.headers.accept || '').includes('text/event-stream')) {
    res.writeHead(200, { 'Content-Type': 'text/event-stream' });
    const listener = { keys, res };
    listeners.add(listener);
    send(res, '/', valueAt(keys));
    const keepAlive = setInterval(() => res.write('event: keep-alive\ndata: null\n\n'), 30000);
    req.on('close', () => { listeners.delete(listener); clearInterval(keepAlive); });
    return;
  }
  let body = '';
  req.on('data', (chunk) => (body += chunk));
  req.on('end', () => {
    res.setHeader('Content-Type', 'application/json');
    const match = req.headers['if-match'];
    if (req.headers['x-firebase-etag'] === 'true' || match !== undefined) res.setHeader('ETag', tagOf(keys));
    if (req.method === 'GET') return res.end(JSON.stringify(valueAt(keys)));
    if (match !== undefined && match !== tagOf(keys)) { res.statusCode = 412; return res.end(JSON.stringify(valueAt(keys))); }
    if (req.headers['x-test-fail'] === 'true') { res.statusCode = 503; return res.end(JSON.stringify({ error: 'test failure' })); }
    if (keys.join('/') === '__test/fail-next') { failNext = body; return res.end('true'); }
    if (failNext === req.method || failNext.startsWith(req.method+':')) { const code=Number(failNext.split(':')[1]); failNext = ''; res.statusCode = [401,403,503].includes(code)?code:503; return res.end(JSON.stringify({ error: 'injected failure' })); }
    const value = req.method === 'DELETE' ? null : resolve(JSON.parse(body || 'null'));
    // 무료 한도가 닫혔을 때 규칙이 하는 일: 새 신청과 수락만 거절합니다.
    if (req.method === 'PATCH' && root?.duelBudget?.closed === true && Object.keys(value || {}).some(key => /^duels\/[^/]+\/(meta\/at|accept)$/.test(key))) { res.statusCode = 401; return res.end('{"error":"Permission denied"}'); }
    // 2.6보다 옛 규칙(rooms/<방>/oldRules로 흉내): 벨과 쪽지함이 든 쓰기는 통째로 거절합니다.
    if (req.method === 'PATCH' && Object.keys(value || {}).some(key => { const [top, , room] = key.split('/'); return top === 'bells' && root?.rooms?.[room]?.oldRules === true; })) { res.statusCode = 401; return res.end('{"error":"Permission denied"}'); }
    if (req.method === 'PATCH') {
      const changed = Object.entries(value || {}).map(([key, child]) => { const path = [...keys, ...key.split('/')], more = child?.['.sv']?.increment; setAt(path, more === undefined ? child : (valueAt(path) ?? 0) + more); return path; });
      notifyPatch(keys, changed);
    } else {
      setAt(keys, value);
      notify(keys);
    }
    console.log(req.method, '/' + keys.join('/'));
    if (req.headers['x-firebase-etag'] === 'true' || match !== undefined) res.setHeader('ETag', tagOf(keys)); // the new value's
    if (url.searchParams.get('print') === 'silent') { res.writeHead(204); return res.end(); }
    res.end(JSON.stringify(value));
  });
}).listen(port, '127.0.0.1', () => console.log(`mock firebase on http://127.0.0.1:${port}`));
