// 1대1 대결 17종의 규칙·조작·그림. Windows(Sources/DuelGame.cs)와 Mac(mac/Sources/DuelGame.swift)은 이 폴더에서 만듭니다:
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
const GAMES: int = 17;
/** 규칙이 바뀌면 올립니다. 규칙 버전이 다른 두 기기는 대결을 시작하지 않습니다. */
const RULES: int = 10;

// ---- 종목표 ---------------------------------------------------------------------------------------------------
const TITLES: string[] = ['쪽지 피구', '종이공 배구', '전자석 줄다리기', '왕관 뺏기', '장애물 경주', '분필 꼬리잡기', '사라지는 책갈피', '문구 낚시', '땅따먹기', '책장 정리', '몰래 만화책', '청소 당번', '기억력 대결', '종이비행기 착륙', '포스터 수선', '펫 세기', '지우개 따먹기'];
/** 제한 시간(초). 한 경기는 길어도 2분입니다. */
const SECONDS: int[] = [60, 90, 45, 45, 75, 90, 75, 60, 75, 120, 60, 75, 52, 68, 60, 68, 110];
const GROUPS: string[] = ['맞대결', '순발력', '심리전', '집중력'];
const GOALS: string[] = ['먼저 5번 맞히면 승리', '먼저 5점 · 시간 종료 동점은 중앙 타격 수', '필통을 내 선까지 끌어오면 승리', '왕관을 먼저 20초 쓰면 승리', '먼저 완주하면 승리', '먼저 3점 · 시간 종료 동점은 앞선 시간', '5번 실수하면 패배 · 동점은 중앙 착지 수와 정확도', '문구 점수가 높으면 승리', '땅이 넓으면 승리 · 동점은 앞선 시간', '넘치면 패배 · 종료 시 줄 수, 최장 연속, 먼저 정리한 순', '선생님 몰래 더 많이 읽으면 승리', '먼지를 더 많이 치우면 승리', '제자리를 더 많이 찾으면 승리 (같으면 먼저 낸 쪽)', '표적에 가까우면 승리 · 동점은 총 오차', '더 꼼꼼히 고치면 승리', '맞힌 점수가 높으면 승리 (같으면 먼저 낸 쪽)', '셋을 떨어뜨리면 승리 · 교착과 1대1에 힘 증가'];
const CONTROLS: string[] = ['← → 이동 · 스페이스 던지기·반격 (직전에 받으면 빠른 회복)', '← → 이동 · 스페이스 짧게 넘기기, 길게 강타 (↓와 함께 떼면 짧은 공)', '스페이스를 눌러 당기고, 뜨거워지면 떼서 식히기', '방향키로 달려가 부딪히면 왕관을 뺏어요 · 스페이스 돌진', '↑ 뛰기 (책탑은 두 번) · ↓ 미끄러지기 · 게이지가 차면 스페이스 질주', '방향키 네 개로 꺾기 (선과 벽에 닿으면 상대 점수)', '← → 이동 · ↓ 내려가기와 급강하 · 공중 스페이스로 감속', '스페이스 내려·감기 (길게 가속) · 클립1 집게3 물고기5 압정-2', '방향키로 둘러싸기 · 스페이스 정지 (밖에서는 귀환 정지 예약·취소)', '← → 옮기기 · ↑ 돌리기 · ↓ 빨리 내리기 · 스페이스 바로 꽂기', '스페이스를 누르는 동안 읽기 · 분필이 멈추면 얼른 떼기', '← → 펫 고르기 · ↑ ↓ 구역 선택 · 스페이스 합치기·분리', '방향키 이동 · 스페이스 놓기와 집기 · 제출 전 ↓ 마지막 배치 취소', '↑ ↓ 각도 · ← → 힘 · 스페이스 초기화', '방향키로 조금씩 움직이기 · 스페이스를 누르는 동안 붙이기 (글자는 피하기)', '보여 주는 목도리만 세기 · ↑ ↓ 수 맞추기 · 스페이스로 결정', '↑ ↓ 지우개 고르기 · ← → 방향 · 스페이스를 눌러 힘을 모으고 떼면 튕기기'];

function seconds(which: int): int { return SECONDS[which]; }
function category(which: int): int { return which === 16 ? 0 : which === 9 ? 3 : div(which, 4); }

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
const MIRROR: int[] = [0, 1, 1, 1, 0, 1, 0, 1, 1, 0, 0, 0, 0, 0, 0, 0, 1];
/** 누르는 대로 상대에게 보내는 종목. 나머지는 고른 답만 마감 때 비공개로 냅니다. */
const OPENLY: int[] = [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0, 0, 1, 0, 1];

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
const KEPTBACK: int = 172;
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
  // 재계산에 포함되는 입력 예약과 동작 시계. 종목별 기존 배열의 끝에서 시작합니다.
  s = zeros(STATE[game] + 24);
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
  if (game === 9) { booksStart(); }
  if (game === 10) { comicStart(); }
  if (game === 11) { cleanStart(); }
  if (game === 12) { memoryStart(); }
  if (game === 13) { planeStart(); }
  if (game === 14) { posterStart(); }
  if (game === 15) { rollStart(); }
  if (game === 16) { rubberStart(); }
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
  if (game === 11 && turn < SHIFTS) { return turn * SHIFT + SEND; }
  if (game === 12 && turn < 1) { return s[DUE]; }
  if (game === 13 && turn < THROWS) { return turn * FLIGHTS + THROW; }
  if (game === 15 && turn < ROLLS) { return turn * ROLL + CALL; }
  return -1;
}
function sealTurn(): int {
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
  if (game === 9) { booksStep(); }
  if (game === 10) { comicStep(); }
  if (game === 11) { cleanStep(); }
  if (game === 12) { memoryStep(); }
  if (game === 13) { planeStep(); }
  if (game === 14) { posterStep(); }
  if (game === 15) { rollStep(); }
  if (game === 16) { rubberStep(); }
  s[OLD] = s[KEY];
  s[OLD + 1] = s[KEY + 1];
  tick += 1;
  if (tick >= duration) { timeUp(); }
}
// 제한 시간에 주점수가 같을 때만 경기 중의 기록을 비교한다. 기록까지 같으면 재경기다.
function tieRecord(p: int): int { return s[STATE[game] + 18 + p]; }
// 주 기록이 같은 경우에만 비교한다. 중앙에서 벗어난 거리는 한 픽셀 단위로 재고,
// 책장은 최종 줄 수에 도달한 순서를 0.1초 단위로 비교한다.
function finesse(p: int): int { return s[STATE[game] + 22 + p]; }
function timeUp(): void {
  if ((game === 1 || game === 5 || game === 13) && s[0] === s[1]) {
    finish(tieRecord(0), tieRecord(1), game === 13);
    return;
  }
  if ((game === 6 || game === 8 || game === 9) && s[0] === s[1]) {
    if (tieRecord(0) === tieRecord(1) && (game === 6 || game === 9)) {
      finish(finesse(0), finesse(1), game === 9);
      return;
    }
    finish(tieRecord(0), tieRecord(1), false);
    return;
  }
  if (game === 2) { finish(-s[ROPE], s[ROPE], false); } else if (game === 4) { finish(s[DIST], s[DIST + 1], false); } else if (game === 15) { finish(rollRank(0), rollRank(1), false); } else { finish(s[0], s[1], game === 6); }
}
/** 0 진행 중, 1 첫째 승, 2 둘째 승, 3 비김. */
function result(): int { return s[OVER]; }
/** 두 기기의 상태가 같은지 견주는 값. */
function digest(): int {
  let h = 7;
  for (let i = 0; i < s.length; i++) { h = (h * 31 + s[i] % 1000003 + 1000003) % 1000003; }
  return (h * 31 + tick) % 1000003;
}

const STATE: int[] = [64, 32, 16, 32, 176, 2072, 2336, 104, 1632, 824, 16, 28, 24, 32, 1240, 172, 56];

// ---- 0 쪽지 피구 ----------------------------------------------------------------------------------------------
const DLANE: int = 8;
const DCOOL: int = 10;
const DSAFE: int = 12;
const DARM: int = 14;
const DHIT: int = 16;
const NOTE: int = 20; // 8장 × [던진 사람 1/2, 칸, 남은 틱, 전체 틱]
const FLIGHT: int = 27; // 가장 빠를 때 건너가는 틱
const CATCH: int = 8; // 닿기 전 이 틱부터 받아칠 수 있습니다

