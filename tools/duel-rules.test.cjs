// 1대1 대결의 보안 규칙과 두 기기 연결을 로컬 에뮬레이터에서 실제 HTTP·SSE로 확인합니다: node tools/test-rules.mjs duel
const assert = require('node:assert/strict');
const { test } = require('node:test');
const fs = require('node:fs');
const host = process.env.FIREBASE_DATABASE_EMULATOR_HOST || '127.0.0.1:19000', NS = 'demo-study-pet';
const room = 'duelclassroom0000001', wait = ms => new Promise(r => setTimeout(r, ms));
const b64 = o => Buffer.from(JSON.stringify(o)).toString('base64url');
const token = uid => { const t = Math.floor(Date.now() / 1000); return `${b64({alg:'none',typ:'JWT'})}.${b64({sub:uid,user_id:uid,iat:t,exp:t+3600,auth_time:t,aud:NS,iss:'https://securetoken.google.com/'+NS,provider_id:'anonymous',firebase:{sign_in_provider:'anonymous',identities:{}}})}.`; };
const url = (path, who, more = '') => `http://${host}/${path}.json?ns=${NS}${who === 'owner' ? '' : '&auth=' + token(who)}${more}`;
const owner = {Authorization: 'Bearer owner'};
const get = async (who, path) => { const r = await fetch(url(path, who), {headers: who === 'owner' ? owner : {}, signal: AbortSignal.timeout(30_000)}); return r.ok ? await r.json() : 'denied'; };
const send = async (who, body) => { const r = await fetch(url('', who).replace('/.json', '/.json'), {method: 'PATCH', body: typeof body === 'string' ? body : JSON.stringify(body), headers: who === 'owner' ? owner : {}}); return r.ok ? await r.json() : false; };
const NOW = {'.sv': 'timestamp'}, ONE = {'.sv': {increment: 1}};
let Peer, fidget, loadDuel, serial = 0;
const newId = () => ('duel' + (++serial) + 'x'.repeat(20)).slice(0, 20);

test('1대1 대결', {concurrency: true}, async t => {
  t.after(() => Device.all.forEach(c => c.close())); // 한 항목이 실패해도 연결을 남기지 않습니다(남으면 10분 제한까지 끝나지 않음)
  const loadedRules = await fetch(`http://${host}/.settings/rules.json?ns=${NS}`, {method: 'PUT', headers: owner, body: fs.readFileSync('../firebase-rules.json', 'utf8')});
  assert.ok(loadedRules.ok, await loadedRules.text());
  ({Peer, fidget} = await import('./duel-client.mjs')); ({loadDuel} = await import('./build-duel.mjs'));
  await fetch(url('', 'owner'), {method: 'DELETE', headers: owner});
  // aa의 계정은 두 기기(aa, aaPhone), 나머지는 기기 하나씩입니다. zz는 방 친구가 아닙니다.
  await send('owner', {[`rooms/${room}/approved`]: Object.fromEntries(['aa','bb','cc','dd','ee','ff','gg','hh','ii','jj','kk','ll'].map(w => [w, true])), 'deviceAccounts/aaPhone/account': 'aa'});
  await Promise.all([t.test('권한과 신청', permissions), t.test('쪽지 피구 한 판: 전송량·지연·제3자', dodge), t.test('청소 당번: 공개 전에는 읽을 수 없다', chores),
      t.test('끊김 29초 복귀와 30초 기권', leaving), t.test('둘 다 끊기면 보류', bothGone)]);
});

