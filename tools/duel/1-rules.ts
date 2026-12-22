// 1대1 대결 16종의 규칙·조작·그림. Windows(Sources/DuelGame.cs)와 Mac(mac/Sources/DuelGame.swift)은 이 폴더에서 만듭니다:
//   node tools/build-duel.mjs            다시 만들기 (만든 두 파일은 손으로 고치지 마세요)
//   node --test tools/duel.test.mjs      규칙 검사
// 두 기기가 같은 입력으로 같은 결과를 내야 하므로 정수만 씁니다. 시간은 1초 30틱, 위치는 대부분 1/100칸입니다.
// 문법은 build-duel.mjs가 옮길 수 있는 것만 씁니다: const/let/while/for/중괄호 있는 if, 삼항, div(), str(), zeros().

//#region native
type int = number;
const { abs, min, max } = Math;
function div(a: int, b: int): int { return Math.trunc(a / b); }
function str(n: int): string { return String(n); }
function zeros(n: int): int[] { return new Array(n).fill(0); }
const PALETTE: Record<string, int> = { k: 0x4a3426, w: 0xfffdf5, p: 0xf6ebd3, y: 0xffd34d, o: 0xe8913a, r: 0xd9534f, b: 0x4a7fb5, g: 0x5a9a5f, l: 0xcfd3d6,
  d: 0x7d8489, n: 0xa8744a, m: 0xc99668, c: 0xf4a6b0, t: 0x2f5d50, e: 0xa9d3ee, s: 0xeadfcb, v: 0x9a7cc0, q: 0x3a6f5f };
function art(...rows: string[]): int[] { return [rows[0].length, rows.length, ...rows.flatMap(r => [...r].map(c => c === '.' ? -1 : PALETTE[c]))]; }
//#endregion

const TPS: int = 30;
const W: int = 320;
const H: int = 180;
const GAMES: int = 16;
/** 규칙이 바뀌면 올립니다. 규칙 버전이 다른 두 기기는 대결을 시작하지 않습니다. */
const RULES: int = 2;

// ---- 종목표 ---------------------------------------------------------------------------------------------------
const TITLES: string[] = ['쪽지 피구', '종이공 배구', '전자석 줄다리기', '왕관 뺏기', '장애물 경주', '분필 꼬리잡기', '사라지는 책갈피', '문구 낚시', '땅따먹기', '매점 눈치싸움', '만화책 단속', '청소 당번', '기억력 대결', '종이비행기 착륙', '포스터 수선', '펫 출석 체크'];
const SECONDS: int[] = [25, 25, 20, 30, 30, 25, 30, 30, 30, 18, 30, 30, 20, 24, 15, 24];
const GROUPS: string[] = ['맞대결', '순발력', '심리전', '집중력'];
const GOALS: string[] = ['먼저 3번 맞히면 승리', '먼저 3점을 내면 승리', '필통을 내 선까지 끌어오면 승리', '왕관을 더 오래 쓰면 승리', '먼저 완주하면 승리', '먼저 3점을 내면 승리', '실수가 적으면 승리', '문구 점수가 높으면 승리', '칸을 더 많이 차지하면 승리', '간식을 더 모으면 승리', '더 많이 읽으면 승리', '통로 두 곳을 먼저 치우면 승리', '제자리를 더 많이 찾으면 승리', '표적에 더 가까우면 승리', '더 꼼꼼히 고치면 승리', '센 수의 오차가 적으면 승리'];
const CONTROLS: string[] = ['← → 이동 · 스페이스 던지기 (닿기 직전엔 받아치기)', '← → 이동 · 스페이스 짧게 넘기기, 길게 강타 (↓와 함께 떼면 짧은 공)', '스페이스를 눌러 당기고, 뜨거워지면 떼서 식히기', '방향키 이동 · 스페이스 돌진해서 왕관 뺏기', '↑ 필통 뛰어넘기 · ↓ 자 아래로 미끄러지기', '← → 방향 전환 · 스페이스 지우개 (한 번)', '← → 이동 · ↓ 아래로 내려가기 (금 간 발판은 접혀요)', '스페이스로 자석 내리기 · 클립 1점, 금색 집게 3점', '방향키로 선을 그어 내 땅으로 돌아오기', '1 · 2 · 3 바구니 고르기 (겹치면 둘 다 빈손)', '읽을 땐 스페이스 유지 · 단속할 땐 클릭 (우클릭은 속임수)', '1 · 2 · 3 통로 고르기 · 스페이스 대걸레 (한 번)', '문구를 누르고, 원래 있던 칸을 누르기', '끌어서 방향과 힘 정하기 (바람을 보세요)', '찢어진 선을 따라 테이프 끌어 붙이기 (글자는 피하기)', '우리 반이 들어오면 ↑ · 나가면 ↓'];

function seconds(which: int): int { return SECONDS[which]; }
function category(which: int): int { return div(which, 4); }

// ---- 한 경기의 상태 -------------------------------------------------------------------------------------------
// s는 두 기기가 같아야 하는 상태, u는 이 기기에서만 쓰는 조작 중 상태입니다.
let s: int[] = [];
let u: int[] = [];
let game: int = 0;
let tick: int = 0;
let me: int = 0;
let startSeed: int = 0;
let duration: int = 0;

const OVER: int = 2; // 0 진행 중, 1 첫째 승, 2 둘째 승, 3 비김
const RNG: int = 3;
const KEY: int = 4;
const OLD: int = 6;
const LEFT: int = 1;
const RIGHT: int = 2;
const UP: int = 4;
const DOWN: int = 8;
const SPACE: int = 16;
/** 두 사람이 마주 보는 종목은 둘째 사람 화면을 좌우로 뒤집어 누구나 왼쪽에서 겨룹니다. 피구는 위아래로 봅니다. */
const MIRROR: int[] = [0, 1, 1, 1, 0, 1, 0, 1, 1, 0, 0, 1, 0, 0, 0, 0];

function rnd(n: int): int {
  let x = s[RNG];
  x = 48271 * (x % 44488) - 3399 * div(x, 44488);
  if (x <= 0) { x += 2147483647; }
  s[RNG] = x;
  return div(x, 16) % n;
}
function on(yes: boolean): int { return yes ? 1 : 0; }
function held(p: int, key: int): boolean { return (s[KEY + p] & key) !== 0; }
function pressed(p: int, key: int): boolean { return (s[KEY + p] & key) !== 0 && (s[OLD + p] & key) === 0; }
function released(p: int, key: int): boolean { return (s[KEY + p] & key) === 0 && (s[OLD + p] & key) !== 0; }
function clamp(v: int, low: int, high: int): int { return max(low, min(high, v)); }
/** 점수가 높은 쪽 승리. low가 참이면 낮은 쪽(오차·실수) 승리. */
function finish(a: int, b: int, low: boolean): void {
  if (s[OVER] !== 0) { return; }
  s[OVER] = a === b ? 3 : (a > b) !== low ? 1 : 2;
}
function isqrt(n: int): int {
  let r = 0;
  let bit = 1 << 14;
  while (bit > 0) {
    const next = r + bit;
    if (next <= 46340 && next * next <= n) { r = next; }
    bit = bit >> 1;
  }
  return r;
}

// ---- 입력 기록 ------------------------------------------------------------------------------------------------
// 입력은 틱 번호와 함께 남기고, 늦게 온 입력이 있으면 처음부터 다시 계산합니다(한 경기 900틱이라 충분히 빠릅니다).
const INPUTS: int = 1500;
let inTick: int[] = [];
let inValue: int[] = [];
let inCount: int[] = [];
let sealValue: int[] = [];
let feedFrom: int[] = [];
let stale: boolean = false;

