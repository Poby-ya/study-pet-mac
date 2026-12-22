
// ---- 이 기기의 조작 -------------------------------------------------------------------------------------------
// 보낼 입력은 outValue에 쌓입니다. outTurn이 0보다 크면 비공개 선택(차례 + 1)입니다.
let outCount: int = 0;
let outValue: int[] = [];
let outTurn: int[] = [];
let sealedTurns: int = 0;
let mouseX: int = -1;
let mouseY: int = -1;
let myTick: int = 0;

const UMASK: int = 0;
const UPICK: int = 1; // 고른 바구니·통로
const UMOP: int = 2;
const UCOUNT: int = 3;
const UHAND: int = 4; // 들고 있는 문구 + 1
const UDRAG: int = 5;
const UX0: int = 6;
const UY0: int = 7;
const UAIM: int = 8;
const UPLACE: int = 16; // 문구를 놓은 칸 + 1

function uiStart(): void {
  outCount = 0;
  outValue = zeros(64);
  outTurn = zeros(64);
  sealedTurns = 0;
  mouseX = -1;
  mouseY = -1;
  myTick = -1;
  u = zeros(64);
}
function emit(value: int, turn: int): void {
  if (outCount < 64) { outValue[outCount] = value; outTurn[outCount] = turn; outCount += 1; }
}
/** 만화책 단속에서 지금 내 역할: 0 독자, 1 단속자. 누르는 순간의 시각으로 정합니다. */
function comicSide(): int { return on((myTick >= 450) === (me === 0)); }
/** 방향키와 스페이스는 1·2·4·8·16, 숫자 1·2·3은 101·102·103입니다. */
function uiKey(code: int, down: boolean): void {
  let key = code;
  if (me === 1 && (MIRROR[game] === 1 || game === 0)) { key = code === LEFT ? RIGHT : code === RIGHT ? LEFT : code; }
  if (key < 100) {
    const mask = down ? u[UMASK] | key : u[UMASK] & (31 - key);
    if (mask === u[UMASK]) { return; }
    u[UMASK] = mask;
    if (game < 9) { emit(mask, 0); }
    if (game === 10) {
      if (comicSide() === 0) { emit(mask, 0); } else if (down && key === SPACE) { emit(100, 0); } else if (down && key === DOWN) { emit(101, 0); }
    }
  }
  if (!down) { return; }
  if (game === 9 || game === 11) {
    if (code > 100 && code < 104) { u[UPICK] = code - 100; }
    if (game === 11 && key === SPACE) { uiMop(); }
  }
  if (game === 15) {
    if (key === UP) { u[UCOUNT] = min(30, u[UCOUNT] + 1); }
    if (key === DOWN) { u[UCOUNT] = max(0, u[UCOUNT] - 1); }
  }
}
function uiMop(): void { u[UMOP] = s[MOP + me] > 0 ? 1 - u[UMOP] : 0; }
/** kind: 0 누름, 1 움직임, 2 뗌, 3 우클릭. 좌표는 320 × 180 칸입니다. */
function uiMouse(kind: int, x: int, y: int): void {
  mouseX = x;
  mouseY = y;
  if (kind === 0 && game === 9) {
    for (let i = 0; i < 3; i++) {
      if (x >= 43 + i * 82 && x < 113 + i * 82 && y >= 58 && y < 134) { u[UPICK] = i + 1; }
    }
  }
  if (kind === 0 && game === 11) {
    for (let i = 0; i < 3; i++) {
      if (y >= 28 + i * 40 && y < 66 + i * 40) { u[UPICK] = i + 1; }
    }
    if (y >= 152 && x >= 112 && x < 208) { uiMop(); }
  }
  if (game === 10 && comicSide() === 1) {
    if (kind === 0) { emit(x >= 222 && y >= 152 ? 101 : 100, 0); }
    if (kind === 3) { emit(101, 0); }
  }
  if (game === 12 && kind === 0 && myTick >= VIEW) { memoryClick(x, y); }
  if (game === 13) {
    if (kind === 0) { u[UDRAG] = 1; u[UX0] = x; u[UY0] = y; }
    if (kind === 2 && u[UDRAG] === 1) { u[UDRAG] = 0; u[UAIM] = planeAim(x, y); }
  }
  if (game === 14) {
    if (kind === 0 && x >= 16 && x < 144 && y >= 34 && y < 162) { u[UDRAG] = 1; u[UX0] = x - 16; u[UY0] = y - 34; }
    if (kind === 2 && u[UDRAG] === 1) {
      u[UDRAG] = 0;
      const end = posterEnd(x, y);
      if (end !== u[UX0] + u[UY0] * 128) { emit(u[UX0] + u[UY0] * 128 + end * 16384, 0); }
    }
  }
}
/** 끈 만큼이 힘입니다. 위로 끌수록 높이, 오른쪽으로 끌수록 멀리 갑니다. */
function planeAim(x: int, y: int): int { return clamp(x - u[UX0], 0, 120) + clamp(u[UY0] - y, 0, 120) * 128; }
/** 남은 길이를 넘지 않게 테이프 끝을 당깁니다. x + y × 128. */
function posterEnd(x: int, y: int): int {
  let ex = clamp(x - 16, 0, 127);
  let ey = clamp(y - 34, 0, 127);
  const dx = ex - u[UX0];
  const dy = ey - u[UY0];
  const length = isqrt(dx * dx + dy * dy) + 1;
  if (length > s[TAPE + me]) {
    ex = u[UX0] + div(dx * s[TAPE + me], length);
    ey = u[UY0] + div(dy * s[TAPE + me], length);
  }
  return ex + ey * 128;
}
function memoryCellX(k: int): int { return 46 + k % 5 * 46; }
function memoryCellY(k: int): int { return 40 + div(k, 5) * 46; }
function memoryClick(x: int, y: int): void {
  if (sealedTurns > 0) { return; }
  for (let i = 0; i < THINGS; i++) {
    if (y >= 144 && y < 174 && x >= 24 + i * 34 && x < 56 + i * 34 && u[UPLACE + i] === 0) { u[UHAND] = i + 1; return; }
  }
  for (let k = 0; k < 10; k++) {
    if (x >= memoryCellX(k) && x < memoryCellX(k) + 44 && y >= memoryCellY(k) && y < memoryCellY(k) + 44) {
      let there = 0;
      for (let i = 0; i < THINGS; i++) {
        if (u[UPLACE + i] === k + 1) { there = i + 1; }
      }
      if (there > 0) { u[UPLACE + there - 1] = 0; }
      if (u[UHAND] > 0) { u[UPLACE + u[UHAND] - 1] = k + 1; u[UHAND] = 0; } else if (there > 0) { u[UHAND] = there; }
      return;
    }
  }
}
/** 화면을 그릴 때마다 부릅니다. now는 공통 시계의 틱입니다. 마감이 되면 고른 답을 비공개로 냅니다. */
function uiTick(now: int): void {
  const before = myTick;
  if (now <= before) { return; }
  myTick = now;
  // 역할이 바뀌는 순간 누르고 있던 키는 놓은 것으로 칩니다.
  if (game === 10 && before < 450 && now >= 450) { u[UMASK] = 0; emit(0, 0); }
  if (game === 15 && now < duration) {
    if (before < 0 || div(before, 240) !== div(now, 240)) { u[UCOUNT] = s[FIRST + div(now, 240)]; }
  }
  let due = sealTick(sealedTurns);
  while (due >= 0 && now >= due) {
    emit(uiAnswer(), sealedTurns + 1);
    sealedTurns += 1;
    u[UPICK] = 0;
    u[UMOP] = 0;
    u[UAIM] = 0;
    u[UDRAG] = 0;
    due = sealTick(sealedTurns);
  }
}
function uiAnswer(): int {
  if (game === 9) { return u[UPICK]; }
  if (game === 11) { return u[UPICK] + (u[UPICK] > 0 ? u[UMOP] * 4 : 0); }
  if (game === 13) { return u[UDRAG] === 1 ? planeAim(mouseX, mouseY) : u[UAIM]; }
  if (game === 15) { return u[UCOUNT]; }
  if (game === 12) {
    let answer = 0;
    for (let i = 0; i < THINGS; i++) { answer = answer * 11 + u[UPLACE + THINGS - 1 - i]; }
    return answer;
  }
  return 0;
}
/** 멈췄다 이어 갈 때 이미 낸 차례 수를 맞추고, 누르고 있던 키는 모두 놓은 것으로 합니다. */
function uiResume(now: int, turns: int): void {
  myTick = now;
  sealedTurns = turns;
  outCount = 0;
  u[UDRAG] = 0;
  u[UMASK] = 0;
  if (game === 15 && now < duration) { u[UCOUNT] = s[FIRST + div(max(0, now), 240)]; }
  if (game < 9 || game === 10) { emit(0, 0); }
}