/** 신청부터 수락까지. */
async function begin(a, b, order, best = 1, more = {}) {
  const d = await loadDuel(), id = newId();
  d.linkStart(id, more.account ?? a, b, 0, best, order, 12345 + serial);
  const invited = await send(a, d.inviteBody(room, a));
  if (!invited) return {id, d, invited};
  const accepted = more.noAccept ? null : await send(b, d.acceptBody(room, b));
  return {id, d, invited, accepted, meta: await get('owner', `duels/${id}/meta`)};
}
/** 한 기기: 스트림 하나와 PATCH. net.delay로 보내기·받기를 늦춥니다. */
class Device {
  static all = [];
  static async open(who, id, meta, side, net = {}) { const c = new Device(); Device.all.push(c); Object.assign(c, {who, id, net, bytes: 0, sent: 0, writes: 0, keys: new Map(), refused: [], lagSeen: [], up: true}); c.p = await Peer.create(id, meta, side); c.p.d.SECONDS.forEach((n, g, all) => all[g] = Math.min(n, 33)); /* 실제 시간으로 도는 검사라 한 판을 짧게 */ c.listen(); c.loop(); return c; }
  now() { return Date.now(); } // 에뮬레이터와 같은 PC라 시계 차이가 없습니다.
  async listen() {
    while (!this.closed) {
      if (!this.up) { await wait(50); continue; }
      const line = this.line = new AbortController();
      try {
        const r = await fetch(url('duels/' + this.id, this.who), {headers: {Accept: 'text/event-stream'}, signal: line.signal});
        if (!r.ok) throw Error(r.status);
        let text = '';
        for await (const chunk of r.body.pipeThrough(new TextDecoderStream())) {
          this.bytes += Buffer.byteLength(chunk); text += chunk;
          let end;
          while ((end = text.indexOf('\n\n')) >= 0) {
            const event = /^event: (.*)$/m.exec(text)?.[1], data = JSON.parse(/^data: (.*)$/m.exec(text)?.[1] ?? 'null'); text = text.slice(end + 2);
            if (event === 'put' || event === 'patch') { await wait(this.net.delay?.() ?? 0); if (this.line === line && this.up) this.p.receive(event, data.path, data.data, this.now()); }
          }
        }
      } catch { await wait(100); }
    }
  }
  async loop() {
    while (!this.closed) {
      const now = this.now(); this.each?.(this, now); fidget(this.p, now, this.seed ??= 1 + (now % 99991));
      const out = this.p.frame(now); if (out) this.post(out, now);
      const want = this.p.d.wanted(); if (want && this.up && !this.fetching) this.fetchSeal(want);
      await wait(30);
    }
  }
  async post([id, body], at) {
    await wait(this.net.delay?.() ?? 0);
    if (!this.up) { await wait(300); return this.p.ack(id, 0, at); }
    this.sent += body.length; this.writes++; const keys = Object.keys(JSON.parse(body)).filter(k => !k.includes('/beat/')); for (const k of keys) this.keys.set(k, (this.keys.get(k) ?? 0) + 1);
    const ok = await send(this.who, body); if (!ok) this.refused.push([this.now() - this.p.base, body.slice(0, 260), keys]);
    await wait(this.net.delay?.() ?? 0);
    this.p.ack(id, !this.up ? 0 : ok ? 1 : -1, at);
  }
  async fetchSeal(want) { this.fetching = true; const turn = want - 1 >> 1, side = (want - 1) % 2, m = this.p.d.loaded; const v = await get(this.who, `duelSecrets/${this.id}/m${m}/t${turn}/p${side}`); this.fetching = false; if (v !== 'denied' && v !== null) this.p.d.reveal(m, turn, side, v); }
  cut() { this.up = false; this.line?.abort(); this.line = null; }
  back() { this.up = true; }
  close() { this.closed = true; this.line?.abort(); }
}
const pair = async (b, x, y, net) => { const c = await Promise.all([Device.open(x, b.id, b.meta, 0, net?.()), Device.open(y, b.id, b.meta, 1, net?.())]); await until(() => c.every(k => k.p.d.loaded >= 0), 30_000, () => '경기를 못 읽음 ' + JSON.stringify(c.map(k => [k.who, k.p.d.loaded, k.bytes]))); c.forEach(k => k.p.d.setReady(true)); return c; };
const until = async (check, ms, what) => { const end = Date.now() + ms; while (!(await check())) { if (Date.now() > end) throw Error('시간 초과: ' + what()); await wait(40); } };
const state = c => JSON.stringify(c.map(k => ({phase: k.p.phase(k.now()), match: k.p.d.loaded, tick: k.p.d.tick, refused: k.refused.slice(-2)})));
/** 비기면 다른 종목이 이어지므로 거기서 첫 사람이 기권해 검사를 짧게 끝냅니다. */
const finished = (c, ms) => until(() => { if (c[0].p.d.loaded > 0) c[0].p.d.setQuit(true); return c.every(k => k.p.d.done()); }, ms, () => state(c));
/** 거절되면 안 되는데 거절된 쓰기. 답이 늦어 같은 것을 다시 보냈거나, 결과가 난 뒤에 도착한 ‘살아 있음’ 신호이거나,
    상대가 끊긴 줄 알고 둘이 함께 멈춘 것(하나만 받음)은 거절되는 것이 맞습니다. 입력·비공개 답·결과는 한 번도 거절되면 안 됩니다. */
