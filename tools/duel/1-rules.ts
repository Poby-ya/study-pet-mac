// 1대1 대결 18종의 규칙·조작·그림. Windows(Sources/DuelGame.cs)와 Mac(mac/Sources/DuelGame.swift)은 이 폴더에서 만듭니다:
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
  d: 0x7d8489, n: 0xa8744a, m: 0xc99668, c: 0xf4a6b0, t: 0x2f5d50, e: 0xa9d3ee, s: 0xeadfcb, v: 0x9a7cc0, q: 0x3a6f5f, f: 0xf8d3b0, h: 0x5b3a2a, H: 0x7a5240, i: 0x5b6bb0, j: 0x46548f };
function art(...rows: string[]): int[] { return [rows[0].length, rows.length, ...rows.flatMap(r => [...r].map(c => c === '.' ? -1 : PALETTE[c]))]; }
//#endregion

const TPS: int = 30;
const W: int = 320;
const H: int = 180;
const GAMES: int = 18;
/** 규칙이 바뀌면 올립니다. 규칙 버전이 다른 두 기기는 대결을 시작하지 않습니다. */
const RULES: int = 3;

// ---- 종목표 ---------------------------------------------------------------------------------------------------
const TITLES: string[] = ['쪽지 피구', '종이공 배구', '전자석 줄다리기', '왕관 뺏기', '장애물 경주', '분필 꼬리잡기', '사라지는 책갈피', '문구 낚시', '땅따먹기', '죄수의 딜레마', '몰래 만화책', '청소 당번', '기억력 대결', '종이비행기 착륙', '포스터 수선', '펫 출석 체크', '지우개 따먹기', '책장 정리'];
/** 제한 시간(초). 한 경기는 길어도 2분입니다. */
const SECONDS: int[] = [60, 90, 45, 45, 75, 90, 75, 60, 60, 105, 60, 66, 50, 58, 60, 80, 110, 120];
const GROUPS: string[] = ['맞대결', '순발력', '심리전', '집중력'];
const GOALS: string[] = ['먼저 5번 맞히면 승리', '먼저 5점을 내면 승리', '필통을 내 선까지 끌어오면 승리', '왕관을 더 오래 쓰면 승리', '먼저 완주하면 승리', '먼저 3점을 내면 승리', '먼저 다섯 번 놓치면 패배', '문구 점수가 높으면 승리', '칸을 더 많이 차지하면 승리', '형량이 적으면 승리 (같으면 전과가 적은 쪽)', '선생님 몰래 더 많이 읽으면 승리', '먼지를 더 많이 치우면 승리', '제자리를 더 많이 찾으면 승리 (같으면 먼저 낸 쪽)', '표적에 더 가까우면 승리', '더 꼼꼼히 고치면 승리', '오차가 적으면 승리 (같으면 먼저 낸 쪽)', '상대 지우개 셋을 먼저 떨어뜨리면 승리', '상대 책장이 먼저 넘치면 승리 (시간이 다 되면 많이 꽂은 쪽)'];
const CONTROLS: string[] = ['← → 이동 · 스페이스 던지기 (닿기 직전엔 받아치기)', '← → 이동 · 스페이스 짧게 넘기기, 길게 강타 (↓와 함께 떼면 짧은 공)', '스페이스를 눌러 당기고, 뜨거워지면 떼서 식히기', '방향키 이동 · 스페이스 돌진해서 왕관 뺏기', '↑ 뛰기 (책탑은 두 번) · ↓ 미끄러지기 · 게이지가 차면 스페이스 질주', '방향키 네 개로 꺾기 (선과 벽에 닿으면 상대 점수)', '← → 이동 · ↓ 금 간 책갈피에서 내려가기 (파란 것은 옆으로만 · 압정 조심)', '스페이스로 자석 내리기 · 클립 1 · 금색 집게 3 · 물고기 5 · 압정 -2', '방향키로 선을 그어 내 땅으로 돌아오기', '← 침묵 · → 자백 (벽 너머로 먼저 말하고, 진짜는 몰래 고르기)', '스페이스를 누르는 동안 읽기 · 분필이 멈추면 얼른 떼기', '↑ ↓ 구역 고르기 · → 펫 보내기 · ← 불러오기', '방향키 이동 · 스페이스 놓기와 집기 · 다 놓으면 이렇게 제출하기', '↑ ↓ 각도 · ← → 힘 (바람과 움직이는 표적을 보세요)', '방향키로 조금씩 움직이기 · 스페이스를 누르는 동안 붙이기 (글자는 피하기)', '우리 반이 들어오면 ↑ · 나가면 ↓ · 스페이스로 제출', '↑ ↓ 지우개 고르기 · ← → 방향 · 스페이스를 눌러 힘을 모으고 떼면 튕기기', '← → 옮기기 · ↑ 돌리기 · ↓ 빨리 내리기 · 스페이스 바로 꽂기'];

