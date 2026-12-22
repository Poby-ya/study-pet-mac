
// ---- 두 기기 잇기 ---------------------------------------------------------------------------------------------
// 서버의 duels/<대결>을 그대로 옮겨 담은 뒤, 그 내용만으로 지금 장면과 보낼 것을 정합니다. 그래서 앱을 다시 켜도 이어집니다.
//   now                      지금 구간 번호 n
//   seg/s<n>                 구간: k 몇 번째 경기, tick 이어 갈 틱, by 기다린 사람(1/2), at 멈춘 때, r0·r1 준비한 때
//   in/s<n>/p<사람>/i<번호>   입력: 틱 + 4096 × 값
//   beat/p<사람>              살아 있음: at, seg, tick 여기까지는 입력을 다 보냈음, n 그 구간에서 보낸 입력 수
//   lock/m<k>/t<차례>/p<사람>  비공개 답을 냈다는 표시. 답은 duelSecrets에 있고 내 답을 낸 뒤에만 읽힙니다
//   out/m<k>/p<사람>          경기 결과 × 확인값. 둘이 같아야 인정합니다
//   final                    w 이긴 사람(0 보류), why 까닭, a·b 이긴 판 수
// 두 사람이 준비하면 3초 뒤 시작합니다. 상대가 3초 넘게 조용하면 새 구간을 만들어 마지막으로 확인한 틱에서 멈추고 30초를 기다립니다.
// 시각은 모두 대결을 만든 때부터 잰 밀리초(서버 시계)입니다.
const KINDS: string[] = ['now', 'seg', 'in', 'beat', 'out', 'lock', 'final', 'accept'];
const FIELDS: string[] = ['k', 'tick', 'by', 'at', 'r0', 'r1', 'seg', 'n', 'w', 'why', 'a', 'b', 'v', 'dev'];
const FK: int = 0;
const FTICK: int = 1;
const FBY: int = 2;
const FAT: int = 3;
const FREADY: int = 4;
const FSEG: int = 6;
const FCOUNT: int = 7;
const FW: int = 8;
const FWHY: int = 9;
const FWINSA: int = 10;
const PLAYED: int = 1;
const QUIT: int = 2;
const GONE: int = 3;
const CANCEL: int = 4;
const CLASH: int = 5;
const BOTHGONE: int = 6;
const STAMP: string = '{".sv":"timestamp"}';
const PLUSONE: string = '{".sv":{"increment":1}}';
const COUNTDOWN: int = 3000;
const SILENT: int = 3000;
const WAIT: int = 30000;
const LAG: int = 3;
const SEGS: int = 300;
const MATCHES: int = 64;
const LOGS: int = 9000;
const RESULT: int = 3500; // 판 결과를 보여 주는 시간. 그다음은 다음 종목의 조작법입니다
const READYBY: int = 25000; // 결과 뒤 이만큼 지나면 저절로 준비합니다(조작법 세 단계를 한 번 다 볼 수 있는 시간)

let duelId: string = '';
let hostId: string = '';
let guestId: string = '';
let best: int = 1;
let order: int[] = [];
let seriesSeed: int = 1;
let accepted: boolean = false;
let nowSeg: int = 0;
let sg: int[] = [];
let bt: int[] = [];
let ot: int[] = [];
let lk: int[] = [];
let fn: int[] = [];
let logCount: int = 0;
let logSeg: int[] = [];
let logSide: int[] = [];
let logSeq: int[] = [];
let logTick: int[] = [];
let logValue: int[] = [];
let logSeen: int = 0;
let loaded: int = -1;
let loadedSeg: int = -1;
let answers: int[] = [];
let sealSent: int[] = [];
let mySeq: int = 0;
let mark: int = 0;
let pendSeq: int[] = [];
let pendTick: int[] = [];
let pendValue: int[] = [];
let pendState: int[] = []; // 0 보낼 것, 1 보내는 중, 2 서버가 받음, 3 버림
let pendCount: int = 0;
let settledCount: int = 0;
let clash: boolean = false;
let wantReady: boolean = false;
let wantQuit: boolean = false;
let settledAt: int = 0;
let beatAt: int = 0;
let overBeat: boolean = false;
let heardAt: int = 0;
let asked: int = 0;
let askedWhat: int = 0;
let message: int = 0;
let messageKind: int[] = [];
let messageFrom: int[] = [];
let messageTo: int[] = [];
let flying: int = 0;
let body: string = '';