// ---- 연습 상대이자 검사용 무작위 조작 -------------------------------------------------------------------------
let botSeed: int = 1;
let botMask: int = 0;
function botRnd(n: int): int {
  botSeed = 48271 * (botSeed % 44488) - 3399 * div(botSeed, 44488);
  if (botSeed <= 0) { botSeed += 2147483647; }
  return div(botSeed, 16) % n;
}
/** 연습 상대가 이 틱에 낼 입력. 낼 것이 없으면 -1입니다. */
function botInput(side: int, at: int): int {
  if (game === 14) { return at % 40 === 20 ? botTape() : -1; }
  if (sealTick(0) >= 0) { return -1; }
  if (game === 10 && on(at >= 450) !== side) { return botRnd(90) === 0 ? 100 + div(botRnd(4), 3) : -1; }
  if (botRnd(9) !== 0) { return -1; }
  const next = botRnd(32);
  if (next === botMask) { return -1; }
  botMask = next;
  return next;
}
function botTape(): int {
  const i = botRnd(80);
  const a = TEAR + i * 2;
  const b = TEAR + (i + 12 + botRnd(8)) * 2;
  return s[a] + s[a + 1] * 128 + s[b] * 16384 + s[b + 1] * 2097152;
}
function botSeal(turn: int): int {
  if (game === 9) { return 1 + botRnd(3); }
  if (game === 11) { return 1 + botRnd(3) + (botRnd(5) === 0 ? 4 : 0); }
  if (game === 13) { return 60 + botRnd(40) + (70 + botRnd(40)) * 128; }
  if (game === 15) { return max(0, s[RIGHTS + turn] + botRnd(5) - 2); }
  let answer = 0;
  for (let i = 0; i < THINGS; i++) { answer = answer * 11 + (botRnd(2) === 0 ? s[SPOT + THINGS - 1 - i] + 1 : 0); }
  return answer;
}
/** 씨앗 하나로 두 사람을 무작위로 움직여 끝까지 돌린 결과. 두 플랫폼의 계산이 같은지 견줍니다. */
function rehearse(which: int, seed: int, until: int, side: int): int {
  start(which, seed * 7919 + 13, side);
  botSeed = seed * 104729 + 7;
  const masks = zeros(2);
  let turn = 0;
  while (result() === 0 && tick < until) {
    const at = tick;
    for (let p = 0; p < 2; p++) {
      botMask = masks[p];
      const v = botInput(p, at);
      if (v >= 0) { feed(p, at, v); }
      masks[p] = botMask;
    }
    if (sealTick(turn) === at) {
      const a = botSeal(turn);
      const b = botSeal(turn);
      unseal(0, turn, a);
      unseal(1, turn, b);
      turn += 1;
    }
    run(at + 1);
  }
  return digest() * 4 + result();
}

