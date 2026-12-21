// 대결 한쪽: 서버의 값을 규칙 코드(tools/duel)에 넣고, 보낼 것을 꺼냅니다. Sources/DuelLink.cs와 mac/Sources/DuelLink.swift가 같은 일을 합니다.
// 여기서는 검사에만 씁니다. 통신은 부르는 쪽이 맡습니다.
import {loadDuel} from './build-duel.mjs';

export class Peer {
  /** @param meta duels/<id>/meta의 내용 (at은 서버 시각) */
  static async create(id, meta, side) {
    const p = new Peer(); p.d = await loadDuel(); p.id = id; p.side = side; p.base = meta.at - 1; p.offset = 0; p.bytes = 0; p.fetching = 0;
    p.d.linkStart(id, meta.host, meta.guest, side, meta.best, meta.order.split(',').map(Number), meta.seed);
    return p;
  }
  /** 서버 이벤트 하나. put이고 경로가 /이면 전체 내용입니다. */
  receive(event, path, data, now) {
    if (event === 'put' && path === '/') this.d.linkClear();
    this.leaves(path.split('/').filter(Boolean), data);
    this.d.refresh(now - this.base);
  }
  leaves(at, value) {
    if (value === null || value === undefined) return;
    if (typeof value === 'object') { for (const [k, v] of Object.entries(value)) this.leaves([...at, ...k.split('/')], v); return; }
    const kind = this.d.KINDS.indexOf(at[0]); if (kind < 0) return;
    const n = at.slice(1).map(p => { const f = this.d.FIELDS.indexOf(p); return f >= 0 ? f : +p.slice(1) || 0; });
    let v = typeof value === 'number' ? value : 1, tick = 0;
    if (kind === 2) { tick = v % 1024; v = Math.floor(v / 1024); } else if (v > 1e12) v -= this.base;
    this.d.put(kind, n[0] ?? 0, n[1] ?? 0, n[2] ?? 0, v, tick);
  }
  /** 한 화면. 보낼 JSON이 있으면 [번호, 글]을 돌려줍니다. */
  frame(now) { const t = now - this.base; this.d.advance(t); const text = this.d.poll(t); return text ? [this.d.message, text] : null; }
  ack(id, answer, sentAt) { this.d.ack(id, answer, sentAt - this.base); }
  phase(now) { return this.d.phase(now - this.base); }
}

/** 무작위로 조작하는 사람. 고르는 종목은 무작위로 고릅니다. */
export function fidget(p, now, seed) {
  const d = p.d;
  if (d.phase(now - p.base) !== 3) return;
  p.rand ??= seed * 7919 + p.side * 31 + 5;
  const r = n => (p.rand = p.rand * 48271 % 2147483647) % n;
  if (d.sealTick(0) >= 0) { d.u[d.UPICK] = 1 + r(3); d.u[d.UAIM] = 60 + r(40) + (60 + r(50)) * 128; if (r(9) === 0) d.u[d.UPLACE + r(8)] = 1 + r(10); if (r(9) === 0) d.u[d.UMOP] = r(2); return; }
  if (r(6)) return;
  d.botSeedSet(1 + r(1e9));
  const v = d.botInput(p.side, d.tick);
  if (v >= 0) d.emit(v, 0);
}