function linkStart(id: string, host: string, guest: string, side: int, rounds: int, games: int[], seed: int): void {
  duelId = id;
  hostId = host;
  guestId = guest;
  best = rounds;
  order = games;
  seriesSeed = seed;
  me = side;
  loaded = -1;
  loadedSeg = -1;
  wantReady = false;
  wantQuit = false;
  message = 0;
  messageKind = zeros(64);
  messageFrom = zeros(64);
  messageTo = zeros(64);
  flying = 0;
  heardAt = 0;
  beatAt = 0;
  asked = 0;
  askedWhat = 0;
  answers = zeros(64);
  sealSent = zeros(64);
  pendCount = 0;
  linkClear();
}
/** 서버가 전체 내용을 다시 보내기 직전에 부릅니다. */
function linkClear(): void {
  accepted = false;
  nowSeg = 0;
  sg = zeros(SEGS * 8);
  bt = zeros(16);
  ot = zeros(MATCHES * 2);
  lk = zeros(MATCHES * 64);
  fn = zeros(16);
  logCount = 0;
  logSeen = 0;
  if (logSeg.length === 0) {
    logSeg = zeros(LOGS);
    logSide = zeros(LOGS);
    logSeq = zeros(LOGS);
    logTick = zeros(LOGS);
    logValue = zeros(LOGS);
  }
  settledCount = 0;
  clash = false;
  loadedSeg = -1;
}
/** 서버의 값 하나. 경로의 이름은 KINDS·FIELDS의 번호로, s3·p0 같은 이름은 뒤의 수로 바꿔 넣습니다. */
function put(kind: int, a: int, b: int, c: int, value: int, at: int): void {
  if (kind === 0) { nowSeg = min(SEGS - 2, value); }
  if (kind === 1 && a < SEGS && b < 8) { sg[a * 8 + b] = value; }
  if (kind === 2 && b < 2) { logInput(a, b, c, value, at); }
  if (kind === 3 && a < 2 && b < 8) { bt[a * 8 + b] = value; }
  if (kind === 4 && a < MATCHES && b < 2) { ot[a * 2 + b] = value + 1; }
  if (kind === 5 && a < MATCHES && b < 32 && c < 2) { lk[a * 64 + b * 2 + c] = 1; }
  if (kind === 6 && a < 16) { fn[a] = value; }
  if (kind === 7) { accepted = true; }
}
function doubled(list: int[]): int[] {
  const more = zeros(list.length * 2);
  for (let i = 0; i < list.length; i++) { more[i] = list[i]; }
  return more;
}
function logInput(segment: int, side: int, seq: int, value: int, at: int): void {
  for (let i = 0; i < logCount; i++) {
    if (logSeq[i] === seq && logSide[i] === side && logSeg[i] === segment) { return; }
  }
  // 2분 경기를 여러 판 하면 처음 잡은 칸을 넘을 수 있습니다. 하나라도 버리면 두 화면이 갈라지므로 늘립니다.
  if (logCount >= logSeg.length) {
    logSeg = doubled(logSeg);
    logSide = doubled(logSide);
    logSeq = doubled(logSeq);
    logTick = doubled(logTick);
    logValue = doubled(logValue);
  }
  logSeg[logCount] = segment;
  logSide[logCount] = side;
  logSeq[logCount] = seq;
  logTick[logCount] = at;
  logValue[logCount] = value;
  logCount += 1;
}
/** 상대의 비공개 답을 읽어 왔을 때. */
function reveal(match: int, turn: int, side: int, value: int): void {
  if (match !== loaded || turn >= 32) { return; }
  answers[turn * 2 + side] = value + 1;
  unseal(side, turn, value);
}
/** 지금 읽어 와야 할 비공개 답: 차례 × 2 + 사람 + 1, 없으면 0. */
function wanted(): int {
  if (loaded < 0) { return 0; }
  for (let t = 0; t < 16; t++) {
    const at = loaded * 64 + t * 2;
    if (lk[at + me] === 1 && answers[t * 2 + me] === 0) { return t * 2 + me + 1; }
    if (lk[at + me] === 1 && lk[at + 1 - me] === 1 && answers[t * 2 + 1 - me] === 0) { return t * 2 + 2 - me; }
  }
  return 0;
}

