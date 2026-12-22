
// ---- 그림 도구 ------------------------------------------------------------------------------------------------
// 320 × 180 칸의 색 배열(px)에 직접 그립니다. 글자는 text*에 모아 두고 플랫폼이 그 위에 씁니다.
//#region native
function blank(n: int): string[] { return new Array(n).fill(''); }
//#endregion
let px: int[] = [];
/** 두 사람의 책상 펫: 사람 2 × 자세 5(앉기·걷기·걷기·기쁨·엎드림) × 12줄 × 17칸, 빈칸은 -1. */
let petPx: int[] = [];
let names: string[] = [];
let textCount: int = 0;
let textX: int[] = [];
let textY: int[] = [];
let textColor: int[] = [];
let textAlign: int[] = []; // 0 왼쪽, 1 가운데, 2 오른쪽
let textBig: int[] = [];
let textWhat: string[] = [];

const INK: int = 0x4a3426;
const PAPER: int = 0xf6ebd3;
const CARD: int = 0xfff9ec;
const WHITE: int = 0xfffdf5;
const GOLD: int = 0xffd34d;
const REDC: int = 0xd9534f;
const BLUE: int = 0x4a7fb5;
const GREEN: int = 0x5a9a5f;
const CHALK: int = 0x2f5d50;
const WOOD: int = 0xc99668;
const DARKWOOD: int = 0xa8744a;
const MINE: int = 0xffd34d; // 내 색은 노랑, 상대는 하늘색
const THEIRS: int = 0x8fc3ea;

const NOTEART: int[] = art('.kkkkkkk.', 'kwwwwwwwk', 'kwkkwkkwk', 'kwwwwwwwk', 'kwkkkkwwk', 'kwwwwwwwk', '.kkkkkkk.');
const BALLART: int[] = art('...kkkk...', '.kkwwwlkk.', '.kwwlwwwk.', 'kwwwwlwwlk', 'kwlwwwwlwk', 'kwwwlwwwwk', 'klwwwwlwwk', '.kwwlwwlk.', '.kklwwwkk.', '...kkkk...');
const CASEART: int[] = art('..kkkkkkkkkkkkkkkk..', '.kbbbbbbbbbbbbbbbbk.', 'kbbeeeeeeeeeeeebbbbk', 'kbbbbbbbbbbbbbbbbbbk', 'kyyyyyyyyyyyyyyyyyyk', 'kbbbbbbbbbbbbbbbbbbk', 'kbbbbbbwwwwwwbbbbbbk', 'kbbbbbbwkkkkwbbbbbbk', 'kbbbbbbwwwwwwbbbbbbk', 'kbbbbbbbbbbbbbbbbbbk', '.kbbbbbbbbbbbbbbbbk.', '..kkkkkkkkkkkkkkkk..');
const MAGNETART: int[] = art('kkkkk....kkkkk', 'klllk....klllk', 'klllk....klllk', 'krrrk....krrrk', 'krrrk....krrrk', 'krrrk....krrrk', 'krrrrkkkkrrrrk', 'krrrrrrrrrrrrk', '.krrrrrrrrrrk.', '..kkrrrrrrkk..', '....kkkkkk....');
const CROWNART: int[] = art('k....k....k', 'kk..kyk..kk', 'kyk.kyk.kyk', 'kyykyyykyyk', 'kyyyyyyyyyk', 'kyryybyyryk', 'kyyyyyyyyyk', 'kkkkkkkkkkk');
const CLIPART: int[] = art('.kkkk.', 'kbbbbk', 'kbwwbk', 'kbwwbk', 'kbkwbk', 'kbkwbk', 'kbkwbk', 'kbbbbk', '.kkkk.');
const CLAMPART: int[] = art('...kkkkkk...', '..kyykkyyk..', '..kyk..kyk..', '..kyykkyyk..', '.kkkkkkkkkk.', 'kyyyyyyyyyyk', 'kywyyyyyyyyk', 'kyyyyyyyyyok', 'kooooooooook', '.kkkkkkkkkk.');
const BREADART: int[] = art('..kkkkkk..', '.kmmmmmmk.', 'kmwmmmmmmk', 'kmmmmmmmmk', 'knmmmmmmnk', 'knnnnnnnnk', '.kkkkkkkk.');
const COMICART: int[] = art('kkkkkkkkkkkkkkk', 'krrwwwwkwwwwrrk', 'kwwwkkwkwkkwwwk', 'kwkkwwwkwwwkkwk', 'kwwwkkwkwkkwwwk', 'kwkkwwwkwwwkkwk', 'kwwwwwwkwwwwwwk', '.kkkkkkkkkkkkk.');
const DUSTART: int[] = art('......kkkk......', '...kkkddddkk....', '..kddlddddldk...', '.kdddddlddddkkk.', 'kdlddddddddldddk', 'kddddlddddddddlk', 'kdddddddldddddk.', '.kkkkkkkkkkkkk..');
const BROOMART: int[] = art('.......kk', '......knk', '.....knk.', '....knk..', '...knk...', '.kknk....', 'kyyyk....', 'kyoyyk...', 'kyoyoyk..', '.kkkkkk..');
const MOPART: int[] = art('......kk', '.....knk', '....knk.', '...knk..', '..knk...', 'kkkkk...', 'keeeek..', 'kewewek.', 'keweewk.', '.kkkkk..');
const PLANEART: int[] = art('kk...........', 'kwkkk........', '.kwwwkkk.....', '.kwwwwwwkkk..', '..kkkkkkkkkkk', '..kllllkkk...', '..klkkk......', '..kk.........');
const ERASERART: int[] = art('.kkkkkkkk.', 'kccccbbbbk', 'kccccbbbbk', 'kccccbbbbk', '.kkkkkkkk.');
const PENCILART: int[] = art('.........kk.', '........kcck', '.......klck.', '......kylk..', '.....kyyk...', '....kyyk....', '...kyyk.....', '..kyyk......', '.kwyk.......', '.kwk........', '.kk.........', '............');
const RULERART: int[] = art('............', '............', 'kkkkkkkkkkkk', 'keekekeekeek', 'keekekeekeek', 'keeeeeeeeeek', 'keeeeeeeeeek', 'kkkkkkkkkkkk', '............', '............', '............', '............');
const SCISSORSART: int[] = art('k.........k.', 'kl.......lk.', '.kl.....lk..', '..kl...lk...', '...kl.lk....', '....klk.....', '...kklkk....', '.kkk...kkk..', 'krrk...krrk.', 'kr.rk.kr.rk.', 'krrk...krrk.', '.kk.....kk..');
const GLUEART: int[] = art('....kkkk....', '....krrk....', '....krrk....', '...kkkkkk...', '...kwwwwk...', '...kwwwwk...', '...kggggk...', '...kggggk...', '...kggggk...', '...kwwwwk...', '...kwwwwk...', '...kkkkkk...');
const TAPEART: int[] = art('............', '...kkkkkk...', '..kyyyyyyk..', '.kyywwwwyyk.', '.kyw....wyk.', '.kyw....wyk.', '.kyw....wykk', '.kyywwwwyyyk', '..kyyyyyyyyk', '...kkkkkkkk.', '............', '............');
const CUPART: int[] = art('............', '..kkkkkkk...', '.kwwwwwwwk..', '.kkkkkkkkkk.', '.kccccccck.k', '.kccccccck.k', '.kccrcrcck.k', '.kcccrccckk.', '.kccccccck..', '..kccccck...', '...kkkkk....', '............');
const STAPLERART: int[] = art('............', '........kkk.', '.....kkkvvk.', '..kkkvvvvvk.', '.kvvvvvvvk..', '.kkkkkkkk...', '.kllllk.....', '.kkkkkkkkkk.', '.kddddddddk.', '.kkkkkkkkkk.', '............', '............');