const refusals = async c => { const over = await get('owner', `duels/${c[0].id}/final/at`) ?? Infinity; return c.flatMap(k => k.refused.filter(([at, , keys]) => !(keys.length ? keys.every(x => k.keys.get(x) > 1) || keys.some(x => x.endsWith('/by')) : at + k.p.base >= over))); };

async function permissions() {
  const d = await loadDuel();
  // 신청: 같은 방 친구만, 자기 이름으로만, 접수가 열려 있을 때만.
  assert.equal((await begin('cc', 'zz', [0])).invited, false, '방에 없는 사람에게');
  assert.equal((await begin('zz', 'cc', [0])).invited, false, '방에 없는 사람이');
  assert.equal((await begin('cc', 'dd', [0], 1, {account: 'ee'})).invited, false, '남의 이름으로');
  const b = await begin('cc', 'dd', [0, 4, 8], 3, {noAccept: true}), at = 'duels/' + b.id + '/';
  assert.ok(b.invited);
  assert.equal((await get('ee', `rooms/${room}/duelInvites/dd`)).from, 'cc', '방 스트림으로 알림');
  for (const [who, sees] of [['cc', true], ['dd', true], ['ee', false], ['zz', false]]) assert.equal((await get(who, 'duels/' + b.id)) !== 'denied', sees, who + ' 읽기');
  // 수락: 신청받은 계정만, 규칙 버전이 같아야, 한 번만.
  const accept = (who, v = d.RULES) => send(who, {[at + 'accept']: {dev: who, v, at: NOW}, [`rooms/${room}/duelInvites/dd`]: null});
  assert.equal(await accept('ee'), false, '제3자 수락'); assert.equal(await accept('cc'), false, '신청한 사람이 수락'); assert.equal(await accept('dd', d.RULES + 1), false, '다른 버전');
  assert.equal(await send('cc', {[at + 'seg/s0/r0']: NOW}), false, '수락 전 준비');
  await send('owner', {'duelBudget/closed': true});
  assert.equal(await accept('dd'), false, '접수가 닫히면 수락 불가'); assert.equal((await begin('ee', 'ff', [0])).invited, false, '접수가 닫히면 신청 불가');
  await send('owner', {'duelBudget/closed': null});
  assert.ok(await accept('dd')); assert.equal(await accept('dd'), false, '두 번 수락');
  assert.equal(await get('dd', `rooms/${room}/duelInvites/dd`), null);
  // 접수가 닫혀도 이미 수락한 대결은 끝까지 갑니다.
  await send('owner', {'duelBudget/closed': true});
  assert.equal(await send('dd', {[at + 'seg/s0/r0']: NOW}), false, '상대 자리로 준비'); assert.ok(await send('dd', {[at + 'seg/s0/r1']: NOW})); 
  assert.equal(await send('cc', {[at + 'in/s0/p0/i0']: 5}), false, '둘 다 준비하기 전 입력');
  assert.ok(await send('cc', {[at + 'seg/s0/r0']: NOW})); assert.equal(await send('cc', {[at + 'seg/s0/r0']: NOW}), false, '준비 시각 고치기');
  await send('owner', {'duelBudget/closed': null});
  const seg = await get('owner', at + 'seg/s0'), origin = Math.max(seg.r0, seg.r1) + 3000, tickNow = () => Math.round((Date.now() - origin) * 3 / 100);
  assert.equal(await send('cc', {[at + 'in/s0/p0/i0']: 200}), false, '아직 오지 않은 때의 입력');
  await wait(origin + 1000 - Date.now());
  const v = tickNow() + 3 + 4096 * 16;
  assert.ok(await send('cc', {[at + 'in/s0/p0/i0']: v})); assert.ok(await send('cc', {[at + 'in/s0/p0/i0']: v}), '같은 입력이 두 번 도착해도 됨');
  assert.equal(await send('cc', {[at + 'in/s0/p0/i0']: v + 4096}), false, '보낸 입력 고치기');
  assert.equal(await send('cc', {[at + 'in/s0/p1/i0']: v}), false, '상대 입력 흉내'); assert.equal(await send('ee', {[at + 'in/s0/p0/i1']: v}), false, '제3자 입력');
  assert.equal(await send('aaPhone', {[at + 'in/s0/p0/i1']: v}), false, '다른 기기 입력'); assert.equal(await send('cc', {[at + 'in/s1/p0/i0']: v}), false, '다른 구간 입력');
  // 2분 경기의 늦은 틱(1024를 넘음)도 받고, 2분을 넘은 틱은 받지 않습니다. 업데이트하지 않은 두 사람(규칙 2)은 1024로 묶어 보냅니다.
  const since = async (seconds, v) => { await send('owner', {[at + 'seg/s0/r0']: Date.now() - 3000 - seconds * 1000, [at + 'seg/s0/r1']: Date.now() - 3000 - seconds * 1000, [at + 'meta/v']: v}); return seconds * 30; };
  let t = await since(100, d.RULES); assert.ok(await send('cc', {[at + 'in/s0/p0/i900']: t + 4096 * 16}), '100초째 입력'); assert.equal(await send('cc', {[at + 'in/s0/p0/i901']: t % 1024 + 4096 * 16}), false, '옛 묶음');
  t = await since(121, d.RULES); assert.equal(await send('cc', {[at + 'in/s0/p0/i902']: t + 4096 * 16}), false, '2분을 넘은 입력');
  t = await since(20, 2); assert.ok(await send('cc', {[at + 'in/s0/p0/i903']: t + 1024 * 16}), '옛 버전끼리의 입력'); assert.equal(await send('cc', {[at + 'in/s0/p0/i904']: t + 4096 * 16 + 512}), false, '옛 버전의 틀린 시각');
  await send('owner', {[at + 'seg/s0/r0']: seg.r0, [at + 'seg/s0/r1']: seg.r1, [at + 'meta/v']: d.RULES, ...Object.fromEntries([900, 903].map(i => [at + 'in/s0/p0/i' + i, null]))});
  assert.equal(await send('cc', {[at + 'now']: 1, [at + 'seg/s1/k']: 1, [at + 'seg/s1/tick']: 0}), false, '결과 없이 다음 경기로');
  assert.equal(await send('cc', {[at + 'final']: {w: 1, why: 1, at: NOW, a: 1, b: 0}}), false, '혼자 이겼다고 쓰기'); assert.equal(await send('cc', {[at + 'final']: {w: 1, why: 3, at: NOW, a: 1, b: 0}}), false, '기다리지 않고 기권승');
  assert.equal(await send('cc', {[at + 'final']: {w: 0, why: 4, at: NOW, a: 0, b: 0}}), false, '시작한 뒤 취소');
  assert.equal(await send('cc', {'duelScores/cc/dd/w': ONE, 'duelScores/cc/dd/id': b.id}), false, '결과 없이 전적 올리기');
  // 비공개 답: 내 답을 낸 뒤에만 상대 답을 읽습니다.
  const secret = `duelSecrets/${b.id}/m0/t0/`;
  assert.ok(await send('dd', {[secret + 'p1']: 7, [at + 'lock/m0/t0/p1']: true}));
  assert.equal(await get('cc', secret + 'p1'), 'denied', '공개 전'); assert.equal(await get('cc', secret.slice(0, -1)), 'denied'); assert.equal(await get('ee', secret + 'p1'), 'denied');
  assert.equal(await send('dd', {[secret + 'p1']: 3}), false, '낸 답 바꾸기'); assert.ok(await send('cc', {[secret + 'p0']: 2, [at + 'lock/m0/t0/p0']: true})); assert.equal(await get('cc', secret + 'p1'), 7, '공개 뒤');
  assert.equal(await get('ee', secret + 'p1'), 'denied', '공개 뒤에도 제3자는 못 읽음');
  // 기권: 상대 승리만 쓸 수 있고 전적은 같은 순간에 한 번만.
  b.d.start; const e = await loadDuel(); e.linkStart(b.id, 'cc', 'dd', 0, 3, [0, 4, 8], 1);
  e.setQuit(true); e.put(7, 0, 0, 0, 1, 0); e.put(1, 0, 4, 0, 1, 0); e.put(1, 0, 5, 0, 1, 0); e.refresh(5000);
  const give = JSON.parse(e.poll(5000));
  assert.equal(await send('ee', give), false, '제3자가 끝내기');
  assert.equal(await send('cc', {...give, 'duelScores/dd/cc/w': 5}), false, '전적을 한꺼번에 올리기');
  assert.ok(await send('cc', give)); assert.equal(await send('cc', give), false, '두 번 끝내기');
  assert.deepEqual([(await get('dd', 'duelScores/dd/cc')).w, (await get('cc', 'duelScores/cc/dd')).l], [1, 1]);
  assert.equal(await get('ee', 'duelScores/dd'), 'denied'); assert.equal(await send('dd', {'duelScores/dd/cc/w': ONE, 'duelScores/dd/cc/id': b.id}), false);
  const left = await get('owner', 'duels/' + b.id); assert.deepEqual(Object.keys(left).sort(), ['accept', 'final', 'meta'], '끝난 뒤 입력은 남지 않음'); assert.equal(await get('owner', 'duelSecrets/' + b.id), null);
  // 위조: 상대가 수락하지 않은 대결은 이길 수 없고, 진 쪽도 전적 없이 결과만 쓸 수는 없습니다.
  const claim = (id, w = 1, why = 3) => ({[`duels/${id}/final`]: {w, why, at: NOW, a: 1, b: 0}, 'duelScores/cc/dd/w': ONE, 'duelScores/cc/dd/id': id, 'duelScores/dd/cc/l': ONE, 'duelScores/dd/cc/id': id});
  const kept = JSON.stringify([await get('owner', 'duelScores/cc'), await get('owner', 'duelScores/dd')]);
  for (const forged of [{by: 1}, {at: 1}, {by: 1, at: 1}, {k: 5}, {tick: 900}]) {
    const f = await loadDuel(), id = newId(); f.linkStart(id, 'cc', 'dd', 0, 1, [0], 1);
    const birth = JSON.parse(f.inviteBody(room, 'cc')); for (const [field, value] of Object.entries(forged)) birth[`duels/${id}/seg/s0/${field}`] = value;
    assert.equal(await send('cc', birth), false, '신청하며 구간을 꾸미기: ' + Object.keys(forged));
  }
  const alone = await begin('cc', 'dd', [0], 1, {noAccept: true});
  await send('owner', {[`duels/${alone.id}/seg/s0/by`]: 1, [`duels/${alone.id}/seg/s0/at`]: Date.now() - 33000, [`duels/${alone.id}/seg/s0/r0`]: Date.now() - 33000});
  assert.equal(await send('cc', claim(alone.id)), false, '수락 없는 기권승');
  const lost = await begin('cc', 'dd', [0]); for (const who of ['cc', 'dd']) assert.ok(await send(who, {[`duels/${lost.id}/seg/s0/r${who === 'cc' ? 0 : 1}`]: NOW}));
  const given = claim(lost.id, 1, 2), only = Object.fromEntries([Object.entries(given)[0]]);
  assert.equal(await send('dd', only), false, '전적 없이 결과만'); assert.equal(await send('dd', {...only, 'duelScores/dd/cc/l': ONE, 'duelScores/dd/cc/id': lost.id}), false, '한쪽 전적만');
  assert.equal(JSON.stringify([await get('owner', 'duelScores/cc'), await get('owner', 'duelScores/dd')]), kept, '위조로 전적이 바뀌지 않음');
  assert.ok(await send('dd', given), '두 전적과 함께면 끝냄');
  // 거절과 오래된 신청.
  const no = await begin('cc', 'dd', [0], 1, {noAccept: true}); const n = await loadDuel(); n.linkStart(no.id, 'cc', 'dd', 1, 1, [0], 1);
  assert.equal(await send('ee', n.cancelBody(room)), false); assert.ok(await send('dd', n.cancelBody(room))); assert.equal(await send('dd', {[`duels/${no.id}/accept`]: {dev: 'dd', v: d.RULES, at: NOW}}), false, '거절한 뒤 수락');
  const old = await begin('cc', 'dd', [0], 1, {noAccept: true}); await send('owner', {[`duels/${old.id}/meta/at`]: Date.now() - 61000});
  assert.equal(await send('dd', {[`duels/${old.id}/accept`]: {dev: 'dd', v: d.RULES, at: NOW}}), false, '1분 지난 신청');
  // 수락한 뒤 한 사람이 방을 나가면 시작할 수 없고, 기록 없이 취소할 수는 있습니다. 시작한 대결은 방을 나가도 끝까지 갑니다.
  const apart = await begin('cc', 'dd', [0]); const member = in_ => send('owner', {[`rooms/${room}/approved/dd`]: in_ ? true : null});
  await member(false); assert.equal(await send('cc', {[`duels/${apart.id}/seg/s0/r0`]: NOW}), false, '상대가 방을 나간 뒤 준비'); assert.equal(await send('dd', {[`duels/${apart.id}/seg/s0/r1`]: NOW}), false, '방을 나간 사람의 준비');
  await member(true); assert.ok(await send('dd', {[`duels/${apart.id}/seg/s0/r1`]: NOW})); assert.ok(await send('cc', {[`duels/${apart.id}/seg/s0/r0`]: NOW}));
  await member(false); const w = await loadDuel(); w.linkStart(apart.id, 'cc', 'dd', 0, 1, [0], 1); w.setQuit(true); w.put(7, 0, 0, 0, 1, 0); w.put(1, 0, 4, 0, 1, 0); w.put(1, 0, 5, 0, 1, 0); w.refresh(5000);
  assert.ok(await send('cc', JSON.parse(w.poll(5000))), '시작한 뒤에는 방과 상관없이 끝냄'); await member(true);
  // 접수 제한은 신청(meta·duelInvites)과 수락에만 걸립니다: 판 사이·재경기·복귀·결과는 상관없습니다.
  assert.equal(JSON.stringify(JSON.parse(fs.readFileSync('../firebase-rules.json', 'utf8')).rules).split("child('duelBudget')").length - 1, 3);
  // 하루 21번째 대결도 열립니다(횟수 제한 없음).
  for (let i = 0; i < 21; i++) { const k = await begin('cc', 'dd', [0]); assert.ok(k.accepted, (i + 1) + '번째'); const q = await loadDuel(); q.linkStart(k.id, 'cc', 'dd', 0, 1, [0], 1); assert.ok(await send('cc', q.cancelBody(room))); }
}