// ---- 지금 장면 ------------------------------------------------------------------------------------------------
function done(): boolean { return fn[FWHY] !== 0; }
function readyOf(side: int): int { return sg[nowSeg * 8 + FREADY + side]; }
/** 이 구간이 시작하는 때. 아직 둘 다 준비하지 않았으면 0입니다. */
function startsAt(): int { return readyOf(0) > 0 && readyOf(1) > 0 ? max(readyOf(0), readyOf(1)) + COUNTDOWN : 0; }
/** 첫 카운트다운이 시작됐는지. 여기서부터 공부 시계를 멈추고, 나가면 기권입니다. */
function begun(): boolean { return nowSeg > 0 || startsAt() > 0; }
function between(): boolean { return settledCount > loaded; }
/** 서버에서 받은 것을 정리합니다. 값이 바뀔 때마다 부릅니다. */
function refresh(now: int): void {
  const match = sg[nowSeg * 8 + FK];
  const results = zeros(MATCHES);
  let n = 0;
  clash = false;
  while (n < MATCHES && !clash && ot[n * 2] !== 0 && ot[n * 2 + 1] !== 0) {
    if (ot[n * 2] === ot[n * 2 + 1]) { results[n] = (ot[n * 2] - 1) % 4; n += 1; } else { clash = true; }
  }
  if (loaded !== match) {
    series(order, best, seriesSeed, results, min(n, match));
    start(playing, matchSeed(seriesSeed, match), me);
    loaded = match;
    loadedSeg = -1;
    answers = zeros(64);
    sealSent = zeros(64);
    overBeat = false;
  }
  // 준비는 판마다 새로 받습니다. 남겨 두면 결과도 조작법도 못 본 채 다음 판이 시작됩니다.
  if (n > settledCount) { settledAt = now; wantReady = false; }
  settledCount = n;
  series(order, best, seriesSeed, results, n);
  if (loadedSeg !== nowSeg) { enterSegment(); } else if (logSeen < logCount) { takeLog(); }
}
/** 새 구간. 서버가 받은 입력만으로 멈춘 틱까지 다시 계산합니다. */
function enterSegment(): void {
  loadedSeg = nowSeg;
  pendCount = 0;
  pendSeq = zeros(INPUTS);
  pendTick = zeros(INPUTS);
  pendValue = zeros(INPUTS);
  pendState = zeros(INPUTS);
  mySeq = 0;
  mark = sg[nowSeg * 8 + FTICK] - 1;
  for (let i = 0; i < logCount; i++) {
    if (logSeg[i] === nowSeg && logSide[i] === me) { mySeq = max(mySeq, logSeq[i] + 1); mark = max(mark, logTick[i]); }
  }
  overBeat = false;
  rebuild();
  let turns = 0;
  while (turns < 16 && lk[loaded * 64 + turns * 2 + me] === 1) { turns += 1; }
  if (nowSeg > 0 || logCount > 0) { uiResume(sg[nowSeg * 8 + FTICK] - 1, max(turns, sealedTurns)); }
}
/** 이 입력이 살아 있는지: 같은 경기의 구간이고, 다음 구간이 잘라 낸 틱보다 앞이어야 합니다. */
function alive(segment: int, at: int): boolean {
  if (sg[segment * 8 + FK] !== loaded || at < sg[segment * 8 + FTICK]) { return false; }
  return segment >= nowSeg || at < sg[segment * 8 + 8 + FTICK];
}
function rebuild(): void {
  forget();
  for (let i = 0; i < logCount; i++) {
    if (logSeg[i] <= nowSeg && alive(logSeg[i], logTick[i])) { feed(logSide[i], logTick[i], logValue[i]); }
  }
  logSeen = logCount;
  for (let i = 0; i < pendCount; i++) {
    if (pendState[i] < 2) { feed(me, pendTick[i], pendValue[i]); }
  }
  for (let t = 0; t < 32; t++) {
    if (answers[t * 2] !== 0) { unseal(0, t, answers[t * 2] - 1); }
    if (answers[t * 2 + 1] !== 0) { unseal(1, t, answers[t * 2 + 1] - 1); }
  }
  rewind(sg[nowSeg * 8 + FTICK]);
}
function takeLog(): void {
  while (logSeen < logCount) {
    const i = logSeen;
    logSeen += 1;
    if (logSeg[i] === nowSeg) {
      let mine = false;
      if (logSide[i] === me) {
        for (let k = 0; k < pendCount; k++) {
          if (pendSeq[k] === logSeq[i]) { pendState[k] = 2; mine = true; }
        }
      }
      if (!mine && alive(nowSeg, logTick[i])) { feed(logSide[i], logTick[i], logValue[i]); }
    }
  }
}
/** 지금 틱에서 다음 틱까지 얼마나 왔는지(%). 그림만 매끄럽게 잇습니다. 답을 기다리며 멈춘 동안은 100입니다. */
function between100(ms: int): int { return tick < duration && s[OVER] === 0 && !waiting() ? max(0, ms) * 3 % 100 : 100; }
function tickAt(now: int): int {
  const from = startsAt();
  const at = sg[nowSeg * 8 + FTICK];
  return from === 0 || now <= from ? at : at + div(min(130000, now - from) * 3, 100);
}
/** 내 신호가 3초 넘게 서버에 닿지 않았는지. */
function offline(now: int): boolean { return begun() && !done() && heardAt > 0 && now - heardAt > SILENT; }
/** 상대를 기다리는 중인지. */
function holding(): boolean { return sg[nowSeg * 8 + FBY] === me + 1 && readyOf(1 - me) === 0; }
/** 0 수락 대기, 1 준비, 2 카운트다운, 3 경기, 4 결과 확인 중, 5 판 결과, 6 상대 복귀 대기, 7 내 연결 끊김, 8 끝. */
function phase(now: int): int {
  if (done()) { return 8; }
  if (!accepted) { return 0; }
  if (offline(now)) { return 7; }
  if (holding()) { return 6; }
  if (between()) { return 5; }
  const from = startsAt();
  if (from === 0) { return 1; }
  if (now < from) { return 2; }
  return s[OVER] !== 0 ? 4 : 3;
}
/** 준비하는 동안 조작법을 보여 줄 종목. 보여 줄 때가 아니면 -1입니다. */
function teaching(now: int): int {
  const what = phase(now);
  if (loaded < 0 || (what !== 1 && what !== 5) || resulting(now)) { return -1; }
  return playing;
}
/** 방금 끝난 판의 결과를 보여 줄 때인지. 상대가 먼저 준비해 다음 판으로 넘어갔어도 보여 줍니다. */
function resulting(now: int): boolean { return settledCount > 0 && now - settledAt < RESULT && (phase(now) === 1 || phase(now) === 5); }
/** 화면을 그릴 때마다 부릅니다. 내 조작을 받아 넣고 지금 틱까지 계산합니다. */
function advance(now: int): void {
  if (loaded < 0) { return; }
  const what = phase(now);
  if (what === 3 || what === 4) {
    const at = tickAt(now);
    uiTick(at);
    for (let i = 0; i < outCount; i++) {
      if (outTurn[i] > 0) {
        const t = outTurn[i] - 1;
        if (answers[t * 2 + me] === 0 && lk[loaded * 64 + t * 2 + me] === 0) { answers[t * 2 + me] = outValue[i] + 1; unseal(me, t, outValue[i]); }
      } else if (pendCount < INPUTS && s[OVER] === 0) {
        const when = max(at + LAG, mark + 1);
        if (when < duration) {
          pendSeq[pendCount] = mySeq;
          pendTick[pendCount] = when;
          pendValue[pendCount] = outValue[i];
          pendState[pendCount] = 0;
          pendCount += 1;
          mySeq += 1;
          mark = when;
          feed(me, when, outValue[i]);
        }
      }
    }
    outCount = 0;
    run(min(at, duration));
  } else {
    outCount = 0;
  }
}