function start(which: int, seed: int, side: int): void {
  game = which;
  startSeed = max(1, seed % 2147483646);
  me = side;
  duration = SECONDS[which] * TPS;
  inTick = zeros(INPUTS * 2);
  inValue = zeros(INPUTS * 2);
  inCount = zeros(2);
  sealValue = zeros(64);
  stale = false;
  reset();
  uiStart();
}
function reset(): void {
  tick = 0;
  feedFrom = zeros(2);
  s = zeros(STATE[game]);
  s[RNG] = startSeed;
  for (let i = 0; i < 5; i++) { rnd(2); }
  if (game === 0) { dodgeStart(); }
  if (game === 1) { volleyStart(); }
  if (game === 3) { crownStart(); }
  if (game === 4) { raceStart(); }
  if (game === 5) { chalkStart(); }
  if (game === 6) { pageStart(); }
  if (game === 7) { fishStart(); }
  if (game === 8) { landStart(); }
  if (game === 9) { snackStart(); }
  if (game === 11) { s[MOP] = 1; s[MOP + 1] = 1; }
  if (game === 12) { memoryStart(); }
  if (game === 13) { planeStart(); }
  if (game === 14) { posterStart(); }
  if (game === 15) { rollStart(); }
}
/** 한쪽의 입력을 더합니다. 이미 지나간 틱이면 다음 run에서 처음부터 다시 계산합니다. */
function feed(side: int, at: int, value: int): void {
  let n = inCount[side];
  if (n >= INPUTS) { return; }
  while (n > 0 && inTick[side * INPUTS + n - 1] > at) {
    inTick[side * INPUTS + n] = inTick[side * INPUTS + n - 1];
    inValue[side * INPUTS + n] = inValue[side * INPUTS + n - 1];
    n -= 1;
  }
  inTick[side * INPUTS + n] = at;
  inValue[side * INPUTS + n] = value;
  inCount[side] += 1;
  if (at < tick) { stale = true; }
}
/** 받은 입력을 모두 지웁니다. 서버의 기록으로 다시 채울 때 씁니다. */
function forget(): void {
  inCount = zeros(2);
  sealValue = zeros(64);
  stale = true;
}
/** 비공개 선택 하나. 값은 0부터이고 두 사람 것이 다 모여야 그 틱을 지나갑니다. */
function unseal(side: int, turn: int, value: int): void { sealValue[turn * 2 + side] = value + 1; }
function hasSeal(side: int, turn: int): boolean { return sealValue[turn * 2 + side] !== 0; }
/** 비공개 선택을 마감하는 틱. 그런 차례가 없으면 -1입니다. */
function sealTick(turn: int): int {
  if (game === 9 && turn < 6) { return turn * 90 + 66; }
  if (game === 11 && turn < 15) { return turn * 60 + 42; }
  if (game === 12 && turn < 1) { return 585; }
  if (game === 13 && turn < 3) { return turn * 240 + 150; }
  if (game === 15 && turn < 3) { return turn * 240 + 216; }
  return -1;
}
function sealTurn(): int {
  if (game === 9) { return div(tick, 90); }
  if (game === 11) { return div(tick, 60); }
  if (game === 13 || game === 15) { return div(tick, 240); }
  return 0;
}
/** 지금 틱이 공개를 기다리는 자리인지. */
function waiting(): boolean {
  const turn = sealTurn();
  return s[OVER] === 0 && sealTick(turn) === tick && (!hasSeal(0, turn) || !hasSeal(1, turn));
}
/** 목표 틱까지 계산합니다. 상대의 비공개 선택이 아직 없으면 그 앞에서 기다립니다. */
function run(target: int): void {
  let goal = target;
  if (stale) {
    stale = false;
    goal = max(target, tick);
    reset();
  }
  while (tick < goal && s[OVER] === 0 && !waiting()) { step(); }
}
/** 끊긴 자리로 되돌립니다. 그 틱까지 다시 계산하고 멈춥니다. */
function rewind(target: int): void {
  reset();
  stale = false;
  while (tick < target && s[OVER] === 0 && !waiting()) { step(); }
}
function step(): void {
  for (let p = 0; p < 2; p++) {
    while (feedFrom[p] < inCount[p] && inTick[p * INPUTS + feedFrom[p]] <= tick) {
      const value = inValue[p * INPUTS + feedFrom[p]];
      feedFrom[p] += 1;
      if (game === 14) { posterTape(p, value); } else if (value < 100) { s[KEY + p] = value; } else if (game === 10) { comicLook(p, value - 100); }
    }
  }
  if (game === 0) { dodgeStep(); }
  if (game === 1) { volleyStep(); }
  if (game === 2) { magnetStep(); }
  if (game === 3) { crownStep(); }
  if (game === 4) { raceStep(); }
  if (game === 5) { chalkStep(); }
  if (game === 6) { pageStep(); }
  if (game === 7) { fishStep(); }
  if (game === 8) { landStep(); }
  if (game === 9) { snackStep(); }
  if (game === 10) { comicStep(); }
  if (game === 11) { cleanStep(); }
  if (game === 12) { memoryStep(); }
  if (game === 13) { planeStep(); }
  if (game === 14) { posterStep(); }
  if (game === 15) { rollStep(); }
  s[OLD] = s[KEY];
  s[OLD + 1] = s[KEY + 1];
  tick += 1;
  if (tick >= duration) { timeUp(); }
}
function timeUp(): void {
  if (game === 2) { finish(-s[ROPE], s[ROPE], false); } else if (game === 4) { finish(s[DIST], s[DIST + 1], false); } else { finish(s[0], s[1], game === 6 || game === 15); }
}
/** 0 진행 중, 1 첫째 승, 2 둘째 승, 3 비김. */
function result(): int { return s[OVER]; }
/** 두 기기의 상태가 같은지 견주는 값. */
function digest(): int {
  let h = 7;
  for (let i = 0; i < s.length; i++) { h = (h * 31 + s[i] % 1000003 + 1000003) % 1000003; }
  return (h * 31 + tick) % 1000003;
}

const STATE: int[] = [64, 32, 16, 32, 72, 2080, 560, 96, 1632, 32, 32, 32, 24, 48, 480, 128];

// ---- 0 쪽지 피구 ----------------------------------------------------------------------------------------------
const DLANE: int = 8;
const DCOOL: int = 10;
const DSAFE: int = 12;
const DARM: int = 14;
const DHIT: int = 16;
const NOTE: int = 20; // 8장 × [던진 사람 1/2, 칸, 남은 틱, 전체 틱]
const FLIGHT: int = 27;