function clear(c: int): void {
  if (px.length === 0) { px = zeros(W * H); }
  rect(0, 0, W, H, c);
  textCount = 0;
  if (textX.length === 0) {
    textX = zeros(80);
    textY = zeros(80);
    textColor = zeros(80);
    textAlign = zeros(80);
    textBig = zeros(80);
    textWhat = blank(80);
  }
}
function rect(x: int, y: int, w: int, h: int, c: int): void {
  const x0 = max(0, x);
  const x1 = min(W, x + w);
  const y0 = max(0, y);
  const y1 = min(H, y + h);
  let j = y0;
  while (j < y1) {
    let i = x0 + j * W;
    const end = x1 + j * W;
    while (i < end) { px[i] = c; i += 1; }
    j += 1;
  }
}
function box(x: int, y: int, w: int, h: int, c: int, edge: int): void {
  rect(x, y, w, h, edge);
  rect(x + 1, y + 1, w - 2, h - 2, c);
}
function pic(a: int[], x: int, y: int, scale: int, flip: boolean): void {
  const w = a[0];
  for (let j = 0; j < a[1]; j++) {
    for (let i = 0; i < w; i++) {
      const c = a[2 + j * w + (flip ? w - 1 - i : i)];
      if (c >= 0) { rect(x + i * scale, y + j * scale, scale, scale, c); }
    }
  }
}
/** 펫의 가운데 아래를 (x, y)에 놓습니다. frame: 0 앉기, 1·2 걷기, 3 기쁨, 4 엎드림. 걷는 그림은 원래 왼쪽을 봅니다. */
function pet(p: int, frame: int, x: int, y: int, scale: int, right: boolean): void {
  if (petPx.length < 2040) { rect(x - 6 * scale, y - 9 * scale, 12 * scale, 9 * scale, p === me ? GOLD : BLUE); return; }
  const from = (p * 5 + frame) * 204;
  for (let j = 0; j < 12; j++) {
    for (let i = 0; i < 17; i++) {
      const c = petPx[from + j * 17 + (right ? 16 - i : i)];
      if (c >= 0) { rect(x + (i - 8) * scale, y + (j - 12) * scale, scale, scale, c); }
    }
  }
}
function line(x0: int, y0: int, x1: int, y1: int, size: int, c: int): void {
  const n = max(1, max(abs(x1 - x0), abs(y1 - y0)));
  for (let i = 0; i <= n; i++) { rect(x0 + div((x1 - x0) * i, n) - div(size, 2), y0 + div((y1 - y0) * i, n) - div(size, 2), size, size, c); }
}
function text(what: string, x: int, y: int, c: int, align: int, big: int): void {
  if (textCount >= 80) { return; }
  textWhat[textCount] = what;
  textX[textCount] = x;
  textY[textCount] = y;
  textColor[textCount] = c;
  textAlign[textCount] = align;
  textBig[textCount] = big;
  textCount += 1;
}
/** 지금까지 그린 것을 좌우로 뒤집습니다. 글자는 자리만 옮깁니다. */
function mirror(): void {
  for (let j = 0; j < H; j++) {
    for (let i = 0; i < 160; i++) {
      const a = px[j * W + i];
      px[j * W + i] = px[j * W + W - 1 - i];
      px[j * W + W - 1 - i] = a;
    }
  }
  for (let i = 0; i < textCount; i++) {
    textX[i] = W - textX[i];
    textAlign[i] = 2 - textAlign[i];
  }
}
function tint(p: int): int { return p === me ? MINE : THEIRS; }
function gait(moving: boolean): int { return moving ? 1 + div(tick, 5) % 2 : 0; }

// ---- 한 장면 --------------------------------------------------------------------------------------------------
function draw(now: int): void {
  clear(PAPER);
  if (game === 0) { dodgeDraw(); }
  if (game === 1) { volleyDraw(); }
  if (game === 2) { magnetDraw(); }
  if (game === 3) { crownDraw(); }
  if (game === 4) { raceDraw(); }
  if (game === 5) { chalkDraw(); }
  if (game === 6) { pageDraw(); }
  if (game === 7) { fishDraw(); }
  if (game === 8) { landDraw(); }
  if (game === 9) { snackDraw(now); }
  if (game === 10) { comicDraw(); }
  if (game === 11) { cleanDraw(now); }
  if (game === 12) { memoryDraw(now); }
  if (game === 13) { planeDraw(now); }
  if (game === 14) { posterDraw(); }
  if (game === 15) { rollDraw(now); }
  if (MIRROR[game] === 1 && me === 1) { mirror(); }
  hud(now);
}
function hud(now: int): void {
  rect(0, 0, W, 19, CHALK);
  rect(0, 19, W, 2, DARKWOOD);
  rect(4, 4, 4, 11, MINE);
  rect(W - 8, 4, 4, 11, THEIRS);
  if (names.length > 1) {
    text(names[0], 11, 3, WHITE, 0, 0);
    text(names[1], W - 11, 3, WHITE, 2, 0);
  }
  const points = game === 0 || game === 1 || game === 5;
  text(points ? str(firm(me, now)) : scoreText(me), 132, 3, MINE, 2, 1);
  text(points ? str(firm(1 - me, now)) : scoreText(1 - me), 188, 3, THEIRS, 0, 1);
  const left = clamp(div(duration - now + TPS - 1, TPS), 0, SECONDS[game]);
  box(145, 2, 30, 15, left <= 5 ? REDC : CARD, INK);
  text(str(left), 160, 3, left <= 5 ? WHITE : INK, 1, 1);
}
// 상대가 막 받아친 입력이 늦게 오면 점수가 났다가 되돌아갑니다. 점수판에는 0.2초 동안 그대로인 점수만 올립니다.
let firmScore: int[] = [0, 0];
let firmTick: int[] = [0, 0];
let firmGame: int = -1;
let firmLast: int = 0;
function firm(p: int, now: int): int {
  if (game !== firmGame || now < firmLast || s[OVER] !== 0) { firmGame = game; firmScore[0] = s[0]; firmScore[1] = s[1]; firmTick[0] = now; firmTick[1] = now; }
  firmLast = now;
  if (s[p] === firmScore[p]) { firmTick[p] = now; } else if (now - firmTick[p] >= 6) { firmScore[p] = s[p]; }
  return firmScore[p];
}
function scoreText(p: int): string {
  if (game === 2) { return str(clamp(50 + div((p === 0 ? -s[ROPE] : s[ROPE]) * 50, LINE), 0, 100)) + '%'; }
  if (game === 3) { return str(div(s[p], 30)) + '초'; }
  if (game === 4) { return str(s[p]) + '%'; }
  if (game === 6) { return '실수 ' + str(s[p]); }
  if (game === 8) { return str(s[p]) + '칸'; }
  if (game === 10) { return str(div(s[p], 30)) + '쪽'; }
  if (game === 15) { return '오차 ' + str(s[p]); }
  return str(s[p]);
}
/** 결과 화면에 적는 이 경기의 점수. */
function finalText(p: int): string {
  // 한 틱 차이로 갈린 승부도 같은 수로 보이지 않게 잘게 적습니다.
  if (game === 3 || game === 10) { const part = div(s[p] % 30 * 10, 3); return str(div(s[p], 30)) + (part < 10 ? '.0' : '.') + str(part) + (game === 3 ? '초' : '쪽'); }
  if (game === 4) { const part = min(1000, div(s[DIST + p] * 10, COURSE)); return str(div(part, 10)) + '.' + str(part % 10) + '%'; }
  if (game === 2) {
    const pull = p === 0 ? -s[ROPE] : s[ROPE];
    const away = min(500, div(max(pull, -pull) * 500 + LINE - 1, LINE));
    const part = pull < 0 ? 500 - away : 500 + away;
    return str(div(part, 10)) + '.' + str(part % 10) + '%';
  }
  return scoreText(p);
}