async function dodge() {
  const b = await begin('aa', 'bb', [0]); assert.ok(b.accepted);
  // 같은 방의 세 번째 기기: 방 스트림만 듣습니다.
  const third = {bytes: 0}, stop = new AbortController();
  fetch(url('rooms/' + room, 'll'), {headers: {Accept: 'text/event-stream'}, signal: stop.signal}).then(async r => { let first = true; for await (const c of r.body) { if (first) first = false; else if (/duels|"in\//.test(Buffer.from(c).toString())) third.bytes += c.length; } }).catch(() => {});
  const net = () => ({delay: () => 15 + Math.floor(Math.random() * 90)});
  const c = await pair(b, 'aa', 'bb', net);
  // 입력이 상대 화면에 닿기까지.
  const seen = new Map(), met = new Set(), lags = [];
  c[0].each = (k, now) => { for (let i = 0; i < k.p.d.pendCount; i++) if (!seen.has(k.p.d.loadedSeg + '/' + k.p.d.pendSeq[i])) seen.set(k.p.d.loadedSeg + '/' + k.p.d.pendSeq[i], now); };
  c[1].each = (k, now) => { const d = k.p.d; for (let i = d.logCount - 1; i >= 0 && i > d.logCount - 6; i--) { const key = d.logSeg[i] + '/' + d.logSeq[i]; if (d.logSide[i] === 0 && seen.has(key) && !met.has(key)) { lags.push(now - seen.get(key)); met.add(key); } } };
  await finished(c, 85000); stop.abort(); // 다섯 번 못 맞히면 카운트다운까지 63초를 다 씁니다
  const [x, y] = c.map(k => k.p.d); lags.sort((p, q) => p - q);
  assert.equal(x.fn[x.FW], y.fn[y.FW]); assert.equal(x.fn[x.FWHY], x.loaded > 0 ? 2 : 1); assert.ok(x.fn[x.FW] > 0);
  assert.deepEqual(await refusals(c), []); assert.equal(third.bytes, 0, '제3자에게 경기 입력이 가지 않음');
  const score = await get('aa', 'duelScores/aa/bb'); assert.equal((score.w ?? 0) + (score.l ?? 0), 1);
  console.log(`쪽지 피구 실측(에뮬레이터, 보내기·받기 각각 15~105ms 지연): 판 ${x.message ? x.nowSeg + 1 : 0}구간, 받은 바이트 ${c.map(k => k.bytes)}, 보낸 본문 ${c.map(k => k.sent)}, 쓰기 ${c.map(k => k.writes)}회, 추가 연결 1개씩, 입력이 상대에 닿기까지 중앙 ${lags[lags.length >> 1]}ms 최대 ${lags.at(-1)}ms`);
  c.forEach(k => k.close());
}

async function chores() {
  const b = await begin('gg', 'hh', [11]); const c = await pair(b, 'gg', 'hh', () => ({delay: () => 10 + Math.floor(Math.random() * 60)}));
  // 두 답을 다 받은 뒤의 화면을 틱마다 적어, 양쪽에 있는 틱끼리 견줍니다(늦게 온 답은 그때 다시 셈합니다).
  const seen = [new Map(), new Map()], end = []; let early = 0;
  // 내 답을 내기 전에 상대 답을 알게 되는 일이 없어야 합니다(서버가 막는 것은 '권한과 신청'에서 확인).
  for (const [i, k] of c.entries()) k.each = () => { const d = k.p.d, turn = Math.max(0, [...Array(20).keys()].filter(i => d.sealTick(i) >= 0 && d.sealTick(i) <= d.tick).length - 1) * 2, known = d.answers[turn] && d.answers[turn + 1]; if (d.loaded === 0 && known && k.knew === turn) seen[i].set(d.tick, d.digest()); if (d.loaded === 0 && d.settledCount > 0) end[i] = d.digest(); k.knew = known ? turn : -1; for (let t = 0; t < 14; t++) if (d.answers[t * 2 + 1 - k.p.side] !== 0 && d.answers[t * 2 + k.p.side] === 0) early++; };
  await finished(c, 95000); const same = [...seen[0]].filter(([t]) => seen[1].has(t)).map(([t, v]) => v === seen[1].get(t) || t + '틱');
  assert.ok(end[0] !== undefined && end[0] === end[1], '판이 끝났을 때 두 화면이 다름: ' + end); assert.deepEqual(same.filter(s => s !== true), [], '두 화면이 다름'); assert.equal(early, 0); assert.deepEqual(await refusals(c), []); assert.equal(c[0].p.d.fn[8], c[1].p.d.fn[8]);
  c.forEach(k => k.close());
}

async function leaving() {
  // 기다리는 30초는 서버의 멈춘 시각을 앞당겨 줄입니다(규칙은 서버 시계와 그 값만 봅니다).
  const run = async (a, z, late) => {
    const b = await begin(a, z, [14]), c = await pair(b, a, z);
    await until(() => c[0].p.phase(c[0].now()) === 3 && c[0].p.d.tick > 90, 15000, () => 'start');
    c[1].cut(); await until(() => c[0].p.phase(c[0].now()) === 6, 9000, () => 'hold ' + JSON.stringify(c[0].refused));
    const n = await get('owner', `duels/${b.id}/now`), seg = `duels/${b.id}/seg/s${n}`, tick = c[0].p.d.tick;
    assert.equal(await send(z, {[seg + '/at']: 1}), false);
    const at = (await get('owner', seg)).at; await send('owner', {[seg + '/at']: at - (late ? 29500 : 27500 - (Date.now() - at))});
    if (late) { await until(() => c[0].p.d.done(), 6000, () => 'gone ' + JSON.stringify(c[0].refused)); assert.deepEqual([c[0].p.d.fn[8], c[0].p.d.fn[9]], [1, 3]); assert.equal(await send(z, {[seg + '/r1']: NOW}), false, '30초 뒤 복귀'); }
    else { c[1].back(); await until(() => c.every(k => k.p.phase(k.now()) === 3), 9000, () => 'resume ' + state(c)); assert.ok(Math.abs(c[1].p.d.tick - tick) < 40); }
    c[1].back(); await finished(c, 85000);
    assert.equal(c[1].p.d.fn[8], c[0].p.d.fn[8]); const w = await get(a, `duelScores/${a}/${z}`); assert.equal((w?.w ?? 0) + (w?.l ?? 0), c[0].p.d.fn[8] ? 1 : 0); c.forEach(k => k.close());
    return c[0].p.d.fn[9] === 2 && c[0].p.d.loaded > 0 ? 1 : c[0].p.d.fn[9];
  };
  assert.deepEqual(await Promise.all([run('ii', 'jj', false), run('ee', 'ff', true)]), [1, 3]);
}

async function bothGone() {
  const b = await begin('kk', 'll', [0]), c = await pair(b, 'kk', 'll');
  await until(() => c[0].p.d.tick > 60, 15000, () => 'start'); c.forEach(k => k.cut()); await wait(600);
  const past = Date.now() - 31000; await send('owner', {[`duels/${b.id}/beat/p0/at`]: past, [`duels/${b.id}/beat/p1/at`]: past});
  c[0].back(); await finished([c[0]], 9000); assert.deepEqual([c[0].p.d.fn[8], c[0].p.d.fn[9]], [0, 6]); assert.equal(await get('kk', 'duelScores/kk'), null);
  c.forEach(k => k.close());
}