function dodgeStart(): void { s[DLANE] = 1; s[DLANE + 1] = 1; }
function dodgeStep(): void {
  for (let p = 0; p < 2; p++) {
    s[DCOOL + p] = max(0, s[DCOOL + p] - 1);
    s[DSAFE + p] = max(0, s[DSAFE + p] - 1);
    s[DARM + p] = max(0, s[DARM + p] - 1);
    s[DHIT + p] = max(0, s[DHIT + p] - 1);
    s[DLANE + p] = clamp(s[DLANE + p] + on(pressed(p, RIGHT)) - on(pressed(p, LEFT)), 0, 2);
  }
  for (let p = 0; p < 2; p++) {
    if (pressed(p, SPACE)) {
      let back = -1;
      let empty = -1;
      for (let i = 0; i < 8; i++) {
        const n = NOTE + i * 4;
        if (s[n] === 2 - p && s[n + 1] === s[DLANE + p] && s[n + 2] <= 7) { back = n; }
        if (s[n] === 0) { empty = n; }
      }
      if (back >= 0) {
        // 닿기 직전에 누르면 더 빠르게 되돌아갑니다.
        s[back] = p + 1;
        s[back + 2] = 17;
        s[back + 3] = 17;
        s[DARM + p] = 8;
      } else if (s[DCOOL + p] === 0 && empty >= 0) {
        s[empty] = p + 1;
        s[empty + 1] = s[DLANE + p];
        s[empty + 2] = FLIGHT;
        s[empty + 3] = FLIGHT;
        s[DCOOL + p] = 20;
        s[DARM + p] = 8;
      }
    }
  }
  for (let i = 0; i < 8; i++) {
    const n = NOTE + i * 4;
    if (s[n] !== 0) {
      s[n + 2] -= 1;
      if (s[n + 2] <= 0) {
        const from = s[n] - 1;
        const to = 1 - from;
        if (s[DLANE + to] === s[n + 1] && s[DSAFE + to] === 0) {
          s[from] += 1;
          s[DSAFE + to] = 20;
          s[DHIT + to] = 18;
        }
        s[n] = 0;
      }
    }
  }
  if (s[0] >= 3 || s[1] >= 3) { finish(s[0], s[1], false); }
}

// ---- 1 종이공 배구 --------------------------------------------------------------------------------------------
const VX: int = 8;
const VHOLD: int = 10;
const VSWING: int = 12;
const VHARD: int = 14;
const BX: int = 16;
const BY: int = 17;
const BDX: int = 18;
const BDY: int = 19;
const VWAIT: int = 20;
const VSIDE: int = 21; // 공이 떨어지는 쪽
const VRALLY: int = 22;
const VLAST: int = 23; // 방금 점수를 낸 사람 1/2
const FLOOR: int = 15800;
const FALL: int = 28;

function volleyStart(): void {
  s[VX] = 8000;
  s[VX + 1] = 24000;
  volleyServe(rnd(2));
}
function volleyServe(side: int): void {
  s[VSIDE] = side;
  s[VWAIT] = 26;
  s[BX] = side === 0 ? 8000 : 24000;
  s[BY] = 5000;
  s[BDX] = 0;
  s[BDY] = 0;
  s[VRALLY] = 0;
}
function volleyStep(): void {
  for (let p = 0; p < 2; p++) {
    const low = p === 0 ? 1700 : 18000;
    s[VX + p] = clamp(s[VX + p] + (on(held(p, RIGHT)) - on(held(p, LEFT))) * 300, low, low + 12300);
    if (held(p, SPACE)) { s[VHOLD + p] = min(30, s[VHOLD + p] + 1); }
    s[VSWING + p] = max(0, s[VSWING + p] - 1);
    if (released(p, SPACE)) {
      s[VSWING + p] = 6;
      s[VHARD + p] = s[VHOLD + p] >= 8 && !held(p, DOWN) ? 1 : 0; // ↓: 강타인 척하다 떼는 순간 짧은 공으로
      s[VHOLD + p] = 0;
    }
  }
  if (s[VWAIT] > 0) { s[VWAIT] -= 1; return; }
  // 타격을 착지보다 먼저 봅니다. 같은 틱이면 친 것으로 칩니다.
  const side = s[VSIDE];
  if (s[VSWING + side] > 0 && abs(s[BX] - s[VX + side]) <= 2600 && s[BY] >= 9000) {
    const hard = s[VHARD + side];
    const time = max(22, (hard === 1 ? 31 : 42) - s[VRALLY]);
    const reach = hard === 1 ? 13000 : 3600;
    const goal = side === 0 ? 16000 + reach : 16000 - reach;
    s[BDX] = div(goal - s[BX], time);
    s[BDY] = div(FLOOR - s[BY] - div(FALL * time * (time + 1), 2), time);
    s[VSIDE] = 1 - side;
    s[VSWING + side] = 0;
    s[VRALLY] = min(12, s[VRALLY] + 1);
  }
  s[BDY] += FALL;
  s[BX] += s[BDX];
  s[BY] += s[BDY];
  if (s[BY] >= FLOOR) {
    const lost = s[VSIDE];
    s[1 - lost] += 1;
    s[VLAST] = 2 - lost;
    if (s[1 - lost] >= 3) { finish(s[0], s[1], false); return; }
    volleyServe(lost);
  }
}

// ---- 2 전자석 줄다리기 ----------------------------------------------------------------------------------------
const ROPE: int = 8; // 음수면 첫째 쪽으로 끌려옴
const PULL: int = 9;
const HEAT: int = 10;
const COLD: int = 12;
const LINE: int = 7000;

function magnetStep(): void {
  let force = 0;
  for (let p = 0; p < 2; p++) {
    let f = 0;
    if (s[COLD + p] > 0) {
      s[COLD + p] -= 1;
      s[HEAT + p] = div(s[COLD + p] * 200, 60);
    } else if (held(p, SPACE)) {
      // 뜨거울수록 세지만 끝까지 가면 2초 동안 꺼집니다.
      f = s[HEAT + p] > 120 ? 80 : 50;
      s[HEAT + p] += 3;
      if (s[HEAT + p] >= 200) { s[COLD + p] = 60; f = 0; }
    } else {
      s[HEAT + p] = max(0, s[HEAT + p] - 4);
    }
    force += p === 0 ? -f : f;
  }
  s[PULL] = div(s[PULL] * 9 + force, 10);
  s[ROPE] += s[PULL];
  if (abs(s[ROPE]) >= LINE) { finish(-s[ROPE], s[ROPE], false); }
}

// ---- 3 왕관 뺏기 ----------------------------------------------------------------------------------------------
const CX: int = 8;
const CY: int = 10;
const FACEX: int = 12;
const FACEY: int = 14;
const DASH: int = 16;
const REST: int = 18;
const CROWNED: int = 20; // 0 바닥, 1/2 쓴 사람
const GUARD: int = 21;
const KX: int = 22;
const KY: int = 23;
const DESKS: int[] = [88, 88, 32, 16, 200, 88, 32, 16, 144, 46, 32, 16, 144, 134, 32, 16];