// 같은 쪽지가 여러 번 돌아오면 비행 시간이 줄어든다. 쪽지가 사라지면 횟수도 초기화한다.
const RALLY: int = 52;
const RECOVER: int = 60;
function dodgeStart(): void { s[DLANE] = 1; s[DLANE + 1] = 1; }
/** 처음에는 1.3초 걸려 날아가고, 갈수록 빨라져 26초부터는 0.9초입니다. */
function dodgeFlight(): int { return max(FLIGHT, 40 - div(tick, 60)); }
function dodgeStep(): void {
  const lead = s[0] - s[1];
  for (let p = 0; p < 2; p++) {
    const a = STATE[0] + p;
    s[a] = max(0, s[a] - 1);
    s[a + 2] = max(0, s[a + 2] - 1);
    const oldLane = s[DLANE + p];
    s[RECOVER + p] = max(0, s[RECOVER + p] - 1);
    s[DCOOL + p] = max(0, s[DCOOL + p] - 1);
    s[DSAFE + p] = max(0, s[DSAFE + p] - 1);
    s[DARM + p] = max(0, s[DARM + p] - 1);
    s[DHIT + p] = max(0, s[DHIT + p] - 1);
    const way = on(held(p, RIGHT)) - on(held(p, LEFT));
    s[a + 4] = way === 0 ? 0 : s[a + 4] + 1;
    // 반대쪽으로 꺾은 뒤 이전 키의 반복 시간이 남아 두 칸 밀리지 않게 한다.
    if (pressed(p, RIGHT) || pressed(p, LEFT)) { s[a + 4] = abs(way); }
    const move = pressed(p, RIGHT) || pressed(p, LEFT) || s[a + 4] === 11;
    if (move) { s[DLANE + p] = clamp(oldLane + way, 0, 2); }
    if (oldLane !== s[DLANE + p]) { s[a + 2] = 5; s[a + 6] = oldLane; }
    if (pressed(p, SPACE)) { s[a] = 4; }
  }
  for (let p = 0; p < 2; p++) {
    const a = STATE[0] + p;
    if (s[a] > 0) {
      let closing = false;
      let back = -1;
      let empty = -1;
      for (let i = 0; i < 8; i++) {
        const n = NOTE + i * 4;
        if (s[a + 2] > 0 && s[n] === 2 - p && s[n + 1] === s[DLANE + p] && s[n + 2] <= CATCH + s[a] - 1) { closing = true; }
        if (s[RECOVER + p] === 0 && s[n] === 2 - p && s[n + 1] === s[DLANE + p] && s[n + 2] <= CATCH && (back < 0 || s[n + 2] < s[back + 2])) { back = n; }
        if (s[n] === 0) { empty = n; }
      }
      if (back >= 0) {
        // 닿기 직전에 누르면 더 빠르게 되돌아갑니다.
        s[back] = p + 1;
        const perfect = s[back + 2] <= 3;
        const chain = RALLY + div(back - NOTE, 4);
        s[chain] = min(5, s[chain] + 1);
        s[back + 2] = max(16, dodgeFlight() - (perfect ? 13 : 10) - (s[chain] - 1) * 4);
        s[RECOVER + p] = perfect ? 3 : 7;
        s[a] = 0;
        s[a + 8] = tick + 1;
        // 옆 칸으로 들어가 정확히 받아내면 바로 다음 공격을 준비할 수 있다.
        const stepCatch = perfect && s[a + 2] > 0;
        s[DCOOL + p] = max(0, s[DCOOL + p] - (stepCatch ? 12 : 6));
        s[back + 3] = s[back + 2];
        s[DARM + p] = 8;
      } else if (!closing && s[DCOOL + p] === 0 && empty >= 0) {
        s[empty] = p + 1;
        s[RALLY + div(empty - NOTE, 4)] = 0;
        s[a] = 0;
        s[empty + 1] = s[DLANE + p];
        s[empty + 2] = dodgeFlight();
        s[empty + 3] = s[empty + 2];
        s[DCOOL + p] = 24;
        s[DARM + p] = 8;
      }
    }
  }
  for (let i = 0; i < 8; i++) {
    const n = NOTE + i * 4;
    if (s[n] !== 0) {
      // 두 점 이상 밀릴 때 마지막 구간에서 쪽지가 펄럭여 반격할 시간이 늘어난다.
      const sender = s[n] - 1;
      if ((sender === 0 ? lead : -lead) >= 2 && s[n + 2] <= 6 && tick % 3 === 1) { continue; }
      s[n + 2] -= 1;
      if (s[n + 2] <= 0) {
        const from = s[n] - 1;
        const to = 1 - from;
        if (s[DLANE + to] === s[n + 1] && s[DSAFE + to] === 0) {
          s[from] += 1;
          s[DSAFE + to] = 32;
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
const FALL: int = 22;

function volleyStart(): void {
  s[VX] = 8000;
  s[VX + 1] = 24000;
  volleyServe(rnd(2));
}
function volleyServe(side: int): void {
  for (let p = 0; p < 2; p++) {
    s[VSWING + p] = 0;
    s[VHOLD + p] = 0;
    s[STATE[1] + 10 + p] = 0;
    s[STATE[1] + 12 + p] = 0;
    s[STATE[1] + p] = 0;
    s[STATE[1] + 2 + p] = 0;
  }
  s[VSIDE] = side;
  s[VWAIT] = 40;
  s[BX] = side === 0 ? 8000 : 24000;
  s[BY] = 5000;
  s[BDX] = 0;
  s[BDY] = 0;
  s[VRALLY] = 0;
}
function volleyRadius(): int {
  const side = s[VSIDE];
  return (s[VRALLY] < 5 ? 2600 : 2100) + (s[1 - side] - s[side] >= 2 ? 450 : 0);
}
function volleyStep(): void {
  for (let p = 0; p < 2; p++) {
    const low = p === 0 ? 1700 : 18000;
    const a = STATE[1] + p;
    const way = on(held(p, RIGHT)) - on(held(p, LEFT));
    // 먼 공을 쫓을 때 가속하고, 공 근처에서는 기존의 짧은 보폭으로 돌아온다.
    const chase = s[VSIDE] === p && s[VWAIT] === 0 && (s[BX] - s[VX + p]) * way > 3500;
    const limit = chase ? 380 : 340;
    s[a] = way === 0 ? 0 : s[a] * way <= 0 ? way * 230 : way * min(limit, abs(s[a]) + 40);
    // 충전 중 공 아래로 파고들면 보폭을 줄여 반대쪽으로 지나치지 않는다.
    if (s[VSIDE] === p && held(p, SPACE) && abs(s[BX] - s[VX + p]) < 1300 && s[BDY] > 0) {
      s[a] = clamp(s[a], -210, 210);
    }
    s[VX + p] = clamp(s[VX + p] + s[a], low, low + 12300);
    s[a + 2] = max(0, s[a + 2] - 1);
    if (held(p, SPACE)) { s[VHOLD + p] = min(30, s[VHOLD + p] + 1); }
    s[VSWING + p] = max(0, s[VSWING + p] - 1);
    s[a + 10] = max(0, s[a + 10] - 1);
    if (released(p, SPACE)) {
      s[VSWING + p] = (s[VRALLY] < 3 ? 8 : 6) + (s[1 - p] - s[p] >= 2 ? 2 : 0);
      s[a + 4] = way;
      s[VHARD + p] = s[VHOLD + p] >= 8 && !held(p, DOWN) ? 1 : 0; // ↓: 강타인 척하다 떼는 순간 짧은 공으로
      s[VHOLD + p] = 0;
    }
  }
  if (s[VWAIT] > 0) { s[VWAIT] -= 1; return; }
  // 타격을 착지보다 먼저 봅니다. 같은 틱이면 친 것으로 칩니다.
  const side = s[VSIDE];
  // 공 쪽으로 달려드는 낮은 수비는 한 뼘 더 닿지만 강타로 이어지지는 않는다.
  const gap = s[BX] - s[VX + side];
  const dive = s[BY] >= 12500 && gap * s[STATE[1] + side] > 0 && abs(gap) > volleyRadius();
  const saving = s[STATE[1] + 10 + side] > 0;
  const stretch = dive && s[side] < s[1 - side] ? 970 : dive ? 450 : 0;
  if (s[VSWING + side] > 0 && abs(gap) <= volleyRadius() + (saving ? 950 : stretch) && s[BY] >= 9000 && (s[BDY] > 0 || saving)) {
    const hard = dive || saving ? 0 : s[VHARD + side];
    s[STATE[1] + 10 + side] = 0;
    // 늦게 맞힌 공은 짧게 뜨고, 중심을 맞힌 강타는 빠르게 꽂힌다.
    const clean = abs(gap) <= (s[side] < s[1 - side] ? 1450 : 1000) && s[BY] <= 13000;
    // 동점 판정에는 점수차와 관계없이 같은 중앙 범위만 적용한다.
    if (abs(gap) <= 1000 && s[BY] <= 13000) { s[STATE[1] + 18 + side] += 1; }
    // 뒤진 쪽이 강타를 정중앙에 맞히면 상대가 자리를 잡기 전에 깊이 파고든다.
    const cushion = s[side] < s[1 - side] && clean && hard === 1 ? -5 : clamp(s[side] - s[1 - side], 0, 2) * 2;
    const time = max(22, (hard === 1 ? (clean ? 36 : 40) : 50) - s[VRALLY] + cushion); // 주고받을수록 빨라집니다
    const push = s[STATE[1] + side + 4] * (side === 0 ? 1 : -1);
    const reach = hard === 1 ? (clean ? 13100 : 11300) + push * 950 : (saving ? 2400 : 3600) + push * 1350;
    s[STATE[1] + side + 2] = 10;
    s[STATE[1] + 6] = s[BX];
    s[STATE[1] + 7] = s[BY];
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
    // 밀리는 쪽은 랠리당 한 번, 충전 중 가까이 떨어진 공을 짧게 띄워 손을 뗄 수 있다.
    const save = STATE[1] + 12 + lost;
    if (s[lost] < s[1 - lost] && s[save] === 0 && held(lost, SPACE) && abs(s[BX] - s[VX + lost]) <= 3900) {
      s[save] = 1;
      s[STATE[1] + 10 + lost] = 12;
      s[BY] = FLOOR - 100;
      s[BDY] = -96;
      s[BDX] = div(s[BDX], 5);
      return;
    }
    s[1 - lost] += 1;
    s[VLAST] = 2 - lost;
    s[STATE[1] + 8] = s[BX];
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
    const a = STATE[2] + p;
    s[a] = max(0, s[a] - 1);
    if (released(p, SPACE) && s[COLD + p] === 0 && s[HEAT + p] >= 180) { s[a] = 10; }
    if (s[COLD + p] > 0) {
      // 과열 직후 손을 뗀 사람은 짧은 냉각 뒤 다시 당길 수 있다.
      if (released(p, SPACE) && s[COLD + p] >= 53) { s[COLD + p] = 24; }
      s[COLD + p] = max(0, s[COLD + p] - 1 - on(!held(p, SPACE) && (tick % 2 === 0 || s[COLD + p] <= 20)));
      s[HEAT + p] = div(s[COLD + p] * 200, 60);
    } else if (held(p, SPACE)) {
      // 뜨거울수록 세지만 3초 넘게 누르면 2초 동안 꺼집니다.
      f = s[HEAT + p] > 120 ? 50 : 30;
      if (s[HEAT + p] < 24) { f += 6; }
      if (s[HEAT + p] >= 186) { f -= 10; }
      // 열을 뺀 뒤 다시 당기는 순간 역방향 관성을 한 번 더 꺾는다.
      if (s[a] > 0 && s[a] <= 6) {
        f += 8;
        if (pressed(p, SPACE) && (p === 0 ? s[PULL] > 0 : s[PULL] < 0)) { f += 18; }
      }
      s[HEAT + p] += 2;
      if (s[HEAT + p] >= 200) { s[COLD + p] = 60; f = 0; }
    } else {
      s[HEAT + p] = max(0, s[HEAT + p] - (s[a] > 0 ? 4 : 3));
    }
    force += p === 0 ? -f : f;
  }
  const drag = force === 0 ? 7 : force * s[PULL] < 0 ? 6 : 9;
  s[PULL] = div(s[PULL] * drag + force, 10);
  s[ROPE] += s[PULL];
  if (abs(s[ROPE]) >= LINE) { finish(-s[ROPE], s[ROPE], false); }
}

// ---- 3 왕관 뺏기 ----------------------------------------------------------------------------------------------
const CX: int = 8;
const CY: int = 10;
const FACEX: int = 12;
const FACEY: int = 14;
const DASH: int = 16;
const REST: int = 18; // 다시 돌진하기까지 남은 틱
const CROWNED: int = 20; // 0 바닥, 1/2 쓴 사람
const GUARD: int = 21;
const KX: int = 22;
const KY: int = 23;
const STUN: int = 24; // 왕관을 뺏겨 어질어질한 틱
const DASHES: int = 7;
const AGAIN: int = 36;
const REIGN: int = 600; // 20초
// 네 귀퉁이에 두어 시작 자리에서 왕관까지, 위에서 아래까지 곧장 달릴 수 있습니다.
const DESKS: int[] = [88, 72, 32, 16, 200, 72, 32, 16, 88, 132, 32, 16, 200, 132, 32, 16];

function crownStart(): void {
  s[CX] = 4000;
  s[CX + 1] = 28000;
  s[CY] = 11000;
  s[CY + 1] = 11000;
  s[FACEX] = 1;
  s[FACEX + 1] = -1;
  s[KX] = 16000;
  s[KY] = 11000;
}
function crownFree(x: int, y: int): boolean {
  // 맨 위에서도 머리 위의 왕관이 점수판에 가리지 않습니다.
  if (x < 1700 || x > 30300 || y < 5500 || y > 16900) { return false; }
  for (let i = 0; i < 4; i++) {
    const d = i * 4;
    if (x > (DESKS[d] - 7) * 100 && x < (DESKS[d] + DESKS[d + 2] + 7) * 100 && y > (DESKS[d + 1] - 6) * 100 && y < (DESKS[d + 1] + DESKS[d + 3] + 6) * 100) { return false; }
  }
  return true;
}
function near(dx: int, dy: int, reach: int): boolean { return abs(dx) <= reach && abs(dy) <= reach && dx * dx + dy * dy <= reach * reach; }
/** 부딪히기만 하면 빼앗습니다. 쓴 쪽이 조금 느려서 가만히 두면 따라잡힙니다. */
function crownStep(): void {
  s[GUARD] = max(0, s[GUARD] - 1);
  for (let p = 0; p < 2; p++) {
    const wears = s[CROWNED] === p + 1;
    const a = STATE[3] + p;
    s[a] = pressed(p, SPACE) ? 5 : max(0, s[a] - 1);
    s[REST + p] = max(0, s[REST + p] - 1);
    if (s[STUN + p] > 0) {
      // 기절 끝에 미리 누른 돌진은 일어나면서 쓴다.
      if (s[STUN + p] <= 6 && pressed(p, SPACE)) { s[a] = 7; }
      s[STUN + p] -= 1;
    } else {
      let dx = on(held(p, RIGHT)) - on(held(p, LEFT));
      let dy = on(held(p, DOWN)) - on(held(p, UP));
      let speed = wears ? 235 : 265;
      if (s[DASH + p] > 0 && s[DASH + p] <= 3 && dx * s[FACEX + p] + dy * s[FACEY + p] < 0) {
        // 돌진 후반에는 반대 방향을 눌러 추격선을 바꿀 수 있다.
        s[DASH + p] = 0;
        s[REST + p] = max(0, s[REST + p] - 5);
      }
      if (s[DASH + p] > 0) {
        dx = s[FACEX + p];
        dy = s[FACEY + p];
        speed = (wears ? 520 : 580) + (s[DASH + p] - 4) * 42;
        s[DASH + p] -= 1;
      } else {
        if (dx !== 0 || dy !== 0) { s[FACEX + p] = dx; s[FACEY + p] = dy; }
        if (s[a] > 0 && s[REST + p] === 0) { s[DASH + p] = DASHES; s[REST + p] = AGAIN; s[a] = 0; }
      }
      if (dx !== 0 && dy !== 0) { speed = div(speed * 7, 10); }
      const x = s[CX + p];
      const y = s[CY + p];
      let xStep = speed;
      let yStep = speed;
      while (xStep > 0 && dx !== 0 && !crownFree(x + dx * xStep, y)) { xStep = div(xStep, 2); }
      s[CX + p] += dx * xStep;
      if (xStep === 0 && dy !== 0) { yStep = div(speed * 10, 7); }
      while (yStep > 0 && dy !== 0 && !crownFree(s[CX + p], y + dy * yStep)) { yStep = div(yStep, 2); }
      // 가로 모서리에서도 세로 모서리와 마찬가지로 벽을 따라 미끄러진다.
      if (yStep === 0 && dx !== 0 && dy !== 0 && xStep === speed) {
        const slideX = x + dx * div(speed * 10, 7);
        if (crownFree(slideX, y)) { s[CX + p] = slideX; }
      }
      s[CY + p] += dy * yStep;
      if ((dx !== 0 || dy !== 0) && x === s[CX + p] && y === s[CY + p] && s[DASH + p] > 0) {
        s[DASH + p] = 0;
        s[REST + p] = min(24, s[REST + p]);
        s[a + 2] = tick + 1;
      }
    }
  }
  if (s[CROWNED] === 0) {
    const a = near(s[CX] - s[KX], s[CY] - s[KY], 1500);
    const b = near(s[CX + 1] - s[KX], s[CY + 1] - s[KY], 1500);
    if (a && b) {
      // 둘이 동시에 집으면 왕관이 튕겨 나갑니다.
      s[KX] = 16000;
      s[KY] = s[KY] < 11000 ? 16200 : 6000;
      s[STATE[3] + 4] = tick + 1;
    } else if (a || b) {
      s[CROWNED] = a ? 1 : 2;
      s[GUARD] = 30;
    }
  } else if (s[GUARD] === 0 && near(s[CX] - s[CX + 1], s[CY] - s[CY + 1], 1800)) {
    const loser = s[CROWNED] - 1;
    s[CROWNED] = 2 - loser;
    s[GUARD] = 36;
    s[STUN + loser] = 15;
    // 왕관을 잃기 직전 쓴 돌진은 기절이 끝날 때 다시 쓸 수 있다.
    s[REST + loser] = min(s[REST + loser], 15);
    s[DASH + loser] = 0;
  }
  if (s[CROWNED] !== 0) {
    s[s[CROWNED] - 1] += 1;
    if (s[s[CROWNED] - 1] >= REIGN) { finish(s[0], s[1], false); }
  }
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
  let x = 300;
  let last = 0;
  for (let i = 0; i < BLOCKS; i++) {
    const far = div(x * 100, COURSE);
    let kind = rnd(2);
    if (far > 14 && rnd(100) < 22) { kind = 2; }
    if (far > 26 && rnd(100) < 34) { kind = 3 + rnd(2); }
    if (far > 44 && rnd(100) < 30) { kind = 5 + rnd(2); }
    // 다음 장애물까지의 틱. 갈수록 촘촘하고, 가끔 바로 이어집니다.
    let gap = 30 - div(far, 9) + rnd(14) + (i < 6 ? 18 - i * 3 : 0);
    if (far > 32 && rnd(100) < 34) { gap = 13 + rnd(5); }
    if (kind === 2 || last === 2) { gap = max(gap, 21); }
    if (kind > 4) { gap = max(gap, 24); }
    x += div(gap * (440 + far * 2), 100);
    last = kind;
    s[BLOCK + i] = x < COURSE - 90 ? x : 99999;
    s[BLOCKKIND + i] = kind;
  }
  s[PACE] = 390;
  s[PACE + 1] = 390;
}
/** 이 장애물을 지금 자세로 지나갈 수 있는지. */
function raceClear(p: int, kind: int): boolean {
  if (kind === 2) { return s[RISE + p] >= 2300; }
  if (kind === 1 || kind === 4 || kind === 6) { return s[SLIDE + p] > 0 && s[RISE + p] < 600; }
  return s[RISE + p] >= 800 || (s[RISING + p] > 0 && s[RISE + p] >= 740);
}
function raceLeap(p: int): void {
  s[LEAPS + p] += 1;
  s[RISING + p] = s[LEAPS + p] === 1 ? 400 : 370;
  s[SLIDE + p] = 0;
  s[EARLY + p] = 0;
}
function raceStep(): void {
  for (let p = 0; p < 2; p++) {
    const a = STATE[4] + p;
    s[a] = pressed(p, SPACE) ? 6 : max(0, s[a] - 1);
    s[a + 2] = max(0, s[a + 2] - 1);
    s[a + 4] = pressed(p, UP) ? 5 : max(0, s[a + 4] - 1);
    s[a + 8] = pressed(p, DOWN) ? 5 : max(0, s[a + 8] - 1);
    if (pressed(p, UP)) { s[a + 8] = 0; } else if (pressed(p, DOWN)) { s[a + 4] = 0; }
    s[SLIDE + p] = max(0, s[SLIDE + p] - 1);
    s[EARLY + p] = max(0, s[EARLY + p] - 1);
    s[NICE + p] = max(0, s[NICE + p] - 1);
    if (s[TRIP + p] > 0) {
      s[TRIP + p] -= 1;
    } else {
      if (s[a + 4] > 0) {
        s[a + 4] = 0;
        s[SLIDE + p] = 0;
        if (s[LEAPS + p] < 2) { raceLeap(p); } else { s[EARLY + p] = 5; }
      }
      if (s[a + 8] > 0) {
        s[a + 8] = 0;
        s[EARLY + p] = 0;
        s[SLIDE + p] = 16;
        if (s[LEAPS + p] > 0) { s[RISING + p] = -900; }
      }
      if (s[a] > 0 && s[CHARGE + p] >= 100 && s[RUSH + p] === 0) { s[CHARGE + p] = 0; s[RUSH + p] = SPRINT; s[a] = 0; }
      if (s[LEAPS + p] > 0) {
        s[RISE + p] += s[RISING + p];
        s[RISING + p] -= 48;
        if (s[RISE + p] <= 0) {
          s[RISE + p] = 0;
          s[LEAPS + p] = 0;
          s[a + 2] = 6;
          // 공중에서 내려찍은 뒤에도 지상에서 짧게 미끄러질 시간이 남는다.
          if (s[SLIDE + p] > 0 && held(p, DOWN)) { s[SLIDE + p] = max(s[SLIDE + p], 14); }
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
          // 같은 실수를 연달아 해도 느린 구간에서 빠져나올 수 있게 다음 질주를 준비한다.
          const recover = s[PACE + p] < 465;
          s[PACE + p] = max(390, s[PACE + p] - 85);
          s[TRIP + p] = tick < 300 || recover ? 14 : 19;
          s[a + 6] = s[TRIP + p];
          s[CHARGE + p] = min(100, s[CHARGE + p] + (recover ? 12 : 5));
          s[RISE + p] = 0;
          s[LEAPS + p] = 0;
          s[SLIDE + p] = 0;
          s[RUSH + p] = 0;
        }
      }
    }
    s[p] = min(100, div(s[DIST + p], COURSE));
  }
  const first = s[DIST] >= COURSE * 100;
  const second = s[DIST + 1] >= COURSE * 100;
  if (first || second) { finish(on(first), on(second), false); }
}

// ---- 네 방향 조종 (꼬리잡기·땅따먹기) --------------------------------------------------------------------------
const HX: int = 8;
const HY: int = 10;
const DIR: int = 12; // 0 위, 1 오른쪽, 2 아래, 3 왼쪽, 4 멈춤
const TURNS: int = 14; // 미리 눌러 둔 방향 둘 (5진수, 0은 없음)
const DX4: int[] = [0, 1, 0, -1];
const DY4: int[] = [-1, 0, 1, 0];

function steerAdd(p: int, way: int): void {
  const queue = s[TURNS + p];
  const last = queue === 0 ? s[DIR + p] : queue >= 5 ? div(queue, 5) - 1 : queue - 1;
  if (last === way) { return; }
  // 두 칸을 예약한 뒤 첫 방향을 다시 누르면 두 번째 꺾기만 취소한다.
  if (queue >= 5 && queue % 5 === way + 1) { s[TURNS + p] = queue % 5; return; }
  // 집을 떠나는 순간의 불가능한 유턴이 다음 유효한 방향을 가리지 않게 한다.
  if (game === 8 && s[TRAIL + p] > 0 && queue === 0 && last < 4 && (last + 2) % 4 === way) { return; }
  if (game === 5 && last < 4 && (last + 2) % 4 === way) { return; }
  if (game === 8 && s[TRAIL + p] > 0 && queue > 0 && (last + 2) % 4 === way) { return; }
  s[TURNS + p] = queue === 0 ? way + 1 : queue % 5 + (way + 1) * 5;
}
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
    if (want !== s[DIR + p] && (back || s[DIR + p] === 4 || (want + 2) % 4 !== s[DIR + p])) {
      s[STATE[game] + p] = tick + 1;
      s[STATE[game] + 2 + p] = s[DIR + p];
      s[DIR + p] = want;
      look = false;
    }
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
const CLOSING: int = 480;

function chalkStart(): void { chalkRound(); }
function chalkRound(): void {
  for (let i = 0; i < CW * CH; i++) { s[BOARD + i] = 0; }
  // 동시 충돌 다음 판에는 대칭인 두 지우개가 중앙 길을 막는다.
  if (s[CRASH] === 3) {
    for (let row = 10; row < 22; row++) {
      s[BOARD + row * CW + 27] = 3;
      s[BOARD + row * CW + 36] = 3;
    }
  }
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
  s[BOARD + s[HY + 1] * CW + s[HX + 1]] = 2;
  s[PAUSE] = 40;
  s[BEAT] = 0;
  s[AGE] = 0;
  s[RING] = 0;
}
/** 시작 후 3초, 9초, 13초에 가속한다. */
function chalkPace(): int { return s[AGE] < 90 ? 5 : s[AGE] < 270 ? 4 : s[AGE] < 390 ? 3 : 2; }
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
  if (s[0] !== s[1] && s[PAUSE] === 0) { s[STATE[5] + 18 + (s[0] > s[1] ? 0 : 1)] += 1; }
  for (let p = 0; p < 2; p++) { steer(p); }
  if (s[PAUSE] > 0) {
    s[PAUSE] -= 1;
    if (s[PAUSE] === 0 && s[CRASH] !== 0) {
      const tied = s[CRASH] === 3;
      chalkRound();
      s[CRASH] = 0;
      s[PAUSE] = tied ? 22 : 30;
    }
    return;
  }
  s[BEAT] += 1;
  s[AGE] += 1;
  let crash = 0;
  // 16초부터 가장자리가 1초에 한 줄씩 지워져 피하기만 할 수는 없습니다.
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
      // 충돌 연출부터 다음 출발까지 계속 잡고 있던 세로 방향도 첫 칸에서 반영한다.
      if (s[AGE] === chalkPace() && s[TURNS + p] === 0 && held(p, UP) !== held(p, DOWN)) {
        steerAdd(p, held(p, UP) ? 0 : 2);
      }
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
    s[PAUSE] = crash === 3 ? 22 : 30;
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
    const tack = r < 7 ? 0 : min(26, 5 + div(r, 3));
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
  s[SCROLL] += 50 + div(tick, 13);
  const fold = zeros(2);
  for (let p = 0; p < 2; p++) {
    s[PSAFE + p] = max(0, s[PSAFE + p] - 1);
    const was = s[PROW + p] - 1;
    const a = STATE[6] + p;
    s[a] = pressed(p, DOWN) ? 5 : max(0, s[a] - 1);
    s[a + 2] = max(0, s[a + 2] - 1);
    const slot = was >= 0 ? div(s[PX + p], 4000) : 0;
    const dx = on(held(p, RIGHT)) - on(held(p, LEFT));
    // 착지하기 전 한 번만 종이를 펼쳐 감속할 수 있다. 급강하가 우선한다.
    if (was >= 0) { s[a + 4] = 0; }
    s[a + 6] = pressed(p, SPACE) ? 4 : max(0, s[a + 6] - 1);
    if (was < 0 && s[a + 4] === 0 && s[a + 6] > 0) { s[a + 4] = 9; }
    if (was < 0) { s[a + 6] = 0; }
    if (held(p, DOWN) && s[a + 4] > 1) {
      s[a + 4] = 1;
      // 활공 취소용 누름을 다음 금 간 발판에서 이탈 예약으로 재사용하지 않는다.
      s[a] = 0;
    }
    const glideOpen = s[a + 4] > 1;
    if (glideOpen) { s[a + 4] -= 1; }
    // 공중에서 방향을 반대로 바꿀 때 첫 걸음을 줄여 좁은 발판을 넘기지 않는다.
    const reverse = dx > 0 ? (s[OLD + p] & LEFT) !== 0 : dx < 0 && (s[OLD + p] & RIGHT) !== 0;
    const speed = glideOpen ? 240 : was < 0 ? (reverse ? 210 : 360) : 330;
    s[PX + p] = clamp(s[PX + p] + dx * speed, 1000, 31000);
    if (was >= 0) {
      const here = pageUnder(was, s[PX + p]);
      // 파란 책갈피는 단단해서 ↓로 못 빠져나갑니다. 옆으로 걸어 나가야 합니다.
      if (here < 0) { s[PROW + p] = 0; s[PDY + p] = 0; s[PY + p] += 1; } else if (s[a] > 0 && s[PAGE + was * COLS + here] === 2) { s[a] = 0; s[PROW + p] = 0; s[PDY + p] = 200; s[PY + p] += 100; }
      const now = s[PROW + p] === 0 ? -1 : div(s[PX + p], 4000);
      if (now !== slot && s[PAGE + was * COLS + slot] === 2) { fold[p] = was * COLS + slot + 1; }
    } else {
      // 공중에서 아래를 계속 누르면 다음 발판까지 더 빨리 떨어진다.
      s[PDY + p] = glideOpen ? min(170, s[PDY + p] + 24) : min(700, s[PDY + p] + (held(p, DOWN) ? 94 : 58));
      const row = div(s[PY + p] + 2999, 3000);
      s[PY + p] += s[PDY + p];
      // 발판 쪽으로 이동 중일 때 마지막 세 픽셀까지 가장자리를 잡는다. 압정은 건너뛰지 않는다.
      if (s[PY + p] >= row * 3000 && dx !== 0 && pageUnder(row, s[PX + p]) < 0) {
        const reach = pageUnder(row, s[PX + p] + dx * 300);
        if (reach >= 0 && s[PAGE + row * COLS + reach] !== 3) {
          s[PX + p] = reach * 4000 + (dx > 0 ? 100 : 3900);
        }
      }
      if (s[PY + p] >= row * 3000 && pageUnder(row, s[PX + p]) >= 0) {
        s[PY + p] = row * 3000;
        s[PDY + p] = 0;
        s[PROW + p] = row + 1;
        s[a + 2] = 7;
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
      if (s[PAGE + at] === 2 && (p === 0 || s[PROW] !== row + 1 || div(s[PX], 4000) !== div(s[PX + p], 4000))) {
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
    // 같은 순간에 접힌 발판, 압정, 자동 복귀에는 착지 점수를 주지 않는다.
    const a = STATE[6] + p;
    if (s[PROW + p] > 0 && s[a + 2] === 7 && y >= 500 && y <= 16000) {
      const slotX = s[PX + p];
      const off = abs(slotX % 4000 - 2000);
      if (s[PAGE + row * COLS + div(slotX, 4000)] !== 3 && off <= 800) {
        s[a + 18] += 1;
        s[a + 20] = tick + 1;
        s[a + 22] += 9 - div(off, 100);
      }
    }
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
      s[STATE[6] + p] = 0;
      s[STATE[6] + 4 + p] = 0;
      s[STATE[6] + 6 + p] = 0;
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
      const rim = abs(s[SWING + p] - 220) > 182;
      // 양 끝에서는 후반에도 방향 전환을 보고 던질 틈이 있다.
      s[SWING + p] += s[SDIR + p] * ((rim ? 5 : 8) + min(rim ? 4 : 8, div(tick, 180)));
      if (s[SWING + p] <= 0) { s[SWING + p] = 0; s[SDIR + p] = 1; }
      if (s[SWING + p] >= 440) { s[SWING + p] = 440; s[SDIR + p] = -1; }
      if (pressed(p, SPACE) || s[STATE[7] + p] > 0) { s[FMODE + p] = 1; s[STATE[7] + p] = 0; }
    } else if (s[FMODE + p] === 1) {
      if (pressed(p, SPACE)) {
        s[FMODE + p] = 2;
        // 일찍 거둔 빈 바늘은 다음 물건을 바로 겨눌 수 있게 한다.
        s[ROD + p] = max(1200, s[ROD + p] - 960);
        continue;
      }
      s[ROD + p] += 560;
      const x = hookX(p, s[SWING + p], s[ROD + p]);
      const y = hookY(s[SWING + p], s[ROD + p]);
      let best = 1000001;
      for (let i = 0; i < ITEMS; i++) {
        const o = ITEM + i * IS;
        const dx = x - s[o];
        const dy = y - fishY(i, tick);
        if (s[o + 3] === 0 && near(dx, dy, GRAB[s[o + 2]]) && dx * dx + dy * dy < best) { grab[p] = i + 1; best = dx * dx + dy * dy; }
      }
      if (x < 600 || x > 31400 || y > 17600) { s[FMODE + p] = 2; }
    } else {
      const load = s[LOAD + p];
      const kind = load > 0 ? s[ITEM + (load - 1) * IS + 2] : 0;
      if (pressed(p, SPACE) && s[ROD + p] <= 1200 + HEAVY[kind] * 4) { s[STATE[7] + p] = 1; }
      // 잡은 물체를 감을 때 길게 누르면 가속한다. 마지막 재발사 예약 구간은 그대로 둔다.
      const reel = held(p, SPACE) && load > 0 && s[ROD + p] > 1200 + HEAVY[kind] * 5;
      s[ROD + p] -= HEAVY[kind] + (load === 0 ? (held(p, SPACE) ? 440 : 160) : reel ? div(HEAVY[kind], 3) : 0);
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
const LPACE: int = 4;
const LBRAKE: int = 28; // 1 다음 이동 때 멈춤, 2 귀환 후 멈춤, 3 방향키를 다시 누를 때까지 정지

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
  if (s[0] !== s[1]) { s[STATE[8] + 18 + (s[0] > s[1] ? 0 : 1)] += 1; }
  for (let p = 0; p < 2; p++) {
    s[LCUT + p] = max(0, s[LCUT + p] - 1);
    s[LGAINAT + p] = max(0, s[LGAINAT + p] - 1);
    if (s[LBRAKE + p] === 3 && (pressed(p, LEFT) || pressed(p, RIGHT) || pressed(p, UP) || pressed(p, DOWN))) { s[LBRAKE + p] = 0; }
    if (pressed(p, SPACE)) {
      s[LBRAKE + p] = s[TRAIL + p] > 0 ? (s[LBRAKE + p] === 2 ? 0 : 2) : 1;
    }
    steer(p);
  }
  s[LBEAT] += 1;
  if (s[LBEAT] < LPACE) { return; }
  s[LBEAT] = 0;
  const cell = zeros(2);
  const moved = zeros(2);
  const closing = zeros(2);
  for (let p = 0; p < 2; p++) {
    // 출발한 땅이 남아 있으면 선이 잘렸을 때 그 지점으로 돌아간다.
    const anchor = STATE[8] + 12 + p;
    const origin = s[HY + p] * LW + s[HX + p];
    if (s[TRAIL + p] === 0 && s[LAND + origin] === p + 1) { s[anchor] = origin + 1; }
    // 선을 그리는 중에 바로 뒤로 돌면 내 선을 밟으므로 받지 않습니다.
    steerTurn(p, s[TRAIL + p] === 0);
    if (s[DIR + p] === 4 && s[LBRAKE + p] !== 3 && !held(p, SPACE)) {
      const dx = on(held(p, RIGHT)) - on(held(p, LEFT));
      const dy = on(held(p, DOWN)) - on(held(p, UP));
      if (dx !== 0 || dy !== 0) { s[DIR + p] = dy !== 0 ? 1 + dy : 2 - dx; }
    }
    if (s[TRAIL + p] === 0 && s[LAND + s[HY + p] * LW + s[HX + p]] === p + 1 && (held(p, SPACE) || s[LBRAKE + p] === 1)) {
      s[DIR + p] = 4;
      s[TURNS + p] = 0;
      s[LBRAKE + p] = held(p, SPACE) ? 0 : 3;
    }
    if (s[LBRAKE + p] === 1) { s[LBRAKE + p] = 0; }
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
    if (closing[p] === 1) {
      s[STATE[8] + 14 + p] = 1;
      s[STATE[8] + 4 + p] = s[HX + p];
      s[STATE[8] + 6 + p] = s[HY + p];
      if (s[LBRAKE + p] === 2) {
        s[DIR + p] = 4;
        s[TURNS + p] = 0;
        s[LBRAKE + p] = 3;
      }
      landErase(p);
    }
    if ((cut & (p + 1)) !== 0) {
      landErase(p);
      s[LCUT + p] = 20;
      s[LBRAKE + p] = 0;
      s[STATE[8] + 8 + p] = s[HX + p];
      s[STATE[8] + 10 + p] = s[HY + p];
      const home = s[STATE[8] + 12 + p] - 1;
      // 출발점을 빼앗겼으면 이전에 닫은 지점이 여전히 내 땅일 때만 그곳으로 복귀한다.
      const last = s[STATE[8] + 6 + p] * LW + s[STATE[8] + 4 + p];
      if (home >= 0 && s[LAND + home] === p + 1) {
        s[HX + p] = home % LW;
        s[HY + p] = div(home, LW);
        s[LGO + p] = 0;
      } else if (s[STATE[8] + 14 + p] > 0 && s[LAND + last] === p + 1) {
        s[HX + p] = last % LW;
        s[HY + p] = div(last, LW);
        s[LGO + p] = 0;
      }
      s[TURNS + p] = 0;
      s[DIR + p] = 4;
    }
  }
  for (let p = 0; p < 2; p++) {
    if ((cut & (p + 1)) === 0 && moved[p] === 1 && closing[p] === 0 && s[LAND + cell[p]] !== p + 1 && cell[0] !== cell[1]) { s[PATH + cell[p]] = p + 1; s[TRAIL + p] += 1; }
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

// ---- 9 책장 정리 ----------------------------------------------------------------------------------------------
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
const BKEND: int = 44; // 북엔드가 놓인 칸 + 1, 소거 중에만 표시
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
const BKPACE: int[] = [25, 19, 14, 10, 7, 4]; // 20초마다 빨라짐
const GIFT: int[] = [0, 1, 2, 4, 6]; // 한 번에 꽂은 줄 → 상대에게 가는 줄
const NUDGEX: int[] = [0, -1, 1, 0, -2, 2, -1, 1, 0];
const NUDGEY: int[] = [0, 0, 0, -1, 0, 0, -1, -1, -2];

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
  // 두 사람 모두 이번 입력 직전 점수로 역전 조건을 본다.
  s[STATE[9] + 16] = s[1] - s[0];
  s[STATE[9] + 17] = s[0] - s[1];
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
  const a = STATE[9] + p;
  // 줄이 사라질 동안 짧게 누른 회전 두 번과 마지막 수평 이동을 다음 묶음에 적용한다.
  if (s[BKFLASH + p] > 0 && pressed(p, UP)) { s[a] = min(2, s[a] + 1); }
  if (s[BKFLASH + p] > 0 && (pressed(p, LEFT) || pressed(p, RIGHT))) {
    s[a + 12] = on(pressed(p, RIGHT)) - on(pressed(p, LEFT));
  }
  if (s[BKFLASH + p] > 0 && s[BKFLASH + p] <= 3 && pressed(p, SPACE)) { s[a + 10] = 1; }
  // 예약 후 새로 방향을 고르면 그 이동은 유지하고 곧장 꽂는 동작만 취소한다.
  if (s[a + 10] > 0 && !pressed(p, SPACE) && (pressed(p, LEFT) || pressed(p, RIGHT) || pressed(p, UP))) { s[a + 10] = 0; }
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
  if (s[a + 12] !== 0 && s[BKWAY + p] === 0) {
    const to = s[BKX + p] + s[a + 12];
    if (booksFit(p, s[BKTURN + p], to, s[BKY + p])) { s[BKX + p] = to; }
  }
  const buffered = s[a + 12] === s[BKWAY + p];
  s[a + 12] = 0;
  if (s[BKWAY + p] !== 0 && (buffered || slid === 0 || (slid >= 5 && (slid >= 10 || slid % 2 === 1))) && booksFit(p, s[BKTURN + p], s[BKX + p] + s[BKWAY + p], s[BKY + p])) {
    s[BKX + p] += s[BKWAY + p];
    booksTouch(p);
  }
  const turns = min(2, s[a] + on(pressed(p, UP)));
  for (let i = 0; i < turns; i++) { booksTurn(p); }
  s[a] = 0;
  if (pressed(p, SPACE) || s[a + 10] > 0) {
    s[a + 10] = 0;
    s[BKY + p] = booksFloor(p);
    booksPut(p, true);
    return;
  }
  if (booksFit(p, s[BKTURN + p], s[BKX + p], s[BKY + p] + 1)) {
    s[BKFALL + p] += 1;
    if (held(p, DOWN) || s[BKFALL + p] >= BKPACE[min(5, div(tick, 600))]) { s[BKY + p] += 1; s[BKFALL + p] = 0; s[BKLAND + p] = 0; }
  } else {
    s[BKLAND + p] += 1;
    if (s[BKLAND + p] >= bookLock()) { booksPut(p, held(p, DOWN)); }
  }
}
/** 바닥에 닿은 뒤에도 움직이면 조금 더 기다려 줍니다(열두 번까지). */
function bookLock(): int { return tick < 300 ? 19 : 15; }
function booksTouch(p: int): void {
  if (s[BKLAND + p] > 0 && s[BKMOVES + p] < 12) { s[BKLAND + p] = 0; s[BKMOVES + p] += 1; }
}
function booksTurn(p: int): void {
  const turn = (s[BKTURN + p] + 1) % 4;
  for (let i = 0; i < NUDGEX.length; i++) {
    const x = s[BKX + p] + NUDGEX[i];
    const y = s[BKY + p] + NUDGEY[i];
    if (booksFit(p, turn, x, y)) {
      s[BKTURN + p] = turn;
      s[STATE[9] + 8 + p] = tick + 1;
      s[BKX + p] = x;
      s[BKY + p] = y;
      booksTouch(p);
      return;
    }
  }
}
// 세 줄 이상 밀리면 이번에 직접 쌓은 줄 한 곳에만 북엔드를 세울 수 있다.
// 완성 직전인 줄에서 빈칸 하나만 채우며, 한 판에 두 번까지다.
function booksBookend(p: int): boolean {
  const used = STATE[9] + 20 + p;
  if (s[used] >= 2 || s[STATE[9] + 16 + p] < 3) { return false; }
  const from = BKGRID + p * SHELFH * SHELFW;
  let target = -1;
  for (let i = 0; i < 4; i++) {
    const c = bookCell(s[BKKIND + p], s[BKTURN + p], i);
    const y = s[BKY + p] + div(c, 4);
    if (y < 0) { continue; }
    let gap = -1;
    for (let x = 0; x < SHELFW; x++) {
      const cell = from + y * SHELFW + x;
      if (s[cell] === 0) {
        if (gap >= 0) { gap = -1; break; }
        gap = cell;
      }
    }
    target = max(target, gap);
  }
  if (target < 0) { return false; }
  s[BKEND + p] = target - from + 1;
  s[target] = s[BKKIND + p] + 1;
  s[used] += 1;
  return true;
}
function booksPut(p: int, manual: boolean): void {
  s[STATE[9] + p + 2] = tick + 1;
  s[STATE[9] + p + 4] = s[BKX + p];
  s[STATE[9] + p + 6] = s[BKY + p];
  for (let i = 0; i < 4; i++) {
    const c = bookCell(s[BKKIND + p], s[BKTURN + p], i);
    const y = s[BKY + p] + div(c, 4);
    if (y >= 0) { s[BKGRID + (p * SHELFH + y) * SHELFW + s[BKX + p] + c % 4] = s[BKKIND + p] + 1; }
  }
  let rows = 0;
  for (let y = 0; y < SHELFH; y++) { rows += on(booksRowFull(p, y)); }
  s[BKEND + p] = 0;
  const assisted = rows === 0 && manual && booksBookend(p);
  if (assisted) { rows = 1; }
  if (rows === 0) {
    s[BKCOMBO + p] = 0;
    booksRise(p);
    if (manual) { booksRescue(p); }
    booksNext(p);
    return;
  }
  s[p] += rows;
  s[STATE[9] + 22 + p] = div(tick, 3);
  s[BKCOMBO + p] += 1;
  s[STATE[9] + 18 + p] = max(tieRecord(p), s[BKCOMBO + p]);
  s[BKFLASH + p] = 8;
  // 내게 올라오던 줄부터 막고, 남은 만큼 보냅니다.
  // 북엔드로 완성한 줄은 최대 세 줄을 막기만 하고 남은 힘으로 공격하지 않는다.
  let give = assisted ? 3 : GIFT[rows] + on(s[BKCOMBO + p] > 1);
  for (let i = 0; i < 8; i++) {
    const cut = min(give, s[BKQUEUE + p * 8 + i]);
    s[BKQUEUE + p * 8 + i] -= cut;
    give -= cut;
  }
  s[BKGIVE + p] = assisted ? 0 : give;
}
// 한 판에 한 번, 꼭대기 여섯 줄에 닿으면 넘어지기 전에 책을 추슬러 빈틈을 메운다.
// 맨 아래 방해 줄은 최대 네 줄(6줄 이상 열세면 여섯 줄)만 걷어내고, 정돈으로 채워진 줄은 득점이나 공격으로 바꾸지 않는다.
function booksRescue(p: int): void {
  const saved = STATE[9] + 14 + p;
  if (s[saved] !== 0 || s[BKNEXT + p] < 5 || s[STATE[9] + 16 + p] < 3) { return; }
  const from = BKGRID + p * SHELFH * SHELFW;
  let high = false;
  for (let i = 0; i < SHELFW * 6; i++) {
    if (s[from + i] > 0) { high = true; }
  }
  if (!high) { return; }
  let floorRow = SHELFH;
  while (floorRow > 0 && (s[from + (floorRow - 1) * SHELFW] === 8 || s[from + (floorRow - 1) * SHELFW + 1] === 8)) { floorRow -= 1; }
  const drop = min(s[STATE[9] + 16 + p] >= 6 ? 6 : 4, SHELFH - floorRow);
  for (let x = 0; x < SHELFW; x++) {
    let dest = SHELFH - 1;
    let y = dest - drop;
    while (y >= 0) {
      const c = s[from + y * SHELFW + x];
      if (y >= floorRow || c > 0) { s[from + dest * SHELFW + x] = c; dest -= 1; }
      y -= 1;
    }
    while (dest >= 0) { s[from + dest * SHELFW + x] = 0; dest -= 1; }
  }
  booksClose(p);
  // 이미 받은 방해만 돌려보낸다. 양쪽 모두 한 번뿐이며 다음 묶음을 직접 놓아야 한다.
  s[BKGIVE + p] = drop;
  s[saved] = tick + 1;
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
/** 기다리던 줄이 아래에서 올라옵니다. 한 묶음 안에서는 나눠 올라와도 같은 자리가 비어 있습니다. */
function booksRise(p: int): void {
  const from = BKGRID + p * SHELFH * SHELFW;
  const cells = SHELFH * SHELFW;
  // 한꺼번에 천장까지 밀리지 않게 초반 2줄, 이후 3줄까지만 받는다. 남은 줄은 취소 가능하다.
  const rescue = s[STATE[9] + 14 + p];
  // 재정돈 직후 8초는 이미 쌓인 방해 줄을 취소할 수 있도록 대기시킨다.
  if (rescue > 0 && tick + 1 - rescue < 240) { return; }
  let left = s[STATE[9] + 16 + p] >= 3 ? 1 : tick < 600 ? 2 : 3;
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
    // 진짜와 속임수의 시작은 똑같습니다. 멈추는 시간은 0.9초쯤에서 갈수록 짧아져 끝에도 최소 14틱을 보장합니다.
    s[TMODE] = 1;
    s[TFAKE] = on(tick >= 300 && s[STATE[10]] === 0 && rnd(100) < 35);
    s[STATE[10]] = s[TFAKE];
    s[TLEFT] = max(14, 27 - div(tick, 95)) + rnd(10);
  } else if (s[TMODE] === 1 && s[TFAKE] === 0) {
    s[TMODE] = 2;
    s[TLEFT] = 22 + rnd(26);
  } else {
    s[TMODE] = 0;
    // 가끔 돌아서자마자 다시 봅니다.
    s[TLEFT] = tick > 300 && rnd(100) < 30 ? 18 + rnd(10) : 45 + rnd(75);
  }
}
function comicStep(): void {
  const before = s[TMODE];
  const lead = s[0] - s[1];
  comicTeacher();
  for (let p = 0; p < 2; p++) {
    s[CAUGHT + p] = max(0, s[CAUGHT + p] - 1);
    // 가짜 멈춤을 보고 책을 덮은 뒤 곧바로 펼치면 이전 속도의 일부를 되찾는다.
    const saved = STATE[10] + 3 + p;
    // 칠판을 보는 중 짧게 키를 놓아도 읽던 속도를 보존한다. 책을 덮은 동안은 무득점.
    const mark = STATE[10] + 10 + p;
    s[mark] = max(0, s[mark] - 1);
    if (s[TMODE] !== 0) { s[mark] = 0; }
    // 두 쪽 이상 뒤졌다면 선생님이 칠판으로 돌아간 직후 다시 펴서 빠르게 읽을 수 있다.
    const restart = STATE[10] + 14 + p;
    s[restart] = max(0, s[restart] - 1);
    if (before === 2 && s[TMODE] === 0 && (p === 0 ? -lead : lead) >= 2 * PAGES) { s[restart] = 18; }
    if (s[restart] > 0 && pressed(p, SPACE) && s[CAUGHT + p] === 0) {
      s[RUN + p] = 72;
      s[restart] = 0;
    }
    if (s[TMODE] === 0 && released(p, SPACE) && s[RUN + p] > 0 && (p === 0 ? -lead : lead) >= 2 * PAGES) {
      s[mark] = 12;
      s[mark + 2] = s[RUN + p];
    }
    if (s[mark] > 0 && pressed(p, SPACE)) { s[RUN + p] = min(72, s[mark + 2]); s[mark] = 0; }
    if (s[TMODE] === 1 && released(p, SPACE)) { s[saved] = min(72, s[RUN + p]); }
    if (before === 1 && s[TMODE] === 0) { s[saved + 2] = 12; }
    if (s[TMODE] === 2) { s[saved] = 0; s[saved + 2] = 0; }
    if (s[saved + 2] > 0) {
      s[saved + 2] -= 1;
      if (pressed(p, SPACE)) { s[RUN + p] = max(s[RUN + p], div(s[saved], 2)); s[saved + 2] = 0; }
      if (s[saved + 2] === 0) { s[saved] = 0; }
    }
    // 선생님이 고개를 돌리는 첫 네 틱 동안은 손을 뗄 수 있다. 그동안 읽은 쪽은 늘지 않는다.
    if (before === 1 && s[TMODE] === 2 && s[RUN + p] > 0 && held(p, SPACE)) { s[saved + 4] = 4; }
    if (!held(p, SPACE) || s[TMODE] !== 2) { s[saved + 4] = 0; }
    if (s[saved + 4] > 0) { s[saved + 4] -= 1; s[RUN + p] = 0; continue; }
    if (held(p, SPACE) && s[CAUGHT + p] === 0) {
      if (s[TMODE] === 2) {
        s[p] = max(0, s[p] - ((p === 0 ? -lead : lead) > LOST ? div(LOST, 2) : LOST));
        s[CAUGHT + p] = 50;
        s[RUN + p] = 0;
      } else {
        if (s[RUN + p] === 0) { s[STATE[10] + 1 + p] = tick + 1; }
        s[p] += comicSpeed(p);
        s[RUN + p] += 1;
      }
    } else {
      s[RUN + p] = 0;
    }
  }
}

// ---- 11 청소 당번 ---------------------------------------------------------------------------------------------
// 펫 두 마리를 세 곳에 몰래 보냅니다(한곳에 둘 다 보내도 됩니다). 더 많이 보낸 쪽이 그곳의 먼지를 다 치우고, 비긴 곳의 먼지는 다음 차례에 쌓입니다.
const DUST: int = 8; // 세 곳의 먼지
const PUT: int = 12; // 사람 × 곳에 보낸 펫 수
const TOOK: int = 18; // 그곳을 차지한 사람 1/2, 3 비김, 0 아직
const WENT: int = 21; // 사람 × 펫이 간 곳
const CREW: int = 2;
const SEND: int = 240;
const SWEEP: int = 28; // 한 곳씩 차례로 결과가 나오는 틱
const SHIFT: int = 375;
const SHIFTS: int = 6;

function cleanDust(turn: int): void {
  // 가장 큰 곳도 나머지 둘을 합친 것보다 작습니다. 그래야 한곳에 둘 다 보내는 배치가 늘 이기지 않습니다.
  // 비긴 곳의 먼지는 세 곳에 고루 날려 다음 차례에 얹힙니다.
  let left = 0;
  for (let i = 0; i < 3; i++) { left += s[TOOK + i] === 3 ? s[DUST + i] : 0; }
  const least = 4 + rnd(3) + div(turn, 2) + div(left, 3);
  const first = rnd(3);
  const way = rnd(2) + 1;
  const middle = 1 + rnd(2);
  const extra = turn < 2 ? 1 : 1 + rnd(2);
  for (let i = 0; i < 3; i++) {
    const offset = i === 0 ? 0 : i === 1 ? middle : middle + extra;
    s[DUST + (first + i * way) % 3] = least + offset + on(i >= 3 - left % 3);
  }
}
function cleanStart(): void { cleanDust(0); }
function cleanStep(): void {
  const turn = div(tick, SHIFT);
  const at = tick % SHIFT;
  if (at === 0 && turn > 0) {
    cleanDust(turn);
    for (let i = 0; i < 3; i++) { s[TOOK + i] = 0; }
  }
  if (at === SEND) {
    for (let i = 0; i < 6; i++) { s[PUT + i] = 0; }
    for (let p = 0; p < 2; p++) {
      const v = max(0, sealValue[turn * 2 + p] - 1);
      s[WENT + p * 2] = v % 3;
      s[WENT + p * 2 + 1] = div(v, 3) % 3;
      for (let k = 0; k < CREW; k++) { s[PUT + p * 3 + s[WENT + p * 2 + k]] += 1; }
    }
  }
  // 결과는 위에서부터 한 곳씩 나옵니다.
  for (let i = 0; i < 3; i++) {
    if (at === SEND + SWEEP * (i + 1)) {
      const more = s[PUT + i] - s[PUT + 3 + i];
      s[TOOK + i] = more > 0 ? 1 : more < 0 ? 2 : 3;
      if (more !== 0) { s[more > 0 ? 0 : 1] += s[DUST + i]; }
    }
  }
}

// ---- 12 기억력 대결 -------------------------------------------------------------------------------------------
const SPOT: int = 8; // 문구 8개가 놓인 칸 (0~11)
const ANSWER: int = 16;
const HANDED: int = 18; // 제출한 틱 + 1, 아직이면 0
const DUE: int = 20; // 답을 여는 틱
const THINGS: int = 8;
const SPOTS: int = 12;
const VIEW: int = 270;
const PLACE: int = 1200;
const SHOWN: int = 85;

function memoryStart(): void {
  const pool = zeros(SPOTS);
  for (let i = 0; i < SPOTS; i++) { pool[i] = i; }
  for (let i = 0; i < THINGS; i++) {
    const k = rnd(SPOTS - i);
    s[SPOT + i] = pool[k];
    pool[k] = pool[SPOTS - i - 1];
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
const THROW: int = 270;
const JUDGE: int = 382;
const FLIGHTS: int = 408;
const THROWS: int = 5;
const BULL: int = 700; // 이 안이면 명중
const SWAY: int[] = [0, 8, 16, 26, 36];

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
  return s[AIM + turn] * 100 + div(swing * (2700 - swing * swing) * SWAY[turn], 540);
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
        s[STATE[13] + p] = tick + 1;
        s[STATE[13] + 2 + p] = planeTarget(tick);
        s[AY + p] = SILL;
        s[FLY + p] = 2;
        s[OFF + p] = abs(s[AX + p] - planeTarget(tick));
      }
    }
  }
  if (at === JUDGE) {
    // 가까운 쪽이 1점, 한가운데에 꽂으면 누구든 1점 더.
    for (let p = 0; p < 2; p++) { s[STATE[13] + 18 + p] += div(s[OFF + p] + 50, 100); }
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
    const starting = stick && s[STUCK + p] === 999;
    let speed = stick ? 72 : 170;
    if (starting) {
      s[TVX + p] = div(s[TVX + p], 3);
      s[TVY + p] = div(s[TVY + p], 3);
    }
    const dx = on(held(p, RIGHT)) - on(held(p, LEFT));
    const dy = on(held(p, DOWN)) - on(held(p, UP));
    if (dx !== 0 && dy !== 0) { speed = div(speed * 7, 10); }
    const beforeX = s[TX + p];
    const beforeY = s[TY + p];
    // 정밀 작업 중 두 축을 모두 놓으면 그 자리에서 멈춰 잉크 위로 밀리지 않는다.
    const brake = stick ? (dx === 0 && dy === 0 ? 10 : 5) : 3;
    // 테이프를 붙이면서 모서리를 돌 때 놓은 축의 관성만 줄인다.
    // 방금 붙인 선을 따라 반대로 돌아올 때 관성 때문에 글자를 덮지 않도록 제동한다.
    if (stick && dx * s[TVX + p] < 0) { s[TVX + p] = 0; }
    if (stick && dy * s[TVY + p] < 0) { s[TVY + p] = 0; }
    if (stick && dx === 0) { s[TVX + p] = div(s[TVX + p], 2); }
    if (stick && dy === 0) { s[TVY + p] = div(s[TVY + p], 2); }
    s[TVX + p] += div((dx * speed - s[TVX + p]) * (dx * s[TVX + p] < 0 ? 6 : brake), 10);
    s[TVY + p] += div((dy * speed - s[TVY + p]) * (dy * s[TVY + p] < 0 ? 6 : brake), 10);
    if (dx === 0 && abs(s[TVX + p]) < 4) { s[TVX + p] = 0; }
    if (dy === 0 && abs(s[TVY + p]) < 4) { s[TVY + p] = 0; }
    s[TX + p] = clamp(s[TX + p] + s[TVX + p], 300, 19700);
    s[TY + p] = clamp(s[TY + p] + s[TVY + p], 300, 13700);
    if (s[TX + p] === beforeX) { s[TVX + p] = 0; }
    if (s[TY + p] === beforeY) { s[TVY + p] = 0; }
    if (stick) {
      const mx = s[TX + p] - beforeX;
      const my = s[TY + p] - beforeY;
      const gone = isqrt(mx * mx + my * my);
      s[TAPE + p] = max(0, s[TAPE + p] - max(gone, s[STUCK + p] === 999 ? 120 : 0));
      s[STUCK + p] += gone;
      if (s[STUCK + p] >= 150) {
        const old = s[MENDED + p];
        posterStick(p);
        if (old < s[MENDED + p]) {
          // 새로 덮은 길이에만 테이프를 되돌려 주고 덧붙이기는 그대로 소모한다.
          s[TAPE + p] = min(TAPES, s[TAPE + p] + (s[MENDED + p] - old) * 30);
          s[STATE[14] + p] = tick + 1;
          s[STATE[14] + 2 + p] = s[TX + p];
          s[STATE[14] + 4 + p] = s[TY + p];
        }
      }
    } else {
      s[STUCK + p] = 999;
    }
    // 0.1점 단위: 고친 만큼에서 가린 글자마다 5점을 빼고, 거의 다 고쳤으면 아낀 테이프를 조금 더합니다.
    s[p] = max(0, div(s[MENDED + p] * 1000, STEM + TWIG) - s[HIDDEN + p] * 50 + (s[MENDED + p] > 120 ? div(s[TAPE + p], 600) : 0));
  }
  if (s[TAPE] === 0 && s[TAPE + 1] === 0) { finish(s[0], s[1], false); }
}

// ---- 15 펫 세기 -----------------------------------------------------------------------------------------------
// 많은 펫이 돌아다니는 가운데 정해 준 목도리를 한 펫만 셉니다. 딱 맞히면 2점, 하나 차이면 1점입니다.
const CLASS: int = 8; // 차례마다 찾을 목도리
const RIGHTS: int = 12; // 차례마다 정답
const COUNTED: int = 16;
const USED: int = 18; // 답을 내는 데 걸린 틱의 합
const CROWD: int = 20; // 30마리 × [x, y, 가로 빠르기, 세로 빠르기, 목도리]
const FLOCK: int = 30;
const ROLL: int = 510;
const CALL: int = 390; // 13초 동안 세고 고칩니다
const ROLLS: int = 4;

function rollCrowd(turn: int): int { return 18 + turn * 4; }
function rollStart(): void {
  for (let r = 0; r < ROLLS; r++) {
    s[CLASS + r] = r > 0 && rnd(3) > 0 ? (s[CLASS + r - 1] + 1 + rnd(2)) % 3 : rnd(3);
    s[RIGHTS + r] = 4 + r + rnd(4);
  }
  rollGather(0);
}
/** 이번 차례의 펫들을 흩어 놓습니다. 배치 후 목도리를 섞어 펫 종류와 정답을 분리합니다. */
function rollGather(turn: int): void {
  for (let i = 0; i < rollCrowd(turn); i++) {
    const o = CROWD + i * 5;
    for (let trial = 0; trial < 24; trial++) {
      s[o] = 2200 + rnd(277) * 100;
      s[o + 1] = 9100 + rnd(82) * 100;
      let free = true;
      for (let j = 0; j < i; j++) {
        if (near(s[o] - s[CROWD + j * 5], s[o + 1] - s[CROWD + j * 5 + 1], 2000)) { free = false; }
      }
      if (free) { break; }
    }
    s[o + 2] = (rnd(2) === 0 ? 1 : -1) * (50 + turn * 22 + rnd(50));
    s[o + 3] = (rnd(2) === 0 ? 1 : -1) * (15 + turn * 6 + rnd(35));
    s[o + 4] = i < s[RIGHTS + turn] ? s[CLASS + turn] : (s[CLASS + turn] + 1 + rnd(2)) % 3;
  }
  for (let j = 1; j < rollCrowd(turn); j++) {
    const i = rollCrowd(turn) - j;
    const a = CROWD + i * 5 + 4;
    const b = CROWD + rnd(i + 1) * 5 + 4;
    const tmp = s[a];
    s[a] = s[b];
    s[b] = tmp;
  }
}
function rollStep(): void {
  const turn = div(tick, ROLL);
  const at = tick % ROLL;
  if (turn >= ROLLS) { return; }
  if (at === 0 && turn > 0) { rollGather(turn); }
  if (at < CALL) {
    for (let i = 0; i < rollCrowd(turn); i++) {
      const o = CROWD + i * 5;
      // 가끔 마음을 바꿔 되돌아갑니다.
      if ((tick + i * 7) % 60 === 0 && rnd(3) === 0) { s[o + 2] = -s[o + 2]; }
      for (let j = 0; j < i; j++) {
        const other = CROWD + j * 5;
        if (abs(s[o] - s[other]) < 1600 && abs(s[o + 1] - s[other + 1]) < 900) {
          const offset = s[o + 1] < s[other + 1] ? -48 : 48;
          // 가장자리에 나란히 몰릴 때는 가로로도 비켜 목도리를 가리지 않는다.
          if (abs(s[o] - s[other]) < 1100) {
            const gap = s[o] < s[other] ? -55 : 55;
            s[o] = clamp(s[o] + gap, 2000, 30000);
            s[other] = clamp(s[other] - gap, 2000, 30000);
          }
          s[o + 1] = clamp(s[o + 1] + offset, 9000, 17400);
          s[other + 1] = clamp(s[other + 1] - offset, 9000, 17400);
        }
      }
      const pace = at < 45 ? 6 : at >= CALL - 60 ? 5 : turn >= 2 ? 9 : 10;
      s[o] += div(s[o + 2] * pace, 10);
      s[o + 1] += div(s[o + 3] * pace, 10);
      if (s[o] < 2000) { s[o + 2] = abs(s[o + 2]); }
      if (s[o] > 30000) { s[o + 2] = -abs(s[o + 2]); }
      if (s[o + 1] < 9000) { s[o + 3] = abs(s[o + 3]); }
      if (s[o + 1] > 17400) { s[o + 3] = -abs(s[o + 3]); }
    }
  }
  if (at === CALL) {
    for (let p = 0; p < 2; p++) {
      const v = max(0, sealValue[turn * 2 + p] - 1);
      s[COUNTED + p] = v % 64;
      s[USED + p] += min(CALL, div(v, 64));
      const off = abs(s[COUNTED + p] - s[RIGHTS + turn]);
      s[p] += off === 0 ? 2 : off === 1 ? 1 : 0;
    }
  }
}
/** 점수가 같으면 답을 빨리 낸 쪽이 이깁니다. */
function rollRank(p: int): int { return s[p] * 4096 + 4000 - s[USED + p]; }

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
const FLICK: int = 300; // 한 차례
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

// 연속 무득점 때 오래 갇힌 지우개도 강하게 밀 수 있다. 약한 샷에는 작은 보정만 준다.
const DUELPOWER: int = 52;
const DRY: int = 53;
const BEFORE: int = 54;
function rubberStart(): void {
  s[ETURN] = rnd(2);
  s[ECLOCK] = FLICK;
  s[EPICK] = 1;
  s[EPICK + 1] = 1;
  s[EAIM + 1] = 180;
  s[ELAY] = rnd(4);
  const stagger = rnd(2) === 0 ? -1800 : 1800;
  // 두 사람의 지우개를 번갈아 둥글게 섞어 놓습니다. 편을 갈라 놓으면 먼저 튕긴 쪽이 되받아칠 자리를 내주어 불리합니다.
  for (let i = 0; i < RUBS; i++) {
    const x = (i === 1 ? 9000 : 20000) + rnd(13) * 100 - 600;
    const y = 6600 + i * 3800 + rnd(13) * 100 - 600;
    for (let p = 0; p < 2; p++) {
      s[EX + p * RUBS + i] = p === 0 ? x : W * 100 - x;
      s[EY + p * RUBS + i] = y + (p === 0 ? -stagger : stagger);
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
function gauge(charge: int): int { const c = charge % 80; return div((c <= 40 ? c : 80 - c) * 5, 2); }
function rubberStep(): void {
  for (let k = 0; k < RUBS * 2; k++) { s[EOUT + k] += on(s[EOUT + k] > 0); }
  for (let p = 0; p < 2; p++) { rubberAim(p); }
  if (s[EMOVE] > 0) { rubberSlide(); return; }
  const now = s[ETURN];
  s[ECLOCK] -= 1;
  if (s[ECHARGE] > 0) {
    // 힘을 모으는 중 위/아래를 새로 누르면 발사만 취소한다. 차례 시간은 계속 흐른다.
    if (held(now, SPACE) && s[ECLOCK] > 0 && (pressed(now, UP) || pressed(now, DOWN))) { s[ECHARGE] = 0; return; }
    if (held(now, SPACE) && s[ECLOCK] > 0) { s[ECHARGE] += 1; } else {
      const k = now * RUBS + s[EPICK + now];
      const power = gauge(s[ECHARGE]);
      s[BEFORE] = s[0] + s[1];
      const v = 250 + power * SNAP + div(power * s[DUELPOWER], 100);
      s[EDX + k] = div(v * sideways(s[EAIM + now]), 1000);
      s[EDY + k] = div(v * downward(s[EAIM + now]), 1000);
      s[ECHARGE] = 0;
      s[EMOVE] = 1;
    }
  } else if (pressed(now, SPACE)) { s[ECHARGE] = 1; } else if (s[ECLOCK] <= 0) { rubberNext(); }
}
/** 고르고 겨누기는 상대 차례에도 됩니다. 힘을 모으는 동안에는 한 번씩만 돌아갑니다. */
function rubberAim(p: int): void {
  const mine = p * RUBS;
  if (s[EOUT + mine + s[EPICK + p]] > 0) {
    for (let i = 0; i < RUBS; i++) {
      if (s[EOUT + mine + s[EPICK + p]] > 0) { s[EPICK + p] = i; }
    }
  }
  if (s[ETURN] === p && s[ECHARGE] > 0) {
    // 충전 중에는 새로 누른 횟수만큼 1도씩 미세 조준한다.
    const fine = on(pressed(p, RIGHT)) - on(pressed(p, LEFT));
    if (held(p, SPACE)) { s[EAIM + p] = (s[EAIM + p] + fine + 360) % 360; }
    return;
  }
  if (pressed(p, UP) !== pressed(p, DOWN)) {
    rubberPick(p, pressed(p, UP) ? -1 : 1);
    s[EHOLD + p] = 0;
  }
  const way = on(held(p, RIGHT)) - on(held(p, LEFT));
  s[EHOLD + p] = way === 0 ? 0 : s[EHOLD + p] + 1;
  if (way !== s[STATE[16] + 8 + p] && way !== 0) { s[EHOLD + p] = 1; }
  s[STATE[16] + 8 + p] = way;
  const h = s[EHOLD + p];
  s[EAIM + p] = (s[EAIM + p] + way * (h === 1 ? 1 : h < 6 ? 0 : h < 12 ? 1 : h < 20 ? 2 : 4) + 360) % 360;
}
/** 화면에서 바로 위(-1)나 아래(1)에 있는 내 지우개. 끝이면 반대쪽 끝으로 갑니다. */
function rubberPick(p: int, way: int): void {
  const mine = EY + p * RUBS;
  const now = s[mine + s[EPICK + p]];
  let best = s[EPICK + p];
  let far = 99999;
  for (let i = 0; i < RUBS; i++) {
    let gap = ((s[mine + i] - now) * 4 + i - s[EPICK + p]) * way;
    if (gap <= 0) { gap += 80000; }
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
    const spin = STATE[16] + 10 + k;
    s[spin] = (s[spin] + 360 + div(v, 54) * (s[EDX + k] >= 0 ? 1 : -1)) % 360;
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
  if (s[0] === RUBS || s[1] === RUBS) { finish(s[0], s[1], false); } else if (!moving) {
    s[DRY] = s[0] + s[1] === s[BEFORE] ? s[DRY] + 1 : 0;
    s[DUELPOWER] = s[0] === 2 && s[1] === 2 ? min(280, (s[DRY] + 1) * 28) : min(80, max(0, s[DRY] - 4) * 14);
    rubberNext();
  }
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
    s[STATE[16] + a] = tick + 1;
    s[STATE[16] + b] = tick + 1;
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
          s[STATE[16] + 6 + i] = tick + 1;
          s[STATE[16] + k] = tick + 1;
        }
        s[EX + k] += div(dx * (RUBBER + MUG - far), far);
        s[EY + k] += div(dy * (RUBBER + MUG - far), far);
      }
    }
  }
}
