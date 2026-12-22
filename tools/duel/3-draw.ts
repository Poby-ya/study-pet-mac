
// ---- 그림 도구 ------------------------------------------------------------------------------------------------
// 320 × 224 칸의 색 배열(px)에 직접 그립니다. 위 180줄이 경기장이고 아래 44줄은 조작법을 적는 안내판입니다. 글자는 text*에 모아 두고 플랫폼이 그 위에 씁니다.
//#region native
function blank(n: int): string[] { return new Array(n).fill(''); }
//#endregion
const DEEP: int = 224;
let px: int[] = [];
/** 여기부터 아래에는 그리지 않습니다. 안내판을 그릴 때만 맨 아래까지 엽니다. */
let floorY: int = 180;
/** 지금 틱에서 다음 틱까지 온 만큼(%). 화면은 1초에 60번, 규칙은 30번 돕니다. */
let part: int = 100;
/** 두 사람의 책상 펫: 사람 2 × 자세 5(앉기·걷기·걷기·기쁨·엎드림) × 19줄 × 21칸, 빈칸은 -1. 펫은 17×12이고 모자가 나올 자리를 위로 7줄, 양옆으로 2칸 둡니다. */
const PETW: int = 21;
const PETH: int = 19;
const PETDX: int = 2;
const PETDY: int = 7;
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
const COMICART: int[] = art('kkkkkkkkkkkkkkk', 'krrwwwwkwwwwrrk', 'kwwwkkwkwkkwwwk', 'kwkkwwwkwwwkkwk', 'kwwwkkwkwkkwwwk', 'kwkkwwwkwwwkkwk', 'kwwwwwwkwwwwwwk', '.kkkkkkkkkkkkk.');
const DUSTART: int[] = art('......kkkk......', '...kkkddddkk....', '..kddlddddldk...', '.kdddddlddddkkk.', 'kdlddddddddldddk', 'kddddlddddddddlk', 'kdddddddldddddk.', '.kkkkkkkkkkkkk..');
const BROOMART: int[] = art('.......kk', '......knk', '.....knk.', '....knk..', '...knk...', '.kknk....', 'kyyyk....', 'kyoyyk...', 'kyoyoyk..', '.kkkkkk..');
const TEACHFRONT: int[] = art('....hhhhhhhhhh....', '...hhhhhhhhhhhh...', '..hhhhhhhhhhhhhh..', '..hhhffffffffhhh..', '..hhffffffffffhh..', '..hfkkkffffkkkfh..', '..hfffkkffkkfffh..', '..hfkkkkffkkkkfh..', '..hfkwrkkkkrwkfh..', '..hfkkkkffkkkkfh..', '...fcffffffffcf...', '...ffffkkkkffff...', '....ffkrrrrkff....', '.....ffkkkkff.....', '.......ffff.......', '....iiiiwwiiii....', '...iiiiiwwiiiiii..', '..iiiiiiwwiiiiii..', '..iijiiiwwiiijii..', '..iijiiiiiiiijii..', '..iijiiiyyiiijii..', '..iijiiiiiiiijii..', '..ffjiiiiiiiijff..', '....jjjjjjjjjj....', '....jjjjjjjjjj....', '....jjjjjjjjjj....');
const TEACHBACK: int[] = art('....hhhhhhhhhh....', '...hhhhhhhhhhhh...', '..hhhhhHHHHhhhhh..', '..hhhhHHHHHHhhhh..', '..hhhhHHHHHHhhhh..', '..hhhhhHHHHhhhhh..', '..hhhhhhhhhhhhhh..', '..fhhhhhhhhhhhhf..', '..fhhhhhhhhhhhhf..', '..fhhhhhhhhhhhhf..', '...hhhhhhhhhhhh...', '...fhhhhhhhhhhf...', '....fhhhhhhhhf....', '.....ffffffff.....', '.......ffff.......', '....iiiiiiiiii....', '...iiiiiiiiiiiii..', '..iiiiiiiiiiiiii..', '..iijiiiiiiiijii..', '..iijiiiiiiiijii..', '..iijiiiiiiiijii..', '..iijiiiiiiiijii..', '..ffjiiiiiiiijff..', '....jjjjjjjjjj....', '....jjjjjjjjjj....', '....jjjjjjjjjj....');
const FISHART: int[] = art('....kkkkkk......', '..kkccccbbkk..kk', '.kcccccbbbbbkkbk', 'kcwkcccbbbbbbbbk', 'kckkcccbbbbbbbbk', 'kccccccbbbbbbbbk', '.kcccccbbbbbkkbk', '..kkccccbbkk..kk', '....kkkkkk......');
const TACKART: int[] = art('...kkk...', '..krrrk..', '..krwrk..', '..krrrk..', '.krrrrrk.', '.kkkkkkk.', '....l....', '....l....', '....k....');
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
  if (px.length === 0) { px = zeros(W * DEEP); }
  floorY = H;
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
  const y1 = min(floorY, y + h);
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
  if (petPx.length < PETW * PETH * 10) { rect(x - 6 * scale, y - 9 * scale, 12 * scale, 9 * scale, p === me ? GOLD : BLUE); return; }
  const from = (p * 5 + frame) * PETW * PETH;
  for (let j = 0; j < PETH; j++) {
    for (let i = 0; i < PETW; i++) {
      const c = petPx[from + j * PETW + (right ? PETW - 1 - i : i)];
      if (c >= 0) { rect(x + (i - 10) * scale, y + (j - PETH) * scale, scale, scale, c); }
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
/** 한 틱 사이를 매끄럽게 이은 상태 값. 멀리 건너뛴 것(새 자리)은 잇지 않습니다. */
function glide(k: int): int {
  const d = s[k] - was[k];
  return abs(d) > 4000 ? s[k] : was[k] + div(d * part, 100);
}
function tint(p: int): int { return p === me ? MINE : THEIRS; }
function gait(moving: boolean): int { return moving ? 1 + div(tick, 5) % 2 : 0; }

// ---- 한 장면 --------------------------------------------------------------------------------------------------
function draw(now: int): void {
  clear(PAPER);
  // 점수판을 먼저 그려야 맨 위로 올라간 펫의 머리와 모자가 가려지지 않습니다. 책갈피는 판이 점수판 밑으로 사라지므로 나중에 그립니다.
  if (game !== 6) { hudBar(now); }
  if (game === 0) { dodgeDraw(); }
  if (game === 1) { volleyDraw(); }
  if (game === 2) { magnetDraw(); }
  if (game === 3) { crownDraw(); }
  if (game === 4) { raceDraw(); }
  if (game === 5) { chalkDraw(); }
  if (game === 6) { pageDraw(); }
  if (game === 7) { fishDraw(); }
  if (game === 8) { landDraw(); }
  if (game === 9) { booksDraw(); }
  if (game === 10) { comicDraw(); }
  if (game === 11) { cleanDraw(now); }
  if (game === 12) { memoryDraw(now); }
  if (game === 13) { planeDraw(now); }
  if (game === 14) { posterDraw(); }
  if (game === 15) { rollDraw(now); }
  if (game === 16) { rubberDraw(); }
  if (MIRROR[game] === 1 && me === 1) { mirror(); }
  if (game === 6) { hudBar(now); }
  hud(now);
  board();
  guide();
}
function secondsLeft(now: int): int { return shownKeys >= 0 ? 99 : clamp(div(duration - now + TPS - 1, TPS), 0, SECONDS[game]); }
function hudBar(now: int): void {
  rect(0, 0, W, 19, CHALK);
  rect(0, 19, W, 2, DARKWOOD);
  box(145, 2, 30, 15, secondsLeft(now) <= 5 ? REDC : CARD, INK);
}
function hud(now: int): void {
  rect(4, 4, 4, 11, MINE);
  rect(W - 8, 4, 4, 11, THEIRS);
  if (names.length > 1) {
    text(names[0], 11, 3, WHITE, 0, 0);
    text(names[1], W - 11, 3, WHITE, 2, 0);
  }
  const points = game === 0 || game === 1 || game === 5;
  text(points ? str(firm(me, now)) : scoreText(me), 132, 3, MINE, 2, 1);
  text(points ? str(firm(1 - me, now)) : scoreText(1 - me), 188, 3, THEIRS, 0, 1);
  const left = secondsLeft(now);
  if (shownKeys >= 0) { text(str(lessonStep + 1) + '/' + str(STEPS), 160, 3, INK, 1, 1); return; }
  text(str(left), 160, 3, left <= 5 ? WHITE : INK, 1, 1);
}

// ---- 안내판 ---------------------------------------------------------------------------------------------------
// 경기장 아래에 늘 이 종목의 키를 보여 줍니다. 누른 키에는 불이 들어옵니다.
const KEYROW: int[] = [3, 16, 0, 3, 16, 0, 16, 0, 0, 15, 16, 0, 4, 8, 16, 15, 0, 0, 3, 8, 0, 16, 0, 0, 15, 0, 0, 3, 4, 16, 16, 0, 0, 3, 12, 0, 15, 16, 0, 12, 3, 0, 15, 16, 0, 12, 16, 0, 3, 12, 16];
const KEYSAY: string[] = ['옮기기', '던지기', '', '옮기기', '눌렀다 떼서 치기', '', '누르면 당기기, 떼면 식히기', '', '', '움직이기', '돌진', '', '뛰기', '미끄러지기', '질주', '방향 꺾기', '', '', '걷기', '내려가기', '', '자석 내리기', '', '', '선 긋기', '', '', '옮기기', '돌리기', '꽂기', '누르는 동안 읽기', '', '', '펫 고르기', '청소할 곳 고르기', '', '칸 고르기', '놓기, 집기', '', '각도', '힘', '', '움직이기', '누르는 동안 붙이기', '', '수 맞추기', '결정', '', '방향', '고르기', '눌렀다 떼기'];
/** 위 글의 너비(칸). duel.test.mjs가 글자 수와 견줍니다. */
const KEYLONG: int[] = [30, 30, 0, 30, 78, 0, 126, 0, 0, 40, 20, 0, 20, 50, 20, 44, 0, 0, 20, 40, 0, 54, 0, 0, 34, 0, 0, 30, 30, 20, 78, 0, 0, 44, 78, 0, 44, 48, 0, 20, 10, 0, 40, 88, 0, 44, 20, 0, 20, 30, 54];
const TIPS: string[] = ['종이가 코앞까지 왔을 때 던지면 되받아쳐요', '오래 누르면 강타, ↓와 함께 떼면 짧은 공', '게이지가 끝까지 차면 2초 동안 못 당겨요', '왕관을 쓴 쪽은 조금 느려요. 부딪히기만 하면 뺏어요', '빨간 것은 ↑, 파란 것은 ↓, 높은 책탑은 ↑ 두 번', '선이나 벽에 닿으면 상대 점수! 앞을 막아 보세요', '노란 금 간 책갈피는 ↓로 내려가고, 붉은 압정은 피해요', '클립 1점, 금색 집게 3점, 물고기 5점, 압정은 -2점', '내 땅 밖으로 선을 긋고 돌아오면 그 안이 내 땅이 돼요', '한 번에 여러 줄을 채우면 상대 책장이 밀려 올라가요', '분필이 멈추면 선생님이 곧 돌아봐요. 얼른 떼세요!', '한곳에 더 많이 보낸 쪽이 그곳의 먼지를 다 가져가요', '다 놓았으면 맨 아래의 이렇게 제출하기를 누르세요', '시간이 다 되면 저절로 날아가요. 바람을 보고 겨누세요', '찢어진 선을 따라 붙이되 글자는 가리지 마세요', '위에 나온 목도리만 세요. 딱 맞히면 2점, 하나 차이는 1점', '상대 지우개를 책상 밖으로! 너무 세면 나도 떨어져요'];
/** 이 기기에서 누르고 있는 키. 튜토리얼에서는 시범을 보이는 키입니다. */
let shownKeys: int = -1;
function keyMask(): int {
  if (shownKeys >= 0) { return shownKeys; }
  // 둘째 사람의 화면이 뒤집히는 종목은 눌린 키도 뒤집어 저장됩니다.
  const mask = u[UMASK];
  if (me === 0 || (MIRROR[game] === 0 && game !== 0)) { return mask; }
  return (mask & 28) + (mask & LEFT) * 2 + div(mask & RIGHT, 2);
}
/** 자판 한 개. 누르면 불이 들어오고 한 칸 내려갑니다. */
function cap(key: int, x: int, y: int, lit: boolean): void {
  const w = key === SPACE ? 46 : 14;
  const down = lit ? 1 : 0;
  rect(x, y + 1, w, 14, INK);
  rect(x + 1, y + 2 + down, w - 2, 11 - down, lit ? GOLD : WHITE);
  if (!lit) { rect(x + 1, y + 12, w - 2, 2, 0xcdbf9f); }
  text(key === SPACE ? '스페이스' : key === LEFT ? '←' : key === RIGHT ? '→' : key === UP ? '↑' : '↓', x + div(w, 2), y + 2 + down, INK, 1, 0);
}
/** 자판 묶음을 그리고 너비를 돌려줍니다. */
function caps(keys: int, x: int, y: int, pressedKeys: int): int {
  let wide = 0;
  for (let k = 0; k < 5; k++) {
    // 화면에서는 ← ↓ ↑ → 스페이스 차례입니다.
    const key = k === 0 ? LEFT : k === 1 ? DOWN : k === 2 ? UP : k === 3 ? RIGHT : SPACE;
    if ((keys & key) !== 0) {
      if (y >= 0) { cap(key, x + wide, y, (pressedKeys & key) !== 0); }
      wide += key === SPACE ? 48 : 15;
    }
  }
  return wide;
}
function board(): void {
  floorY = DEEP;
  rect(0, H, W, DEEP - H, CARD);
  rect(0, H, W, 2, DARKWOOD);
  floorY = H;
}
function guide(): void {
  if (shownKeys >= 0) { return; }
  floorY = DEEP;
  const mask = keyMask();
  let whole = -14;
  for (let i = 0; i < 3; i++) {
    const keys = KEYROW[game * 3 + i];
    if (keys > 0) { whole += caps(keys, 0, -1, 0) + 3 + KEYLONG[game * 3 + i] + 14; }
  }
  let x = 160 - div(whole, 2);
  for (let i = 0; i < 3; i++) {
    const keys = KEYROW[game * 3 + i];
    if (keys > 0) {
      x += caps(keys, x, 185, mask) + 3;
      text(KEYSAY[game * 3 + i], x, 187, INK, 0, 0);
      x += KEYLONG[game * 3 + i] + 14;
    }
  }
  text(TIPS[game], 160, 207, 0x7a6350, 1, 0);
  floorY = H;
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
  if (game === 6) { return '♥' + str(max(0, HEARTS - s[p])); }
  if (game === 8) { return str(s[p]) + '칸'; }
  if (game === 9) { return str(s[p]) + '줄'; }
  if (game === 10) { return str(div(s[p], PAGES)) + '쪽'; }
  if (game === 14) { return str(div(s[p], 10)) + '점'; }
  if (game === 15) { return str(s[p]) + '점'; }
  if (game === 16) { return str(s[p]) + '개'; }
  return str(s[p]);
}
/** 결과 화면에 적는 이 경기의 점수. */
function finalText(p: int): string {
  // 한 틱 차이로 갈린 승부도 같은 수로 보이지 않게 잘게 적습니다.
  if (game === 3 || game === 10) {
    const one = game === 3 ? 30 : PAGES;
    const rest = div(s[p] % one * 100, one);
    return str(div(s[p], one)) + (rest < 10 ? '.0' : '.') + str(rest) + (game === 3 ? '초' : '쪽');
  }
  if (game === 4) { const far = min(10000, div(s[DIST + p], div(COURSE, 100))); return str(div(far, 100)) + '.' + str(div(far % 100, 10)) + str(far % 10) + '%'; }
  if (game === 6) { return '놓침 ' + str(s[p]) + '번'; }
  if (game === 14) { return str(div(s[p], 10)) + '.' + str(s[p] % 10) + '점'; }
  if (game === 12 || game === 15) {
    // 같은 수로 갈렸으면 걸린 시간도 적습니다.
    const spent = game === 15 ? s[USED + p] : s[HANDED + p] > 0 ? s[HANDED + p] - VIEW : PLACE;
    const count = str(s[p]) + (game === 15 ? '점' : '개');
    return s[0] === s[1] ? count + ' · ' + str(div(spent, 30)) + '.' + str(div(spent % 30, 3)) + '초' : count;
  }
  if (game === 2) {
    const pull = p === 0 ? -s[ROPE] : s[ROPE];
    const away = min(500, div(max(pull, -pull) * 500 + LINE - 1, LINE));
    const shown = pull < 0 ? 500 - away : 500 + away;
    return str(div(shown, 10)) + '.' + str(shown % 10) + '%';
  }
  if (game === 9 && s[BKFULL + p] > 0) { return str(s[p]) + '줄 · 책장 넘침'; }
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
    if (s[n] === 2 - me && s[n + 2] <= CATCH) { box(dodgeX(s[n + 1]) - 30, 160, 60, 14, s[n + 1] === s[DLANE + me] ? GOLD : WOOD, INK); }
  }
  const them = 1 - me;
  pet(them, s[DHIT + them] > 0 ? 4 : s[DARM + them] > 0 ? 3 : 0, dodgeX(s[DLANE + them]), 60, 2, false);
  for (let i = 0; i < 8; i++) {
    const n = NOTE + i * 4;
    if (s[n] !== 0) {
      const mine = s[n] === me + 1;
      const gone = max(0, (s[n + 3] - s[n + 2]) * 100 - 100 + part);
      const y = mine ? 142 - div(gone * 90, s[n + 3] * 100) : 52 + div(gone * 92, s[n + 3] * 100);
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
    const x = div(glide(VX + p), 100);
    const moving = held(p, LEFT) || held(p, RIGHT);
    pet(p, s[VSWING + p] > 0 ? 3 : gait(moving), x, 159, 2, held(p, RIGHT));
    if (s[VHOLD + p] > 0) {
      box(x - 14, 113, 28, 5, CARD, INK);
      rect(x - 13, 114, div(min(8, s[VHOLD + p]) * 26, 8), 3, s[VHOLD + p] >= 8 ? REDC : GOLD);
    }
  }
  const bx = div(glide(BX), 100);
  rect(bx - 6, 156, 12, 2, 0xb5815a);
  pic(BALLART, bx - 8, div(glide(BY), 100) - 18, 2, div(tick, 6) % 2 === 0);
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
    if (s[COLD + p] > 0) { text('과열! 식히는 중', clamp(x, 44, 276), 162, REDC, 1, 0); }
  }
  const cx = 160 + div(glide(ROPE), 100);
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
  // 점수판 바로 밑의 막대가 끝까지 차면 이깁니다.
  for (let p = 0; p < 2; p++) {
    const fill = div(min(REIGN, s[p]) * 156, REIGN);
    rect(p === 0 ? 0 : 162, 21, 158, 5, INK);
    rect(p === 0 ? 1 : 163, 22, 156, 3, 0x6b5a48);
    rect(p === 0 ? 1 : 319 - fill, 22, fill, 3, tint(p));
  }
  if (s[CROWNED] === 0) { pic(CROWNART, div(s[KX], 100) - 11, div(s[KY], 100) - 8 - div(tick, 8) % 2 * 2, 2, false); }
  for (let k = 0; k < 2; k++) {
    const p = s[CY] <= s[CY + 1] ? k : 1 - k;
    const x = div(glide(CX + p), 100);
    const y = div(glide(CY + p), 100);
    const moving = held(p, LEFT) || held(p, RIGHT) || held(p, UP) || held(p, DOWN);
    rect(x - 12, y + 7, 24, 3, tint(p));
    // 돌진을 다시 쓸 때까지 발밑의 띠가 차오릅니다.
    if (s[REST + p] > 0) { rect(x + 12 - div(s[REST + p] * 24, AGAIN), y + 7, div(s[REST + p] * 24, AGAIN), 3, 0xa58f6a); }
    if (s[DASH + p] > 0) {
      for (let i = 1; i < 4; i++) { rect(x - s[FACEX + p] * i * 9 - 3, y - s[FACEY + p] * i * 9 - 3, 6, 6, 0xf7ecd6); }
    }
    pet(p, s[STUN + p] > 0 ? 4 : s[DASH + p] > 0 ? 3 : gait(moving), x, y + 9, 2, s[FACEX + p] > 0);
    if (s[STUN + p] > 0) {
      for (let i = 0; i < 3; i++) { rect(x - 13 + (i * 11 + tick) % 27, y - 16 + (i + div(tick, 4)) % 2 * 2, 3, 3, GOLD); }
    }
    if (s[CROWNED] === p + 1) {
      pic(CROWNART, x - 11, y - 30, 2, false);
      if (s[GUARD] > 0 && div(tick, 3) % 2 === 0) { rect(x - 16, y - 12, 2, 18, WHITE); rect(x + 14, y - 12, 2, 18, WHITE); }
    }
  }
  if (s[STUN + 1 - me] > 0) { text('뺏었다!', 160, 28, 0xb5552b, 1, 1); } else if (s[STUN + me] > 0) { text('뺏겼다!', 160, 28, REDC, 1, 1); } else { text(s[CROWNED] === 0 ? '왕관을 먼저 집으세요!' : s[CROWNED] === me + 1 ? '도망치세요!' : '쫓아가서 부딪히세요!', 160, 28, INK, 1, 1); }
}
function raceBlock(i: int, x: int, top: int, floor: int, open: boolean): void {
  const kind = s[BLOCKKIND + i];
  // 뛰어넘을 것은 붉은색, 아래로 지나갈 것은 푸른색입니다.
  if (kind === 0) { pic(CASEART, x - 10, floor - 12, 1, false); rect(x - 7, floor - 9, 14, 2, REDC); }
  if (kind === 1) {
    box(x - 7, top, 14, floor - top - 17, 0xa9d3ee, INK);
    for (let k = 0; k < 6; k++) { rect(x - 6, top + 4 + k * 7, k % 2 === 0 ? 7 : 4, 1, INK); }
    rect(x - 7, floor - 19, 14, 2, BLUE);
  }
  if (kind === 2) {
    for (let k = 0; k < 4; k++) {
      box(x - 11 + k % 2 * 2, floor - 7 - k * 7, 21 - k % 2 * 2, 8, k === 0 ? REDC : k === 1 ? 0xe8913a : k === 2 ? 0xc96b8a : 0xd9534f, INK);
      rect(x - 9 + k % 2 * 2, floor - 3 - k * 7, 17 - k % 2 * 2, 2, WHITE);
    }
  }
  if (kind === 3) {
    pic(BALLART, x - 6, floor - 11, 1, div(tick, 3) % 2 === 0);
    for (let k = 0; k < 3; k++) { rect(x + 8 + k * 6, floor - 3 - k * 3, 8, 1, WHITE); }
  }
  if (kind === 4) {
    pic(PLANEART, x - 13, floor - 34, 2, true);
    for (let k = 0; k < 3; k++) { rect(x + 16 + k * 7, floor - 30 + k * 4, 9, 1, WHITE); }
  }
  if (kind > 4) {
    if (!open) {
      box(x - 9, floor - 17, 18, 18, GOLD, INK);
      rect(x - 1, floor - 16, 3, 16, 0xe8913a);
      rect(x - 8, floor - 10, 16, 3, 0xe8913a);
    } else if (kind === 5) {
      box(x - 9, floor - 9, 18, 10, REDC, INK);
      for (let k = 0; k < 4; k++) { rect(x - 7 + k * 4, floor - 13, 2, 4, INK); }
    } else {
      for (let k = 0; k < 5; k++) { rect(x - 3 + k % 2 * 3, top + k * 4, 5, 2, 0x7d8489); }
      box(x - 9, top + 19, 18, floor - top - 36, BLUE, INK);
      rect(x - 6, floor - 24, 12, 3, WHITE);
    }
  }
}
function raceDraw(): void {
  for (let row = 0; row < 2; row++) {
    const p = row === 1 ? me : 1 - me;
    const top = row === 1 ? 104 : 22;
    const floor = top + 60;
    const at = div(glide(DIST + p), 100);
    const from = at - 70;
    const rush = s[RUSH + p] > 0;
    rect(0, top, W, 62, row === 1 ? 0xdcebf5 : 0xe4eee6);
    for (let i = 0; i < 9; i++) {
      const w = i * 48 - ((div(from, 2) % 48 + 48) % 48);
      box(w, top + 6, 30, 22, 0xc4def0, 0xa9bcc4);
      rect(w + 14, top + 7, 2, 20, 0xa9bcc4);
    }
    rect(0, floor, W, 14, WOOD);
    rect(0, floor, W, 2, INK);
    for (let i = 0; i < 12; i++) { rect(i * 32 - ((from % 32 + 32) % 32), floor + 7, 18, 1, DARKWOOD); }
    const flag = COURSE - from;
    if (flag < W + 20) {
      for (let i = 0; i < 10; i++) { rect(flag + i % 2 * 5, top + 2 + i * 6, 5, 6, INK); rect(flag + 5 - i % 2 * 5, top + 2 + i * 6, 5, 6, WHITE); }
    }
    for (let i = 0; i < BLOCKS; i++) {
      const far = s[BLOCK + i] - at;
      const kind = s[BLOCKKIND + i];
      // 공과 비행기는 이쪽으로 다가와서 더 늦게 나타나고 더 빨리 옵니다.
      const x = 70 + (kind === 3 || kind === 4 ? div(far * 17, 10) : far);
      if (x > -30 && x < W + 30) {
        raceBlock(i, x, top, floor, far <= PEEK);
        if (row === 1 && i < 8 && x > 0 && x < W - 14 && (kind < 5 || far <= PEEK)) {
          const twice = kind === 2;
          box(x - (twice ? 13 : 7), floor + 2, twice ? 27 : 15, 12, GOLD, INK);
          text(twice ? '↑↑' : kind === 0 || kind === 3 || kind === 5 ? '↑' : '↓', x, floor + 3, INK, 1, 0);
        }
      }
    }
    const up = div(glide(RISE + p), 100);
    rect(60, floor - 1, 20, 2, DARKWOOD);
    if (rush) { for (let i = 1; i < 4; i++) { rect(62 - i * 13, floor - 6 - (tick + i * 5) % 18, 12, 2, tint(p)); } }
    pet(p, s[TRIP + p] > 0 || s[SLIDE + p] > 0 ? 4 : s[LEAPS + p] > 0 ? 3 : 1 + div(tick, rush ? 2 : 4) % 2, 70, floor + 1 - up, 2, true);
    if (s[LEAPS + p] > 1) { rect(62, floor + 3 - up, 5, 1, WHITE); rect(73, floor + 3 - up, 5, 1, WHITE); }
    if (s[TRIP + p] > 0) { text('꽈당!', 70, top + 10, REDC, 1, 1); } else if (s[NICE + p] > 0) { text('아슬아슬!', 70, top + 8 + div(s[NICE + p], 4), BLUE, 1, 0); }
    box(6, top + 3, 52, 7, CARD, INK);
    rect(7, top + 4, div(s[CHARGE + p], 2), 5, s[CHARGE + p] >= 100 ? (div(tick, 4) % 2 === 0 ? GOLD : 0xe8913a) : 0x8fc3ea);
    if (row === 1 && s[CHARGE + p] >= 100) { text('스페이스 질주!', 64, top + 2, 0xb5552b, 0, 0); }
  }
  box(60, 97, 200, 8, CARD, INK);
  for (let k = 0; k < 2; k++) {
    const p = k === 0 ? 1 - me : me;
    rect(61 + div(min(COURSE, div(s[DIST + p], 100)) * 192, COURSE), 95, 6, 12, INK);
    rect(62 + div(min(COURSE, div(s[DIST + p], 100)) * 192, COURSE), 96, 4, 10, tint(p));
  }
}
/** 한 칸을 가는 동안의 자리: 아직 못 온 거리(칸 크기 size의 1/100). */
function lag(beat: int, pace: int, size: int): int { return size * 100 - div((beat * 100 + part) * size, pace); }
function chalkDraw(): void {
  rect(0, 21, W, 159, 0x2c574b);
  for (let i = 1; i < 8; i++) { rect(i * 40, 21, 1, 159, 0x33604f); }
  for (let i = 1; i < 4; i++) { rect(0, 20 + i * 40, W, 1, 0x33604f); }
  for (let y = 0; y < CH; y++) {
    for (let x = 0; x < CW; x++) {
      const c = s[BOARD + y * CW + x];
      const head = (x === s[HX] && y === s[HY]) || (x === s[HX + 1] && y === s[HY + 1]);
      if (c === 3) { rect(x * 5, 20 + y * 5, 5, 5, (x + y) % 2 === 0 ? 0xc99668 : 0xbd895a); } else if (c > 0 && !head) { rect(x * 5, 20 + y * 5, 5, 5, tint(c - 1)); rect(x * 5 + 1, 21 + y * 5, 2, 2, WHITE); }
    }
  }
  // 가장자리가 곧 지워질 자리를 미리 깜빡입니다.
  if (s[AGE] > CLOSING - 60 && s[PAUSE] === 0 && s[RING] < 15 && div(tick, 5) % 2 === 0) {
    const r = s[RING] * 5;
    rect(r, 20 + r, W - r * 2, 2, REDC);
    rect(r, 178 - r, W - r * 2, 2, REDC);
    rect(r, 20 + r, 2, 160 - r * 2, REDC);
    rect(W - 2 - r, 20 + r, 2, 160 - r * 2, REDC);
  }
  for (let p = 0; p < 2; p++) {
    const late = s[PAUSE] > 0 ? 0 : div(max(0, lag(s[BEAT], chalkPace(), 5)), 100);
    const d = s[DIR + p];
    const x = s[HX + p] * 5 + 2 - DX4[d] * late;
    const y = 22 + s[HY + p] * 5 - DY4[d] * late;
    const hit = (s[CRASH] & (p + 1)) !== 0;
    line(s[HX + p] * 5 + 2 - DX4[d] * 5, 22 + s[HY + p] * 5 - DY4[d] * 5, x, y, 5, tint(p));
    pet(p, hit ? 4 : gait(s[PAUSE] === 0), x, y + 7, 1, d === 1);
    if (hit) { text('쿵!', clamp(x, 14, 306), max(24, y - 20), WHITE, 1, 1); }
  }
  if (s[PAUSE] > 0 && s[CRASH] === 3) { text('동시에 쿵! 무득점', 160, 90, WHITE, 1, 1); }
  if (s[PAUSE] > 0 && s[CRASH] === 0) { text('준비…', 160, 90, WHITE, 1, 1); }
}
function heart(x: int, y: int, c: int): void {
  rect(x, y + 1, 7, 2, c);
  rect(x + 1, y, 2, 1, c);
  rect(x + 4, y, 2, 1, c);
  rect(x + 1, y + 3, 5, 1, c);
  rect(x + 2, y + 4, 3, 1, c);
  rect(x + 3, y + 5, 1, 1, c);
}
function pageDraw(): void {
  const scroll = glide(SCROLL);
  rect(0, 21, W, 159, 0xf4ead2);
  for (let i = 0; i < 9; i++) { rect(0, 30 + (i * 20 - div(scroll, 200) % 20 + 20) % 180, W, 1, 0xe3d6b8); }
  rect(159, 21, 2, 159, 0xe3d6b8);
  for (let r = 0; r < ROWS; r++) {
    const y = 20 + r * 30 - div(scroll, 100);
    if (y > 16 && y < H) {
      for (let k = 0; k < COLS; k++) {
        const kind = s[PAGE + r * COLS + k];
        const old = s[CREAK + r * COLS + k];
        const x = k * 40 + 2;
        if (kind === 1) { box(x, y, 36, 7, BLUE, INK); rect(x + 2, y + 1, 32, 1, 0x86b2de); }
        if (kind === 2 && (old < 12 || div(old, 3) % 2 === 0)) {
          box(x, y, 36, 5, old > 0 ? 0xf0a04b : 0xe8c88f, INK);
          line(x + 11, y, x + 14, y + 4, 1, INK);
          line(x + 24, y + 4, x + 26, y, 1, INK);
        }
        if (kind === 3) {
          box(x, y + 3, 36, 4, REDC, INK);
          for (let n = 0; n < 6; n++) { rect(x + 3 + n * 6, y - 3, 1, 6, INK); rect(x + 2 + n * 6, y, 3, 3, 0xcfd3d6); }
        }
      }
    }
  }
  for (let k = 0; k < 2; k++) {
    const p = k === 0 ? 1 - me : me;
    const x = div(glide(PX + p), 100);
    const y = 20 + div(glide(PY + p) - scroll, 100);
    const moving = held(p, LEFT) || held(p, RIGHT);
    if (s[PSAFE + p] === 0 || div(tick, 3) % 2 === 0) { pet(p, s[PSAFE + p] > 18 ? 4 : s[PROW + p] === 0 ? 3 : gait(moving), x, y + 1, 2, held(p, RIGHT)); }
    rect(x - 5, y - 26, 10, 2, tint(p));
    if (s[PSAFE + p] > 14) { text(s[POUCH + p] === 1 ? '따끔!' : '놓쳤다!', clamp(x, 24, 296), clamp(y - 42, 32, 150), REDC, 1, 1); }
  }
  rect(0, 21, W, 5, 0x8c4a3a);
  for (let i = 0; i < 20; i++) { rect(i * 16, 26, 8, 3, 0x8c4a3a); }
  rect(0, 177, W, 3, 0x6d5a45);
}
function fishThing(kind: int, x: int, y: int, right: boolean): void {
  if (kind === 1) { pic(CLIPART, x - 3, y - 4, 1, false); }
  if (kind === 2) { pic(CLAMPART, x - 6, y - 5, 1, false); }
  if (kind === 3) { pic(FISHART, x - 8, y - 5, 1, right); }
  if (kind === 4) { pic(TACKART, x - 4, y - 5, 1, false); }
}
function fishDraw(): void {
  rect(0, 21, W, 32, 0xe7d8bd);
  box(4, 52, 312, 126, 0xcfe4ea, INK);
  rect(5, 53, 310, 6, 0xe3f1f4);
  for (let i = 0; i < 14; i++) { rect(5 + (i * 23 + div(tick, 3)) % 308, 57 + i % 3, 9, 1, WHITE); }
  rect(5, 160, 310, 17, 0xbcd6de);
  for (let i = 0; i < 9; i++) {
    const rise = (tick + i * 31) % 100;
    rect(20 + i * 34 + div(rise, 16) % 2, 158 - rise, 2, 2, 0xe9f6f9);
  }
  for (let i = 0; i < ITEMS; i++) {
    const o = ITEM + i * IS;
    if (s[o + 3] === 0 || (s[o + 3] > 0 && s[o + 3] < 15)) { fishThing(s[o + 2], div(glide(o), 100), div(fishY(i, tick), 100), s[o + 4] > 0); }
  }
  for (let p = 0; p < 2; p++) {
    const ax = p === 0 ? 105 : 215;
    const swing = glide(SWING + p);
    const rod = glide(ROD + p);
    const x = div(hookX(p, swing, rod), 100);
    const y = div(hookY(swing, rod), 100);
    pet(p, s[GOTAT + p] > 0 && s[GOT + p] < 0 ? 4 : s[FMODE + p] === 0 ? 0 : 3, p === 0 ? 72 : 248, 52, 2, p === 0);
    box(p === 0 ? 86 : 212, 38, 22, 5, WOOD, INK);
    line(ax, 40, x, y - 4, 1, INK);
    const load = s[LOAD + p];
    if (load > 0) { fishThing(s[ITEM + (load - 1) * IS + 2], x, y + 8, p === 0); }
    box(x - 5, y - 4, 10, 6, REDC, INK);
    rect(x - 4, y + 1, 3, 3, 0xcfd3d6);
    rect(x + 1, y + 1, 3, 3, 0xcfd3d6);
    rect(x - 5, y - 6, 10, 2, tint(p));
    if (s[MISS + p] > 0) { text('같이 잡아서 놓쳤다!', 160, 62, REDC, 1, 1); }
    if (s[GOTAT + p] > 0) { text(s[GOT + p] > 0 ? '+' + str(s[GOT + p]) : '따끔! ' + str(s[GOT + p]), p === 0 ? 29 : 291, 24 + div(s[GOTAT + p], 5), s[GOT + p] > 0 ? BLUE : REDC, 1, 1); }
  }
}
function landHead(path: int, x: int, y: int): boolean { return x === s[HX + path - 1] && y === s[HY + path - 1]; }
function landDraw(): void {
  rect(0, 20, W, 160, 0xf1e6cf);
  for (let y = 0; y < LH; y++) {
    for (let x = 0; x < LW; x++) {
      const i = y * LW + x;
      const land = s[LAND + i];
      const path = s[PATH + i];
      const px0 = x * 8;
      const py0 = 20 + y * 8;
      if (land > 0) {
        const mine = land === me + 1;
        const edge = mine ? 0xd9a62e : 0x5f9bc9;
        rect(px0, py0, 8, 8, mine ? ((x + y) % 2 === 0 ? 0xffe08a : 0xffd970) : ((x + y) % 2 === 0 ? 0xb9dcf5 : 0xa9d3ee));
        if (x === 0 || s[LAND + i - 1] !== land) { rect(px0, py0, 1, 8, edge); }
        if (x === LW - 1 || s[LAND + i + 1] !== land) { rect(px0 + 7, py0, 1, 8, edge); }
        if (y === 0 || s[LAND + i - LW] !== land) { rect(px0, py0, 8, 1, edge); }
        if (y === LH - 1 || s[LAND + i + LW] !== land) { rect(px0, py0 + 7, 8, 1, edge); }
      } else if ((x + y) % 2 === 0) { rect(px0, py0, 8, 8, 0xeadcc0); }
      // 앞서 그린 왼쪽·위 칸과 이어서 선이 끊겨 보이지 않게 합니다. 머리는 아래에서 따로 그립니다.
      if (path > 0 && !landHead(path, x, y)) {
        const c = path === me + 1 ? 0xe8913a : BLUE;
        const a = x > 0 && s[PATH + i - 1] === path && !landHead(path, x - 1, y);
        const b = y > 0 && s[PATH + i - LW] === path && !landHead(path, x, y - 1);
        rect(a ? px0 - 2 : px0 + 2, py0 + 2, a ? 8 : 4, 4, c);
        if (b) { rect(px0 + 2, py0 - 2, 4, 6, c); }
      }
    }
  }
  for (let k = 0; k < 2; k++) {
    const p = k === 0 ? 1 - me : me;
    const go = s[LGO + p];
    const late = go > 0 ? div(max(0, lag(s[LBEAT], LPACE, 8)), 100) : 0;
    const d = max(0, go - 1);
    const x = s[HX + p] * 8 + 4 - DX4[d] * late;
    const y = 24 + s[HY + p] * 8 - DY4[d] * late;
    if (s[TRAIL + p] > 0 && go > 0) { line(s[HX + p] * 8 + 4 - DX4[d] * 8, 24 + s[HY + p] * 8 - DY4[d] * 8, x, y, 4, p === me ? 0xe8913a : BLUE); }
    pet(p, s[LCUT + p] > 0 ? 4 : s[LGAINAT + p] > 0 ? 3 : gait(go > 0), x, y + 5, 1, s[DIR + p] === 1);
    if (s[LCUT + p] > 0) { text('선이 끊겼다!', clamp(x, 40, 280), max(24, y - 22), REDC, 1, 1); }
    if (s[LGAINAT + p] > 0 && s[LGAIN + p] > 0) { text('+' + str(s[LGAIN + p]) + '칸', clamp(x, 24, 296), max(24, y - 28 + div(s[LGAINAT + p], 4)), p === me ? 0xb5552b : BLUE, 1, 1); }
  }
}
/** 고르는 시간이 얼마나 남았는지. */
function pickBar(left: int, whole: int, y: int): void {
  box(110, y, 100, 6, CARD, INK);
  rect(111, y + 1, div(clamp(left, 0, whole) * 98, whole), 4, left < 45 ? REDC : GOLD);
}
/** 말풍선. 꼬리는 아래에 있습니다. */
function bubble(what: string, x: int, y: int, w: int, c: int): void {
  box(x - div(w, 2), y, w, 17, c, INK);
  rect(x - 2, y + 16, 5, 3, INK);
  rect(x - 1, y + 15, 3, 3, c);
  text(what, x, y + 3, INK, 1, 0);
}
function teacher(x: int, y: int): void {
  const mode = s[TMODE];
  if (mode === 2) {
    pic(TEACHFRONT, x - 27, y - 78, 3, false);
    line(x + 20, y - 34, x + 44, y - 48, 6, 0x5b6bb0);
    box(x + 42, y - 53, 7, 7, 0xf8d3b0, INK);
    return;
  }
  const sway = mode === 1 ? (div(tick, 2) % 2 === 0 ? 2 : -2) : 0;
  pic(TEACHBACK, x - 27 + sway, y - 78, 3, false);
  if (mode === 0) {
    // 분필을 든 손이 움직이면 쓰는 중입니다.
    const w = tick % 24;
    const hx = x + 34 + (w < 12 ? w : 24 - w);
    const hy = y - 66 + w % 6;
    line(x + 18, y - 36, hx, hy, 6, 0x5b6bb0);
    box(hx - 3, hy - 4, 7, 7, 0xf8d3b0, INK);
    rect(hx + 1, hy - 8, 2, 5, WHITE);
  } else {
    line(x + 18 + sway, y - 36, x + 26 + sway, y - 20, 6, 0x5b6bb0);
    box(x + 23 + sway, y - 21, 7, 7, 0xf8d3b0, INK);
  }
}
function comicDraw(): void {
  const mode = s[TMODE];
  rect(0, 21, W, 159, 0xefe6cf);
  box(34, 28, 252, 70, CHALK, DARKWOOD);
  rect(35, 97, 250, 3, 0xc99668);
  // 칠판 글씨는 쓰는 만큼 늘어납니다.
  const wrote = div(tick, 9) % 60;
  for (let i = 0; i < wrote; i++) {
    if (i % 10 < 9) { rect(44 + i % 20 * 11 + (i % 20 > 9 ? 10 : 0), 38 + div(i, 20) * 16, 6 + i % 3 * 2, 2, 0x9fc4b5); }
  }
  rect(0, 112, W, 68, 0xd9bd8b);
  rect(0, 112, W, 1, 0xb99a68);
  if (mode === 2) {
    for (let i = 0; i < 24; i++) { rect(160 - 20 - i * 6, 84 + i * 4, 40 + i * 12, 4, i % 2 === 0 ? 0xffe39a : 0xffeab3); }
  }
  teacher(160, 114);
  if (mode === 1) { bubble('…?', 112, 38, 26, CARD); }
  if (mode === 2) { bubble('거기 !!', 104, 34, 46, 0xffb3a8); }
  for (let p = 0; p < 2; p++) {
    const mine = p === me;
    const x = mine ? 70 : 250;
    const caught = s[CAUGHT + p] > 0;
    const reading = held(p, SPACE) && !caught;
    const fast = comicSpeed(p);
    pet(p, caught ? 4 : reading ? 3 : 0, x, 152, 3, mine);
    box(x - 52, 150, 104, 13, WOOD, INK);
    rect(x - 51, 151, 102, 3, 0xe0b98f);
    rect(x - 44, 163, 8, 17, DARKWOOD);
    rect(x + 36, 163, 8, 17, DARKWOOD);
    if (reading) {
      pic(COMICART, x - 15, 139, 2, div(tick, 9 - fast * 2) % 2 === 0);
      for (let i = 0; i < fast; i++) { heart(x + 24 + i * 9, 122 - (tick + i * 6) % 10, REDC); }
    } else if (!caught) { box(x - 17, 134, 34, 18, GREEN, INK); rect(x - 12, 139, 24, 2, WHITE); rect(x - 12, 143, 16, 2, WHITE); }
    // 읽은 쪽은 책상 위에 쌓입니다.
    const pile = min(16, div(s[p], PAGES * 4));
    for (let i = 0; i < pile; i++) { rect(x - 48, 149 - i * 2, 18, 1, i % 2 === 0 ? REDC : WHITE); rect(x - 48, 148 - i * 2, 18, 1, INK); }
    if (caught) { box(x - 38, 86, 76, 16, WHITE, REDC); text('들켰다! -4쪽', x, 88, REDC, 1, 1); } else if (reading) { text('×' + str(fast), x - 38, 104, 0xb5552b, 1, 1); }
  }
  if (s[CAUGHT + me] > 34) { rect(0, 21, W, 3, REDC); rect(0, 177, W, 3, REDC); rect(0, 21, 3, 159, REDC); rect(W - 3, 21, 3, 159, REDC); }
}
const ZONES: string[] = ['칠판', '창문', '바닥'];
function cleanColor(i: int): int { return i === 0 ? 0x3d6d60 : i === 1 ? 0xbfe0f2 : 0xdcb88a; }
function cleanDraw(now: int): void {
  const turn = min(SHIFTS - 1, div(tick, SHIFT));
  const at = tick - turn * SHIFT;
  const shown = at > SEND;
  const run = at - SEND;
  rect(0, 21, W, 159, 0xe9e2cf);
  for (let i = 0; i < 3; i++) {
    const y = 23 + i * 44;
    const took = shown && run > SWEEP * (i + 1) ? s[TOOK + i] : 0;
    const since = run - SWEEP * (i + 1);
    const looking = shown && run > SWEEP * i && since <= 0;
    box(4, y, 312, 42, cleanColor(i), INK);
    if (looking || (shown && since > 0 && since < 10)) { box(5, y + 1, 310, 40, cleanColor(i), GOLD); }
    if (i === 1) { rect(108, y + 2, 2, 38, 0xe8f5fb); rect(210, y + 2, 2, 38, 0xe8f5fb); }
    if (i === 2) { rect(6, y + 14, 308, 1, 0xc9a273); rect(6, y + 28, 308, 1, 0xc9a273); }
    const ink = i === 0 ? WHITE : INK;
    text(ZONES[i], 10, y + 15, ink, 0, 1);
    // 먼지는 차지한 쪽으로 쓸려 갑니다.
    const dust = s[DUST + i];
    const pull = took === 0 || took === 3 ? 0 : min(58, since * 6) * (took === me + 1 ? -1 : 1);
    if (took === 0 || took === 3 || since < 14) {
      for (let k = 0; k < min(7, div(dust + 1, 2)); k++) { pic(DUSTART, 152 + pull + (k % 3 - 1) * 13, y + 30 - div(k, 3) * 5, 1, k % 2 === 0); }
    }
    if (took === 1 || took === 2) {
      const mine = took === me + 1;
      text((mine ? '내가 +' : '상대 +') + str(dust), 160, y + 14, mine ? (i === 0 ? GOLD : 0xb5552b) : (i === 0 ? THEIRS : BLUE), 1, 1);
    } else {
      const none = s[PUT + i] + s[PUT + 3 + i] === 0;
      const wide = took === 3 ? (none ? 62 : 92) : 52;
      box(160 - div(wide, 2), y + 3, wide, 15, took === 3 ? 0xf5c6bf : CARD, INK);
      text(took === 3 ? (none ? '다음에 쌓임' : '비김! 다음에 쌓임') : '먼지 ' + str(dust), 160, y + 5, INK, 1, 0);
    }
    if (!shown) { text('?', 268, y + 10, ink, 1, 2); }
  }
  for (let i = 0; i < 3; i++) {
    const y = 23 + i * 44;
    const took = shown && run > SWEEP * (i + 1) ? s[TOOK + i] : 0;
    for (let p = 0; p < 2; p++) {
      const mine = p === me;
      for (let k = 0; k < CREW; k++) {
        const place = shown ? s[WENT + p * 2 + k] : mine ? u[UPUT + k] : -1;
        if (place === i) {
          // 상대의 펫은 공개될 때 옆에서 걸어 들어옵니다.
          const walk = mine || !shown ? 0 : max(0, 90 - run * 6);
          const x = 62 + k * 32 - walk;
          if (mine && !shown && u[ULANE] === k) {
            rect(x - 15, y + 37, 30, 4, REDC);
            rect(x - 14, y + 38, 28, 2, GOLD);
          }
          pet(p, took === p + 1 ? 3 : took > 0 && took !== 3 ? 4 : walk > 0 ? gait(true) : 0, mine ? x : W - x, y + 39, 2, mine);
        }
      }
    }
  }
  text(str(turn + 1) + '/' + str(SHIFTS), 8, 158, INK, 0, 0);
  if (shown) { text(run <= SWEEP * 3 ? '누가 더 많이 보냈을까?' : '이번에 나 +' + str(cleanGot(me)) + ' · 상대 +' + str(cleanGot(1 - me)), 160, 159, INK, 1, 1); } else {
    text('펫 두 마리를 어디로 보낼까?', 160, 156, INK, 1, 1);
    pickBar(SEND - now % SHIFT, SEND, 172);
  }
}
/** 이번 차례에 얻은 먼지. */
function cleanGot(p: int): int {
  let got = 0;
  for (let i = 0; i < 3; i++) { got += s[TOOK + i] === p + 1 ? s[DUST + i] : 0; }
  return got;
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
function memoryCellX(k: int): int { return 23 + k % 6 * 46; }
function memoryCellY(k: int): int { return 27 + div(k, 6) * 46; }
function memoryDraw(now: int): void {
  rect(0, 21, W, 159, 0xe7d8bd);
  box(18, 23, 284, 97, WOOD, INK);
  const looking = now < VIEW;
  const done = tick > s[DUE];
  const c = u[UCURSOR];
  let answer = s[ANSWER + me]; // 채점할 때는 낸 답을 보입니다: 다시 들어와 놓던 자리가 비어 있어도 같습니다.
  for (let k = 0; k < SPOTS; k++) { box(memoryCellX(k), memoryCellY(k), 44, 44, 0xf3e4c6, DARKWOOD); }
  let placed = 0;
  for (let i = 0; i < THINGS; i++) {
    const spot = s[SPOT + i];
    if (looking) { thing(i, memoryCellX(spot) + 10, memoryCellY(spot) + 10, 2); } else {
      const at = (done ? answer % 13 : u[UPLACE + i]) - 1;
      answer = div(answer, 13);
      if (at >= 0) {
        placed += 1;
        if (done) { box(memoryCellX(at), memoryCellY(at), 44, 44, at === spot ? 0xcfe8c4 : 0xf5c6bf, INK); }
        thing(i, memoryCellX(at) + 10, memoryCellY(at) + 10, 2);
      } else if (!done) {
        box(32 + i * 32, 122, 31, 28, u[UHAND] === i + 1 ? GOLD : CARD, INK);
        thing(i, 36 + i * 32, 124, 2);
      }
    }
  }
  if (looking) {
    text('자리를 외우세요!', 160, 128, INK, 1, 1);
    text(str(div(VIEW - now + 29, 30)), 160, 144, REDC, 1, 2);
    return;
  }
  if (done) {
    text('나 ' + str(s[me]) + '개 · 상대 ' + str(s[1 - me]) + '개', 160, 130, INK, 1, 1);
    if (s[me] === s[1 - me]) { text(s[HANDED] === s[HANDED + 1] ? '똑같아요!' : memoryRank(me) > memoryRank(1 - me) ? '같은 수! 내가 먼저 냈어요' : '같은 수! 상대가 먼저 냈어요', 160, 150, REDC, 1, 1); }
    return;
  }
  const sent = u[USENT] > 0;
  if (!sent && c < SPOTS) {
    const x = memoryCellX(c);
    const y = memoryCellY(c);
    for (let k = 0; k < 3; k++) { rect(x + k, y + k, 44 - k * 2, 1, REDC); rect(x + k, y + 43 - k, 44 - k * 2, 1, REDC); rect(x + k, y + k, 1, 44 - k * 2, REDC); rect(x + 43 - k, y + k, 1, 44 - k * 2, REDC); }
    if (u[UHAND] > 0) { thing(u[UHAND] - 1, x + 18, y - 4 - div(tick, 8) % 2, 2); }
  }
  if (!sent && c >= SPOTS && c < SUBMIT) { box(30 + (c - SPOTS) * 32, 120, 35, 32, u[UPLACE + c - SPOTS] === 0 ? GOLD : CARD, REDC); if (u[UPLACE + c - SPOTS] === 0) { thing(c - SPOTS, 36 + (c - SPOTS) * 32, 124, 2); } }
  const here = c === SUBMIT && !sent;
  if (here) { box(82, 151, 156, 22, REDC, INK); }
  box(84, 153, 152, 18, sent ? 0xcfe8c4 : here ? GOLD : CARD, INK);
  text(sent ? '냈어요! 상대를 기다려요' : placed < THINGS ? '이렇게 제출하기 (' + str(THINGS - placed) + '개 남음)' : '이렇게 제출하기', 160, 157, INK, 1, 0);
  if (s[HANDED + 1 - me] > 0) { text('상대는 냈어요!', 310, 157, REDC, 2, 0); }
  pickBar(s[DUE] - now, PLACE, 173);
}
function planeDraw(now: int): void {
  const turn = min(THROWS - 1, div(tick, FLIGHTS));
  const at = tick - turn * FLIGHTS;
  rect(0, 21, W, 135, 0xcfe7f5);
  rect(0, 21, W, 30, 0xb9dcf0);
  const w = s[WIND + turn];
  // 구름과 바람개비가 바람 쪽으로 흐릅니다.
  for (let i = 0; i < 4; i++) {
    const x = ((i * 97 + div(tick * w, 5)) % 380 + 380) % 380 - 30;
    rect(x, 58 + i % 2 * 18, 26, 6, WHITE);
    rect(x + 6, 54 + i % 2 * 18, 14, 4, WHITE);
  }
  rect(0, 156, W, 24, 0xe8dcc6);
  rect(0, 156, W, 2, INK);
  box(0, 146, 44, 12, WOOD, INK);
  text('바람 ' + (w > 0 ? '→' : '←') + ' ' + str(abs(w)), 160, 24, INK, 1, 1);
  for (let i = 0; i < abs(w); i++) {
    const x = w > 0 ? 164 + i * 14 : 148 - i * 14;
    line(x, 43, x + 8, 43, 2, BLUE);
    line(w > 0 ? x + 8 : x, 43, x + 4, 39, 2, BLUE);
    line(w > 0 ? x + 8 : x, 43, x + 4, 47, 2, BLUE);
  }
  const t = div(planeTarget(min(tick, duration - 1)), 100);
  box(t - 17, 154, 34, 6, REDC, INK);
  rect(t - 11, 155, 22, 4, WHITE);
  rect(t - 5, 155, 10, 4, REDC);
  rect(t, 134, 1, 20, INK);
  rect(t + 1, 134, 10, 7, GOLD);
  for (let p = 0; p < 2; p++) {
    if (s[FLY + p] > 0) {
      let x = 2600;
      let y = TOSS;
      let vx = planeRight(s[SENT + p]);
      let vy = planeUp(s[SENT + p]);
      let n = 0;
      while (y < SILL && n <= at - THROW) {
        vx += w;
        vy += 14;
        x += vx;
        y += vy;
        n += 1;
        if (n % 3 === 0 && y > 2200) { rect(div(x, 100), div(y, 100), 2, 2, tint(p)); }
      }
      const ax = div(glide(AX + p), 100);
      const ay = div(glide(AY + p), 100);
      if (ay > 26) { pic(PLANEART, ax - 12, ay - 12, 2, false); rect(ax - 6, ay + 2, 12, 2, tint(p)); } else { rect(ax - 3, 26, 7, 2, tint(p)); rect(ax - 1, 23, 3, 3, tint(p)); }
    }
    if (s[FLY + p] === 2) { text((p === me ? '나 ' : '상대 ') + (s[OFF + p] <= BULL ? '명중! ' : '') + str(div(s[OFF + p], 100)) + '칸', p === me ? 64 : 256, 163, p === me ? INK : BLUE, 1, 1); }
  }
  if (now - turn * FLIGHTS < THROW) {
    // 바람을 뺀 처음 부분만 보여 줍니다. 나머지는 바람을 보고 어림합니다.
    let x = 2600;
    let y = TOSS;
    const vx = planeRight(u[UANGLE] + u[UPOWER] * 128);
    let vy = planeUp(u[UANGLE] + u[UPOWER] * 128);
    for (let i = 0; i < 26; i++) {
      vy += 14;
      x += vx;
      y += vy;
      if (i % 3 === 2 && y > 2200) { rect(div(x, 100) - 1, div(y, 100) - 1, 3, 3, i < 14 ? 0xb5552b : 0xe8b48a); }
    }
    pic(PLANEART, 14, 105, 2, false);
    box(52, 160, 88, 17, CARD, INK);
    text('↑↓ 각도 ' + str(u[UANGLE]) + '도', 96, 164, INK, 1, 0);
    box(180, 160, 88, 17, CARD, INK);
    rect(181, 161, div(u[UPOWER] * 86, 100), 15, 0xffe08a);
    text('←→ 힘 ' + str(u[UPOWER]), 224, 164, INK, 1, 0);
    pickBar(THROW - (now - turn * FLIGHTS), THROW, 50);
  }
  pet(me, at >= THROW && at < THROW + 20 ? 3 : 0, 22, 147, 2, true);
  text(str(turn + 1) + '/' + str(THROWS), 8, 24, INK, 0, 0);
}
/** 포스터 한 장. 내 것은 그대로, 상대 것은 절반 크기입니다. */
function posterSheet(p: int, left: int, top: int, half: int): void {
  const wide = div(200, half);
  const tall = div(140, half);
  box(left - 2, top - 2, wide + 4, tall + 4, WHITE, INK);
  rect(left + div(10, half), top + div(8, half), div(180, half), div(16, half), 0xf7c9a9);
  rect(left + div(30, half), top + div(36, half), div(60, half), div(70, half), 0xd9ecf6);
  rect(left + div(108, half), top + div(36, half), div(62, half), div(44, half), 0xe3efd9);
  rect(left + div(108, half), top + div(90, half), div(62, half), div(6, half), 0xe4dccb);
  rect(left + div(108, half), top + div(102, half), div(44, half), div(6, half), 0xe4dccb);
  rect(left + div(10, half), top + div(118, half), div(180, half), div(14, half), 0xeadff5);
  const size = half === 1 ? 7 : 4;
  for (let i = 0; i < s[STRIPS + p]; i++) {
    const v = s[STRIP + p * MARKS + i];
    rect(left + div(v % 256, half) - div(size, 2), top + div(div(v, 256), half) - div(size, 2), size, size, p === me ? 0xffe28a : 0xb9dcf0);
  }
  for (let i = 0; i < STEM + TWIG; i++) {
    const x = left + div(s[TEAR + i * 2], half);
    const y = top + div(s[TEAR + i * 2 + 1], half);
    const mended = (s[COVER + i] & (p + 1)) !== 0;
    // 찢어진 가장자리는 들쭉날쭉합니다.
    if (mended) { rect(x, y, div(2, half), div(2, half), p === me ? 0xc9962e : 0x5f9bc9); } else if (half === 1) { rect(x - 1, y - 1 + i % 2, 4, 3, 0x5c4636); rect(x + i % 3 - 1, y - 2 + i % 2 * 4, 2, 1, 0xb8a48c); } else { rect(x, y, 2, 1, 0x5c4636); }
  }
  for (let i = 0; i < WORDS; i++) {
    const w = WORD + i * 3;
    const x = left + div(s[w], half);
    const y = top + div(s[w + 1], half);
    const hidden = (s[w + 2] & (p + 1)) !== 0;
    if (half === 1) {
      if (hidden) { box(x - 7, y - 7, 14, 14, 0xf5c6bf, REDC); }
      text(LETTERS[i], x, y - 6, hidden ? REDC : INK, 1, 0);
    } else { rect(x - 2, y - 2, 4, 4, hidden ? REDC : 0x9a8b78); }
  }
  const tx = left + div(div(glide(TX + p), half), 100);
  const ty = top + div(div(glide(TY + p), half), 100);
  if (half === 1) {
    const stick = held(p, SPACE) && s[TAPE + p] > 0;
    pic(TAPEART, tx + 3, ty - 17, 1, false);
    line(tx, ty, tx + 6, ty - 8, 1, INK);
    box(tx - 3, ty - 3, 7, 7, stick ? GOLD : WHITE, stick ? 0xb5552b : INK);
    rect(tx, ty, 1, 1, REDC);
  } else { box(tx - 2, ty - 2, 5, 5, THEIRS, INK); }
}
function posterDraw(): void {
  rect(0, 21, W, 159, 0xcdb99a);
  const them = 1 - me;
  posterSheet(me, 8, 26, 1);
  posterSheet(them, 214, 40, 2);
  text('상대 ' + finalText(them), 264, 116, INK, 1, 0);
  for (let k = 0; k < 2; k++) {
    const p = k === 0 ? me : them;
    const left = k === 0 ? 6 : 212;
    const wide = k === 0 ? 204 : 104;
    const y = k === 0 ? 170 : 130;
    box(left, y, wide, 8, CARD, INK);
    rect(left + 1, y + 1, div(div(s[TAPE + p], 100) * (wide - 2), div(TAPES, 100)), 6, tint(p));
  }
  text('남은 테이프', 264, 142, INK, 1, 0);
  if (s[HIDDEN + me] > 0) { text('글자 ' + str(s[HIDDEN + me]) + '개 가림', 264, 158, REDC, 1, 0); }
}
const LETTERS: string[] = ['우', '리', '반', '공', '부', '친', '구', '들'];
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
  const turn = min(ROLLS - 1, div(tick, ROLL));
  const at = tick - turn * ROLL;
  const want = s[CLASS + turn];
  const many = rollCrowd(turn);
  const showing = at > CALL;
  rect(0, 21, W, 159, 0xe4ecd2);
  for (let i = 0; i < 40; i++) { rect((i * 83 + 11) % 316, 58 + (i * 47) % 118, 4, 1, 0xcfdcb6); }
  // 아래쪽 펫이 앞에 옵니다.
  const line2 = zeros(FLOCK);
  for (let i = 0; i < many; i++) {
    let k = i;
    while (k > 0 && s[CROWD + line2[k - 1] * 5 + 1] > s[CROWD + i * 5 + 1]) { line2[k] = line2[k - 1]; k -= 1; }
    line2[k] = i;
  }
  for (let pass = 0; pass < 2; pass++) {
    if (pass === 1 && showing) {
      // 정답이 아닌 펫은 흐려지고 정답인 펫만 또렷이 남습니다.
      for (let y = 21; y < H; y++) {
        for (let x = y % 2; x < W; x++) {
          if ((x + y) % 2 === 0) { px[y * W + x] = 0xe4ecd2; }
        }
      }
    }
    let n = 0;
    for (let k = 0; k < many; k++) {
      const i = line2[k];
      const o = CROWD + i * 5;
      const right = s[o + 4] === want;
      if (pass === (showing && right ? 1 : 0)) {
        const x = div(glide(o), 100);
        const y = div(glide(o + 1), 100);
        rect(x - 10, y - 1, 20, 2, 0xc3d1a8);
        pet(i % 2, showing ? (right ? 3 : 0) : 1 + div(tick + i * 3, 5) % 2, x, y, 2, s[o + 2] > 0);
        scarf(s[o + 4], x, y - 9, 2);
        if (showing && right) {
          n += 1;
          if (at - CALL > n * 7) { box(x - 9, y - 46, 18, 16, GOLD, INK); text(str(n), x, y - 44, INK, 1, 1); }
        }
      }
    }
  }
  box(4, 23, 116, 29, CARD, INK);
  scarf(want, 24, 32, 3);
  text('이 목도리만', 80, 26, INK, 1, 0);
  text('세어 보세요!', 80, 38, INK, 1, 0);
  const sent = u[USENT] > 0;
  box(126, 23, 112, 22, sent || showing ? CARD : GOLD, INK);
  text(showing ? '정답 ' + str(s[RIGHTS + turn]) + '마리' : str(u[UCOUNT]) + '마리' + (sent ? ' 결정!' : ''), 182, 28, showing ? REDC : INK, 1, 1);
  text(str(turn + 1) + '/' + str(ROLLS), 312, 25, INK, 2, 0);
  if (showing) {
    box(60, 156, 200, 20, CARD, INK);
    text('나 ' + str(s[COUNTED + me]) + rollGain(me, turn) + ' · 상대 ' + str(s[COUNTED + 1 - me]) + rollGain(1 - me, turn), 160, 160, INK, 1, 1);
  } else {
    box(126, 46, 112, 6, CARD, INK);
    const left = CALL - (now - turn * ROLL);
    rect(127, 47, div(clamp(left, 0, CALL) * 110, CALL), 4, left < 90 ? REDC : GOLD);
  }
}
function rollGain(p: int, turn: int): string {
  const off = abs(s[COUNTED + p] - s[RIGHTS + turn]);
  return off === 0 ? '(+2)' : off === 1 ? '(+1)' : '(0)';
}

// ---- 종목 그림 ------------------------------------------------------------------------------------------------
/** 목록에 쓰는 48 × 30칸 그림을 px의 왼쪽 위에 그립니다. */
/** 채운 동그라미. */
function disc(x: int, y: int, r: int, c: int): void {
  for (let j = -r; j <= r; j++) {
    const w = isqrt(r * r - j * j + r);
    rect(x - w, y + j, w * 2 + 1, 1, c);
  }
}
/** 위에서 본 네모 지우개. half는 반쪽 크기, 띠 색으로 주인을 압니다. */
function rubber(x: int, y: int, half: int, band: int): void {
  if (half < 2) { return; }
  rect(x - half + 1, y - half, half * 2 - 2, half * 2, INK);
  rect(x - half, y - half + 1, half * 2, half * 2 - 2, INK);
  rect(x - half + 1, y - half + 1, half * 2 - 2, half * 2 - 2, WHITE);
  rect(x - half + 1, y - div(half, 2), half * 2 - 2, half + 1, band);
  rect(x - half + 1, y + half - 2, half * 2 - 2, 1, 0xd8cdb8);
}
function rubberDraw(): void {
  rect(0, 21, W, 159, 0xd9c7a6);
  for (let i = 0; i < 8; i++) { rect(0, 40 + i * 20, W, 1, 0xcbb791); }
  rect(38, 41, 246, 136, 0xb59d73);
  box(37, 34, 246, 140, 0xdfae72, INK);
  rect(38, 35, 244, 2, 0xeec690);
  for (let i = 0; i < 6; i++) { rect(38, 55 + i * 21, 244, 1, 0xd3a065); }
  rect(159, 37, 2, 134, 0xd3a065);
  const turn = s[ETURN];
  const aiming = s[EMOVE] === 0 && s[OVER] === 0;
  for (let i = 0; i < 2; i++) {
    const x = MUGX[s[ELAY] * 2 + i];
    const y = MUGY[s[ELAY] * 2 + i];
    if (x > 0) {
      disc(x + 1, y + 2, 10, 0xb98a52);
      disc(x, y, 10, INK);
      disc(x, y, 9, 0xe9f1f4);
      disc(x, y, 6, 0x7b5138);
      rect(x - 3, y - 4, 4, 1, 0xa57a5c);
    }
  }
  // 겨누는 선: 내 것은 늘 보이고, 상대 것은 상대 차례에만 보입니다.
  for (let p = 0; p < 2; p++) {
    const k = p * RUBS + s[EPICK + p];
    if (s[EOUT + k] === 0 && s[OVER] === 0 && (p === me || turn === p && aiming)) {
      const x = div(s[EX + k], 100);
      const y = div(s[EY + k], 100);
      const now = turn === p && aiming;
      for (let i = 0; i < 6; i++) {
        const far = 13 + i * 6;
        rect(x + div(far * sideways(s[EAIM + p]), 1000) - 1, y + div(far * downward(s[EAIM + p]), 1000) - 1, 3, 3, now ? p === me ? REDC : BLUE : 0xbf8f58);
      }
      if (now) { disc(x, y, 11, p === me ? REDC : BLUE); disc(x, y, 10, 0xf3cf9c); }
    }
  }
  for (let k = 0; k < RUBS * 2; k++) {
    const p = div(k, RUBS);
    const gone = s[EOUT + k];
    if (gone < 14) { rubber(div(glide(EX + k), 100), div(glide(EY + k), 100) + div(gone, 2), 8 - div(gone, 2), tint(p)); }
  }
  if (s[EHIT + 2] > 0 && tick - s[EHIT + 2] < 6) {
    const x = div(s[EHIT], 100);
    const y = div(s[EHIT + 1], 100);
    const r = 4 + tick - s[EHIT + 2];
    line(x - r, y, x - r + 3, y, 1, WHITE);
    line(x + r - 3, y, x + r, y, 1, WHITE);
    line(x, y - r, x, y - r + 3, 1, WHITE);
    line(x, y + r - 3, x, y + r, 1, WHITE);
  }
  // 양옆에는 펫과 따먹은 지우개.
  for (let p = 0; p < 2; p++) {
    const x = p === 0 ? 18 : W - 18;
    pet(p, s[OVER] === p + 1 ? 3 : 0, x, 172, 2, p === 0);
    for (let i = 0; i < RUBS; i++) {
      box(x - 9, 113 - i * 21, 18, 18, 0xcbb791, 0xb59d73);
      if (i < s[p]) { rubber(x, 122 - i * 21, 8, tint(1 - p)); }
    }
  }
  if (aiming) {
    const x = turn === 0 ? 38 : 182;
    rect(x, 26, div(100 * s[ECLOCK], FLICK), 4, s[ECLOCK] < 75 ? REDC : tint(turn));
    text(turn === me ? '내 차례' : '상대 차례', turn === 0 ? 150 : 170, 22, INK, turn === 0 ? 0 : 2, 0);
    if (s[ECHARGE] > 0) {
      const k = turn * RUBS + s[EPICK + turn];
      const g = gauge(s[ECHARGE]);
      const y = div(s[EY + k], 100);
      const bar = div(s[EX + k], 100) - 17;
      box(bar, y > 60 ? y - 23 : y + 15, 34, 8, CARD, INK);
      const fill = div(g * 32, 100); // 둘째 사람 화면은 뒤집히므로 늘 왼쪽부터 차게 합니다
      rect(me === 1 ? bar + 33 - fill : bar + 1, (y > 60 ? y - 23 : y + 15) + 1, fill, 6, g > 80 ? REDC : g > 45 ? 0xe8913a : GREEN);
    }
  }
}

const BOOKC: int[] = [0xfbf1dc, 0x6fb7dd, 0xf2c23e, 0x9a7cc0, 0x5fa566, 0xd9605a, 0x4a72b8, 0xe58a35, 0xb3a796];
/** 책등 한 칸. */
function spine(x: int, y: int, c: int): void {
  const dark = (c >> 17 & 127) * 65536 + (c >> 9 & 127) * 256 + (c >> 1 & 127);
  rect(x, y, 8, 8, dark);
  rect(x, y, 7, 7, c);
  rect(x + 1, y + 1, 5, 1, WHITE);
  rect(x + 1, y + 4, 5, 1, dark);
}
function booksPiece(kind: int, turn: int, x: int, y: int, c: int, ghost: boolean): void {
  for (let i = 0; i < 4; i++) {
    const cell = bookCell(kind, turn, i);
    const cx = x + cell % 4 * 8;
    const cy = y + div(cell, 4) * 8;
    if (cy >= 25) {
      if (ghost) { rect(cx, cy, 7, 7, c); rect(cx + 1, cy + 1, 5, 5, BOOKC[0]); } else { spine(cx, cy, c); }
    }
  }
}
function booksComing(p: int): int {
  let come = 0;
  for (let i = 0; i < 8; i++) { come += s[BKQUEUE + p * 8 + i]; }
  return come;
}
function booksShelf(p: int, left: int): void {
  const top = 27;
  const shaken = s[BKROSE + p] > 0 && tick - s[BKROSE + p] < 5 ? tick % 2 : 0;
  box(left - 5, top - 4, 90, 153, DARKWOOD, INK);
  rect(left - 4, top - 3, 88, 1, WOOD);
  rect(left - 1, top - 1, 82, 146, INK);
  rect(left, top, 80, 144, BOOKC[0]);
  for (let y = 0; y < 18; y++) { rect(left, top + y * 8 + 7, 80, 1, 0xeee0c2); }
  for (let y = 2; y < SHELFH; y++) {
    const bright = s[BKFLASH + p] > 0 && booksRowFull(p, y);
    for (let x = 0; x < SHELFW; x++) {
      const c = s[BKGRID + (p * SHELFH + y) * SHELFW + x];
      if (c > 0) { spine(left + x * 8, top + (y - 2) * 8 - shaken, bright && s[BKFLASH + p] % 4 < 2 ? WHITE : BOOKC[c]); }
    }
  }
  if (s[BKFLASH + p] === 0 && s[BKFULL + p] === 0) {
    const x = left + s[BKX + p] * 8;
    if (p === me) { booksPiece(s[BKKIND + p], s[BKTURN + p], x, top + (booksFloor(p) - 2) * 8, 0xb9a88c, true); }
    booksPiece(s[BKKIND + p], s[BKTURN + p], x, top + (s[BKY + p] - 2) * 8, BOOKC[s[BKKIND + p] + 1], false);
  }
  if (s[BKFULL + p] > 0) { box(left - 4, 84, 88, 20, REDC, INK); text('책장이 넘쳤어요', left + 40, 88, WHITE, 1, 0); }
  // 곧 올라올 줄: 책장 안쪽 기둥에 붉은 눈금으로 쌓입니다.
  const come = booksComing(p);
  const post = p === me ? left + 87 : left - 12;
  box(post, top + 72, 6, 74, 0xe4d3b3, INK);
  for (let i = 0; i < min(come, 9); i++) { rect(post + 1, top + 138 - i * 8, 4, 7, REDC); }
}
function booksDraw(): void {
  rect(0, 21, W, 159, 0xe9dcc3);
  for (let i = 0; i < 16; i++) { rect(i * 20 + 10, 21, 1, 159, 0xdfcfb1); }
  booksShelf(me, 12);
  booksShelf(1 - me, 228);
  text('다음', 124, 24, INK, 1, 0);
  text('다음', 196, 24, INK, 1, 0);
  for (let p = 0; p < 2; p++) {
    const x = p === me ? 108 : 180;
    box(x, 37, 32, p === me ? 62 : 24, CARD, INK);
    for (let i = 0; i < (p === me ? 3 : 1); i++) {
      const kind = s[BKBAG + (s[BKNEXT + p] + i) % BKBAGS];
      for (let k = 0; k < 4; k++) {
        rect(x + 16 + BOOKS[kind * 8 + k * 2] * 6 - BOOKSIZE[kind] * 3, 42 + i * 19 + BOOKS[kind * 8 + k * 2 + 1] * 6, 5, 5, BOOKC[kind + 1]);
      }
    }
    pet(p, s[BKFLASH + p] > 0 || s[OVER] === p + 1 ? 3 : 0, p === me ? 134 : 186, 172, 2, p === me);
    if (s[BKSENT + p] > 0 && tick - s[BKSENT + 2 + p] < 45) {
      box(p === me ? 109 : 175, 102, 36, 15, p === me ? GOLD : THEIRS, INK);
      text('+' + str(s[BKSENT + p]) + '줄', p === me ? 127 : 193, 104, INK, 1, 0);
    }
  }
  const come = booksComing(me);
  if (come > 0 && s[OVER] === 0) {
    box(112, 122, 96, 16, REDC, INK);
    text('곧 ' + str(come) + '줄 올라와요', 160, 125, WHITE, 1, 0);
  }
}
function icon(which: int): void {
  clear(PAPER);
  const g = category(which);
  rect(0, 0, 48, 30, g === 0 ? 0xfbdcc4 : g === 1 ? 0xd7ebd3 : g === 2 ? 0xe5dcf3 : 0xd3e6f5);
  if (which === 0) { pic(NOTEART, 6, 4, 2, false); pic(NOTEART, 26, 13, 2, true); }
  if (which === 1) { pic(BALLART, 4, 4, 2, false); box(30, 10, 5, 20, REDC, INK); }
  if (which === 2) { pic(MAGNETART, 2, 5, 1, false); pic(MAGNETART, 32, 5, 1, false); pic(CASEART, 14, 15, 1, false); }
  if (which === 3) { pic(CROWNART, 13, 7, 2, false); }
  if (which === 4) { pic(CASEART, 4, 17, 1, false); box(32, 0, 8, 17, 0xa9d3ee, INK); rect(0, 28, 48, 2, INK); }
  if (which === 5) { rect(0, 0, 48, 30, CHALK); line(4, 6, 24, 6, 3, MINE); line(24, 6, 24, 22, 3, MINE); line(44, 14, 32, 14, 3, THEIRS); line(32, 14, 32, 26, 3, THEIRS); }
  if (which === 6) { box(4, 6, 24, 5, BLUE, INK); box(22, 15, 22, 5, 0xe8c88f, INK); box(6, 24, 20, 5, BLUE, INK); }
  if (which === 7) { line(24, 0, 16, 12, 1, INK); box(11, 11, 10, 6, REDC, INK); pic(FISHART, 28, 15, 1, true); pic(CLAMPART, 6, 19, 1, false); }
  if (which === 8) { rect(4, 4, 18, 14, 0xffd970); rect(28, 12, 16, 14, 0xa9d3ee); line(22, 10, 27, 10, 2, 0xe8913a); line(27, 10, 27, 4, 2, 0xe8913a); }
  if (which === 9) {
    rect(0, 27, 48, 3, DARKWOOD);
    for (let i = 0; i < 6; i++) {
      if (i !== 3) { spine(i * 8, 19, BOOKC[1 + i]); }
    }
    spine(24, 3, BOOKC[2]);
    spine(24, 11, BOOKC[2]);
    spine(16, 3, BOOKC[2]);
    spine(8, 11, BOOKC[6]);
  }
  if (which === 10) { pic(TEACHFRONT, 2, 3, 1, false); pic(COMICART, 26, 14, 1, false); }
  if (which === 11) { pic(BROOMART, 2, 5, 2, false); pic(DUSTART, 27, 6, 1, false); pic(DUSTART, 30, 18, 1, true); }
  if (which === 12) { thing(0, 4, 3, 1); thing(3, 20, 14, 1); thing(6, 33, 4, 1); }
  if (which === 13) { pic(PLANEART, 6, 4, 2, false); box(30, 25, 14, 4, REDC, INK); }
  if (which === 14) { box(9, 2, 30, 26, WHITE, INK); line(12, 8, 24, 20, 2, 0x5c4636); line(24, 20, 36, 10, 2, 0x5c4636); line(12, 8, 22, 18, 4, 0xffe28a); pic(TAPEART, 24, 6, 1, false); }
  if (which === 15) { box(2, 2, 21, 13, GOLD, INK); box(25, 15, 21, 13, GOLD, INK); scarf(1, 12, 5, 1); scarf(1, 35, 18, 1); scarf(0, 35, 5, 1); scarf(2, 12, 18, 1); }
  if (which === 16) { rect(0, 25, 48, 5, WOOD); rect(0, 25, 48, 1, INK); rubber(12, 17, 8, MINE); rubber(34, 12, 8, THEIRS); line(21, 15, 25, 14, 1, INK); line(21, 19, 24, 20, 1, INK); }
}
/** 그림이 두 플랫폼에서 같은지 견주는 값. */
function inkDigest(): int {
  let h = 7;
  for (let i = 0; i < W * DEEP; i++) { h = (h * 31 + px[i]) % 1000003; }
  return h;
}