function crownStart(): void {
  s[CX] = 4000;
  s[CX + 1] = 28000;
  s[CY] = 9800;
  s[CY + 1] = 9800;
  s[FACEX] = 1;
  s[FACEX + 1] = -1;
  s[KX] = 16000;
  s[KY] = 9800;
}
function crownFree(x: int, y: int): boolean {
  if (x < 1700 || x > 30300 || y < 3800 || y > 16900) { return false; }
  for (let i = 0; i < 4; i++) {
    const d = i * 4;
    if (x > (DESKS[d] - 7) * 100 && x < (DESKS[d] + DESKS[d + 2] + 7) * 100 && y > (DESKS[d + 1] - 6) * 100 && y < (DESKS[d + 1] + DESKS[d + 3] + 6) * 100) { return false; }
  }
  return true;
}
function near(dx: int, dy: int, reach: int): boolean { return abs(dx) <= reach && abs(dy) <= reach && dx * dx + dy * dy <= reach * reach; }
function crownStep(): void {
  s[GUARD] = max(0, s[GUARD] - 1);
  for (let p = 0; p < 2; p++) {
    const wears = s[CROWNED] === p + 1;
    if (s[REST + p] > 0) {
      s[REST + p] -= 1;
    } else {
      let dx = on(held(p, RIGHT)) - on(held(p, LEFT));
      let dy = on(held(p, DOWN)) - on(held(p, UP));
      let speed = wears ? 165 : 205;
      if (s[DASH + p] > 0) {
        dx = s[FACEX + p];
        dy = s[FACEY + p];
        speed = wears ? 400 : 520;
        s[DASH + p] -= 1;
        if (s[DASH + p] === 0) { s[REST + p] = 11; }
      } else {
        if (dx !== 0 || dy !== 0) { s[FACEX + p] = dx; s[FACEY + p] = dy; }
        if (pressed(p, SPACE)) { s[DASH + p] = 8; }
      }
      if (dx !== 0 && dy !== 0) { speed = div(speed * 7, 10); }
      if (dx !== 0 && crownFree(s[CX + p] + dx * speed, s[CY + p])) { s[CX + p] += dx * speed; }
      if (dy !== 0 && crownFree(s[CX + p], s[CY + p] + dy * speed)) { s[CY + p] += dy * speed; }
    }
  }
  if (s[CROWNED] === 0) {
    const a = near(s[CX] - s[KX], s[CY] - s[KY], 1400);
    const b = near(s[CX + 1] - s[KX], s[CY + 1] - s[KY], 1400);
    if (a && b) {
      // 둘이 동시에 집으면 왕관이 튕겨 나갑니다.
      s[KX] = 16000;
      s[KY] = s[KY] < 9800 ? 16200 : 4000;
    } else if (a || b) {
      s[CROWNED] = a ? 1 : 2;
      s[GUARD] = 30;
    }
  } else if (s[GUARD] === 0) {
    const thief = 2 - s[CROWNED];
    if (s[DASH + thief] > 0 && near(s[CX] - s[CX + 1], s[CY] - s[CY + 1], 1600)) {
      s[CROWNED] = thief + 1;
      s[GUARD] = 30;
      s[DASH + thief] = 0;
    }
  }
  if (s[CROWNED] !== 0) { s[s[CROWNED] - 1] += 1; }
}

// ---- 4 장애물 경주 --------------------------------------------------------------------------------------------
const DIST: int = 8;
const PACE: int = 10;
const AIR: int = 12;
const SLIDE: int = 14;
const TRIP: int = 16;
const NEXT: int = 18;
const BLOCK: int = 24; // 위치(칸)
const BLOCKKIND: int = 48; // 0 필통(뛰기), 1 자(미끄러지기)
const COURSE: int = 2700;
const BLOCKS: int = 18;

function raceStart(): void {
  let x = 180;
  for (let i = 0; i < BLOCKS; i++) {
    s[BLOCK + i] = x;
    s[BLOCKKIND + i] = rnd(2);
    x += 108 + rnd(64);
  }
  s[PACE] = 330;
  s[PACE + 1] = 330;
}
function raceStep(): void {
  for (let p = 0; p < 2; p++) {
    s[AIR + p] = max(0, s[AIR + p] - 1);
    s[SLIDE + p] = max(0, s[SLIDE + p] - 1);
    if (s[TRIP + p] > 0) {
      s[TRIP + p] -= 1;
    } else {
      if (pressed(p, UP) && s[AIR + p] === 0) { s[AIR + p] = 20; s[SLIDE + p] = 0; }
      if (pressed(p, DOWN)) { s[SLIDE + p] = 18; s[AIR + p] = 0; }
      s[DIST + p] += s[PACE + p];
      const n = s[NEXT + p];
      if (n < BLOCKS && s[DIST + p] >= s[BLOCK + n] * 100) {
        s[NEXT + p] += 1;
        const clear = s[BLOCKKIND + n] === 0 ? s[AIR + p] >= 3 && s[AIR + p] <= 18 : s[SLIDE + p] > 0;
        if (clear) {
          // 바로 앞에서 아슬아슬하게 피하면 더 빨라집니다.
          const close = s[BLOCKKIND + n] === 0 ? s[AIR + p] >= 14 : s[SLIDE + p] >= 13;
          s[PACE + p] = min(450, s[PACE + p] + (close ? 14 : 6));
        } else {
          s[PACE + p] = 330;
          s[TRIP + p] = 22;
          s[AIR + p] = 0;
          s[SLIDE + p] = 0;
        }
      }
    }
    s[p] = min(100, div(s[DIST + p], COURSE));
  }
  const a = s[DIST] >= COURSE * 100;
  const b = s[DIST + 1] >= COURSE * 100;
  if (a || b) { finish(on(a), on(b), false); }
}

// ---- 5 분필 꼬리잡기 ------------------------------------------------------------------------------------------
const HX: int = 8;
const HY: int = 10;
const DIR: int = 12; // 0 위, 1 오른쪽, 2 아래, 3 왼쪽
const RUB: int = 14;
const TURNS: int = 16;
const PAUSE: int = 18;
const BEAT: int = 19;
const CRASH: int = 20; // 부딪힌 사람 비트
const AGE: int = 21; // 이번 차례가 시작하고 지난 틱
const BOARD: int = 24;
const CW: int = 64;
const CH: int = 32;
const DX4: int[] = [0, 1, 0, -1];
const DY4: int[] = [-1, 0, 1, 0];

function chalkStart(): void {
  s[RUB] = 1;
  s[RUB + 1] = 1;
  chalkRound();
}
function chalkRound(): void {
  for (let i = 0; i < CW * CH; i++) { s[BOARD + i] = 0; }
  const y = 10 + rnd(12);
  s[HX] = 8;
  s[HX + 1] = CW - 9;
  s[HY] = y;
  s[HY + 1] = y;
  s[DIR] = 1;
  s[DIR + 1] = 3;
  s[TURNS] = 0;
  s[TURNS + 1] = 0;
  s[BOARD + y * CW + s[HX]] = 1;
  s[BOARD + y * CW + s[HX + 1]] = 2;
  s[PAUSE] = 24;
  s[BEAT] = 0;
  s[AGE] = 0;
}
function chalkStep(): void {
  for (let p = 0; p < 2; p++) {
    for (let k = 0; k < 2; k++) {
      if (pressed(p, k === 0 ? LEFT : RIGHT) && !pressed(p, k === 0 ? RIGHT : LEFT)) {
        if (s[TURNS + p] === 0) { s[TURNS + p] = k + 1; } else if (s[TURNS + p] < 3) { s[TURNS + p] += (k + 1) * 3; }
      }
    }
  }
  if (s[PAUSE] > 0) {
    s[PAUSE] -= 1;
    if (s[PAUSE] === 0 && s[CRASH] !== 0) { s[CRASH] = 0; chalkRound(); }
    return;
  }
  for (let p = 0; p < 2; p++) {
    if (pressed(p, SPACE) && s[RUB + p] > 0) {
      s[RUB + p] = 0;
      const d = s[DIR + p];
      for (let i = 1; i < 6; i++) {
        for (let k = -1; k < 2; k++) {
          const x = s[HX + p] + DX4[d] * i + DY4[d] * k;
          const y = s[HY + p] + DY4[d] * i + DX4[d] * k;
          if (x >= 0 && x < CW && y >= 0 && y < CH) { s[BOARD + y * CW + x] = 0; }
        }
      }
    }
  }
  s[BEAT] += 1;
  s[AGE] += 1;
  // 4초마다 빨라집니다. 피하기만 하면 25초 안에 승부가 나지 않습니다.
  if (s[BEAT] < max(1, 3 - div(s[AGE], 120))) { return; }
  s[BEAT] = 0;
  for (let p = 0; p < 2; p++) {
    const turn = s[TURNS + p] % 3;
    s[TURNS + p] = div(s[TURNS + p], 3);
    if (turn === 1) { s[DIR + p] = (s[DIR + p] + 3) % 4; }
    if (turn === 2) { s[DIR + p] = (s[DIR + p] + 1) % 4; }
    s[HX + p] += DX4[s[DIR + p]];
    s[HY + p] += DY4[s[DIR + p]];
  }
  let crash = s[HX] === s[HX + 1] && s[HY] === s[HY + 1] ? 3 : 0;
  for (let p = 0; p < 2; p++) {
    if (s[HX + p] < 0 || s[HX + p] >= CW || s[HY + p] < 0 || s[HY + p] >= CH) { crash = crash | (p + 1); } else if (s[BOARD + s[HY + p] * CW + s[HX + p]] !== 0) { crash = crash | (p + 1); }
  }
  for (let p = 0; p < 2; p++) {
    s[HX + p] = clamp(s[HX + p], 0, CW - 1);
    s[HY + p] = clamp(s[HY + p], 0, CH - 1);
    if ((crash & (p + 1)) === 0) { s[BOARD + s[HY + p] * CW + s[HX + p]] = p + 1; }
  }
  if (crash !== 0) {
    // 동시에 부딪히면 그 차례는 무득점입니다.
    if (crash === 1) { s[1] += 1; }
    if (crash === 2) { s[0] += 1; }
    s[CRASH] = crash;
    s[PAUSE] = 26;
    if (s[0] >= 3 || s[1] >= 3) { finish(s[0], s[1], false); }
  }
}