function dodgeX(lane: int): int { return 160 + (me === 0 ? lane - 1 : 1 - lane) * 84; }
function dodgeDraw(): void {
  rect(0, 21, W, 159, 0xe9d3ab);
  for (let i = 0; i < 8; i++) { rect(0, 40 + i * 20, W, 1, 0xdcc190); }
  for (let i = 0; i < 3; i++) {
    const x = 160 + (i - 1) * 84;
    rect(x - 34, 21, 68, 159, 0xf1dfbd);
    rect(x - 34, 100, 68, 2, 0xd9bd8b);
    box(x - 30, 160, 60, 14, WOOD, INK);
    box(x - 30, 27, 60, 12, WOOD, INK);
  }
  for (let i = 0; i < 8; i++) {
    const n = NOTE + i * 4;
    if (s[n] === 2 - me && s[n + 2] <= 7) { box(dodgeX(s[n + 1]) - 30, 160, 60, 14, s[n + 1] === s[DLANE + me] ? GOLD : WOOD, INK); }
  }
  const them = 1 - me;
  pet(them, s[DHIT + them] > 0 ? 4 : s[DARM + them] > 0 ? 3 : 0, dodgeX(s[DLANE + them]), 60, 2, false);
  for (let i = 0; i < 8; i++) {
    const n = NOTE + i * 4;
    if (s[n] !== 0) {
      const mine = s[n] === me + 1;
      const gone = s[n + 3] - s[n + 2];
      const y = mine ? 142 - div(gone * 90, s[n + 3]) : 52 + div(gone * 92, s[n + 3]);
      const x = dodgeX(s[n + 1]);
      rect(x - 9, y + 14, 18, 2, 0xd2b584);
      pic(NOTEART, x - 9, y - 6, 2, div(tick, 4) % 2 === 0);
      rect(x - 9, y - 9, 18, 2, mine ? MINE : THEIRS);
    }
  }
  pet(me, s[DHIT + me] > 0 ? 4 : s[DARM + me] > 0 ? 3 : 0, dodgeX(s[DLANE + me]), 162, 2, false);
  for (let p = 0; p < 2; p++) {
    if (s[DHIT + p] > 0) { text('맞았다!', dodgeX(s[DLANE + p]), p === me ? 122 : 64, REDC, 1, 1); }
  }
}
function volleyDraw(): void {
  rect(0, 21, W, 137, 0xdfe9e2);
  for (let i = 0; i < 5; i++) { box(14 + i * 62, 34, 44, 34, 0xbfe0f2, 0x9fb7b0); }
  rect(0, 158, W, 22, WOOD);
  rect(0, 158, W, 2, INK);
  rect(0, 166, W, 1, DARKWOOD);
  box(157, 128, 6, 31, 0xd9534f, INK);
  rect(158, 134, 4, 2, WHITE);
  rect(158, 144, 4, 2, WHITE);
  if (s[VWAIT] === 0) {
    // 내 쪽으로 오는 공은 떨어질 자리를 바닥에 보여 줍니다.
    let x = s[BX];
    let y = s[BY];
    let v = s[BDY];
    while (y < FLOOR) { v += FALL; y += v; x += s[BDX]; }
    if (s[VSIDE] === me) { rect(div(x, 100) - 12, 159, 24, 3, GOLD); }
  }
  for (let p = 0; p < 2; p++) {
    const x = div(s[VX + p], 100);
    const moving = held(p, LEFT) || held(p, RIGHT);
    pet(p, s[VSWING + p] > 0 ? 3 : gait(moving), x, 159, 2, held(p, RIGHT));
    if (s[VHOLD + p] > 0) {
      box(x - 14, 126, 28, 5, CARD, INK);
      rect(x - 13, 127, div(min(8, s[VHOLD + p]) * 26, 8), 3, s[VHOLD + p] >= 8 ? REDC : GOLD);
    }
  }
  const bx = div(s[BX], 100);
  rect(bx - 6, 156, 12, 2, 0xb5815a);
  pic(BALLART, bx - 8, div(s[BY], 100) - 18, 2, div(tick, 6) % 2 === 0);
  if (s[VWAIT] > 8 && s[0] + s[1] > 0) { text(s[VLAST] === me + 1 ? '내 점수!' : '상대 점수', 160, 82, s[VLAST] === me + 1 ? BLUE : REDC, 1, 1); }
}
function magnetDraw(): void {
  rect(0, 21, W, 159, 0xe7d8bd);
  box(12, 92, 296, 50, WOOD, INK);
  rect(13, 93, 294, 4, 0xe0b98f);
  rect(159, 86, 2, 60, INK);
  for (let p = 0; p < 2; p++) {
    const goal = p === 0 ? 90 : 230;
    line(goal, 94, goal, 138, 2, tint(p));
    const x = p === 0 ? 34 : 286;
    pet(p, s[COLD + p] > 0 ? 4 : held(p, SPACE) ? 3 : 0, x, 90, 2, p === 0);
    pic(MAGNETART, p === 0 ? 40 : 252, 106, 2, false);
    box(x - 24, 148, 48, 10, CARD, INK);
    const heat = div(min(200, s[HEAT + p]) * 46, 200);
    rect(x - 23, 149, heat, 8, s[COLD + p] > 0 ? 0x9fb7c4 : s[HEAT + p] > 120 ? REDC : 0xf0a04b);
    rect(x - 23 + 27, 149, 1, 8, INK);
    if (s[COLD + p] > 0) { text('과열! 식히는 중', x, 162, REDC, 1, 0); }
  }
  const cx = 160 + div(s[ROPE], 100);
  for (let p = 0; p < 2; p++) {
    if (held(p, SPACE) && s[COLD + p] === 0) {
      for (let i = 0; i < 4; i++) {
        const a = p === 0 ? 72 : 248;
        const at = a + div((cx - a) * ((i * 10 + tick * 2) % 40), 40);
        rect(at, 114 + i % 2 * 6, 4, 2, tint(p));
      }
    }
  }
  pic(CASEART, cx - 20, 104, 2, false);
}
function crownDraw(): void {
  rect(0, 21, W, 159, 0xe9d3ab);
  for (let i = 0; i < 10; i++) { rect(i * 32, 21, 1, 159, 0xdcc190); }
  for (let i = 0; i < 6; i++) { rect(0, 26 + i * 28, W, 1, 0xdcc190); }
  for (let i = 0; i < 4; i++) {
    const d = i * 4;
    rect(DESKS[d] + 2, DESKS[d + 1] + 4, DESKS[d + 2], DESKS[d + 3], 0xcdb07e);
    box(DESKS[d], DESKS[d + 1], DESKS[d + 2], DESKS[d + 3], WOOD, INK);
    rect(DESKS[d] + 1, DESKS[d + 1] + 1, DESKS[d + 2] - 2, 3, 0xe0b98f);
  }
  if (s[CROWNED] === 0) { pic(CROWNART, div(s[KX], 100) - 11, div(s[KY], 100) - 8 - div(tick, 8) % 2, 2, false); }
  for (let k = 0; k < 2; k++) {
    const p = s[CY] <= s[CY + 1] ? k : 1 - k;
    const x = div(s[CX + p], 100);
    const y = div(s[CY + p], 100);
    const moving = held(p, LEFT) || held(p, RIGHT) || held(p, UP) || held(p, DOWN);
    rect(x - 12, y + 7, 24, 3, tint(p));
    if (s[DASH + p] > 0) {
      for (let i = 1; i < 4; i++) { rect(x - s[FACEX + p] * i * 9 - 3, y - s[FACEY + p] * i * 9 - 3, 6, 6, 0xf7ecd6); }
    }
    pet(p, s[REST + p] > 0 ? 4 : s[DASH + p] > 0 ? 3 : gait(moving), x, y + 9, 2, s[FACEX + p] > 0);
    if (s[CROWNED] === p + 1) {
      pic(CROWNART, x - 11, y - 30, 2, false);
      if (s[GUARD] > 0 && div(tick, 3) % 2 === 0) { rect(x - 16, y - 12, 2, 18, WHITE); rect(x + 14, y - 12, 2, 18, WHITE); }
    }
  }
}
function raceDraw(): void {
  for (let row = 0; row < 2; row++) {
    const p = row === 1 ? me : 1 - me;
    const top = row === 1 ? 104 : 22;
    const floor = top + 60;
    const from = div(s[DIST + p], 100) - 70;
    rect(0, top, W, 62, row === 1 ? 0xdcebf5 : 0xe4eee6);
    for (let i = 0; i < 8; i++) {
      const w = i * 48 - ((from % 48 + 48) % 48);
      box(w, top + 6, 34, 24, 0xc4def0, 0xa9bcc4);
    }
    rect(0, floor, W, 14, WOOD);
    rect(0, floor, W, 2, INK);
    const flag = COURSE - from;
    if (flag < W + 20) {
      for (let i = 0; i < 10; i++) { rect(flag + i % 2 * 5, top + 2 + i * 6, 5, 6, INK); rect(flag + 5 - i % 2 * 5, top + 2 + i * 6, 5, 6, WHITE); }
    }
    for (let i = 0; i < BLOCKS; i++) {
      const x = s[BLOCK + i] - from;
      if (x > -30 && x < W + 30) {
        if (s[BLOCKKIND + i] === 0) { pic(CASEART, x - 6, floor - 11, 1, false); } else {
          box(x - 3, top, 14, floor - top - 16, 0xa9d3ee, INK);
          for (let k = 0; k < 6; k++) { rect(x - 2, top + 4 + k * 7, k % 2 === 0 ? 6 : 4, 1, INK); }
        }
      }
    }
    const air = 20 - s[AIR + p];
    const up = s[AIR + p] > 0 ? div(air * (20 - air) * 34, 100) : 0;
    rect(60, floor - 1, 20, 2, DARKWOOD);
    pet(p, s[TRIP + p] > 0 || s[SLIDE + p] > 0 ? 4 : s[AIR + p] > 0 ? 3 : gait(true), 70, floor + 1 - up, 2, true);
    if (s[TRIP + p] > 0) { text('꽈당!', 70, top + 14, REDC, 1, 1); }
    if (s[PACE + p] > 400 && s[TRIP + p] === 0) { for (let i = 0; i < 3; i++) { rect(30 - i * 6, floor - 8 - i * 7, 14, 2, WHITE); } }
  }
  box(60, 97, 200, 8, CARD, INK);
  for (let k = 0; k < 2; k++) {
    const p = k === 0 ? 1 - me : me;
    rect(61 + div(min(COURSE, div(s[DIST + p], 100)) * 192, COURSE), 95, 6, 12, INK);
    rect(62 + div(min(COURSE, div(s[DIST + p], 100)) * 192, COURSE), 96, 4, 10, tint(p));
  }
}
function chalkDraw(): void {
  rect(0, 21, W, 159, 0x2c574b);
  for (let i = 1; i < 8; i++) { rect(i * 40, 21, 1, 159, 0x33604f); }
  for (let y = 0; y < CH; y++) {
    for (let x = 0; x < CW; x++) {
      const c = s[BOARD + y * CW + x];
      if (c > 0) { rect(x * 5, 20 + y * 5, 5, 5, tint(c - 1)); rect(x * 5 + 1, 21 + y * 5, 2, 2, WHITE); }
    }
  }
  for (let p = 0; p < 2; p++) {
    const x = s[HX + p] * 5 + 2;
    const y = 20 + s[HY + p] * 5 + 2;
    const hit = (s[CRASH] & (p + 1)) !== 0;
    pet(p, hit ? 4 : gait(s[PAUSE] === 0), x, y + 7, 1, s[DIR + p] === 1);
    if (hit) { text('쿵!', x, max(24, y - 20), WHITE, 1, 1); }
    if (s[RUB + p] > 0) { pic(ERASERART, p === 0 ? 4 : W - 14, 172, 1, false); }
  }
  if (s[PAUSE] > 0 && s[CRASH] === 3) { text('동시에 쿵! 무득점', 160, 90, WHITE, 1, 1); }
}
function pageDraw(): void {
  rect(0, 21, W, 159, 0xf4ead2);
  for (let i = 0; i < 9; i++) { rect(0, 30 + (i * 20 - div(s[SCROLL], 200) % 20 + 20) % 180, W, 1, 0xe3d6b8); }
  rect(159, 21, 2, 159, 0xe3d6b8);
  for (let r = 0; r < ROWS; r++) {
    const y = 20 + r * 30 - div(s[SCROLL], 100);
    if (y > 16 && y < H) {
      for (let k = 0; k < 5; k++) {
        const kind = s[PAGE + r * 5 + k];
        const old = s[CREAK + r * 5 + k];
        if (kind === 1) { box(k * 64 + 3, y, 58, 6, BLUE, INK); rect(k * 64 + 5, y + 1, 54, 1, 0x86b2de); }
        if (kind === 2 && (old < 22 || div(old, 3) % 2 === 0)) {
          box(k * 64 + 3, y, 58, 5, old > 0 ? 0xf0a04b : 0xe8c88f, INK);
          line(k * 64 + 20, y, k * 64 + 24, y + 4, 1, INK);
          line(k * 64 + 40, y + 4, k * 64 + 43, y, 1, INK);
        }
      }
    }
  }
  for (let k = 0; k < 2; k++) {
    const p = k === 0 ? 1 - me : me;
    const y = 20 + div(s[PY + p] - s[SCROLL], 100);
    const moving = held(p, LEFT) || held(p, RIGHT);
    if (s[PSAFE + p] === 0 || div(tick, 3) % 2 === 0) { pet(p, s[PROW + p] === 0 ? 3 : gait(moving), div(s[PX + p], 100), y + 1, 2, held(p, RIGHT)); }
    rect(div(s[PX + p], 100) - 5, y - 26, 10, 2, tint(p));
  }
  rect(0, 21, W, 5, 0x8c4a3a);
  for (let i = 0; i < 20; i++) { rect(i * 16, 26, 8, 3, 0x8c4a3a); }
  rect(0, 177, W, 3, 0x6d5a45);
}
function fishDraw(): void {
  rect(0, 21, W, 32, 0xe7d8bd);
  box(4, 52, 312, 126, 0xcfe4ea, INK);
  rect(5, 53, 310, 6, 0xe3f1f4);
  rect(5, 160, 310, 17, 0xbcd6de);
  for (let i = 0; i < ITEMS; i++) {
    const o = ITEM + i * 4;
    if (s[o + 3] === 0 || (s[o + 3] > 0 && s[o + 3] < 15)) {
      if (s[o + 2] === 2) { pic(CLAMPART, s[o] - 6, s[o + 1] - 5, 1, false); } else { pic(CLIPART, s[o] - 3, s[o + 1] - 5, 1, false); }
    }
  }
  for (let p = 0; p < 2; p++) {
    const ax = p === 0 ? 105 : 215;
    const x = div(hookX(p), 100);
    const y = div(hookY(p), 100);
    pet(p, s[FMODE + p] === 0 ? 0 : 3, p === 0 ? 72 : 248, 52, 2, p === 0);
    box(p === 0 ? 86 : 212, 38, 22, 5, WOOD, INK);
    line(ax, 40, x, y - 4, 1, INK);
    const load = s[LOAD + p];
    if (load > 0) {
      if (s[ITEM + load * 4 - 2] === 2) { pic(CLAMPART, x - 6, y + 3, 1, false); } else { pic(CLIPART, x - 3, y + 3, 1, false); }
    }
    box(x - 5, y - 4, 10, 6, REDC, INK);
    rect(x - 4, y + 1, 3, 3, 0xcfd3d6);
    rect(x + 1, y + 1, 3, 3, 0xcfd3d6);
    rect(x - 5, y - 6, 10, 2, tint(p));
    if (s[MISS + p] > 0) { text('같이 잡아서 놓쳤다!', 160, 62, REDC, 1, 1); }
  }
}
function landDraw(): void {
  rect(0, 20, W, 160, 0xf1e6cf);
  for (let y = 0; y < LH; y++) {
    for (let x = 0; x < LW; x++) {
      const i = y * LW + x;
      const land = s[LAND + i];
      const path = s[PATH + i];
      if (land > 0) { rect(x * 8, 20 + y * 8, 8, 8, land === me + 1 ? ((x + y) % 2 === 0 ? 0xffe08a : 0xffd970) : ((x + y) % 2 === 0 ? 0xb9dcf5 : 0xa9d3ee)); } else if ((x + y) % 2 === 0) { rect(x * 8, 20 + y * 8, 8, 8, 0xeadcc0); }
      if (path > 0) { rect(x * 8 + 2, 22 + y * 8, 4, 4, path === me + 1 ? 0xe8913a : BLUE); }
    }
  }
  for (let k = 0; k < 2; k++) {
    const p = k === 0 ? 1 - me : me;
    const x = s[HX + p] * 8 + 4;
    const y = 28 + s[HY + p] * 8;
    pet(p, s[LCUT + p] > 0 ? 4 : gait(s[DIR + p] < 4), x, y + 1, 1, s[DIR + p] === 1);
    if (s[LCUT + p] > 0) { text('선이 끊겼다!', clamp(x, 40, 280), max(24, y - 26), REDC, 1, 0); }
  }
}
/** 고르는 시간이 얼마나 남았는지. */
function pickBar(now: int, length: int, choose: int, y: int): void {
  const left = max(0, choose - now % length);
  box(110, y, 100, 6, CARD, INK);
  rect(111, y + 1, div(left * 98, choose), 4, left < 15 ? REDC : GOLD);
}
function snackDraw(now: int): void {
  rect(0, 21, W, 159, 0xf2dfc4);
  rect(0, 134, W, 46, WOOD);
  rect(0, 134, W, 2, INK);
  for (let i = 0; i < 16; i++) { rect(i * 20, 21, 10, 12, REDC); rect(i * 20 + 10, 21, 10, 12, WHITE); }
  const shown = tick % 90 > 66;
  for (let i = 0; i < 3; i++) {
    const x = 78 + i * 82;
    const picked = u[UPICK] === i + 1 && !shown;
    if (picked) { box(x - 37, 56, 74, 80, 0xffe8a6, INK); }
    const count = s[BASKET + i];
    for (let k = 0; k < min(9, count); k++) { pic(BREADART, x - 27 + k % 3 * 18, 102 - div(k, 3) * 13, 2, false); }
    box(x - 30, 112, 60, 22, 0xd8a86a, INK);
    for (let k = 0; k < 7; k++) { rect(x - 26 + k * 8, 114, 1, 18, DARKWOOD); }
    text(str(count) + '개', x, 116, INK, 1, 1);
    text(str(i + 1), x, 138, picked ? INK : WHITE, 1, 1);
  }
  for (let p = 0; p < 2; p++) {
    const pick = shown ? s[PICK + p] : 0;
    const side = p === me ? -1 : 1;
    pet(p, shown && s[GAIN + p] > 0 ? 3 : shown ? 4 : 0, pick > 0 ? 78 + (pick - 1) * 82 + side * 14 : 160 + side * 142, pick > 0 ? 172 : 176, 2, p === me);
    if (shown) { text(pick === 0 ? '못 골랐어요' : s[GAIN + p] > 0 ? '+' + str(s[GAIN + p]) : '빈손!', pick > 0 ? 78 + (pick - 1) * 82 + side * 16 : 160 + side * 120, pick > 0 ? 40 : 100, s[GAIN + p] > 0 ? BLUE : REDC, 1, 1); }
  }
  if (!shown) { pickBar(now, 90, 66, 44); }
  text(str(min(6, div(now, 90) + 1)) + '/6', 8, 36, INK, 0, 0);
}
function comicDraw(): void {
  const reader = comicReader();
  const watcher = 1 - reader;
  rect(0, 21, W, 159, 0xe9e2cf);
  box(150, 32, 150, 70, CHALK, DARKWOOD);
  rect(160, 44, 60, 2, 0x7fa294);
  rect(160, 54, 84, 2, 0x7fa294);
  rect(160, 64, 44, 2, 0x7fa294);
  rect(0, 146, W, 34, 0xd9bd8b);
  const looking = s[LOOK] > 0;
  const lead = looking && s[LOOK] > STARE;
  const staring = looking && !lead && s[REAL] === 1;
  const sway = lead ? (div(tick, 3) % 2 === 0 ? 3 : -3) : 0;
  // 단속자는 칠판을 보고 있다가 어깨를 들썩이고, 진짜일 때만 돌아봅니다.
  if (staring) {
    for (let i = 0; i < 9; i++) { rect(214 - i * 14, 124 - i, 14, 4 + i * 4, 0xfff1b8); }
    pet(watcher, 0, 236, 148, 3, false);
    text('!', 236, 92, REDC, 1, 1);
  } else {
    pet(watcher, 1, 236 + sway, 148, 3, true);
    if (lead) { text('?', 236, 92, INK, 1, 1); }
  }
  const reading = held(reader, SPACE) && s[CAUGHT] === 0;
  box(34, 134, 92, 14, WOOD, INK);
  rect(42, 148, 8, 11, DARKWOOD);
  rect(110, 148, 8, 11, DARKWOOD);
  pet(reader, s[CAUGHT] > 0 ? 4 : reading ? 3 : 0, 80, 136, 3, true);
  if (reading) { pic(COMICART, 65, 122, 2, div(tick, 8) % 2 === 0); } else { box(70, 128, 24, 7, REDC, INK); }
  if (s[CAUGHT] > 0) { text('들켰다! 두 쪽 잃음', 80, 74, REDC, 1, 1); }
  for (let i = 0; i < 3; i++) { box(152 + i * 12, 108, 10, 8, i < s[LOOKS] ? REDC : 0xd9d2c0, INK); }
  if (me === reader) {
    text('내 차례: 스페이스를 누르는 동안 읽어요', 160, 162, INK, 1, 0);
  } else {
    text('클릭: 돌아보기 ' + str(s[LOOKS]) + '번', 116, 162, INK, 1, 0);
    box(222, 154, 92, 22, s[FAKES] > 0 ? 0xffe8a6 : 0xd9d2c0, INK);
    text('어깨짓 (속임수) ' + str(s[FAKES]), 268, 160, INK, 1, 0);
  }
  text(tick < 450 ? '앞 차례' : '뒤 차례', 8, 24, INK, 0, 0);
}
function cleanDraw(now: int): void {
  rect(0, 21, W, 159, 0xdfe5df);
  const shown = tick % 60 > 42;
  for (let i = 0; i < 3; i++) {
    const y = 28 + i * 40;
    const at = s[DUST + i];
    const mine = u[UPICK] === i + 1 && !shown;
    box(30, y, 260, 36, at === 2 ? (me === 0 ? 0xffe08a : 0xb9dcf5) : at === -2 ? (me === 1 ? 0xffe08a : 0xb9dcf5) : mine ? 0xfff1c4 : 0xf4efe2, mine ? 0xe8913a : INK);
    for (let k = 0; k < 5; k++) { rect(159 + (k - 2) * 52, y + 2, 2, 32, k === 2 ? 0x9a9a90 : 0xd3ccb8); }
    text(str(i + 1), MIRROR[game] === 1 && me === 1 ? W - 14 : 14, y + 11, mine ? REDC : INK, 1, 1);
    if (abs(at) < 2) { pic(DUSTART, 144 + at * 52, y + 12, 2, false); } else { text('깨끗!', 160 + (at > 0 ? 60 : -60), y + 10, (at === 2) === (me === 0) ? BLUE : REDC, 1, 1); }
  }
  for (let p = 0; p < 2; p++) {
    const pick = shown ? s[CPICK + p] : 0;
    const lane = pick % 4;
    const x = p === 0 ? 44 : 276;
    if (lane > 0) {
      const y = 28 + (lane - 1) * 40;
      const step = min(24, (tick % 60 - 42) * 3);
      pet(p, 3, p === 0 ? x + step : x - step, y + 34, 2, p === 0);
      if (pick >= 4) { pic(MOPART, p === 0 ? x + step + 14 : x - step - 30, y + 10, 2, p === 1); } else { pic(BROOMART, p === 0 ? x + step + 14 : x - step - 32, y + 10, 2, p === 1); }
    } else {
      pet(p, 0, p === 0 ? 24 : 296, 176, 2, p === 0);
    }
  }
  box(112, 152, 96, 20, s[MOP + me] === 0 ? 0xd9d2c0 : u[UMOP] === 1 ? GOLD : CARD, INK);
  text(s[MOP + me] === 0 ? '대걸레 다 씀' : u[UMOP] === 1 ? '대걸레 준비!' : '대걸레 (스페이스)', 160, 156, INK, 1, 0);
  if (!shown) { pickBar(now, 60, 42, 173); }
}
function thing(i: int, x: int, y: int, scale: int): void {
  if (i === 0) { pic(PENCILART, x, y, scale, false); }
  if (i === 1) { pic(ERASERART, x + scale, y + 4 * scale, scale, false); }
  if (i === 2) { pic(RULERART, x, y, scale, false); }
  if (i === 3) { pic(SCISSORSART, x, y, scale, false); }
  if (i === 4) { pic(GLUEART, x, y, scale, false); }
  if (i === 5) { pic(TAPEART, x, y, scale, false); }
  if (i === 6) { pic(CUPART, x, y, scale, false); }
  if (i === 7) { pic(STAPLERART, x, y, scale, false); }
}
function memoryDraw(now: int): void {
  rect(0, 21, W, 159, 0xe7d8bd);
  box(38, 32, 244, 106, WOOD, INK);
  const looking = now < VIEW;
  const done = tick > 585;
  let answer = s[ANSWER + me]; // 채점할 때는 낸 답을 보입니다: 다시 들어와 놓던 자리가 비어 있어도 같습니다.
  for (let k = 0; k < 10; k++) {
    const x = memoryCellX(k);
    const y = memoryCellY(k);
    const over = !looking && mouseX >= x && mouseX < x + 44 && mouseY >= y && mouseY < y + 44;
    box(x, y, 44, 44, over && u[UHAND] > 0 ? 0xffe8a6 : 0xf3e4c6, DARKWOOD);
  }
  for (let i = 0; i < THINGS; i++) {
    const spot = s[SPOT + i];
    if (looking) { thing(i, memoryCellX(spot) + 10, memoryCellY(spot) + 10, 2); } else {
      const at = (done ? answer % 11 : u[UPLACE + i]) - 1;
      answer = div(answer, 11);
      if (at >= 0) {
        if (done) { box(memoryCellX(at), memoryCellY(at), 44, 44, at === spot ? 0xcfe8c4 : 0xf5c6bf, INK); }
        thing(i, memoryCellX(at) + 10, memoryCellY(at) + 10, 2);
      } else {
        box(24 + i * 34, 144, 32, 30, u[UHAND] === i + 1 ? GOLD : CARD, INK);
        thing(i, 28 + i * 34, 147, 2);
      }
    }
  }
  if (looking) { text('자리를 외우세요! ' + str(div(VIEW - now + 29, 30)), 160, 150, INK, 1, 1); }
  if (done) { text('나 ' + str(s[me]) + '개 · 상대 ' + str(s[1 - me]) + '개', 160, 150, INK, 1, 1); }
}
function planeDraw(now: int): void {
  const turn = min(2, div(tick, 240));
  rect(0, 21, W, 135, 0xcfe7f5);
  rect(0, 21, W, 30, 0xb9dcf0);
  for (let i = 0; i < 3; i++) { rect(60 + i * 96, 38 + i % 2 * 12, 26, 6, WHITE); rect(66 + i * 96, 34 + i % 2 * 12, 14, 4, WHITE); }
  rect(0, 156, W, 24, 0xe8dcc6);
  rect(0, 156, W, 2, INK);
  box(0, 146, 44, 12, WOOD, INK);
  const w = s[WIND + turn];
  text('바람', 128, 26, INK, 2, 0);
  for (let i = 0; i < abs(w); i++) {
    const x = w > 0 ? 136 + i * 14 : 180 - i * 14;
    line(x, 33, x + 8, 33, 2, BLUE);
    line(w > 0 ? x + 8 : x, 33, x + 4, 29, 2, BLUE);
    line(w > 0 ? x + 8 : x, 33, x + 4, 37, 2, BLUE);
  }
  const t = div(planeTarget(min(tick, duration - 1)), 100);
  box(t - 14, 154, 28, 5, REDC, INK);
  rect(t - 5, 155, 10, 3, WHITE);
  rect(t, 138, 1, 16, INK);
  rect(t + 1, 138, 9, 6, GOLD);
  for (let p = 0; p < 2; p++) {
    if (s[FLY + p] === 1 || s[FLY + p] === 2) {
      let x = 2600;
      let y = TOSS;
      let vx = s[SENT + p] % 128 * 5;
      let vy = div(s[SENT + p], 128) * -4;
      let n = 0;
      while (y < SILL && n <= tick - sealTick(turn)) {
        vx += w;
        vy += 14;
        x += vx;
        y += vy;
        n += 1;
        if (n % 3 === 0) { rect(div(x, 100), div(y, 100), 2, 2, tint(p)); }
      }
      pic(PLANEART, div(s[AX + p], 100) - 12, div(s[AY + p], 100) - 12, 2, false);
      rect(div(s[AX + p], 100) - 6, div(s[AY + p], 100) + 2, 12, 2, tint(p));
    }
    if (s[FLY + p] === 2) { text((p === me ? '나 ' : '상대 ') + str(div(s[OFF + p], 100)) + '칸', p === me ? 60 : 260, 162, p === me ? INK : BLUE, 1, 0); }
    if (s[FLY + p] === 3) { text(p === me ? '던지지 못했어요' : '상대가 못 던졌어요', p === me ? 60 : 260, 162, REDC, 1, 0); }
  }
  if (now % 240 < 150) {
    pic(PLANEART, 14, 105, 2, false);
    const aim = u[UDRAG] === 1 ? planeAim(mouseX, mouseY) : u[UAIM];
    if (aim > 0) {
      const ax = aim % 128;
      const ay = div(aim, 128);
      line(26, 117, 26 + div(ax * 2, 3), 117 - div(ay * 2, 3), 2, u[UDRAG] === 1 ? 0xe8913a : INK);
      box(24 + div(ax * 2, 3), 115 - div(ay * 2, 3), 6, 6, GOLD, INK);
    }
    pickBar(now, 240, 150, 170);
  }
  pet(me, now % 240 >= 150 && now % 240 < 170 ? 3 : 0, 22, 147, 2, true);
  text(str(turn + 1) + '/3', 8, 24, INK, 0, 0);
}
function posterDraw(): void {
  rect(0, 21, W, 159, 0xcdb99a);
  for (let k = 0; k < 2; k++) {
    const p = k === 0 ? me : 1 - me;
    const left = k === 0 ? 16 : 176;
    rect(left - 2, 34, 134, 132, 0xb29d7c);
    box(left - 4, 30, 136, 134, WHITE, INK);
    rect(left + 8, 40, 112, 10, 0xf7c9a9);
    box(left + 36, 74, 56, 40, 0xd9ecf6, 0xb8cdd8);
    rect(left + 14, 128, 100, 3, 0xe4dccb);
    rect(left + 14, 136, 76, 3, 0xe4dccb);
    for (let i = 0; i < 100; i++) {
      const x = left + s[TEAR + i * 2];
      const y = 34 + s[TEAR + i * 2 + 1];
      rect(x - 1, y, 3, 2, 0x7a6350);
    }
    for (let i = 0; i < s[STRIPS + p]; i++) {
      const o = STRIP + p * 48 + i * 4;
      line(left + s[o], 34 + s[o + 1], left + s[o + 2], 34 + s[o + 3], 9, k === 0 ? 0xf5df8f : 0xb9dcf0);
    }
    for (let i = 0; i < 100; i++) {
      if ((s[COVER + i] & (p + 1)) !== 0) { rect(left + s[TEAR + i * 2], 34 + s[TEAR + i * 2 + 1], 1, 1, 0xc9a24b); }
    }
    for (let i = 0; i < WORDS; i++) {
      const x = left + s[WORD + i * 2];
      const y = 34 + s[WORD + i * 2 + 1];
      const hidden = posterHidden(p, i);
      if (hidden) { box(x - 8, y - 8, 16, 16, 0xf5c6bf, REDC); }
      text(LETTERS[i], x, y - 7, hidden ? REDC : INK, 1, 0);
    }
    box(left - 4, 167, 136, 12, CARD, INK);
    rect(left - 3, 168, div(s[TAPE + p] * 134, TAPES), 10, k === 0 ? GOLD : THEIRS);
    text('남은 테이프', left + 64, 168, INK, 1, 0);
  }
  if (u[UDRAG] === 1) {
    const end = posterEnd(mouseX, mouseY);
    line(16 + u[UX0], 34 + u[UY0], 16 + end % 128, 34 + div(end, 128), 9, 0xfff1b8);
    line(16 + u[UX0], 34 + u[UY0], 16 + end % 128, 34 + div(end, 128), 1, INK);
  }
}
const LETTERS: string[] = ['우', '리', '반', '도', '서', '관', '날'];
/** 목도리: 0 민무늬, 1 줄무늬, 2 방울무늬. 색뿐 아니라 무늬로도 구별됩니다. */
function scarf(kind: int, x: int, y: int, scale: int): void {
  const cloth = kind === 0 ? REDC : kind === 1 ? BLUE : GREEN;
  rect(x - 6 * scale, y, 12 * scale, 2 * scale, cloth);
  rect(x + 2 * scale, y + 2 * scale, 3 * scale, 3 * scale, cloth);
  for (let i = 0; i < 3; i++) {
    if (kind === 1) { rect(x + (i * 4 - 5) * scale, y, scale, 2 * scale, WHITE); }
    if (kind === 2) { rect(x + (i * 4 - 5) * scale, y + scale * (i % 2), scale, scale, GOLD); }
  }
}
function rollDraw(now: int): void {
  const turn = min(2, div(tick, 240));
  const at = tick % 240;
  const mine = s[CLASS + turn];
  rect(0, 21, W, 159, 0xe6eee4);
  rect(0, 136, W, 44, 0xd9bd8b);
  rect(0, 136, W, 2, INK);
  box(236, 56, 70, 82, 0xb5815a, INK);
  box(244, 64, 54, 74, 0x6d5a45, INK);
  text('우리 반', 271, 42, INK, 1, 1);
  for (let i = 0; i < WALKERS; i++) {
    const o = WALK + (turn * WALKERS + i) * 3;
    const gone = at - s[o];
    if (gone >= 0 && gone < 45 && tick < duration) {
      const into = s[o + 1] === 1;
      const x = into ? 10 + gone * 6 : 274 - gone * 6;
      pet(i % 2, 1 + div(gone, 4) % 2, x, 138 + i % 3 * 8, 2, into);
      scarf(s[o + 2], x, 129 + i % 3 * 8, 2);
    }
  }
  box(8, 44, 86, 48, CARD, INK);
  text('우리 반 목도리', 51, 48, INK, 1, 0);
  scarf(mine, 51, 68, 3);
  box(116, 44, 96, 48, GOLD, INK);
  if (at < 30) { text('처음 ' + str(s[FIRST + turn]) + '마리', 164, 60, INK, 1, 1); } else if (at > 216) {
    text('정답 ' + str(s[RIGHTS + turn]) + '마리', 164, 50, REDC, 1, 1);
    text('나 ' + str(s[COUNTED + me]) + ' · 상대 ' + str(s[COUNTED + 1 - me]), 164, 70, INK, 1, 0);
  } else {
    text(str(u[UCOUNT]) + '마리', 164, 60, INK, 1, 1);
  }
  text(str(turn + 1) + '/3', 8, 24, INK, 0, 0);
}