// ---- 보낼 것 --------------------------------------------------------------------------------------------------
function add(path: string, value: string): void {
  if (body !== '') { body += ','; }
  body += '"';
  body += path;
  body += '":';
  body += value;
}
function here(tail: string): string { return 'duels/' + duelId + '/' + tail; }
function quoted(what: string): string { return '"' + what + '"'; }
function segment(n: int, field: string): string { return here('seg/s' + str(n) + '/') + field; }
function mine(field: string): string { return field + str(me); }
function post(kind: int, from: int, to: int): string {
  message += 1;
  messageKind[message % 64] = kind;
  messageFrom[message % 64] = from;
  messageTo[message % 64] = to;
  flying += 1;
  const text = '{' + body + '}';
  body = '';
  return text;
}
/** 같은 요청을 1.5초 안에 되풀이하지 않습니다. 그 뒤에도 필요하면 다시 보냅니다. */
function ask(what: int, now: int): boolean {
  if (askedWhat === what && now - asked < 1500) { return false; }
  askedWhat = what;
  asked = now;
  return true;
}
/** 보낸 것의 답: 1 받음, 0 연결 실패, -1 서버가 거절. at은 보낸 때입니다. */
function ack(id: int, answer: int, at: int): void {
  flying = max(0, flying - 1);
  const slot = id % 64;
  if (answer === 1) { heardAt = max(heardAt, at); }
  if (messageKind[slot] === 1) {
    let dropped = false;
    for (let i = 0; i < pendCount; i++) {
      if (pendSeq[i] >= messageFrom[slot] && pendSeq[i] < messageTo[slot] && pendState[i] === 1) {
        if (answer === 1) { pendState[i] = 2; if (loadedSeg === nowSeg) { logInput(nowSeg, me, pendSeq[i], pendValue[i], pendTick[i]); logSeen = min(logSeen, logCount); } }
        if (answer === 0) { pendState[i] = 0; }
        if (answer < 0) { pendState[i] = 3; dropped = true; }
      }
    }
    // 서버가 받지 않은 입력은 상대에게도 없으므로 내 계산에서도 뺍니다.
    if (dropped) { rebuild(); emit(u[UMASK], 0); }
  }
  if (messageKind[slot] === 2 && answer !== 1) { sealSent[messageFrom[slot]] = 0; }
}
function finalBody(w: int, why: int): void {
  let text = '{"w":' + str(w) + ',"why":';
  text += str(why) + ',"at":' + STAMP;
  text += ',"a":' + str(winsA);
  text += ',"b":' + str(winsB) + '}';
  add(here('final'), text);
  if (w > 0) {
    const won = w === 1 ? hostId : guestId;
    const lost = w === 1 ? guestId : hostId;
    const a = 'duelScores/' + won + '/' + lost;
    const b = 'duelScores/' + lost + '/' + won;
    add(a + '/w', PLUSONE);
    add(a + '/id', quoted(duelId));
    add(b + '/l', PLUSONE);
    add(b + '/id', quoted(duelId));
  }
  for (let i = 0; i < 6; i++) { add(here(KINDS[i]), 'null'); }
  add('duelSecrets/' + duelId, 'null');
}
/** 지금 서버에 보낼 것 하나(여러 경로를 한 번에 바꾸는 JSON). 없으면 빈 글입니다. 보낸 뒤 ack(message, …)를 부릅니다. */
function poll(now: int): string {
  if (done() || loaded < 0 || flying > 3) { return ''; }
  body = '';
  const peer = 1 - me;
  const at = nowSeg * 8;
  if (wantQuit) {
    if (!ask(1, now)) { return ''; }
    if (begun()) { finalBody(peer + 1, QUIT); } else { finalBody(0, CANCEL); }
    return post(3, 0, 0);
  }
  if (!accepted) { return ''; }
  const from = startsAt();
  const over = s[OVER] !== 0;
  const quietPeer = now - bt[peer * 8 + FAT];
  if (clash) {
    if (ask(2, now)) { finalBody(0, CLASH); return post(3, 0, 0); }
    return '';
  }
  const lost = sg[at + FBY];
  const late = lost > 0 && from === 0 && now - sg[at + FAT] > WAIT + 10000;
  if (begun() && (late || (quietPeer > WAIT && now - bt[me * 8 + FAT] > WAIT && (lost === 0 || from > 0)))) {
    // 둘 다 끊겨 누가 먼저 떠났는지 가릴 수 없으면 전적 없이 끝냅니다.
    if (ask(3, now)) { finalBody(0, BOTHGONE); return post(3, 0, 0); }
    return '';
  }
  if (lost === peer + 1 && readyOf(me) === 0) {
    if (now - sg[at + FAT] < WAIT && ask(4, now)) {
      add(segment(nowSeg, mine('r')), STAMP);
      addBeat(now);
      return post(3, 0, 0);
    }
    return '';
  }
  if (holding() && now - sg[at + FAT] > WAIT + 150) {
    if (ask(5, now)) { finalBody(me + 1, GONE); return post(3, 0, 0); }
    return '';
  }
  if (between()) {
    if (playing < 0) {
      // 진 쪽이 결과를 확정합니다. 이긴 쪽은 상대가 사라졌을 때만 기다렸다가 확정합니다.
      const winner = winsA > winsB ? 0 : 1;
      if (winner === peer) {
        if (ask(6, now)) { finalBody(winner + 1, PLAYED); return post(3, 0, 0); }
        return '';
      }
    } else if (wantReady || now - settledAt > READYBY) {
      if (ask(7, now)) {
        add(here('now'), str(nowSeg + 1));
        add(segment(nowSeg + 1, 'k'), str(loaded + 1));
        add(segment(nowSeg + 1, 'tick'), '0');
        add(segment(nowSeg + 1, mine('r')), STAMP);
        addBeat(now);
        return post(3, 0, 0);
      }
      return '';
    }
  } else if (from === 0 && lost === 0 && readyOf(me) === 0 && (wantReady || (loaded > 0 && now - settledAt > READYBY))) {
    if (ask(7, now)) {
      add(segment(nowSeg, mine('r')), STAMP);
      addBeat(now);
      return post(3, 0, 0);
    }
  }
  if (over && !between() && ot[loaded * 2 + me] === 0 && agreed()) {
    if (ask(9, now)) {
      add(here('out/m' + str(loaded) + '/') + mine('p'), str(digest() * 4 + result()));
      addBeat(now);
      return post(3, 0, 0);
    }
  }
  // 상대가 조용하면 상대가 마지막으로 확인해 준 틱에서 멈춥니다. 내 신호는 살아 있어야 합니다.
  const patience = from > 0 && now > from && !over ? SILENT + 400 : 8000;
  if (begun() && !holding() && (!between() || playing < 0) && quietPeer > patience && heardAt > 0 && now - heardAt < 2500 && now - max(readyOf(0), readyOf(1)) > patience) {
    if (ask(10, now)) {
      const n = nowSeg + 1;
      add(here('now'), str(n));
      add(segment(n, 'k'), str(loaded));
      add(segment(n, 'tick'), str(bt[peer * 8 + FSEG] === nowSeg ? max(sg[at + FTICK], bt[peer * 8 + FTICK] + 1) : sg[at + FTICK]));
      add(segment(n, 'by'), str(me + 1));
      add(segment(n, 'at'), STAMP);
      add(segment(n, mine('r')), STAMP);
      return post(3, 0, 0);
    }
  }
  for (let t = 0; t < 16; t++) {
    if (answers[t * 2 + me] !== 0 && sealSent[t] === 0 && lk[loaded * 64 + t * 2 + me] === 0) {
      sealSent[t] = 1;
      const place = 'm' + str(loaded) + '/t' + str(t) + '/';
      add('duelSecrets/' + duelId + '/' + place + mine('p'), str(answers[t * 2 + me] - 1));
      add(here('lock/') + place + mine('p'), 'true');
      return post(2, t, 0);
    }
  }
  let first = -1;
  let last = -1;
  for (let i = 0; i < pendCount; i++) {
    if (pendState[i] === 0) {
      if (first < 0) { first = pendSeq[i]; }
      last = pendSeq[i];
      pendState[i] = 1;
      add(here('in/s' + str(nowSeg) + '/') + mine('p') + '/i' + str(pendSeq[i]), join(pendTick[i], pendValue[i]));
    }
  }
  const pace = from > 0 && !over && !between() ? 1000 : 2000;
  const tell = over && !overBeat;
  if (first >= 0 || tell || now - beatAt >= pace) {
    if (over) { overBeat = true; }
    addBeat(now);
    return post(1, first, last + 1);
  }
  return '';
}
//#region native
function join(at: int, value: int): string { return String(at + 4096 * value); }
//#endregion
function addBeat(now: int): void {
  beatAt = now;
  let sent = 0;
  for (let i = 0; i < logCount; i++) {
    if (logSeg[i] === nowSeg && logSide[i] === me) { sent += 1; }
  }
  for (let i = 0; i < pendCount; i++) {
    if (pendState[i] < 2) { sent += 1; }
  }
  // 앞으로 낼 입력은 모두 이 틱보다 뒤입니다.
  if (phase(now) === 3 || phase(now) === 4) { mark = max(mark, tickAt(now) + LAG - 1); }
  let text = '{"at":' + STAMP;
  text += ',"seg":' + str(nowSeg);
  text += ',"tick":' + str(clamp(mark, 0, duration));
  text += ',"n":' + str(sent) + '}';
  add(here('beat/') + mine('p'), text);
}
/** 끝난 틱까지 두 사람의 입력이 모두 모였는지. */
function agreed(): boolean {
  const peer = 1 - me;
  if (stale || bt[peer * 8 + FSEG] !== nowSeg || bt[peer * 8 + FTICK] < tick - 1) { return false; }
  let got = 0;
  for (let i = 0; i < logCount; i++) {
    if (logSeg[i] === nowSeg && logSide[i] === peer) { got += 1; }
  }
  if (got < bt[peer * 8 + FCOUNT]) { return false; }
  for (let i = 0; i < pendCount; i++) {
    if (pendState[i] < 2 && pendTick[i] < tick) { return false; }
  }
  return true;
}