// ---- 6 사라지는 책갈피 ----------------------------------------------------------------------------------------
const PX: int = 8;
const PY: int = 10;
const PDY: int = 12;
const PROW: int = 14; // 서 있는 줄 + 1, 떨어지는 중이면 0
const PSAFE: int = 16;
const SCROLL: int = 18;
const PAGE: int = 24; // 48줄 × 5칸: 0 없음, 1 단단함, 2 금 감
const CREAK: int = 264; // 밟고 선 틱
const SOLID: int = 504; // 줄마다 남겨 둔 단단한 칸
const ROWS: int = 48;

function pageStart(): void {
  let path = 2;
  for (let r = 0; r < ROWS; r++) {
    path = r === 2 ? 2 : clamp(path + rnd(3) - 1, 0, 4);
    s[SOLID + r] = path;
    for (let k = 0; k < 5; k++) {
      const roll = rnd(100);
      s[PAGE + r * 5 + k] = k === path ? 1 : roll < 38 ? 0 : 2;
    }
  }
  s[PAGE + 11] = 1;
  s[PAGE + 13] = 1;
  s[PX] = 9600;
  s[PX + 1] = 22400;
  s[PY] = 6000;
  s[PY + 1] = 6000;
  s[PROW] = 3;
  s[PROW + 1] = 3;
}
/** 그 줄에서 발밑의 칸. 발판 사이 틈이면 -1입니다. */
function pageUnder(row: int, x: int): int {
  const k = div(x, 6400);
  const inside = x - k * 6400;
  return x >= 0 && k < 5 && row >= 0 && row < ROWS && inside >= 300 && inside <= 6100 && s[PAGE + row * 5 + k] !== 0 ? k : -1;
}
function pageStep(): void {
  s[SCROLL] += 60 + div(tick, 6);
  const fold = zeros(2);
  for (let p = 0; p < 2; p++) {
    s[PSAFE + p] = max(0, s[PSAFE + p] - 1);
    const was = s[PROW + p] - 1;
    const slot = was >= 0 ? div(s[PX + p], 6400) : 0;
    const dx = on(held(p, RIGHT)) - on(held(p, LEFT));
    s[PX + p] = clamp(s[PX + p] + dx * 280, 1200, 30800);
    if (was >= 0) {
      if (pressed(p, DOWN)) { s[PROW + p] = 0; s[PDY + p] = 200; s[PY + p] += 100; } else if (pageUnder(was, s[PX + p]) < 0) { s[PROW + p] = 0; s[PDY + p] = 0; s[PY + p] += 1; }
      const now = s[PROW + p] === 0 ? -1 : div(s[PX + p], 6400);
      if (now !== slot && s[PAGE + was * 5 + slot] === 2) { fold[p] = was * 5 + slot + 1; }
    } else {
      s[PDY + p] = min(620, s[PDY + p] + 45);
      const row = div(s[PY + p] + 2999, 3000);
      s[PY + p] += s[PDY + p];
      if (s[PY + p] >= row * 3000 && pageUnder(row, s[PX + p]) >= 0) {
        s[PY + p] = row * 3000;
        s[PDY + p] = 0;
        s[PROW + p] = row + 1;
      }
    }
  }
  // 접히는 일은 두 사람이 다 움직인 뒤에 한꺼번에 합니다. 같은 틱의 착지와 접힘이 순서를 타지 않습니다.
  for (let p = 0; p < 2; p++) {
    if (fold[p] > 0) { s[PAGE + fold[p] - 1] = 0; }
  }
  for (let p = 0; p < 2; p++) {
    const row = s[PROW + p] - 1;
    if (row >= 0) {
      const at = row * 5 + div(s[PX + p], 6400);
      if (s[PAGE + at] === 2) {
        s[CREAK + at] += 1;
        if (s[CREAK + at] >= 40) { s[PAGE + at] = 0; }
      }
    }
  }
  for (let p = 0; p < 2; p++) {
    const row = s[PROW + p] - 1;
    if (row >= 0 && pageUnder(row, s[PX + p]) < 0) { s[PROW + p] = 0; s[PDY + p] = 0; s[PY + p] += 1; }
    const y = s[PY + p] - s[SCROLL];
    if (y < 600 || y > 16000) {
      s[p] += 1;
      let back = 0;
      while (back < ROWS - 1 && back * 3000 - s[SCROLL] < 6500) { back += 1; }
      s[PROW + p] = back + 1;
      s[PY + p] = back * 3000;
      s[PX + p] = s[SOLID + back] * 6400 + 3200;
      s[PDY + p] = 0;
      s[PSAFE + p] = 30;
    }
  }
}

// ---- 7 문구 낚시 ----------------------------------------------------------------------------------------------
const SWING: int = 8;
const SDIR: int = 10;
const ROD: int = 12;
const FMODE: int = 14; // 0 흔들림, 1 내려감, 2 올라옴
const LOAD: int = 16; // 물건 번호 + 1
const MISS: int = 18; // 겹쳐서 놓친 표시
const ITEM: int = 20; // 14개 × [x, y, 종류 1/2, 다시 나올 틱(-1 끌려가는 중)]
const ITEMS: int = 14;
const SIN: int[] = [-914, -891, -866, -839, -809, -777, -743, -707, -669, -629, -588, -545, -500, -454, -407, -358, -309, -259, -208, -156, -105, -52, 0, 52, 105, 156, 208, 259, 309, 358, 407, 454, 500, 545, 588, 629, 669, 707, 743, 777, 809, 839, 866, 891, 914];
const COS: int[] = [407, 454, 500, 545, 588, 629, 669, 707, 743, 777, 809, 839, 866, 891, 914, 934, 951, 966, 978, 988, 995, 999, 1000, 999, 995, 988, 978, 966, 951, 934, 914, 891, 866, 839, 809, 777, 743, 707, 669, 629, 588, 545, 500, 454, 407];