function seconds(which: int): int { return SECONDS[which]; }
function category(which: int): int { return which === 16 ? 0 : which === 17 ? 3 : div(which, 4); }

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
const MIRROR: int[] = [0, 1, 1, 1, 0, 1, 0, 1, 1, 0, 0, 0, 0, 0, 0, 0, 1, 0];
/** 누르는 대로 상대에게 보내는 종목. 나머지는 고른 답만 마감 때 비공개로 냅니다. */
const OPENLY: int[] = [1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 1, 0, 0, 0, 1, 0, 1, 1];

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
// 입력은 틱 번호와 함께 남기고, 늦게 온 입력이 있으면 처음부터 다시 계산합니다(한 경기는 길어도 3600틱).
const INPUTS: int = 3601; // 한 틱에 하나씩만 남으므로 쉬지 않고 눌러도 넘치지 않습니다
let inTick: int[] = [];
let inValue: int[] = [];
let inCount: int[] = [];
let sealValue: int[] = [];
let feedFrom: int[] = [];
let stale: boolean = false;
// 그림이 한 틱 사이를 매끄럽게 잇도록 남겨 두는 바로 앞 틱의 상태. 승부에는 쓰지 않습니다.
const KEPTBACK: int = 128;
let was: int[] = [];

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
  was = zeros(KEPTBACK);
  for (let i = 0; i < 5; i++) { rnd(2); }
  if (game === 0) { dodgeStart(); }
  if (game === 1) { volleyStart(); }
  if (game === 3) { crownStart(); }
  if (game === 4) { raceStart(); }
  if (game === 5) { chalkStart(); }
  if (game === 6) { pageStart(); }
  if (game === 7) { fishStart(); }
  if (game === 8) { landStart(); }
  if (game === 9) { jailStart(); }
  if (game === 10) { comicStart(); }
  if (game === 11) { cleanStart(); }
  if (game === 12) { memoryStart(); }
  if (game === 13) { planeStart(); }
  if (game === 14) { posterStart(); }
  if (game === 15) { rollStart(); }
  if (game === 16) { rubberStart(); }
  if (game === 17) { booksStart(); }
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
  if (game === 9 && turn < DEALS * 2) { return div(turn, 2) * DEAL + (turn % 2 === 0 ? TALK : CHOOSE); }
  if (game === 11 && turn < SHIFTS) { return turn * SHIFT + SEND; }
  if (game === 12 && turn < 1) { return s[DUE]; }
  if (game === 13 && turn < THROWS) { return turn * FLIGHTS + THROW; }
  if (game === 15 && turn < ROLLS) { return turn * ROLL + CALL; }
  return -1;
}
function sealTurn(): int {
  if (game === 9) { return div(tick, DEAL) * 2 + on(tick % DEAL > TALK); }
  if (game === 11) { return div(tick, SHIFT); }
  if (game === 13) { return div(tick, FLIGHTS); }
  if (game === 15) { return div(tick, ROLL); }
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
  const kept = min(KEPTBACK, s.length);
  for (let i = 0; i < kept; i++) { was[i] = s[i]; }
  for (let p = 0; p < 2; p++) {
    while (feedFrom[p] < inCount[p] && inTick[p * INPUTS + feedFrom[p]] <= tick) {
      const value = inValue[p * INPUTS + feedFrom[p]];
      feedFrom[p] += 1;
      if (value < 100) { s[KEY + p] = value; } else if (game === 12) { memoryHand(p); }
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
  if (game === 9) { jailStep(); }
  if (game === 10) { comicStep(); }
  if (game === 11) { cleanStep(); }
  if (game === 12) { memoryStep(); }
  if (game === 13) { planeStep(); }
  if (game === 14) { posterStep(); }
  if (game === 15) { rollStep(); }
  if (game === 16) { rubberStep(); }
  if (game === 17) { booksStep(); }
  s[OLD] = s[KEY];
  s[OLD + 1] = s[KEY + 1];
  tick += 1;
  if (tick >= duration) { timeUp(); }
}
function timeUp(): void {
  if (game === 2) { finish(-s[ROPE], s[ROPE], false); } else if (game === 4) { finish(s[DIST], s[DIST + 1], false); } else if (game === 15) { finish(rollRank(0), rollRank(1), true); } else if (game === 9) { finish(jailRank(0), jailRank(1), true); } else { finish(s[0], s[1], game === 6); }
}
/** 0 진행 중, 1 첫째 승, 2 둘째 승, 3 비김. */
function result(): int { return s[OVER]; }
/** 두 기기의 상태가 같은지 견주는 값. */
function digest(): int {
  let h = 7;
  for (let i = 0; i < s.length; i++) { h = (h * 31 + s[i] % 1000003 + 1000003) % 1000003; }
  return (h * 31 + tick) % 1000003;
}

const STATE: int[] = [64, 32, 16, 32, 176, 2072, 2336, 104, 1632, 48, 16, 24, 24, 32, 1240, 192, 56, 824];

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
  if (s[0] >= 5 || s[1] >= 5) { finish(s[0], s[1], false); }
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
    if (s[1 - lost] >= 5) { finish(s[0], s[1], false); return; }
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
const RISE: int = 12; // 뛰어오른 높이
const RISING: int = 14;
const SLIDE: int = 16;
const TRIP: int = 18;
const NEXT: int = 20;
const LEAPS: int = 22; // 이번에 뛴 횟수 (두 번까지)
const EARLY: int = 24; // 내려앉기 직전에 누른 ↑를 기억
const CHARGE: int = 26; // 질주 게이지 0~100
const RUSH: int = 28;
const NICE: int = 30; // 아슬아슬하게 피한 표시
const BLOCK: int = 32; // 위치(칸)
const BLOCKKIND: int = 104; // 0 필통, 1 매달린 자, 2 책탑(두 번 뛰기), 3 굴러오는 공, 4 날아오는 비행기, 5·6 깜짝 상자(뛰기·미끄러지기)
const COURSE: int = 7600;
const BLOCKS: int = 72;
const SPRINT: int = 60;
const PEEK: int = 100; // 깜짝 상자가 열리는 거리

function raceStart(): void {
  let x = 260;
  let last = 0;
  for (let i = 0; i < BLOCKS; i++) {
    const far = div(x * 100, COURSE);
    let kind = rnd(2);
    if (far > 14 && rnd(100) < 22) { kind = 2; }
    if (far > 26 && rnd(100) < 34) { kind = 3 + rnd(2); }
    if (far > 44 && rnd(100) < 30) { kind = 5 + rnd(2); }
    // 다음 장애물까지의 틱. 갈수록 촘촘하고, 가끔 바로 이어집니다.
    let gap = 30 - div(far, 9) + rnd(14);
    if (far > 32 && rnd(100) < 34) { gap = 13 + rnd(5); }
    if (kind === 2 || last === 2) { gap = max(gap, 21); }
    if (kind > 4) { gap = max(gap, 24); }
    x += div(gap * (440 + far * 2), 100);
    last = kind;
    s[BLOCK + i] = x < COURSE - 90 ? x : 99999;
    s[BLOCKKIND + i] = kind;
  }
  s[PACE] = 430;
  s[PACE + 1] = 430;
}
/** 이 장애물을 지금 자세로 지나갈 수 있는지. */
function raceClear(p: int, kind: int): boolean {
  if (kind === 2) { return s[RISE + p] >= 2300; }
  if (kind === 1 || kind === 4 || kind === 6) { return s[SLIDE + p] > 0 && s[RISE + p] < 600; }
  return s[RISE + p] >= 800;
}
function raceLeap(p: int): void {
  s[LEAPS + p] += 1;
  s[RISING + p] = s[LEAPS + p] === 1 ? 400 : 370;
  s[SLIDE + p] = 0;
  s[EARLY + p] = 0;
}
function raceStep(): void {
  for (let p = 0; p < 2; p++) {
    s[SLIDE + p] = max(0, s[SLIDE + p] - 1);
    s[EARLY + p] = max(0, s[EARLY + p] - 1);
    s[NICE + p] = max(0, s[NICE + p] - 1);
    if (s[TRIP + p] > 0) {
      s[TRIP + p] -= 1;
    } else {
      if (pressed(p, UP)) {
        if (s[LEAPS + p] < 2) { raceLeap(p); } else { s[EARLY + p] = 5; }
      }
      if (pressed(p, DOWN)) {
        s[SLIDE + p] = 16;
        if (s[LEAPS + p] > 0) { s[RISING + p] = -900; }
      }
      if (pressed(p, SPACE) && s[CHARGE + p] >= 100) { s[CHARGE + p] = 0; s[RUSH + p] = SPRINT; }
      if (s[LEAPS + p] > 0) {
        s[RISE + p] += s[RISING + p];
        s[RISING + p] -= 48;
        if (s[RISE + p] <= 0) {
          s[RISE + p] = 0;
          s[LEAPS + p] = 0;
          if (s[EARLY + p] > 0) { raceLeap(p); }
        }
      }
      // 미끄러지면 조금 느려서 계속 엎드려 있으면 손해입니다.
      let go = s[SLIDE + p] > 0 ? div(s[PACE + p] * 88, 100) : s[PACE + p];
      if (s[RUSH + p] > 0) { s[RUSH + p] -= 1; go = div(go * 14, 10); }
      s[DIST + p] += go;
      const n = s[NEXT + p];
      if (n < BLOCKS && s[DIST + p] >= s[BLOCK + n] * 100) {
        s[NEXT + p] += 1;
        const kind = s[BLOCKKIND + n];
        if (raceClear(p, kind)) {
          // 바로 앞에서 아슬아슬하게 피할수록 빨라지고 질주 게이지도 많이 찹니다.
          const close = kind === 2 ? s[RISING + p] > 0 : s[SLIDE + p] > 0 ? s[SLIDE + p] >= 11 : s[RISING + p] > 130;
          s[PACE + p] = min(640, s[PACE + p] + (close ? 11 : 5));
          s[CHARGE + p] = min(100, s[CHARGE + p] + (close ? 22 : 9));
          if (close) { s[NICE + p] = 14; }
        } else {
          s[PACE + p] = max(430, s[PACE + p] - 110);
          s[TRIP + p] = 26;
          s[RISE + p] = 0;
          s[LEAPS + p] = 0;
          s[SLIDE + p] = 0;
          s[RUSH + p] = 0;
        }
      }
    }
    s[p] = min(100, div(s[DIST + p], COURSE));
  }
  const a = s[DIST] >= COURSE * 100;
  const b = s[DIST + 1] >= COURSE * 100;
  if (a || b) { finish(on(a), on(b), false); }
}

// ---- 네 방향 조종 (꼬리잡기·땅따먹기) --------------------------------------------------------------------------
const HX: int = 8;
const HY: int = 10;
const DIR: int = 12; // 0 위, 1 오른쪽, 2 아래, 3 왼쪽, 4 멈춤
const TURNS: int = 14; // 미리 눌러 둔 방향 둘 (5진수, 0은 없음)
const DX4: int[] = [0, 1, 0, -1];
const DY4: int[] = [-1, 0, 1, 0];

function steerAdd(p: int, way: int): void { s[TURNS + p] = s[TURNS + p] === 0 ? way + 1 : s[TURNS + p] % 5 + (way + 1) * 5; }
/** 누른 방향을 줄 세웁니다. 마주 보는 두 키를 함께 누르면 고르지 않은 것입니다. 그래야 두 자리가 똑같이 유리합니다. */
function steer(p: int): void {
  const dy = on(pressed(p, DOWN)) - on(pressed(p, UP));
  const dx = on(pressed(p, RIGHT)) - on(pressed(p, LEFT));
  if (dy !== 0) { steerAdd(p, 1 + dy); }
  if (dx !== 0) { steerAdd(p, 2 - dx); }
}
/** 한 칸 움직이기 직전에 방향 하나를 꺼냅니다. 뒤로 돌기는 back일 때만 됩니다. */
function steerTurn(p: int, back: boolean): void {
  let look = true;
  while (look && s[TURNS + p] > 0) {
    const want = s[TURNS + p] % 5 - 1;
    s[TURNS + p] = div(s[TURNS + p], 5);
    if (want !== s[DIR + p] && (back || s[DIR + p] === 4 || (want + 2) % 4 !== s[DIR + p])) { s[DIR + p] = want; look = false; }
  }
}

// ---- 5 분필 꼬리잡기 ------------------------------------------------------------------------------------------
const PAUSE: int = 16;
const BEAT: int = 17;
const CRASH: int = 18; // 부딪힌 사람 비트
const AGE: int = 19; // 이번 차례가 시작하고 지난 틱
const RING: int = 20; // 지워진 가장자리의 두께
const BOARD: int = 24; // 0 빈칸, 1·2 분필 선, 3 지워진 가장자리
const CW: int = 64;
const CH: int = 32;
const CLOSING: int = 420;

function chalkStart(): void { chalkRound(); }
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
  s[PAUSE] = 30;
  s[BEAT] = 0;
  s[AGE] = 0;
  s[RING] = 0;
}
/** 한 칸 가는 틱: 6초 뒤부터 빨라집니다. */
function chalkPace(): int { return s[AGE] < 180 ? 3 : 2; }
/** 가장자리를 한 줄 지웁니다. 그 줄에 있던 머리는 부딪힌 것입니다. */
function chalkClose(): void {
  const r = s[RING];
  for (let i = 0; i < CW * CH; i++) {
    const x = i % CW;
    const y = div(i, CW);
    if (min(min(x, CW - 1 - x), min(y, CH - 1 - y)) === r) { s[BOARD + i] = 3; }
  }
  s[RING] = r + 1;
}
function chalkStep(): void {
  for (let p = 0; p < 2; p++) { steer(p); }
  if (s[PAUSE] > 0) {
    s[PAUSE] -= 1;
    if (s[PAUSE] === 0 && s[CRASH] !== 0) { s[CRASH] = 0; chalkRound(); }
    return;
  }
  s[BEAT] += 1;
  s[AGE] += 1;
  let crash = 0;
  // 14초부터 가장자리가 1초에 한 줄씩 지워져 피하기만 할 수는 없습니다.
  if (s[AGE] >= CLOSING && s[AGE] % 30 === 0 && s[RING] < 15) {
    chalkClose();
    for (let p = 0; p < 2; p++) {
      if (s[BOARD + s[HY + p] * CW + s[HX + p]] === 3) { crash = crash | (p + 1); }
    }
  }
  if (crash === 0) {
    if (s[BEAT] < chalkPace()) { return; }
    s[BEAT] = 0;
    for (let p = 0; p < 2; p++) {
      steerTurn(p, false);
      s[HX + p] += DX4[s[DIR + p]];
      s[HY + p] += DY4[s[DIR + p]];
    }
    if (s[HX] === s[HX + 1] && s[HY] === s[HY + 1]) { crash = 3; }
    for (let p = 0; p < 2; p++) {
      if (s[HX + p] < 0 || s[HX + p] >= CW || s[HY + p] < 0 || s[HY + p] >= CH) { crash = crash | (p + 1); } else if (s[BOARD + s[HY + p] * CW + s[HX + p]] !== 0) { crash = crash | (p + 1); }
    }
    for (let p = 0; p < 2; p++) {
      s[HX + p] = clamp(s[HX + p], 0, CW - 1);
      s[HY + p] = clamp(s[HY + p], 0, CH - 1);
      if ((crash & (p + 1)) === 0) { s[BOARD + s[HY + p] * CW + s[HX + p]] = p + 1; }
    }
  }
  if (crash !== 0) {
    // 동시에 부딪히면 그 차례는 무득점입니다.
    if (crash === 1) { s[1] += 1; }
    if (crash === 2) { s[0] += 1; }
    s[CRASH] = crash;
    s[PAUSE] = 30;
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
const POUCH: int = 20; // 방금 실수한 까닭 (0 없음, 1 압정, 2 화면 밖)
const COLS: int = 8;
const ROWS: int = 136;
const PAGE: int = 24; // 줄 × 8칸: 0 없음, 1 단단한 파란 책갈피, 2 금 감, 3 압정
const CREAK: int = 1112; // 밟고 선 틱
const SOLID: int = 2200; // 줄마다 왼쪽 절반에 남겨 둔 안전한 칸 (오른쪽 절반은 거울)
const HEARTS: int = 5;
const FOLD: int = 26;

function pageSet(row: int, col: int, kind: int): void { s[PAGE + row * COLS + col] = kind; s[PAGE + row * COLS + COLS - 1 - col] = kind; }
function pageStart(): void {
  for (let r = 0; r < ROWS; r++) {
    // 두 사람의 길은 거울처럼 똑같습니다. 갈수록 압정이 늘고 단단한 칸이 줄어듭니다.
    const tack = min(30, 6 + div(r, 3));
    for (let k = 0; k < 4; k++) {
      const roll = rnd(100);
      pageSet(r, k, roll < tack ? 3 : roll < tack + 24 ? 2 : roll < tack + 44 ? 1 : 0);
    }
  }
  let path = 2;
  for (let r = 0; r < ROWS; r++) {
    // 안전한 길: 이 칸에 서서 옆 칸으로 나가 떨어지면 다음 줄의 안전한 칸입니다.
    s[SOLID + r] = path;
    pageSet(r, path, r < 4 || rnd(100) < 62 ? 1 : 2);
    const next = r < 2 ? path : path === 0 ? 1 : path === 3 ? 2 : path + rnd(2) * 2 - 1;
    if (next !== path) { pageSet(r, next, rnd(100) < 70 ? 0 : 2); }
    path = next;
  }
  s[PX] = 10000;
  s[PX + 1] = 22000;
  s[PY] = 6000;
  s[PY + 1] = 6000;
  s[PROW] = 3;
  s[PROW + 1] = 3;
}
function pageLane(p: int, row: int): int { return p === 0 ? s[SOLID + row] : COLS - 1 - s[SOLID + row]; }
/** 그 줄에서 발밑의 칸. 빈칸이면 -1입니다. 나란한 책갈피 사이는 그냥 걸어 지나갑니다. */
function pageUnder(row: int, x: int): int {
  const k = div(x, 4000);
  return x >= 0 && k < COLS && row >= 0 && row < ROWS && s[PAGE + row * COLS + k] !== 0 ? k : -1;
}
function pageStep(): void {
  s[SCROLL] += 76 + div(tick, 14);
  const fold = zeros(2);
  for (let p = 0; p < 2; p++) {
    s[PSAFE + p] = max(0, s[PSAFE + p] - 1);
    const was = s[PROW + p] - 1;
    const slot = was >= 0 ? div(s[PX + p], 4000) : 0;
    const dx = on(held(p, RIGHT)) - on(held(p, LEFT));
    s[PX + p] = clamp(s[PX + p] + dx * 330, 1000, 31000);
    if (was >= 0) {
      const here = pageUnder(was, s[PX + p]);
      // 파란 책갈피는 단단해서 ↓로 못 빠져나갑니다. 옆으로 걸어 나가야 합니다.
      if (here < 0) { s[PROW + p] = 0; s[PDY + p] = 0; s[PY + p] += 1; } else if (pressed(p, DOWN) && s[PAGE + was * COLS + here] === 2) { s[PROW + p] = 0; s[PDY + p] = 200; s[PY + p] += 100; }
      const now = s[PROW + p] === 0 ? -1 : div(s[PX + p], 4000);
      if (now !== slot && s[PAGE + was * COLS + slot] === 2) { fold[p] = was * COLS + slot + 1; }
    } else {
      s[PDY + p] = min(700, s[PDY + p] + 58);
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
    fold[p] = 0;
  }
  for (let p = 0; p < 2; p++) {
    const row = s[PROW + p] - 1;
    if (row >= 0) {
      const at = row * COLS + div(s[PX + p], 4000);
      if (s[PAGE + at] === 2) {
        s[CREAK + at] += 1;
        if (s[CREAK + at] >= FOLD) { s[PAGE + at] = 0; }
      }
      if (s[PAGE + at] === 3 && s[PSAFE + p] === 0) { fold[p] = at + 1; }
    }
  }
  for (let p = 0; p < 2; p++) {
    if (fold[p] > 0) { s[PAGE + fold[p] - 1] = 0; s[p] += 1; s[PSAFE + p] = 30; s[POUCH + p] = 1; }
  }
  for (let p = 0; p < 2; p++) {
    const row = s[PROW + p] - 1;
    if (row >= 0 && pageUnder(row, s[PX + p]) < 0) { s[PROW + p] = 0; s[PDY + p] = 0; s[PY + p] += 1; }
    const y = s[PY + p] - s[SCROLL];
    if (y < 500 || y > 16000) {
      s[p] += 1;
      let back = 0;
      while (back < ROWS - 1 && back * 3000 - s[SCROLL] < 6500) { back += 1; }
      const col = pageLane(p, back);
      s[PAGE + back * COLS + col] = 1; // 돌아올 자리는 늘 단단합니다.
      s[PROW + p] = back + 1;
      s[PY + p] = back * 3000;
      s[PX + p] = col * 4000 + 2000;
      s[PDY + p] = 0;
      s[PSAFE + p] = 36;
      s[POUCH + p] = 2;
    }
  }
  if (s[0] >= HEARTS || s[1] >= HEARTS) { finish(s[0], s[1], true); }
}

// ---- 7 문구 낚시 ----------------------------------------------------------------------------------------------
const SWING: int = 8; // 0~440
const SDIR: int = 10;
const ROD: int = 12;
const FMODE: int = 14; // 0 흔들림, 1 내려감, 2 올라옴
const LOAD: int = 16; // 물건 번호 + 1
const MISS: int = 18; // 겹쳐서 놓친 표시
const GOT: int = 20; // 방금 낚은 점수와 보이는 틱
const GOTAT: int = 22;
const ITEM: int = 24; // 16개 × [x, y, 종류, 다시 나올 틱(-1 끌려가는 중), 헤엄치는 빠르기]
const ITEMS: int = 16;
const IS: int = 5;
const WORTH: int[] = [0, 1, 3, 5, -2]; // 1 클립, 2 금색 집게, 3 지우개 물고기, 4 압정
const HEAVY: int[] = [820, 480, 230, 270, 330]; // 끌어 올리는 빠르기
const GRAB: int[] = [0, 800, 1000, 950, 750];
const SIN: int[] = [-914, -891, -866, -839, -809, -777, -743, -707, -669, -629, -588, -545, -500, -454, -407, -358, -309, -259, -208, -156, -105, -52, 0, 52, 105, 156, 208, 259, 309, 358, 407, 454, 500, 545, 588, 629, 669, 707, 743, 777, 809, 839, 866, 891, 914];
const COS: int[] = [407, 454, 500, 545, 588, 629, 669, 707, 743, 777, 809, 839, 866, 891, 914, 934, 951, 966, 978, 988, 995, 999, 1000, 999, 995, 988, 978, 966, 951, 934, 914, 891, 866, 839, 809, 777, 743, 707, 669, 629, 588, 545, 500, 454, 407];

/** 각도표 사이를 이어 읽습니다. at은 0~440(-66도~66도)입니다. */
function lean(table: int[], at: int): int {
  const k = min(43, div(at, 10));
  return table[k] + div((table[k + 1] - table[k]) * (at - k * 10), 10);
}
function fishStart(): void {
  for (let i = 0; i < 8; i++) {
    const kind = i < 3 ? 1 : i < 5 ? 2 : i === 5 ? 3 : 4;
    const x = 1800 + rnd(130) * 100;
    const y = kind === 1 ? 8200 + rnd(40) * 100 : 10500 + rnd(56) * 100;
    const v = kind === 1 ? 0 : kind === 3 ? 170 : 35 + rnd(30);
    fishPut(i * 2, x, y, kind, v);
    fishPut(i * 2 + 1, W * 100 - x, y, kind, -v);
  }
  s[SWING + 1] = 440;
  s[SDIR] = 1;
  s[SDIR + 1] = -1;
}
function fishPut(i: int, x: int, y: int, kind: int, v: int): void {
  const o = ITEM + i * IS;
  s[o] = x;
  s[o + 1] = y;
  s[o + 2] = kind;
  s[o + 3] = 0;
  s[o + 4] = v;
}
/** 물건의 높이: 헤엄치는 것은 위아래로 일렁입니다. */
function fishY(i: int, at: int): int {
  const o = ITEM + i * IS;
  if (s[o + 2] === 1) { return s[o + 1]; }
  const w = (at * (s[o + 2] === 3 ? 3 : 1) + div(i, 2) * 23) % 88;
  return s[o + 1] + SIN[w < 44 ? w : 88 - w];
}
function hookX(p: int, swing: int, rod: int): int { return (p === 0 ? 10500 : 21500) + div(lean(SIN, swing) * rod, 1000); }
function hookY(swing: int, rod: int): int { return 4000 + div(lean(COS, swing) * rod, 1000); }
function fishStep(): void {
  const grab = zeros(2);
  for (let i = 0; i < ITEMS; i++) {
    const o = ITEM + i * IS;
    if (s[o + 3] > 0) { s[o + 3] -= 1; }
    if (s[o + 3] === 0 && s[o + 4] !== 0) {
      s[o] += s[o + 4];
      // 지우개 물고기는 갈수록 빨라지고, 가끔 갑자기 되돌아갑니다.
      const fast = s[o + 2] === 3 ? 170 + div(tick, 20) : abs(s[o + 4]);
      let way = s[o + 4] > 0 ? 1 : -1;
      if (s[o + 2] === 3 && tick % 45 === div(i, 2) * 7 && rnd(3) === 0) { way = -way; }
      if (s[o] < 1200) { way = 1; }
      if (s[o] > 30800) { way = -1; }
      s[o + 4] = way * fast;
    }
  }
  for (let p = 0; p < 2; p++) {
    s[MISS + p] = max(0, s[MISS + p] - 1);
    s[GOTAT + p] = max(0, s[GOTAT + p] - 1);
    if (s[FMODE + p] === 0) {
      s[ROD + p] = 1200;
      s[SWING + p] += s[SDIR + p] * (11 + div(tick, 180));
      if (s[SWING + p] <= 0) { s[SWING + p] = 0; s[SDIR + p] = 1; }
      if (s[SWING + p] >= 440) { s[SWING + p] = 440; s[SDIR + p] = -1; }
      if (pressed(p, SPACE)) { s[FMODE + p] = 1; }
    } else if (s[FMODE + p] === 1) {
      s[ROD + p] += 560;
      const x = hookX(p, s[SWING + p], s[ROD + p]);
      const y = hookY(s[SWING + p], s[ROD + p]);
      for (let i = 0; i < ITEMS; i++) {
        const o = ITEM + i * IS;
        if (s[o + 3] === 0 && grab[p] === 0 && near(x - s[o], y - fishY(i, tick), GRAB[s[o + 2]])) { grab[p] = i + 1; }
      }
      if (x < 600 || x > 31400 || y > 17600) { s[FMODE + p] = 2; }
    } else {
      const load = s[LOAD + p];
      const kind = load > 0 ? s[ITEM + (load - 1) * IS + 2] : 0;
      s[ROD + p] -= HEAVY[kind];
      if (s[ROD + p] <= 1200) {
        s[ROD + p] = 1200;
        s[FMODE + p] = 0;
        if (load > 0) {
          s[p] = max(0, s[p] + WORTH[kind]);
          s[GOT + p] = WORTH[kind];
          s[GOTAT + p] = 30;
          const v = (rnd(2) === 0 ? 1 : -1) * (kind === 1 ? 0 : kind === 3 ? 170 : 35 + rnd(30));
          fishPut(load - 1, kind === 3 ? (v > 0 ? 1200 : 30800) : 1800 + rnd(284) * 100, kind === 1 ? 8200 + rnd(80) * 100 : 10500 + rnd(56) * 100, kind, v);
          s[ITEM + (load - 1) * IS + 3] = kind === 3 ? 100 : 50;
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
      if (grab[p] !== 0) { s[FMODE + p] = 2; s[LOAD + p] = grab[p]; s[ITEM + (grab[p] - 1) * IS + 3] = -1; }
    }
  }
}

// ---- 8 땅따먹기 -----------------------------------------------------------------------------------------------
const TRAIL: int = 16; // 그리는 중인 선의 길이
const LBEAT: int = 18;
const LCUT: int = 20; // 방금 선이 끊긴 표시
const LGO: int = 22; // 마지막에 실제로 움직인 방향 + 1
const LGAIN: int = 24; // 방금 넓힌 칸 수와 보이는 틱
const LGAINAT: int = 26;
const LAND: int = 32;
const PATH: int = 832;
const LW: int = 40;
const LH: int = 20;
const LPACE: int = 3;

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
    s[LGAINAT + p] = max(0, s[LGAINAT + p] - 1);
    steer(p);
  }
  s[LBEAT] += 1;
  if (s[LBEAT] < LPACE) { return; }
  s[LBEAT] = 0;
  const cell = zeros(2);
  const moved = zeros(2);
  const closing = zeros(2);
  for (let p = 0; p < 2; p++) {
    // 선을 그리는 중에 바로 뒤로 돌면 내 선을 밟으므로 받지 않습니다.
    steerTurn(p, s[TRAIL + p] === 0);
    const d = s[DIR + p];
    s[LGO + p] = 0;
    if (d < 4) {
      const x = clamp(s[HX + p] + DX4[d], 0, LW - 1);
      const y = clamp(s[HY + p] + DY4[d], 0, LH - 1);
      moved[p] = x !== s[HX + p] || y !== s[HY + p] ? 1 : 0;
      s[LGO + p] = moved[p] * (d + 1);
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
    if ((cut & (p + 1)) !== 0) { landErase(p); s[LCUT + p] = 20; }
  }
  for (let p = 0; p < 2; p++) {
    if (moved[p] === 1 && closing[p] === 0 && s[LAND + cell[p]] !== p + 1 && cell[0] !== cell[1]) { s[PATH + cell[p]] = p + 1; s[TRAIL + p] += 1; }
  }
  if (closed) {
    const before = zeros(2);
    before[0] = s[0];
    before[1] = s[1];
    landCount();
    for (let p = 0; p < 2; p++) {
      if (s[p] === 0) { landPatch(p); }
    }
    landCount();
    for (let p = 0; p < 2; p++) {
      if (closing[p] === 1) { s[LGAIN + p] = max(0, s[p] - before[p]); s[LGAINAT + p] = 30; }
    }
  }
}

// ---- 9 죄수의 딜레마 ------------------------------------------------------------------------------------------
// 따로 불려 간 두 사람이 사건 일곱 개를 치릅니다. 벽 너머로 말하기(거짓말 가능) → 침묵·자백 몰래 고르기 → 공개.
//   둘 다 침묵 1년씩 · 나만 자백 나는 석방, 상대는 상대의 증거만큼 · 둘 다 자백 2년 + 내 전과 1범마다 2년
// 증거는 나만 보이고, 두 사람이 1~7을 다른 순서로 한 번씩 받습니다. 모두 보이면 '몇 번 참고 그 뒤로 자백'이 정답이 되어
// 버립니다. 전과(자백한 횟수)가 없으면 늘 자백해서 적어도 비길 수 있습니다.
const EVID: int = 8; // 7사건 × 두 사람
const PICK: int = 22; // 1 침묵, 2 자백
const SAID: int = 24;
const GAIN: int = 26;
const PRIOR: int = 28;
const PAST: int = 30; // 7사건 × 두 사람이 고른 것
const TALK: int = 135;
const CHOOSE: int = 315;
const DEAL: int = 450;
const DEALS: int = 7;

function jailStart(): void {
  for (let p = 0; p < 2; p++) {
    for (let i = 0; i < DEALS; i++) { s[EVID + i * 2 + p] = i + 1; }
    for (let n = 1; n < DEALS; n++) {
      const i = DEALS - n;
      const k = rnd(i + 1);
      const card = s[EVID + i * 2 + p];
      s[EVID + i * 2 + p] = s[EVID + k * 2 + p];
      s[EVID + k * 2 + p] = card;
    }
  }
}
function jailYears(mine: int, theirs: int, evidence: int, prior: int): int {
  if (mine === 1) { return theirs === 1 ? 1 : evidence; }
  return theirs === 1 ? 0 : 2 + prior * 2;
}
/** 형량이 같으면 전과가 적은 쪽이 이깁니다. */
function jailRank(p: int): int { return s[p] * 10 + s[PRIOR + p]; }
function jailStep(): void {
  const turn = div(tick, DEAL);
  const at = tick % DEAL;
  if (at === 0) {
    for (let p = 0; p < 2; p++) { s[PICK + p] = 0; s[SAID + p] = 0; s[GAIN + p] = 0; }
  }
  if (at === TALK) {
    s[SAID] = sealValue[turn * 4] - 1;
    s[SAID + 1] = sealValue[turn * 4 + 1] - 1;
  }
  if (at === CHOOSE) {
    for (let p = 0; p < 2; p++) {
      s[PICK + p] = sealValue[turn * 4 + 2 + p] - 1 === 2 ? 2 : 1; // 못 고르면 묵비권
      s[PAST + turn * 2 + p] = s[PICK + p];
    }
    for (let p = 0; p < 2; p++) {
      s[GAIN + p] = jailYears(s[PICK + p], s[PICK + 1 - p], s[EVID + turn * 2 + p], s[PRIOR + p]);
      s[p] += s[GAIN + p];
    }
    for (let p = 0; p < 2; p++) { s[PRIOR + p] += on(s[PICK + p] === 2); }
  }
}

// ---- 10 몰래 만화책 -------------------------------------------------------------------------------------------
const TMODE: int = 8; // 0 칠판에 쓰는 중, 1 분필을 멈춤, 2 돌아봄
const TLEFT: int = 9;
const TFAKE: int = 10;
const CAUGHT: int = 12;
const RUN: int = 14; // 이어서 읽은 틱
const PAGES: int = 60; // 한 쪽
const LOST: int = 240;

function comicStart(): void { s[TLEFT] = 75; }
/** 이어 읽을수록 빨리 넘깁니다: 1~4배. */
function comicSpeed(p: int): int { return 1 + min(3, div(s[RUN + p], 36)); }
function comicTeacher(): void {
  s[TLEFT] -= 1;
  if (s[TLEFT] > 0) { return; }
  if (s[TMODE] === 0) {
    // 진짜와 속임수의 시작은 똑같습니다. 멈추는 시간은 갈수록 짧아져 끝에는 0.2~0.5초입니다.
    s[TMODE] = 1;
    s[TFAKE] = on(tick > 200 && rnd(100) < 32);
    s[TLEFT] = max(6, 20 - div(tick, 90)) + rnd(10);
  } else if (s[TMODE] === 1 && s[TFAKE] === 0) {
    s[TMODE] = 2;
    s[TLEFT] = 24 + rnd(34);
  } else {
    s[TMODE] = 0;
    // 가끔 돌아서자마자 다시 봅니다.
    s[TLEFT] = tick > 300 && rnd(100) < 30 ? 12 + rnd(10) : 45 + rnd(75);
  }
}
function comicStep(): void {
  comicTeacher();
  for (let p = 0; p < 2; p++) {
    s[CAUGHT + p] = max(0, s[CAUGHT + p] - 1);
    if (held(p, SPACE) && s[CAUGHT + p] === 0) {
      if (s[TMODE] === 2) {
        s[p] = max(0, s[p] - LOST);
        s[CAUGHT + p] = 50;
        s[RUN + p] = 0;
      } else {
        s[p] += comicSpeed(p);
        s[RUN + p] += 1;
      }
    } else {
      s[RUN + p] = 0;
    }
  }
}

// ---- 11 청소 당번 ---------------------------------------------------------------------------------------------
// 펫 여섯 마리를 세 구역에 몰래 나눠 보냅니다. 더 많이 보낸 쪽이 그 구역의 먼지를 다 치우고, 같으면 다음 차례에 쌓입니다.
const DUST: int = 8; // 구역 셋의 먼지
const PUT: int = 12; // 사람 × 구역에 보낸 펫
const TOOK: int = 18; // 구역을 차지한 사람 1/2, 3 비김
const CREW: int = 6;
const SEND: int = 225;
const SHIFT: int = 330;
const SHIFTS: int = 6;

function cleanDust(turn: int): void {
  // 가장 큰 구역도 나머지 둘을 합친 것보다 작습니다. 그래야 한 곳에 다 보내는 배치가 늘 이기지 않습니다.
  // 비긴 구역의 먼지는 세 구역에 고루 날려 다음 차례에 얹힙니다.
  let left = 0;
  for (let i = 0; i < 3; i++) { left += s[TOOK + i] === 3 ? s[DUST + i] : 0; }
  const least = 3 + rnd(3) + div(turn, 2) + div(left + 2, 3);
  const first = rnd(3);
  const way = rnd(2) + 1;
  for (let i = 0; i < 3; i++) { s[DUST + (first + i * way) % 3] = least + div(i * 3, 2); }
}
function cleanStart(): void { cleanDust(0); }
function cleanStep(): void {
  const turn = div(tick, SHIFT);
  const at = tick % SHIFT;
  if (at === 0 && turn > 0) {
    cleanDust(turn);
    for (let i = 0; i < 3; i++) { s[TOOK + i] = 0; }
  }
  if (at !== SEND) { return; }
  for (let p = 0; p < 2; p++) {
    const v = max(0, sealValue[turn * 2 + p] - 1);
    const a = v % 7;
    const b = div(v, 7) % 7;
    const c = div(v, 49) % 7;
    const fair = a + b + c <= CREW;
    s[PUT + p * 3] = fair ? a : 0;
    s[PUT + p * 3 + 1] = fair ? b : 0;
    s[PUT + p * 3 + 2] = fair ? c : 0;
  }
  for (let i = 0; i < 3; i++) {
    const more = s[PUT + i] - s[PUT + 3 + i];
    s[TOOK + i] = more > 0 ? 1 : more < 0 ? 2 : 3;
    if (more !== 0) { s[more > 0 ? 0 : 1] += s[DUST + i]; }
  }
}

// ---- 12 기억력 대결 -------------------------------------------------------------------------------------------
const SPOT: int = 8; // 문구 8개가 놓인 칸 (0~11)
const ANSWER: int = 16;
const HANDED: int = 18; // 제출한 틱 + 1, 아직이면 0
const DUE: int = 20; // 답을 여는 틱
const THINGS: int = 8;
const SPOTS: int = 12;
const VIEW: int = 180;
const PLACE: int = 1200;
const SHOWN: int = 110;

function memoryStart(): void {
  const used = zeros(SPOTS);
  for (let i = 0; i < THINGS; i++) {
    let k = rnd(SPOTS);
    while (used[k] !== 0) { k = (k + 1) % SPOTS; }
    used[k] = 1;
    s[SPOT + i] = k;
  }
  s[DUE] = VIEW + PLACE;
}
/** 다 놓았다고 냈습니다. 둘 다 내면 기다리지 않고 답을 엽니다. */
function memoryHand(p: int): void {
  if (tick < VIEW || s[HANDED + p] > 0 || tick >= s[DUE]) { return; }
  s[HANDED + p] = tick + 1;
  if (s[HANDED + 1 - p] > 0) { s[DUE] = min(s[DUE], tick + 15); }
}
/** 답은 문구마다 칸 + 1(안 놓았으면 0)을 13진수로 묶은 수입니다. */
function memoryRight(answer: int): int {
  let right = 0;
  let rest = answer;
  for (let i = 0; i < THINGS; i++) {
    if (rest % 13 === s[SPOT + i] + 1) { right += 1; }
    rest = div(rest, 13);
  }
  return right;
}
/** 맞힌 수가 같으면 먼저 낸 쪽이 이깁니다. */
function memoryRank(p: int): int { return s[p] * 4096 + (s[HANDED + p] > 0 ? 4000 - s[HANDED + p] : 0); }
function memoryStep(): void {
  if (tick === s[DUE]) {
    for (let p = 0; p < 2; p++) {
      s[ANSWER + p] = sealValue[p] - 1;
      s[p] = memoryRight(s[ANSWER + p]);
    }
  }
  if (tick === s[DUE] + SHOWN) { finish(memoryRank(0), memoryRank(1), false); }
}

// ---- 13 종이비행기 착륙 ---------------------------------------------------------------------------------------
const WIND: int = 8;
const AIM: int = 13; // 차례마다 표적의 기준 위치
const AX: int = 18;
const AY: int = 20;
const ADX: int = 22;
const ADY: int = 24;
const FLY: int = 26; // 0 대기, 1 나는 중, 2 내림
const OFF: int = 28;
const SENT: int = 30; // 이번 차례의 각도와 힘 (공개 뒤)
const SILL: int = 15600;
const TOSS: int = 11700; // 던지는 높이
const THROW: int = 210;
const JUDGE: int = 322;
const FLIGHTS: int = 348;
const THROWS: int = 5;
const BULL: int = 500; // 이 안이면 명중
const SWAY: int[] = [0, 12, 22, 30, 36];

function planeStart(): void {
  for (let i = 0; i < THROWS; i++) {
    const w = 1 + rnd(2 + i);
    s[WIND + i] = rnd(2) === 0 ? w : -min(w, 4);
    s[AIM + i] = 165 + rnd(s[WIND + i] < -2 ? 45 : 85);
  }
}
/** 표적은 첫 차례에는 가만히 있고, 갈수록 크게 오갑니다. */
function planeTarget(at: int): int {
  const turn = min(THROWS - 1, div(at, FLIGHTS));
  const phase = at % FLIGHTS % 120;
  const swing = phase < 60 ? phase - 30 : 90 - phase;
  return s[AIM + turn] * 100 + div(swing * SWAY[turn] * 100, 30);
}
function planeRight(aim: int): int { return div(div(aim, 128) * 7 * lean(COS, 220 + div(aim % 128 * 10, 3)), 1000); }
function planeUp(aim: int): int { return div(div(aim, 128) * -7 * lean(SIN, 220 + div(aim % 128 * 10, 3)), 1000); }
function planeStep(): void {
  const turn = div(tick, FLIGHTS);
  const at = tick % FLIGHTS;
  if (at === 0) {
    for (let p = 0; p < 2; p++) { s[FLY + p] = 0; s[OFF + p] = 0; s[AX + p] = 2600; s[AY + p] = TOSS; s[SENT + p] = 0; }
  }
  if (at === THROW) {
    for (let p = 0; p < 2; p++) {
      const v = sealValue[turn * 2 + p] - 1;
      s[FLY + p] = 1;
      s[SENT + p] = v;
      s[ADX + p] = planeRight(v);
      s[ADY + p] = planeUp(v);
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
  if (at === JUDGE) {
    // 가까운 쪽이 1점, 한가운데에 꽂으면 누구든 1점 더.
    if (s[OFF] < s[OFF + 1]) { s[0] += 1; }
    if (s[OFF + 1] < s[OFF]) { s[1] += 1; }
    for (let p = 0; p < 2; p++) { s[p] += on(s[OFF + p] <= BULL); }
  }
}

// ---- 14 포스터 수선 -------------------------------------------------------------------------------------------
// 찢어진 선은 2칸 간격의 점들입니다: 큰 줄기 STEM개, 갈라진 가지 TWIG개. 테이프 롤을 방향키로 끌고 다니며 붙입니다.
const TX: int = 8; // 1/100칸
const TY: int = 10;
const TVX: int = 12;
const TVY: int = 14;
const TAPE: int = 16;
const STRIPS: int = 18; // 붙인 자국의 수
const MENDED: int = 20;
const HIDDEN: int = 22;
const STUCK: int = 24; // 마지막 자국 뒤로 움직인 거리
const TEAR: int = 32; // 점마다 x, y
const COVER: int = 392; // 점마다 덮은 사람 비트
const WORD: int = 572; // 글자 8개의 x, y, 가린 사람 비트
const STRIP: int = 600; // 사람마다 자국 320개 (x + y × 256)
const STEM: int = 120;
const TWIG: int = 34;
const WORDS: int = 8;
const TAPES: int = 37000;
const MARKS: int = 320;

function posterStart(): void {
  let x = 900;
  let y = 5000 + rnd(4000);
  let tilt = 220;
  let bend = 0;
  for (let i = 0; i < STEM + TWIG; i++) {
    if (i === STEM) {
      // 가지는 큰 줄기 가운데에서 넓은 쪽으로 갈라집니다.
      const from = 50 + rnd(24);
      x = s[TEAR + from * 2] * 100;
      y = s[TEAR + from * 2 + 1] * 100;
      tilt = 120 + rnd(200);
      bend = y < 7000 ? 1 : -1;
    }
    const twig = i >= STEM;
    s[TEAR + i * 2] = div(x, 100);
    s[TEAR + i * 2 + 1] = div(y, 100);
    if (i % 9 === 0 && !twig) { bend = rnd(9) - 4; }
    if (!twig) {
      if (y < 2200) { bend = 4; }
      if (y > 11800) { bend = -4; }
      tilt = clamp(tilt + bend * 9 + rnd(21) - 10, 20, 420);
      // 곧게 뻗어도 종이 안에서 끝나는 간격입니다.
      x += div(lean(COS, tilt) * 10, 64);
      y += div(lean(SIN, tilt) * 10, 64);
    } else {
      tilt = clamp(tilt + rnd(61) - 30, 40, 400);
      x = clamp(x + div(lean(SIN, tilt), 5), 600, 19400);
      y = clamp(y + bend * div(lean(COS, tilt), 5), 600, 13400);
    }
  }
  for (let i = 0; i < WORDS; i++) {
    // 글자는 찢어진 선 바로 위아래에 번갈아 있습니다.
    const at = TEAR + (9 + i * 15) * 2;
    s[WORD + i * 3] = s[at];
    s[WORD + i * 3 + 1] = clamp(s[at + 1] + (i % 2 === 0 ? -1 : 1) * (11 + rnd(3)), 7, 133);
  }
  for (let p = 0; p < 2; p++) {
    s[TX + p] = s[TEAR] * 100;
    s[TY + p] = s[TEAR + 1] * 100;
    s[TAPE + p] = TAPES;
    s[STUCK + p] = 999;
  }
}
function posterStick(p: int): void {
  const n = s[STRIPS + p];
  if (n >= MARKS) { return; }
  const x = div(s[TX + p], 100);
  const y = div(s[TY + p], 100);
  s[STRIP + p * MARKS + n] = x + y * 256;
  s[STRIPS + p] = n + 1;
  s[STUCK + p] = 0;
  for (let i = 0; i < STEM + TWIG; i++) {
    if ((s[COVER + i] & (p + 1)) === 0 && near(x - s[TEAR + i * 2], y - s[TEAR + i * 2 + 1], 3)) { s[COVER + i] = s[COVER + i] | (p + 1); s[MENDED + p] += 1; }
  }
  for (let i = 0; i < WORDS; i++) {
    const w = WORD + i * 3;
    if ((s[w + 2] & (p + 1)) === 0 && abs(x - s[w]) < 7 && abs(y - s[w + 1]) < 7) { s[w + 2] = s[w + 2] | (p + 1); s[HIDDEN + p] += 1; }
  }
}
function posterStep(): void {
  for (let p = 0; p < 2; p++) {
    const stick = held(p, SPACE) && s[TAPE + p] > 0;
    // 붙일 때는 천천히, 들고 옮길 때는 빨리. 방향을 바꾸면 조금 미끄러집니다.
    let speed = stick ? 72 : 170;
    const dx = on(held(p, RIGHT)) - on(held(p, LEFT));
    const dy = on(held(p, DOWN)) - on(held(p, UP));
    if (dx !== 0 && dy !== 0) { speed = div(speed * 7, 10); }
    s[TVX + p] += div((dx * speed - s[TVX + p]) * 3, 10);
    s[TVY + p] += div((dy * speed - s[TVY + p]) * 3, 10);
    if (dx === 0 && abs(s[TVX + p]) < 4) { s[TVX + p] = 0; }
    if (dy === 0 && abs(s[TVY + p]) < 4) { s[TVY + p] = 0; }
    s[TX + p] = clamp(s[TX + p] + s[TVX + p], 300, 19700);
    s[TY + p] = clamp(s[TY + p] + s[TVY + p], 300, 13700);
    if (stick) {
      const gone = isqrt(s[TVX + p] * s[TVX + p] + s[TVY + p] * s[TVY + p]);
      s[TAPE + p] = max(0, s[TAPE + p] - gone);
      s[STUCK + p] += gone;
      if (s[STUCK + p] >= 150) { posterStick(p); }
    } else {
      s[STUCK + p] = 999;
    }
    // 0.1점 단위: 고친 만큼에서 가린 글자마다 5점을 빼고, 거의 다 고쳤으면 아낀 테이프를 조금 더합니다.
    s[p] = max(0, div(s[MENDED + p] * 1000, STEM + TWIG) - s[HIDDEN + p] * 50 + (s[MENDED + p] > 120 ? div(s[TAPE + p], 600) : 0));
  }
  if (s[TAPE] === 0 && s[TAPE + 1] === 0) { finish(s[0], s[1], false); }
}

// ---- 15 펫 출석 체크 ------------------------------------------------------------------------------------------
const FIRST: int = 8; // 차례마다 처음 인원
const CLASS: int = 12;
const RIGHTS: int = 16; // 차례마다 정답
const COUNTED: int = 20;
const USED: int = 22; // 답을 내는 데 걸린 틱의 합
const WALK: int = 24; // 4차례 × 14마리 × [나오는 틱, 방향 1/-1, 목도리]
const WALKERS: int = 14;
const ROLL: int = 600;
const ASK: int = 400; // 여기서부터 답할 시간
const CALL: int = 520;
const ROLLS: int = 4;

function rollCrowd(turn: int): int { return 8 + turn * 2; }
/** 문에서 화면 끝까지 걷는 틱. */
function rollPace(turn: int): int { return 84 - turn * 8; }
function rollStart(): void {
  for (let r = 0; r < ROLLS; r++) {
    s[FIRST + r] = 3 + rnd(5);
    s[CLASS + r] = rnd(3);
    let inside = s[FIRST + r];
    const gap = div(ASK - 60 - rollPace(r), rollCrowd(r));
    for (let i = 0; i < WALKERS; i++) {
      const o = WALK + (r * WALKERS + i) * 3;
      const mine = rnd(100) < 60;
      s[o] = i < rollCrowd(r) ? 50 + i * gap + rnd(div(gap, 2)) : 9999;
      s[o + 1] = rnd(2) === 0 || inside < 2 ? 1 : -1;
      s[o + 2] = mine ? s[CLASS + r] : (s[CLASS + r] + 1 + rnd(2)) % 3;
      if (mine && i < rollCrowd(r)) { inside += s[o + 1]; }
    }
    s[RIGHTS + r] = inside;
  }
}
function rollStep(): void {
  const turn = div(tick, ROLL);
  if (tick % ROLL !== CALL) { return; }
  for (let p = 0; p < 2; p++) {
    const v = max(0, sealValue[turn * 2 + p] - 1);
    s[COUNTED + p] = v % 64;
    s[USED + p] += min(CALL - ASK, div(v, 64));
    s[p] += abs(s[COUNTED + p] - s[RIGHTS + turn]);
  }
}
/** 오차가 같으면 답을 빨리 낸 쪽이 이깁니다. */
function rollRank(p: int): int { return s[p] * 1024 + s[USED + p]; }

// ---- 16 지우개 따먹기 -----------------------------------------------------------------------------------------
const RUBS: int = 3;
const EX: int = 8; // 사람 2 × 지우개 3
const EY: int = 14;
const EDX: int = 20;
const EDY: int = 26;
const EOUT: int = 32; // 떨어진 뒤 지난 틱, 책상 위에 있으면 0
const EPICK: int = 38; // 고른 지우개
const EAIM: int = 40; // 방향(도). 오른쪽이 0이고 시계 방향으로 늡니다
const ETURN: int = 42;
const ECLOCK: int = 43; // 이번 차례에 남은 틱
const EMOVE: int = 44; // 튕긴 뒤 지난 틱, 겨누는 중이면 0
const ECHARGE: int = 45; // 힘을 모은 틱
const EHOLD: int = 46; // 좌우 키를 누르고 있는 틱
const EHIT: int = 48; // 마지막으로 부딪힌 자리(x, y)와 틱
const ELAY: int = 51;
const FLICK: int = 240; // 한 차례
const DESKL: int = 4000;
const DESKR: int = 28000;
const DESKT: int = 3700;
const DESKB: int = 17100;
const RUBBER: int = 800; // 반지름
const MUG: int = 1000;
const GRIP: int = 28; // 한 틱에 줄어드는 빠르기
const SNAP: int = 6; // 힘 1마다 더하는 빠르기
const MUGX: int[] = [160, 0, 160, 160, 56, 264, 0, 0]; // 책상 넷 × 컵 둘
const MUGY: int[] = [104, 0, 58, 150, 104, 104, 0, 0];

function rubberStart(): void {
  s[ETURN] = rnd(2);
  s[ECLOCK] = FLICK;
  s[EPICK] = 1;
  s[EPICK + 1] = 1;
  s[EAIM + 1] = 180;
  s[ELAY] = rnd(4);
  // 두 사람의 지우개를 번갈아 둥글게 섞어 놓습니다. 편을 갈라 놓으면 먼저 튕긴 쪽이 되받아칠 자리를 내주어 불리합니다.
  for (let i = 0; i < RUBS; i++) {
    const x = (i === 1 ? 9000 : 19500) + rnd(13) * 100 - 600;
    const y = 6600 + i * 3800 + rnd(13) * 100 - 600;
    for (let p = 0; p < 2; p++) {
      s[EX + p * RUBS + i] = p === 0 ? x : W * 100 - x;
      s[EY + p * RUBS + i] = y;
    }
  }
}
/** 방향의 가로·세로(1000이 1). 좌우로 뒤집어도 값이 정확히 같습니다. */
function sideways(deg: int): int {
  const q = div((deg + 45) % 360, 90);
  const r = (deg + 45) % 90 - 45;
  const k = 22 + div(abs(r), 3);
  const rest = abs(r) % 3;
  const c = COS[k] + div((COS[k + 1] - COS[k]) * rest, 3);
  const n = (r < 0 ? -1 : 1) * (SIN[k] + div((SIN[k + 1] - SIN[k]) * rest, 3));
  return q === 0 ? c : q === 1 ? -n : q === 2 ? -c : n;
}
function downward(deg: int): int { return sideways((deg + 270) % 360); }
/** 힘은 0에서 100까지 찼다가 다시 줄어듭니다. */
function gauge(charge: int): int { const c = charge % 50; return (c <= 25 ? c : 50 - c) * 4; }
function rubberStep(): void {
  for (let k = 0; k < RUBS * 2; k++) { s[EOUT + k] += on(s[EOUT + k] > 0); }
  for (let p = 0; p < 2; p++) { rubberAim(p); }
  if (s[EMOVE] > 0) { rubberSlide(); return; }
  const now = s[ETURN];
  s[ECLOCK] -= 1;
  if (s[ECHARGE] > 0) {
    if (held(now, SPACE) && s[ECLOCK] > 0) { s[ECHARGE] += 1; } else {
      const k = now * RUBS + s[EPICK + now];
      const v = 250 + gauge(s[ECHARGE]) * SNAP;
      s[EDX + k] = div(v * sideways(s[EAIM + now]), 1000);
      s[EDY + k] = div(v * downward(s[EAIM + now]), 1000);
      s[ECHARGE] = 0;
      s[EMOVE] = 1;
    }
  } else if (pressed(now, SPACE)) { s[ECHARGE] = 1; } else if (s[ECLOCK] <= 0) { rubberNext(); }
}
/** 고르고 겨누기는 상대 차례에도 됩니다. 힘을 모으는 동안에는 그대로 멈춥니다. */
function rubberAim(p: int): void {
  const mine = p * RUBS;
  if (s[EOUT + mine + s[EPICK + p]] > 0) {
    for (let i = 0; i < RUBS; i++) {
      if (s[EOUT + mine + s[EPICK + p]] > 0) { s[EPICK + p] = i; }
    }
  }
  if (s[ETURN] === p && s[ECHARGE] > 0) { return; }
  if (pressed(p, UP)) { rubberPick(p, -1); }
  if (pressed(p, DOWN)) { rubberPick(p, 1); }
  const way = on(held(p, RIGHT)) - on(held(p, LEFT));
  s[EHOLD + p] = way === 0 ? 0 : s[EHOLD + p] + 1;
  const h = s[EHOLD + p];
  s[EAIM + p] = (s[EAIM + p] + way * (h === 1 ? 1 : h < 8 ? 0 : h < 18 ? 2 : 4) + 360) % 360;
}
/** 화면에서 바로 위(-1)나 아래(1)에 있는 내 지우개. 끝이면 반대쪽 끝으로 갑니다. */
function rubberPick(p: int, way: int): void {
  const mine = EY + p * RUBS;
  const now = s[mine + s[EPICK + p]];
  let best = s[EPICK + p];
  let far = 99999;
  for (let i = 0; i < RUBS; i++) {
    let gap = (s[mine + i] - now) * way;
    if (gap <= 0) { gap += 40000; }
    if (s[EOUT + p * RUBS + i] === 0 && i !== s[EPICK + p] && gap < far) { best = i; far = gap; }
  }
  s[EPICK + p] = best;
}
function rubberNext(): void {
  for (let k = 0; k < RUBS * 2; k++) { s[EDX + k] = 0; s[EDY + k] = 0; }
  s[EMOVE] = 0;
  s[ETURN] = 1 - s[ETURN];
  s[ECLOCK] = FLICK;
}
function rubberHit(x: int, y: int): void {
  s[EHIT] = x;
  s[EHIT + 1] = y;
  s[EHIT + 2] = tick;
}
function rubberSlide(): void {
  s[EMOVE] += 1;
  for (let half = 0; half < 2; half++) {
    for (let k = 0; k < RUBS * 2; k++) {
      if (s[EOUT + k] < 14) { s[EX + k] += div(s[EDX + k], 2); s[EY + k] += div(s[EDY + k], 2); }
    }
    for (let a = 0; a < RUBS * 2; a++) {
      for (let b = a + 1; b < RUBS * 2; b++) {
        if (s[EOUT + a] === 0 && s[EOUT + b] === 0) { rubberBump(a, b); }
      }
      if (s[EOUT + a] === 0) { rubberMug(a); }
    }
  }
  let moving = false;
  for (let k = 0; k < RUBS * 2; k++) {
    const v = isqrt(s[EDX + k] * s[EDX + k] + s[EDY + k] * s[EDY + k]);
    if (v <= GRIP) { s[EDX + k] = 0; s[EDY + k] = 0; } else {
      s[EDX + k] -= div(s[EDX + k] * GRIP, v);
      s[EDY + k] -= div(s[EDY + k] * GRIP, v);
      moving = moving || s[EOUT + k] < 14;
    }
    if (s[EOUT + k] === 0 && (s[EX + k] < DESKL || s[EX + k] > DESKR || s[EY + k] < DESKT || s[EY + k] > DESKB)) {
      s[EOUT + k] = 1;
      s[k < RUBS ? 1 : 0] += 1;
      moving = true;
    }
  }
  if (s[0] === RUBS || s[1] === RUBS) { finish(s[0], s[1], false); } else if (!moving) { rubberNext(); }
}
/** 두 지우개가 부딪히면 마주 보는 방향의 빠르기를 거의 다 주고받습니다. */
function rubberBump(a: int, b: int): void {
  const dx = s[EX + b] - s[EX + a];
  const dy = s[EY + b] - s[EY + a];
  if (abs(dx) >= RUBBER * 2 || abs(dy) >= RUBBER * 2) { return; }
  const far = max(1, isqrt(dx * dx + dy * dy));
  if (far >= RUBBER * 2) { return; }
  const push = div((s[EDX + a] - s[EDX + b]) * dx + (s[EDY + a] - s[EDY + b]) * dy, far);
  if (push > 0) {
    const jx = div(div(push * 90, 100) * dx, far);
    const jy = div(div(push * 90, 100) * dy, far);
    s[EDX + a] -= jx;
    s[EDY + a] -= jy;
    s[EDX + b] += jx;
    s[EDY + b] += jy;
    rubberHit(s[EX + a] + div(dx, 2), s[EY + a] + div(dy, 2));
  }
  const over = div(RUBBER * 2 - far + 1, 2);
  s[EX + a] -= div(dx * over, far);
  s[EY + a] -= div(dy * over, far);
  s[EX + b] += div(dx * over, far);
  s[EY + b] += div(dy * over, far);
}
function rubberMug(k: int): void {
  for (let i = 0; i < 2; i++) {
    const mx = MUGX[s[ELAY] * 2 + i] * 100;
    const dx = s[EX + k] - mx;
    const dy = s[EY + k] - MUGY[s[ELAY] * 2 + i] * 100;
    if (mx > 0 && abs(dx) < RUBBER + MUG && abs(dy) < RUBBER + MUG) {
      const far = max(1, isqrt(dx * dx + dy * dy));
      if (far < RUBBER + MUG) {
        const push = div(s[EDX + k] * dx + s[EDY + k] * dy, far);
        if (push < 0) {
          s[EDX + k] -= div(div(push * 18, 10) * dx, far);
          s[EDY + k] -= div(div(push * 18, 10) * dy, far);
          rubberHit(s[EX + k] - div(dx * RUBBER, far), s[EY + k] - div(dy * RUBBER, far));
        }
        s[EX + k] += div(dx * (RUBBER + MUG - far), far);
        s[EY + k] += div(dy * (RUBBER + MUG - far), far);
      }
    }
  }
}

// ---- 17 책장 정리 ---------------------------------------------------------------------------------------------
const BKKIND: int = 8; // 떨어지는 묶음의 종류
const BKTURN: int = 10;
const BKX: int = 12;
const BKY: int = 14;
const BKFALL: int = 16;
const BKLAND: int = 18; // 바닥에 닿아 있던 틱
const BKWAY: int = 20; // 옆으로 가는 방향
const BKSLIDE: int = 22; // 그 방향으로 누르고 있는 틱
const BKNEXT: int = 24;
const BKCOMBO: int = 26;
const BKFLASH: int = 28; // 다 찬 줄이 빛나는 남은 틱
const BKGIVE: int = 30; // 이번 틱에 보낼 줄
const BKMOVES: int = 32; // 바닥에서 버틴 횟수
const BKFULL: int = 34; // 책장이 넘침
const BKGOT: int = 36; // 받은 묶음 수
const BKROSE: int = 38; // 마지막으로 밀려 올라간 틱 + 1
const BKSENT: int = 40; // 마지막으로 보낸 줄 수와 틱
const BKQUEUE: int = 48; // 사람마다 8칸: 곧 올라올 줄
const BKDUE: int = 64;
const BKBAG: int = 80;
const BKBAGS: int = 280;
const BKHOLE: int = 360;
const BKGRID: int = 424; // 사람 2 × 20줄 × 10칸, 위의 두 줄은 화면 밖
const SHELFW: int = 10;
const SHELFH: int = 20;
const BOOKS: int[] = [0, 1, 1, 1, 2, 1, 3, 1, 0, 0, 1, 0, 0, 1, 1, 1, 1, 0, 0, 1, 1, 1, 2, 1, 1, 0, 2, 0, 0, 1, 1, 1, 0, 0, 1, 0, 1, 1, 2, 1, 0, 0, 0, 1, 1, 1, 2, 1, 2, 0, 0, 1, 1, 1, 2, 1]; // 일곱 묶음 × 네 칸의 (x, y)
const BOOKSIZE: int[] = [4, 2, 3, 3, 3, 3, 3];
const BKPACE: int[] = [20, 15, 11, 8, 5, 3]; // 20초마다 빨라짐
const GIFT: int[] = [0, 1, 2, 4, 6]; // 한 번에 꽂은 줄 → 상대에게 가는 줄
const NUDGEX: int[] = [0, -1, 1, 0, -2, 2];
const NUDGEY: int[] = [0, 0, 0, -1, 0, 0];

function booksStart(): void {
  for (let i = 0; i < BKBAGS; i++) { s[BKBAG + i] = i % 7; }
  for (let i = 0; i < BKBAGS; i++) {
    const j = i + rnd(7 - i % 7);
    const other = s[BKBAG + j];
    s[BKBAG + j] = s[BKBAG + i];
    s[BKBAG + i] = other;
  }
  for (let i = 0; i < 64; i++) { s[BKHOLE + i] = rnd(SHELFW); }
  for (let p = 0; p < 2; p++) { booksNext(p); }
}
/** 돌린 묶음의 i번째 칸: x + y × 4. */
function bookCell(kind: int, turn: int, i: int): int {
  let x = BOOKS[kind * 8 + i * 2];
  let y = BOOKS[kind * 8 + i * 2 + 1];
  for (let t = 0; t < turn; t++) {
    const old = x;
    x = BOOKSIZE[kind] - 1 - y;
    y = old;
  }
  return x + y * 4;
}
function booksFit(p: int, turn: int, x: int, y: int): boolean {
  for (let i = 0; i < 4; i++) {
    const c = bookCell(s[BKKIND + p], turn, i);
    const cx = x + c % 4;
    const cy = y + div(c, 4);
    if (cx < 0 || cx >= SHELFW || cy >= SHELFH) { return false; }
    if (cy >= 0 && s[BKGRID + (p * SHELFH + cy) * SHELFW + cx] !== 0) { return false; }
  }
  return true;
}
/** 지금 놓으면 내려앉을 줄. */
function booksFloor(p: int): int {
  let y = s[BKY + p];
  while (booksFit(p, s[BKTURN + p], s[BKX + p], y + 1)) { y += 1; }
  return y;
}
function booksRowFull(p: int, y: int): boolean {
  for (let x = 0; x < SHELFW; x++) {
    if (s[BKGRID + (p * SHELFH + y) * SHELFW + x] === 0) { return false; }
  }
  return true;
}
function booksNext(p: int): void {
  const kind = s[BKBAG + s[BKNEXT + p] % BKBAGS];
  s[BKNEXT + p] += 1;
  s[BKKIND + p] = kind;
  s[BKTURN + p] = 0;
  s[BKX + p] = div(SHELFW - BOOKSIZE[kind], 2);
  s[BKY + p] = 0;
  s[BKFALL + p] = 0;
  s[BKLAND + p] = 0;
  s[BKMOVES + p] = 0;
  if (!booksFit(p, 0, s[BKX + p], 0)) { s[BKFULL + p] = 1; } else if (booksFit(p, 0, s[BKX + p], 1)) { s[BKY + p] = 1; }
}
function booksStep(): void {
  for (let p = 0; p < 2; p++) { booksHand(p); }
  // 같은 틱에 보낸 것은 두 사람을 다 움직인 뒤에 주고받아 순서가 승부에 끼지 않습니다.
  for (let p = 0; p < 2; p++) {
    if (s[BKGIVE + p] > 0) {
      let slot = (1 - p) * 8;
      while (slot % 8 < 7 && s[BKQUEUE + slot] > 0) { slot += 1; }
      s[BKQUEUE + slot] += s[BKGIVE + p];
      s[BKDUE + slot] = tick + 30;
      s[BKSENT + p] = s[BKGIVE + p];
      s[BKSENT + 2 + p] = tick;
      s[BKGIVE + p] = 0;
    }
  }
  if (s[BKFULL] + s[BKFULL + 1] > 0) { finish(s[BKFULL], s[BKFULL + 1], true); }
}
function booksHand(p: int): void {
  if (pressed(p, RIGHT)) { s[BKWAY + p] = 1; s[BKSLIDE + p] = 0; }
  if (pressed(p, LEFT)) { s[BKWAY + p] = -1; s[BKSLIDE + p] = 0; }
  if (!held(p, s[BKWAY + p] === 1 ? RIGHT : LEFT)) {
    s[BKWAY + p] = on(held(p, RIGHT)) - on(held(p, LEFT));
    s[BKSLIDE + p] = 0;
  }
  const slid = s[BKSLIDE + p];
  s[BKSLIDE + p] += on(s[BKWAY + p] !== 0);
  if (s[BKFLASH + p] > 0) {
    s[BKFLASH + p] -= 1;
    if (s[BKFLASH + p] === 0) { booksClose(p); booksNext(p); }
    return;
  }
  if (s[BKWAY + p] !== 0 && (slid === 0 || slid >= 5) && booksFit(p, s[BKTURN + p], s[BKX + p] + s[BKWAY + p], s[BKY + p])) {
    s[BKX + p] += s[BKWAY + p];
    booksTouch(p);
  }
  if (pressed(p, UP)) { booksTurn(p); }
  if (pressed(p, SPACE)) { s[BKY + p] = booksFloor(p); booksPut(p); return; }
  if (booksFit(p, s[BKTURN + p], s[BKX + p], s[BKY + p] + 1)) {
    s[BKFALL + p] += 1;
    if (held(p, DOWN) || s[BKFALL + p] >= BKPACE[min(5, div(tick, 600))]) { s[BKY + p] += 1; s[BKFALL + p] = 0; s[BKLAND + p] = 0; }
  } else {
    s[BKLAND + p] += 1;
    if (s[BKLAND + p] >= 15) { booksPut(p); }
  }
}
/** 바닥에 닿은 뒤에도 움직이면 조금 더 기다려 줍니다(열두 번까지). */
function booksTouch(p: int): void {
  if (s[BKLAND + p] > 0 && s[BKMOVES + p] < 12) { s[BKLAND + p] = 0; s[BKMOVES + p] += 1; }
}
function booksTurn(p: int): void {
  const turn = (s[BKTURN + p] + 1) % 4;
  for (let i = 0; i < 6; i++) {
    const x = s[BKX + p] + NUDGEX[i];
    const y = s[BKY + p] + NUDGEY[i];
    if (booksFit(p, turn, x, y)) {
      s[BKTURN + p] = turn;
      s[BKX + p] = x;
      s[BKY + p] = y;
      booksTouch(p);
      return;
    }
  }
}
function booksPut(p: int): void {
  for (let i = 0; i < 4; i++) {
    const c = bookCell(s[BKKIND + p], s[BKTURN + p], i);
    const y = s[BKY + p] + div(c, 4);
    if (y >= 0) { s[BKGRID + (p * SHELFH + y) * SHELFW + s[BKX + p] + c % 4] = s[BKKIND + p] + 1; }
  }
  let rows = 0;
  for (let y = 0; y < SHELFH; y++) { rows += on(booksRowFull(p, y)); }
  if (rows === 0) {
    s[BKCOMBO + p] = 0;
    booksRise(p);
    booksNext(p);
    return;
  }
  s[p] += rows;
  s[BKCOMBO + p] += 1;
  s[BKFLASH + p] = 8;
  // 내게 올라오던 줄부터 막고, 남은 만큼 보냅니다.
  let give = GIFT[rows] + on(s[BKCOMBO + p] > 1);
  for (let i = 0; i < 8; i++) {
    const cut = min(give, s[BKQUEUE + p * 8 + i]);
    s[BKQUEUE + p * 8 + i] -= cut;
    give -= cut;
  }
  s[BKGIVE + p] = give;
}
function booksClose(p: int): void {
  const from = BKGRID + p * SHELFH * SHELFW;
  for (let y = 0; y < SHELFH; y++) {
    if (booksRowFull(p, y)) {
      let i = from + (y + 1) * SHELFW - 1;
      while (i >= from) { s[i] = i - SHELFW >= from ? s[i - SHELFW] : 0; i -= 1; }
    }
  }
}
/** 기다리던 줄이 아래에서 올라옵니다. 한 묶음은 같은 자리가 비어 있습니다. 한 번에 네 줄까지. */
function booksRise(p: int): void {
  const from = BKGRID + p * SHELFH * SHELFW;
  const cells = SHELFH * SHELFW;
  let left = 4;
  for (let q = p * 8; q < p * 8 + 8; q++) {
    while (left > 0 && s[BKQUEUE + q] > 0 && s[BKDUE + q] <= tick) {
      for (let i = 0; i < cells; i++) { s[from + i] = i < cells - SHELFW ? s[from + i + SHELFW] : i % SHELFW === s[BKHOLE + s[BKGOT + p] % 64] ? 0 : 8; }
      s[BKQUEUE + q] -= 1;
      s[BKROSE + p] = tick + 1;
      s[BKGOT + p] += on(s[BKQUEUE + q] === 0);
      left -= 1;
    }
  }
}