// ---- 종목 순서와 연전 -----------------------------------------------------------------------------------------
let round: int = 0; // 지금 판 (0부터)
let winsA: int = 0;
let winsB: int = 0;
let playing: int = 0; // 이번에 겨룰 종목, 끝났으면 -1
let replay: int = 0; // 이번 판의 동점 재경기 번호

function mix(seed: int, n: int): int {
  const y = (seed % 2147000000) + n * 97;
  const x = 48271 * (y % 44488) - 3399 * div(y, 44488);
  return x > 0 ? x : x + 2147483647;
}
function matchSeed(seed: int, match: int): int { return mix(seed, 1000 + match); }
/** 지금까지의 결과(1·2 승, 3 비김)로 연전의 위치를 정합니다. 두 기기가 같은 씨앗을 쓰므로 재경기 종목도 같습니다. */
function series(order: int[], best: int, seed: int, results: int[], count: int): void {
  round = 0;
  winsA = 0;
  winsB = 0;
  replay = 0;
  playing = order[0];
  const need = div(best, 2) + 1;
  const used = zeros(GAMES);
  const planned = zeros(GAMES);
  for (let i = 0; i < best; i++) { used[order[i]] = 1; planned[order[i]] = 1; }
  for (let i = 0; i < count; i++) {
    if (results[i] === 3) {
      let left = 0;
      for (let g = 0; g < GAMES; g++) { left += 1 - used[g]; }
      if (left === 0) {
        // 재경기 후보를 다 쓰면 처음 순서표와 방금 겨룬 종목만 뺍니다.
        for (let g = 0; g < GAMES; g++) {
          used[g] = planned[g] === 1 || g === playing ? 1 : 0;
          left += 1 - used[g];
        }
      }
      let skip = div(mix(seed, i + 1), 16) % left;
      let pick = -1;
      for (let g = 0; g < GAMES; g++) {
        if (used[g] === 0) {
          if (skip === 0) { pick = g; }
          skip -= 1;
        }
      }
      playing = pick;
      used[pick] = 1;
      replay += 1;
    } else {
      if (results[i] === 1) { winsA += 1; } else { winsB += 1; }
      round += 1;
      replay = 0;
      if (winsA >= need || winsB >= need) { playing = -1; return; }
      playing = order[round];
    }
  }
}
/** 고정하지 않은 판(-1)을 서로 겹치지 않게 뽑아 채웁니다. */
function draft(chosen: int[], count: int, seed: int): int[] {
  const order = zeros(count);
  const used = zeros(GAMES);
  for (let i = 0; i < count; i++) {
    order[i] = chosen[i];
    if (chosen[i] >= 0) { used[chosen[i]] = 1; }
  }
  botSeed = max(1, seed % 2147483646);
  for (let i = 0; i < count; i++) {
    if (order[i] < 0) {
      let g = botRnd(GAMES);
      while (used[g] !== 0) { g = (g + 1 + botRnd(3)) % GAMES; }
      used[g] = 1;
      order[i] = g;
    }
  }
  return order;
}