function fishStart(): void {
  for (let i = 0; i < 7; i++) {
    const x = 18 + i * 20 + rnd(10);
    const y = 84 + rnd(4) * 22 + rnd(8);
    const kind = i === 2 || i === 5 ? 2 : 1;
    fishPut(i * 2, x, y, kind);
    fishPut(i * 2 + 1, W - x, y, kind);
  }
  s[SWING + 1] = 44;
  s[SDIR] = 1;
  s[SDIR + 1] = -1;
}
function fishPut(i: int, x: int, y: int, kind: int): void {
  s[ITEM + i * 4] = x;
  s[ITEM + i * 4 + 1] = y;
  s[ITEM + i * 4 + 2] = kind;
  s[ITEM + i * 4 + 3] = 0;
}
function hookX(p: int): int { return (p === 0 ? 10500 : 21500) + div(SIN[s[SWING + p]] * s[ROD + p], 1000); }
function hookY(p: int): int { return 4000 + div(COS[s[SWING + p]] * s[ROD + p], 1000); }
function fishStep(): void {
  const grab = zeros(2);
  for (let p = 0; p < 2; p++) {
    s[MISS + p] = max(0, s[MISS + p] - 1);
    if (s[FMODE + p] === 0) {
      s[ROD + p] = 1200;
      s[SWING + p] += s[SDIR + p];
      if (s[SWING + p] <= 0) { s[SDIR + p] = 1; }
      if (s[SWING + p] >= 44) { s[SDIR + p] = -1; }
      if (pressed(p, SPACE)) { s[FMODE + p] = 1; }
    } else if (s[FMODE + p] === 1) {
      s[ROD + p] += 520;
      const x = hookX(p);
      const y = hookY(p);
      for (let i = 0; i < ITEMS; i++) {
        const o = ITEM + i * 4;
        if (s[o + 3] === 0 && grab[p] === 0 && near(x - s[o] * 100, y - s[o + 1] * 100, s[o + 2] === 2 ? 1100 : 900)) { grab[p] = i + 1; }
      }
      if (x < 600 || x > 31400 || y > 17600) { s[FMODE + p] = 2; }
    } else {
      const load = s[LOAD + p];
      const kind = load > 0 ? s[ITEM + load * 4 - 2] : 0;
      s[ROD + p] -= kind === 2 ? 170 : kind === 1 ? 420 : 760;
      if (s[ROD + p] <= 1200) {
        s[ROD + p] = 1200;
        s[FMODE + p] = 0;
        if (load > 0) {
          s[p] += kind === 2 ? 3 : 1;
          fishPut(load - 1, 16 + rnd(288), 84 + rnd(86), kind);
          s[ITEM + load * 4 - 1] = 45;
          s[LOAD + p] = 0;
        }
      }
    }
  }
  if (grab[0] !== 0 && grab[0] === grab[1]) {
    // 같은 물건을 동시에 잡으면 둘 다 놓치고 물건은 제자리에 남습니다.
    for (let p = 0; p < 2; p++) { s[FMODE + p] = 2; s[MISS + p] = 20; }
  } else {
    for (let p = 0; p < 2; p++) {
      if (grab[p] !== 0) { s[FMODE + p] = 2; s[LOAD + p] = grab[p]; s[ITEM + grab[p] * 4 - 1] = -1; }
    }
  }
  for (let i = 0; i < ITEMS; i++) {
    if (s[ITEM + i * 4 + 3] > 0) { s[ITEM + i * 4 + 3] -= 1; }
  }
}

// ---- 8 땅따먹기 -----------------------------------------------------------------------------------------------
const TRAIL: int = 14; // 그리는 중인 선의 길이
const LBEAT: int = 16;
const LCUT: int = 18; // 방금 선이 끊긴 표시
const LAND: int = 24;
const PATH: int = 824;
const LW: int = 40;
const LH: int = 20;

function landStart(): void {
  s[HX] = 3;
  s[HX + 1] = LW - 4;
  s[HY] = 10;
  s[HY + 1] = 10;
  s[DIR] = 4;
  s[DIR + 1] = 4;
  landPatch(0);
  landPatch(1);
  landCount();
}
function landPatch(p: int): void {
  for (let j = -1; j < 2; j++) {
    for (let i = -1; i < 2; i++) {
      const x = s[HX + p] + i;
      const y = s[HY + p] + j;
      if (x >= 0 && x < LW && y >= 0 && y < LH) { s[LAND + y * LW + x] = p + 1; }
    }
  }
}
function landCount(): void {
  s[0] = 0;
  s[1] = 0;
  for (let i = 0; i < LW * LH; i++) {
    if (s[LAND + i] > 0) { s[s[LAND + i] - 1] += 1; }
  }
}
function landErase(p: int): void {
  for (let i = 0; i < LW * LH; i++) {
    if (s[PATH + i] === p + 1) { s[PATH + i] = 0; }
  }
  s[TRAIL + p] = 0;
}
/** 바깥에서 닿는 칸에 1을 표시합니다. 0으로 남는 칸이 내 땅과 선으로 둘러싸인 곳입니다. */
function landOutside(p: int): int[] {
  const seen = zeros(LW * LH);
  const queue = zeros(LW * LH);
  let n = 0;
  for (let i = 0; i < LW * LH; i++) {
    const x = i % LW;
    const y = div(i, LW);
    if ((x === 0 || y === 0 || x === LW - 1 || y === LH - 1) && s[LAND + i] !== p + 1 && s[PATH + i] !== p + 1) { seen[i] = 1; queue[n] = i; n += 1; }
  }
  let from = 0;
  while (from < n) {
    const c = queue[from];
    from += 1;
    for (let d = 0; d < 4; d++) {
      const x = c % LW + DX4[d];
      const y = div(c, LW) + DY4[d];
      const k = y * LW + x;
      if (x >= 0 && x < LW && y >= 0 && y < LH) {
        if (seen[k] === 0 && s[LAND + k] !== p + 1 && s[PATH + k] !== p + 1) { seen[k] = 1; queue[n] = k; n += 1; }
      }
    }
  }
  return seen;
}
function landStep(): void {
  for (let p = 0; p < 2; p++) {
    s[LCUT + p] = max(0, s[LCUT + p] - 1);
    let want = s[DIR + p];
    // 마주 보는 두 키를 함께 누르면 어느 쪽도 고르지 않습니다. 그래야 두 자리가 똑같이 유리합니다.
    const dx = on(pressed(p, RIGHT)) - on(pressed(p, LEFT));
    const dy = on(pressed(p, DOWN)) - on(pressed(p, UP));
    if (dy !== 0) { want = 1 + dy; }
    if (dx !== 0) { want = 2 - dx; }
    // 선을 그리는 중에 바로 뒤로 돌면 내 선을 밟으므로 받지 않습니다.
    if (s[TRAIL + p] === 0 || s[DIR + p] === 4 || (want + 2) % 4 !== s[DIR + p]) { s[DIR + p] = want; }
  }
  s[LBEAT] += 1;
  if (s[LBEAT] < 4) { return; }
  s[LBEAT] = 0;
  const cell = zeros(2);
  const moved = zeros(2);
  const closing = zeros(2);
  for (let p = 0; p < 2; p++) {
    const d = s[DIR + p];
    if (d < 4) {
      const x = clamp(s[HX + p] + DX4[d], 0, LW - 1);
      const y = clamp(s[HY + p] + DY4[d], 0, LH - 1);
      moved[p] = x !== s[HX + p] || y !== s[HY + p] ? 1 : 0;
      s[HX + p] = x;
      s[HY + p] = y;
    }
    cell[p] = s[HY + p] * LW + s[HX + p];
    if (moved[p] === 1 && s[TRAIL + p] > 0 && s[LAND + cell[p]] === p + 1) { closing[p] = 1; }
  }
  // 닫기가 끊기보다 먼저입니다. 두 사람이 동시에 닫으면 겹치는 칸은 원래 주인에게 둡니다.
  const outA = closing[0] === 1 ? landOutside(0) : zeros(1);
  const outB = closing[1] === 1 ? landOutside(1) : zeros(1);
  let cut = 0;
  for (let p = 0; p < 2; p++) {
    if (moved[p] === 1 && s[PATH + cell[p]] !== 0) {
      const owner = s[PATH + cell[p]] - 1;
      if (closing[owner] === 0) { cut = cut | (owner + 1); }
    }
  }
  const closed = closing[0] === 1 || closing[1] === 1;
  if (closed) {
    for (let i = 0; i < LW * LH; i++) {
      const a = closing[0] === 1 ? outA[i] === 0 : false;
      const b = closing[1] === 1 ? outB[i] === 0 : false;
      if (a !== b) { s[LAND + i] = a ? 1 : 2; }
    }
  }
  for (let p = 0; p < 2; p++) {
    if (closing[p] === 1) { landErase(p); }
    if ((cut & (p + 1)) !== 0) { landErase(p); s[LCUT + p] = 15; }
  }
  for (let p = 0; p < 2; p++) {
    if (moved[p] === 1 && closing[p] === 0 && s[LAND + cell[p]] !== p + 1 && cell[0] !== cell[1]) { s[PATH + cell[p]] = p + 1; s[TRAIL + p] += 1; }
  }
  if (closed) {
    landCount();
    for (let p = 0; p < 2; p++) {
      if (s[p] === 0) { landPatch(p); }
    }
    landCount();
  }
}