// ---- 신청과 수락 ----------------------------------------------------------------------------------------------
/** 신청: 대결을 만들고 상대의 방 스트림에 알립니다. */
function inviteBody(room: string, device: string): string {
  body = '';
  let list = '';
  for (let i = 0; i < best; i++) { list += (i > 0 ? ',' : '') + str(order[i]); }
  add(here('meta/room'), quoted(room));
  add(here('meta/host'), quoted(hostId));
  add(here('meta/guest'), quoted(guestId));
  add(here('meta/hostDev'), quoted(device));
  add(here('meta/v'), str(RULES));
  add(here('meta/seed'), str(seriesSeed));
  add(here('meta/best'), str(best));
  add(here('meta/order'), quoted(list));
  add(here('meta/at'), STAMP);
  add(here('now'), '0');
  add(segment(0, 'k'), '0');
  add(segment(0, 'tick'), '0');
  let invite = '{"from":' + quoted(hostId);
  invite += ',"id":' + quoted(duelId);
  invite += ',"at":' + STAMP + '}';
  add('rooms/' + room + '/duelInvites/' + guestId, invite);
  return '{' + body + '}';
}
function acceptBody(room: string, device: string): string {
  body = '';
  let text = '{"dev":' + quoted(device);
  text += ',"v":' + str(RULES);
  text += ',"at":' + STAMP + '}';
  add(here('accept'), text);
  add('rooms/' + room + '/duelInvites/' + guestId, 'null');
  return '{' + body + '}';
}
/** 시작 전에 신청을 거두거나 거절합니다. 기록은 남지 않습니다. */
function cancelBody(room: string): string {
  body = '';
  finalBody(0, CANCEL);
  add('rooms/' + room + '/duelInvites/' + guestId, 'null');
  return '{' + body + '}';
}