// ---- 종목 그림 ------------------------------------------------------------------------------------------------
/** 목록에 쓰는 48 × 30칸 그림을 px의 왼쪽 위에 그립니다. */
function icon(which: int): void {
  clear(PAPER);
  const g = category(which);
  rect(0, 0, 48, 30, g === 0 ? 0xfbdcc4 : g === 1 ? 0xd7ebd3 : g === 2 ? 0xe5dcf3 : 0xd3e6f5);
  if (which === 0) { pic(NOTEART, 6, 4, 2, false); pic(NOTEART, 26, 13, 2, true); }
  if (which === 1) { pic(BALLART, 4, 4, 2, false); box(30, 10, 5, 20, REDC, INK); }
  if (which === 2) { pic(MAGNETART, 2, 5, 1, false); pic(MAGNETART, 32, 5, 1, false); pic(CASEART, 14, 15, 1, false); }
  if (which === 3) { pic(CROWNART, 13, 7, 2, false); }
  if (which === 4) { pic(CASEART, 4, 17, 1, false); box(32, 0, 8, 17, 0xa9d3ee, INK); rect(0, 28, 48, 2, INK); }
  if (which === 5) { rect(0, 0, 48, 30, CHALK); line(4, 6, 24, 6, 3, MINE); line(24, 6, 24, 22, 3, MINE); line(44, 14, 32, 14, 3, THEIRS); pic(ERASERART, 30, 21, 1, false); }
  if (which === 6) { box(4, 6, 24, 5, BLUE, INK); box(22, 15, 22, 5, 0xe8c88f, INK); box(6, 24, 20, 5, BLUE, INK); }
  if (which === 7) { line(24, 0, 16, 12, 1, INK); box(11, 11, 10, 6, REDC, INK); pic(CLIPART, 30, 16, 1, false); pic(CLAMPART, 6, 19, 1, false); }
  if (which === 8) { rect(4, 4, 18, 14, 0xffd970); rect(28, 12, 16, 14, 0xa9d3ee); line(22, 10, 27, 10, 2, 0xe8913a); line(27, 10, 27, 4, 2, 0xe8913a); }
  if (which === 9) { for (let i = 0; i < 3; i++) { box(2 + i * 15, 18, 14, 10, 0xd8a86a, INK); pic(BREADART, 4 + i * 15, 11, 1, false); } }
  if (which === 10) { pic(COMICART, 9, 7, 2, false); }
  if (which === 11) { pic(BROOMART, 4, 5, 2, false); pic(DUSTART, 26, 18, 1, false); }
  if (which === 12) { thing(0, 4, 3, 1); thing(3, 20, 14, 1); thing(6, 33, 4, 1); }
  if (which === 13) { pic(PLANEART, 6, 4, 2, false); box(30, 25, 14, 4, REDC, INK); }
  if (which === 14) { box(9, 2, 30, 26, WHITE, INK); line(16, 4, 30, 26, 2, 0x7a6350); line(14, 10, 30, 16, 5, 0xf5df8f); }
  if (which === 15) { scarf(0, 12, 4, 1); scarf(1, 32, 4, 1); scarf(2, 22, 16, 2); }
}
/** 그림이 두 플랫폼에서 같은지 견주는 값. */
function inkDigest(): int {
  let h = 7;
  for (let i = 0; i < W * H; i++) { h = (h * 31 + px[i]) % 1000003; }
  return h;
}