// ---- 9 매점 눈치싸움 ------------------------------------------------------------------------------------------
const BASKET: int = 8;
const PICK: int = 12;
const GAIN: int = 14;

function snackStart(): void {
  const first = rnd(3);
  const way = rnd(2) + 1;
  for (let i = 0; i < 3; i++) { s[BASKET + (first + i * way) % 3] = i + 1; }
}
function snackStep(): void {
  const turn = div(tick, 90);
  if (tick === turn * 90) { s[PICK] = 0; s[PICK + 1] = 0; s[GAIN] = 0; s[GAIN + 1] = 0; }
  if (tick !== sealTick(turn)) { return; }
  const a = sealValue[turn * 2] - 1;
  const b = sealValue[turn * 2 + 1] - 1;
  s[PICK] = a;
  s[PICK + 1] = b;
  for (let i = 1; i < 4; i++) {
    const o = BASKET + i - 1;
    if (a === i && b === i) {
      // 겹치면 둘 다 빈손이고 바구니는 그대로입니다.
      s[GAIN] = 0;
    } else if (a === i) {
      s[GAIN] = s[o];
      s[0] += s[o];
      s[o] = 1;
    } else if (b === i) {
      s[GAIN + 1] = s[o];
      s[1] += s[o];
      s[o] = 1;
    } else {
      s[o] += 1;
    }
  }
}

// ---- 10 만화책 단속 -------------------------------------------------------------------------------------------
const LOOKS: int = 8; // 남은 진짜
const FAKES: int = 9;
const LOOK: int = 10; // 돌아보기 진행: 0 없음, 양수면 남은 틱
const REAL: int = 11;
const LEAD: int = 12; // 어깨가 움직이는 틱
const CAUGHT: int = 13;
const STARE: int = 16;

function comicReader(): int { return tick < 450 ? 0 : 1; }
function comicTurn(): void {
  s[LOOKS] = 3;
  s[FAKES] = 1;
  s[LOOK] = 0;
  s[CAUGHT] = 0;
}
function comicLook(p: int, fake: int): void {
  if (tick % 450 === 0) { comicTurn(); }
  if (p === comicReader() || s[LOOK] > 0 || tick % 450 > 416) { return; }
  if (fake === 0 && s[LOOKS] > 0) { s[LOOKS] -= 1; s[REAL] = 1; } else if (fake === 1 && s[FAKES] > 0) { s[FAKES] -= 1; s[REAL] = 0; } else { return; }
  // 어깨짓의 길이는 매번 달라 박자를 외울 수 없습니다. 진짜와 속임수의 시작은 똑같습니다.
  s[LEAD] = 10 + rnd(8);
  s[LOOK] = s[LEAD] + STARE;
  s[CAUGHT] = 0;
}
function comicStep(): void {
  if (tick % 450 === 0 && s[LOOK] === 0) { comicTurn(); }
  const p = comicReader();
  const staring = s[LOOK] > 0 && s[REAL] === 1 && s[LOOK] <= STARE;
  if (held(p, SPACE) && s[CAUGHT] === 0) {
    if (staring) { s[p] = max(0, s[p] - 60); s[CAUGHT] = 1; } else { s[p] += 1; }
  }
  if (s[LOOK] > 0) {
    s[LOOK] -= 1;
    if (s[LOOK] === 0) { s[CAUGHT] = 0; }
  }
}

// ---- 11 청소 당번 ---------------------------------------------------------------------------------------------
const DUST: int = 8; // 통로 셋: 첫째가 밀면 +, 둘째가 밀면 -
const MOP: int = 11;
const CPICK: int = 13;

function cleanStep(): void {
  const turn = div(tick, 60);
  if (tick === turn * 60) { s[CPICK] = 0; s[CPICK + 1] = 0; }
  if (tick !== sealTick(turn)) { return; }
  const push = zeros(3);
  for (let p = 0; p < 2; p++) {
    const v = sealValue[turn * 2 + p] - 1;
    const lane = v % 4;
    const mop = v >= 4 && s[MOP + p] > 0;
    s[CPICK + p] = lane + (mop ? 4 : 0);
    if (lane > 0) {
      if (abs(s[DUST + lane - 1]) < 2) {
        if (mop) { s[MOP + p] = 0; }
        push[lane - 1] += (p === 0 ? 1 : -1) * (mop ? 2 : 1);
      }
    }
  }
  s[0] = 0;
  s[1] = 0;
  for (let i = 0; i < 3; i++) {
    s[DUST + i] = clamp(s[DUST + i] + push[i], -2, 2);
    if (s[DUST + i] === 2) { s[0] += 1; }
    if (s[DUST + i] === -2) { s[1] += 1; }
  }
  if (s[0] >= 2 || s[1] >= 2) { finish(s[0], s[1], false); }
}

// ---- 12 기억력 대결 -------------------------------------------------------------------------------------------
const SPOT: int = 8; // 문구 8개가 놓인 칸 (0~9)
const ANSWER: int = 16;
const THINGS: int = 8;
const VIEW: int = 150;

function memoryStart(): void {
  const used = zeros(10);
  for (let i = 0; i < THINGS; i++) {
    let k = rnd(10);
    while (used[k] !== 0) { k = (k + 1) % 10; }
    used[k] = 1;
    s[SPOT + i] = k;
  }
}
/** 답은 문구마다 칸 + 1(안 놓았으면 0)을 11진수로 묶은 수입니다. */
function memoryRight(answer: int): int {
  let right = 0;
  let rest = answer;
  for (let i = 0; i < THINGS; i++) {
    if (rest % 11 === s[SPOT + i] + 1) { right += 1; }
    rest = div(rest, 11);
  }
  return right;
}
function memoryStep(): void {
  if (tick !== sealTick(0)) { return; }
  for (let p = 0; p < 2; p++) {
    s[ANSWER + p] = sealValue[p] - 1;
    s[p] = memoryRight(s[ANSWER + p]);
  }
}