// ---- 연습 -----------------------------------------------------------------------------------------------------
let solo: boolean = false;
let soloMask: int = 0;
let soloTurn: int = 0;
function soloStart(which: int, seed: int): void {
  start(which, seed, 0);
  solo = true;
  botSeed = max(1, seed % 2147483646);
  soloMask = 0;
  soloTurn = 0;
}
/** 연습 한 화면. now는 시작한 때부터의 밀리초이고 앞의 3초는 카운트다운입니다. */
function soloTick(now: int): void {
  if (now < COUNTDOWN) { return; }
  const goal = min(duration, div((now - COUNTDOWN) * 3, 100));
  while (tick < goal && s[OVER] === 0) {
    const at = tick;
    uiTick(at);
    for (let i = 0; i < outCount; i++) {
      if (outTurn[i] > 0) { unseal(0, outTurn[i] - 1, outValue[i]); } else { feed(0, at, outValue[i]); }
    }
    outCount = 0;
    // 연습 상대는 셋 중 한 번만 조작해 느긋합니다.
    botMask = soloMask;
    const v = at % 3 === 0 ? botInput(1, at) : -1;
    soloMask = botMask;
    if (v >= 0) { feed(1, at, v); }
    if (sealTick(soloTurn) === at) { unseal(1, soloTurn, botSeal(soloTurn)); soloTurn += 1; }
    run(at + 1);
  }
}

