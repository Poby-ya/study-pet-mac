// ---- 이 기기의 조작 -------------------------------------------------------------------------------------------
// 모두 키보드로 합니다. 보낼 입력은 outValue에 쌓입니다. outTurn이 0보다 크면 비공개 선택(차례 + 1)입니다.
let outCount: int = 0;
let outValue: int[] = [];
let outTurn: int[] = [];
let sealedTurns: int = 0;
let myTick: int = 0;

const UMASK: int = 0;
const ULANE: int = 2; // 청소 당번에서 고른 펫
const UCOUNT: int = 3;
const UHAND: int = 4; // 들고 있는 문구 + 1
const UCURSOR: int = 5; // 기억력: 0~11 칸, 12~19 필통, 20 제출
const USENT: int = 6; // 제출함
const UUSED: int = 7; // 제출하기까지 걸린 틱
const UHELD: int = 8; // 방향키 넷을 누르고 있는 틱
const UANGLE: int = 12;
const UPOWER: int = 13;
const UBACK: int = 14; // 필통에서 돌아갈 칸
const UPLACE: int = 16; // 문구를 놓은 칸 + 1
const UPUT: int = 24; // 펫마다 보낼 곳
const SUBMIT: int = 20;

function uiStart(): void {
  outCount = 0;
  outValue = zeros(64);
  outTurn = zeros(64);
  sealedTurns = 0;
  myTick = -1;
  u = zeros(64);
  u[UANGLE] = 45;
  u[UPOWER] = 65;
  u[UHAND] = 1;
  u[UPUT + 1] = 1;
}
function emit(value: int, turn: int): void {
  if (outCount < 64) { outValue[outCount] = value; outTurn[outCount] = turn; outCount += 1; }
}
/** 방향키와 스페이스는 1·2·4·8·16입니다. */
function uiKey(code: int, down: boolean): void {
  let key = code;
  if (me === 1 && (MIRROR[game] === 1 || game === 0)) { key = code === LEFT ? RIGHT : code === RIGHT ? LEFT : code; }
  const mask = down ? u[UMASK] | key : u[UMASK] & (31 - key);
  if (mask === u[UMASK]) { return; }
  u[UMASK] = mask;
  for (let i = 0; i < 4; i++) {
    if (key === (1 << i)) { u[UHELD + i] = 0; }
  }
  if (OPENLY[game] === 1) { emit(mask, 0); } else if (down && key === SPACE) { uiPress(); } else if (down) { uiMove(key); }
}
/** 방향키를 누르고 있으면 0.3초 뒤부터 되풀이하고, 오래 누를수록 빨라집니다. 펫 세기는 한 마리씩 맞추기 쉽게 느립니다. */
function uiRepeat(): void {
  for (let k = 0; k < 4; k++) {
    const key = 1 << k;
    if ((u[UMASK] & key) !== 0) {
      u[UHELD + k] += 1;
      const age = u[UHELD + k];
      const opposite = k % 2 === 0 ? key * 2 : div(key, 2);
      if ((u[UMASK] & opposite) !== 0) { u[UHELD + k] = 0; continue; }
      if (game === 11 || (game === 15 && k < 2)) { continue; }
      // 아래를 오래 눌러도 필통에서 제출까지 지나치지 않는다.
      if (game === 12 && key === DOWN && u[UCURSOR] >= SPOTS) { continue; }
      // 두 축을 동시에 맞출 때는 한 축씩 움직일 때보다 천천히 반복한다.
      const fine = game === 13 && (((u[UMASK] & 3) !== 0 && (u[UMASK] & 12) !== 0) || (myTick % FLIGHTS >= THROW - 30 && age < 30));
      const strideTicks = fine ? 4 : game === 15 ? (age > 36 ? 5 : 7) : game === 12 ? 4 : age > 42 ? 1 : age > 30 ? 2 : 3;
      if (age > 8 && age % strideTicks === 0) { uiMove(key); }
    } else {
      u[UHELD + k] = 0;
    }
  }
}
function uiMove(key: int): void {
  if (game === 11 && myTick % SHIFT < SEND) {
    const old = u[UPUT + u[ULANE]];
    if (key === LEFT) { u[ULANE] = 0; }
    if (key === RIGHT) { u[ULANE] = 1; }
    if (key === UP) { u[UPUT + u[ULANE]] = (old + 2) % 3; }
    if (key === DOWN) { u[UPUT + u[ULANE]] = (old + 1) % 3; }
    if (key >= UP && old !== u[UPUT + u[ULANE]]) { u[USPLIT] = 0; moveCrew(u[ULANE], old); }
  }
  if (game === 12) { memoryMove(key); }
  if (game === 13 && myTick % FLIGHTS < THROW) {
    if (key === UP) { u[UANGLE] = min(65, u[UANGLE] + 1); }
    if (key === DOWN) { u[UANGLE] = max(20, u[UANGLE] - 1); }
    if (key === RIGHT) { u[UPOWER] = min(100, u[UPOWER] + 1); }
    if (key === LEFT) { u[UPOWER] = max(30, u[UPOWER] - 1); }
  }
  if (game === 15 && u[USENT] === 0 && myTick % ROLL < CALL) {
    // 다섯 마리 묶음은 누를 때 한 번만, 한 마리 조정은 기존처럼 반복한다.
    if (key === RIGHT) { u[UCOUNT] = min(rollCrowd(min(ROLLS - 1, div(max(0, myTick), ROLL))), u[UCOUNT] + 5); }
    if (key === LEFT) { u[UCOUNT] = max(0, u[UCOUNT] - 5); }
    if (key === UP) { u[UCOUNT] = min(rollCrowd(min(ROLLS - 1, div(max(0, myTick), ROLL))), u[UCOUNT] + 1); }
    if (key === DOWN) { u[UCOUNT] = max(0, u[UCOUNT] - 1); }
  }
}
const UCREWAT: int = 26;
const UCREWFROM: int = 28;
const UDROPPED: int = 30;
const UDROPTIME: int = 31;
const URETURN: int = 32;
const UREVIEW: int = 34; // 처음은 0, 사용하면 다시 보기 종료 틱
const USPLIT: int = 33; // 합치기 직전 옮긴 펫 × 3 + 그 구역 + 1
function moveCrew(k: int, old: int): void {
  u[UCREWAT + k] = myTick + 1;
  u[UCREWFROM + k] = old;
}
function uiPress(): void {
  if (game === 11 && myTick % SHIFT < SEND) {
    const k = u[USPLIT] > 0 ? div(u[USPLIT] - 1, 3) : 1 - u[ULANE];
    const old = u[UPUT + k];
    if (old === u[UPUT + 1 - k]) {
      const previous = u[USPLIT] > 0 ? (u[USPLIT] - 1) % 3 : -1;
      u[UPUT + k] = previous >= 0 && previous !== old ? previous : (old + 1) % 3;
      u[USPLIT] = 0;
    } else {
      u[USPLIT] = k * 3 + old + 1;
      u[UPUT + k] = u[UPUT + u[ULANE]];
    }
    moveCrew(k, old);
  }
  if (game === 13 && myTick % FLIGHTS < THROW) {
    for (let i = 0; i < 4; i++) { u[UHELD + i] = 0; }
    u[UANGLE] = 45;
    u[UPOWER] = 65;
  }
  if (game === 12) { memoryPress(); }
  if (game === 15 && u[USENT] === 0 && u[UCOUNT] > 0 && myTick % ROLL < CALL) { u[USENT] = 1; u[UUSED] = max(0, myTick) % ROLL; }
}
function memoryMove(key: int): void {
  if (myTick < VIEW || myTick >= s[DUE] || u[USENT] > 0 || myTick < u[UREVIEW]) { return; }
  const c = u[UCURSOR];
  // 윗줄에서 위를 새로 누른 경우만. 반복 이동으로 소모하지 않는다.
  if (key === UP && c < 6 && u[UHELD + 2] === 0 && u[UREVIEW] === 0 && placedCount() >= 3) {
    u[UREVIEW] = myTick + 45;
    return;
  }
  let to = c;
  if (c < SPOTS) {
    if (key === LEFT && c % 6 > 0) { to = c - 1; }
    if (key === RIGHT && c % 6 < 5) { to = c + 1; }
    if (key === UP && c >= 6) { to = c - 6; }
    if (key === DOWN) { to = c < 6 ? c + 6 : SPOTS + div(c % 6 * 7, 5); }
    u[UBACK] = to < SPOTS ? to : c;
  } else if (c < SUBMIT) {
    if (key === LEFT) { to = c === SPOTS ? SUBMIT - 1 : c - 1; }
    if (key === RIGHT) { to = c === SUBMIT - 1 ? SPOTS : c + 1; }
    if (key === UP) { to = u[UBACK]; }
    if (key === DOWN) { to = SUBMIT; u[URETURN] = c; }
  } else if (key === DOWN && u[UDROPTIME] > 0) {
    // 제출 전에 마지막으로 놓은 물건을 다시 집어 바로 옮긴다.
    const last = memoryAt(u[UDROPPED]);
    if (last > 0 && u[UHAND] === 0) {
      u[UHAND] = last;
      u[UPLACE + last - 1] = 0;
      to = u[UDROPPED];
      u[UBACK] = to;
      u[UDROPTIME] = 0;
    }
  } else if (key === UP) {
    to = memoryFree() > 0 ? max(SPOTS, u[URETURN]) : u[UBACK];
  }
  u[UCURSOR] = to;
}
/** 아직 놓지 않은 첫 문구 + 1, 다 놓았으면 0. */
function memoryFree(): int {
  for (let i = 0; i < THINGS; i++) {
    if (u[UPLACE + i] === 0) { return i + 1; }
  }
  return 0;
}
/** 그 칸에 놓은 문구 + 1. */
function memoryAt(cell: int): int {
  for (let i = 0; i < THINGS; i++) {
    if (u[UPLACE + i] === cell + 1) { return i + 1; }
  }
  return 0;
}
function memoryPress(): void {
  const c = u[UCURSOR];
  if (myTick < VIEW || myTick >= s[DUE] || u[USENT] > 0 || myTick < u[UREVIEW]) { return; }
  if (c === SUBMIT) { u[USENT] = 1; emit(100, 0); return; }
  if (c >= SPOTS) {
    // 필통에서 고른 문구를 들고 놓던 자리로 돌아갑니다.
    const place = u[UPLACE + c - SPOTS];
    if (place === 0) { u[UHAND] = c - SPOTS + 1; u[UCURSOR] = u[UBACK]; } else { u[UCURSOR] = place - 1; u[UBACK] = place - 1; }
    return;
  }
  const there = memoryAt(c);
  if (there > 0) { u[UPLACE + there - 1] = 0; }
  if (u[UHAND] > 0) {
    u[UPLACE + u[UHAND] - 1] = c + 1;
    u[UDROPPED] = c;
    u[UDROPTIME] = myTick + 1;
    u[UHAND] = there > 0 ? there : memoryFree();
    if (u[UHAND] === 0) { u[UCURSOR] = SUBMIT; }
  } else {
    u[UHAND] = there;
  }
}
/** 화면을 그릴 때마다 부릅니다. now는 공통 시계의 틱입니다. 마감이 되면 고른 답을 비공개로 냅니다. */
function uiTick(now: int): void {
  const before = myTick;
  if (now <= before) { return; }
  myTick = now;
  // 이전 차례에서 붙든 키가 다음 차례의 수나 조준을 임의로 바꾸지 않는다.
  const span = game === 15 ? ROLL : FLIGHTS;
  if ((game === 15 || game === 13) && before >= 0 && div(before, span) !== div(now, span)) {
    u[UMASK] = 0;
    for (let k = 0; k < 4; k++) { u[UHELD + k] = 0; }
  }
  for (let i = max(before, now - 6); i < now; i++) { uiRepeat(); }
  if (game === 15 && now < duration) {
    if (before < 0 || div(before, ROLL) !== div(now, ROLL)) { u[UCOUNT] = 0; }
  }
  let due = sealTick(sealedTurns);
  while (due >= 0 && now >= due) {
    emit(uiAnswer(), sealedTurns + 1);
    sealedTurns += 1;
    if (game === 15) { u[USENT] = 0; }
    due = sealTick(sealedTurns);
  }
}
function uiAnswer(): int {
  if (game === 11) { return u[UPUT] + u[UPUT + 1] * 3; }
  if (game === 13) { return u[UANGLE] + u[UPOWER] * 128; }
  if (game === 15) { return u[UCOUNT] + (u[USENT] > 0 ? u[UUSED] : CALL) * 64; }
  if (game === 12) {
    let answer = 0;
    for (let i = 0; i < THINGS; i++) { answer = answer * 13 + u[UPLACE + THINGS - 1 - i]; }
    return answer;
  }
  return 0;
}
/** 멈췄다 이어 갈 때 이미 낸 차례 수를 맞추고, 누르고 있던 키는 모두 놓은 것으로 합니다. */
function uiResume(now: int, turns: int): void {
  myTick = now;
  sealedTurns = turns;
  outCount = 0;
  u[UMASK] = 0;
  if (OPENLY[game] === 1) { emit(0, 0); }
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
  if (game === 12) { return at === VIEW + 501 + side * 39 ? 100 : -1; }
  if (OPENLY[game] === 0 || botRnd(9) !== 0) { return -1; }
  const next = botRnd(32);
  if (next === botMask) { return -1; }
  botMask = next;
  return next;
}
function botSeal(turn: int): int {
  if (game === 11) { return botRnd(9); }
  if (game === 13) { return 35 + botRnd(20) + (60 + botRnd(30)) * 128; }
  if (game === 15) { return max(0, s[RIGHTS + turn] + botRnd(3) - 1) + (150 + botRnd(CALL - 150)) * 64; }
  let answer = 0;
  for (let i = 0; i < THINGS; i++) { answer = answer * 13 + (botRnd(2) === 0 ? s[SPOT + THINGS - 1 - i] + 1 : 0); }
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