// ---- 13 종이비행기 착륙 ---------------------------------------------------------------------------------------
const WIND: int = 8;
const AIM: int = 11; // 차례마다 표적의 기준 위치
const AX: int = 14;
const AY: int = 16;
const ADX: int = 18;
const ADY: int = 20;
const FLY: int = 22; // 0 대기, 1 나는 중, 2 내림, 3 던지지 않음
const OFF: int = 24;
const SENT: int = 26; // 이번 차례의 방향과 힘 (공개 뒤)
const SILL: int = 15600;
const TOSS: int = 11700; // 던지는 높이

function planeStart(): void {
  for (let i = 0; i < 3; i++) {
    const w = rnd(9) - 4;
    s[WIND + i] = w === 0 ? 2 : w;
    s[AIM + i] = 190 + rnd(60);
  }
}
function planeTarget(at: int): int {
  const turn = min(2, div(at, 240));
  const phase = at % 240 % 120;
  const swing = phase < 60 ? phase - 30 : 90 - phase;
  return s[AIM + turn] * 100 + swing * 130;
}
function planeStep(): void {
  const turn = div(tick, 240);
  if (tick === turn * 240) {
    for (let p = 0; p < 2; p++) { s[FLY + p] = 0; s[OFF + p] = 0; s[AX + p] = 2600; s[AY + p] = TOSS; s[SENT + p] = 0; }
  }
  if (tick === sealTick(turn)) {
    for (let p = 0; p < 2; p++) {
      const v = sealValue[turn * 2 + p] - 1;
      s[FLY + p] = v === 0 ? 3 : 1;
      s[SENT + p] = v;
      s[ADX + p] = v % 128 * 5;
      s[ADY + p] = div(v, 128) * -4;
    }
  }
  for (let p = 0; p < 2; p++) {
    if (s[FLY + p] === 1) {
      s[ADX + p] += s[WIND + turn];
      s[ADY + p] += 14;
      s[AX + p] += s[ADX + p];
      s[AY + p] += s[ADY + p];
      if (s[AY + p] >= SILL) {
        s[AY + p] = SILL;
        s[FLY + p] = 2;
        s[OFF + p] = abs(s[AX + p] - planeTarget(tick));
      }
    }
  }
  if (tick === turn * 240 + 228) {
    const a = s[FLY] === 2 ? s[OFF] : 99999;
    const b = s[FLY + 1] === 2 ? s[OFF + 1] : 99999;
    if (a < b) { s[0] += 1; }
    if (b < a) { s[1] += 1; }
  }
}

// ---- 14 포스터 수선 -------------------------------------------------------------------------------------------
const TAPE: int = 8;
const STRIPS: int = 10;
const TEAR: int = 16; // 101점의 x, y
const WORD: int = 220; // 글자 7개의 x, y
const STRIP: int = 236; // 사람마다 12장 × 4
const COVER: int = 332; // 100구간의 덮임 비트
const WORDS: int = 7;
const TAPES: int = 230;

function posterStart(): void {
  let x = 30 + rnd(20);
  let y = 12;
  let lean = 0;
  for (let i = 0; i < 101; i++) {
    s[TEAR + i * 2] = x;
    s[TEAR + i * 2 + 1] = y;
    if (i % 12 === 0) { lean = rnd(5) - 1; }
    x = clamp(x + on(lean > 0 && i % 2 === 0) + on(lean > 1 && i % 3 === 0) - on(lean < 0), 8, 118);
    y = min(116, y + 1 + on(i % 25 === 7));
  }
  for (let i = 0; i < WORDS; i++) {
    const at = TEAR + (8 + i * 13) * 2;
    s[WORD + i * 2] = clamp(s[at] + (rnd(2) === 0 ? -1 : 1) * (10 + rnd(5)), 8, 118);
    s[WORD + i * 2 + 1] = s[at + 1];
  }
  s[TAPE] = TAPES;
  s[TAPE + 1] = TAPES;
}
/** 점이 테이프(선분)에서 reach 안에 있는지. */
function posterOn(strip: int, x: int, y: int, reach: int): boolean {
  const ax = s[strip];
  const ay = s[strip + 1];
  const dx = s[strip + 2] - ax;
  const dy = s[strip + 3] - ay;
  const len = dx * dx + dy * dy;
  const dot = (x - ax) * dx + (y - ay) * dy;
  if (dot < 0 || dot > len || len === 0) { return false; }
  const cross = (x - ax) * dy - (y - ay) * dx;
  return cross * cross <= reach * reach * len;
}
/** 양 끝의 좌표 넷(각 0~127)을 한 수로 묶은 테이프 한 장. */
function posterTape(p: int, value: int): void {
  const n = s[STRIPS + p];
  if (n >= 12) { return; }
  const o = STRIP + p * 48 + n * 4;
  s[o] = value % 128;
  s[o + 1] = div(value, 128) % 128;
  s[o + 2] = div(value, 16384) % 128;
  s[o + 3] = div(value, 2097152) % 128;
  const dx = s[o + 2] - s[o];
  const dy = s[o + 3] - s[o + 1];
  const length = isqrt(dx * dx + dy * dy);
  if (length < 5 || length > s[TAPE + p]) { return; }
  s[TAPE + p] -= length;
  s[STRIPS + p] = n + 1;
  let score = 0;
  for (let i = 0; i < 100; i++) {
    const x = div(s[TEAR + i * 2] + s[TEAR + i * 2 + 2], 2);
    const y = div(s[TEAR + i * 2 + 1] + s[TEAR + i * 2 + 3], 2);
    if (posterOn(o, x, y, 5)) { s[COVER + i] = s[COVER + i] | (p + 1); }
    if ((s[COVER + i] & (p + 1)) !== 0) { score += 1; }
  }
  for (let i = 0; i < WORDS; i++) {
    if (posterHidden(p, i)) { score -= 3; }
  }
  s[p] = score;
}
function posterHidden(p: int, word: int): boolean {
  for (let k = 0; k < s[STRIPS + p]; k++) {
    if (posterOn(STRIP + p * 48 + k * 4, s[WORD + word * 2], s[WORD + word * 2 + 1], 7)) { return true; }
  }
  return false;
}
function posterStep(): void {
  if (s[TAPE] < 5 && s[TAPE + 1] < 5) { finish(s[0], s[1], false); }
}

// ---- 15 펫 출석 체크 ------------------------------------------------------------------------------------------
const FIRST: int = 8; // 차례마다 처음 인원
const CLASS: int = 11;
const RIGHTS: int = 14; // 차례마다 정답
const COUNTED: int = 18;
const WALK: int = 24; // 3차례 × 10마리 × [나오는 틱, 방향 1/-1, 목도리]
const WALKERS: int = 10;

function rollStart(): void {
  for (let r = 0; r < 3; r++) {
    s[FIRST + r] = 3 + rnd(5);
    s[CLASS + r] = rnd(3);
    let inside = s[FIRST + r];
    let at = 32;
    for (let i = 0; i < WALKERS; i++) {
      const o = WALK + (r * WALKERS + i) * 3;
      const mine = rnd(100) < 58;
      s[o] = at;
      s[o + 1] = rnd(2) === 0 || inside < 2 ? 1 : -1;
      s[o + 2] = mine ? s[CLASS + r] : (s[CLASS + r] + 1 + rnd(2)) % 3;
      if (mine) { inside += s[o + 1]; }
      at += 9 + rnd(8 - r * 2);
    }
    s[RIGHTS + r] = inside;
  }
}
function rollStep(): void {
  const turn = div(tick, 240);
  if (tick !== sealTick(turn)) { return; }
  for (let p = 0; p < 2; p++) {
    s[COUNTED + p] = sealValue[turn * 2 + p] - 1;
    s[p] += abs(s[COUNTED + p] - s[RIGHTS + turn]);
  }
}