// ---- 경기 위에 겹치는 안내 ------------------------------------------------------------------------------------
function panel(y: int, h: int): void {
  for (let j = y; j < y + h; j++) {
    for (let i = 0; i < W; i++) {
      if ((i + j) % 2 === 0) { px[j * W + i] = INK; }
    }
  }
  rect(30, y + 6, W - 60, h - 12, INK);
  rect(31, y + 7, W - 62, h - 14, CARD);
}
function say(title: string, detail: string): void {
  // 안내판에 가려지는 글자는 빼고, 이름·점수·시간은 남깁니다.
  let kept = 0;
  for (let i = 0; i < textCount; i++) {
    if (textY[i] >= 50 && textY[i] < 128) { continue; }
    textWhat[kept] = textWhat[i];
    textX[kept] = textX[i];
    textY[kept] = textY[i];
    textColor[kept] = textColor[i];
    textAlign[kept] = textAlign[i];
    textBig[kept] = textBig[i];
    kept += 1;
  }
  textCount = kept;
  panel(62, 66);
  text(title, 160, 76, INK, 1, 2);
  text(detail, 160, 102, INK, 1, 0);
}
function winText(): string { return '나 ' + str(me === 0 ? winsA : winsB) + ' : ' + str(me === 0 ? winsB : winsA) + ' 상대'; }
/** 대결 화면 전체. 카운트다운, 끊김, 판 결과까지 그립니다. */
function scene(now: int): void {
  const what = phase(now);
  if (loaded < 0) { clear(PAPER); return; }
  part = what === 3 && tick === tickAt(now) ? between100(now - startsAt()) : 100;
  draw(what === 3 || what === 4 ? min(duration, tickAt(now)) : tick);
  if (what === 2) { say(str(clamp(div(startsAt() - now + 999, 1000), 1, 3)), TITLES[game] + ' · ' + GOALS[game]); }
  if (what === 6) { say('연결이 끊겼어요', '상대의 복귀까지 ' + str(clamp(div(sg[nowSeg * 8 + FAT] + WAIT - now + 999, 1000), 0, 30)) + '초'); }
  if (what === 7) { say('연결이 끊겼어요', '내 연결의 복귀까지 ' + str(clamp(div(heardAt + SILENT + WAIT - now + 999, 1000), 0, 30)) + '초'); }
  if (what === 5 || resulting(now)) {
    const r = (ot[(settledCount - 1) * 2] - 1) % 4;
    const next = playing >= 0 ? ' · 다음은 ' + TITLES[playing] : '';
    if (r === 3) { say('비겼어요!', '동점' + next); } else { say(r === me + 1 ? '이번 판 승리!' : '이번 판은 졌어요', winText() + next); }
  }
}
function soloScene(now: int): void {
  part = now >= COUNTDOWN && tick === div((now - COUNTDOWN) * 3, 100) ? between100(now - COUNTDOWN) : 100;
  draw(tick);
  if (now < COUNTDOWN) { say(str(clamp(div(COUNTDOWN - now + 999, 1000), 1, 3)), GOALS[game]); }
  if (s[OVER] !== 0) { say(s[OVER] === 3 ? '비겼어요' : s[OVER] === 1 ? '이겼어요!' : '연습 상대가 이겼어요', '연습은 전적에 남지 않아요'); }
}
