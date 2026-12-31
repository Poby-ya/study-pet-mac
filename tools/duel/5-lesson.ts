
// ---- 조작법 튜토리얼 ------------------------------------------------------------------------------------------
// 경기 전에 진짜 경기 화면을 대본대로 움직여 종목마다 세 단계로 보여 줍니다. 경기와 섞이지 않게 창이 따로 만든 DuelGame에서만 부릅니다.
//   lessonStart(종목) → 화면마다 lessonScene(밀리초) · ← →는 lessonMove(-1 또는 1)
const STEPS: int = 3;
const STEPLONG: int = 156; // 한 단계 5.2초
/** 단계마다 굵은 줄과 작은 줄. */
const LESSON: string[] = ['← →로 옆자리로 피하세요', '종이가 날아오는 줄에 서 있으면 맞아요', '스페이스로 종이를 던지세요', '앞에 있는 상대를 맞히면 1점, 5점을 먼저 내면 승리', '코앞까지 온 종이는 스페이스로 받아치기', '내 책상이 노랗게 빛날 때 누르면 되돌아가요', '← →로 노란 표시까지 걸어가세요', '공이 떨어질 자리를 바닥에 미리 보여 줘요', '공이 내려올 때 스페이스를 눌렀다 떼기', '상대 쪽 바닥에 떨어지면 1점, 5점을 먼저 내면 승리', '오래 눌렀다 떼면 멀리 가는 강타', '막대가 빨갛게 차면 떼세요. ↓와 함께 떼면 짧은 공', '스페이스를 누르고 있으면 당겨요', '필통을 내 쪽 노란 선까지 끌어오면 승리', '빨갛게 뜨거워지면 잠깐 떼세요', '뜨거울 때 더 세게 당기지만, 떼야 식어요', '끝까지 누르면 과열! 2초 동안 못 당겨요', '막대가 끝까지 차기 전에 떼는 것이 요령이에요', '방향키로 달려가 왕관을 집으세요', '왕관을 쓰고 있는 동안 맨 위의 막대가 차요', '상대가 썼다면 부딪혀서 뺏으세요', '몸이 닿기만 하면 왕관이 내 것이 돼요', '스페이스를 누르면 빠르게 돌진해요', '맨 위의 막대를 먼저 끝까지(20초) 채우면 승리', '빨간 장애물은 ↑로 뛰어넘기', '바닥에 나오는 화살표를 그대로 누르면 돼요', '파란 장애물은 ↓로 미끄러지기', '위에 매달린 것은 아래로 지나가요', '높은 책탑은 ↑를 두 번!', '잘 피하면 게이지가 차고, 꽉 차면 스페이스로 질주해요', '방향키로 꺾으며 달리세요', '지나간 자리에 분필 선이 남아요', '선이나 벽에 닿으면 상대가 1점', '내 선에 닿아도 안 돼요. 3점을 먼저 내면 승리', '상대 앞을 가로질러 막으세요', '갈수록 빨라지고 가장자리도 지워져요', '← →로 걸어서 아래로 내려가세요', '화면이 계속 올라가니 따라 내려가야 해요', '금 간 노란 책갈피는 ↓로 뚫고 내려가기', '오래 서 있으면 저절로 부서져요', '붉은 압정을 밟으면 ♥를 잃어요', '화면 밖으로 나가도 잃어요. ♥를 먼저 다 잃으면 패배', '스페이스를 누르면 자석이 내려가요', '흔들리는 자석이 물건 쪽을 볼 때 누르세요', '물건마다 점수가 달라요', '멀고 움직이는 것일수록 점수가 높아요', '붉은 압정은 피하세요! -2점', '60초 동안 점수를 더 많이 모으면 승리', '방향키로 내 땅 밖에 선을 그으세요', '내 땅을 나서면 지나간 자리에 선이 남아요', '내 땅으로 돌아오면 그 안이 모두 내 땅!', '크게 돌수록 많이 얻어요. 칸이 많은 쪽이 승리', '돌아오기 전에 선을 밟히면 사라져요', '거꾸로 상대의 선을 밟아 끊을 수도 있어요', '← →로 옮기고 ↑로 돌리세요', '↓를 누르고 있으면 빨리 내려와요', '스페이스를 누르면 바로 꽂혀요', '가로 한 줄을 꽉 채우면 사라져요', '여러 줄을 한 번에 채우면 공격!', '상대 책장이 밀려 올라가요. 먼저 넘치는 쪽이 패배', '스페이스를 누르는 동안 만화책 읽기', '이어서 읽을수록 ×2, ×3으로 빨라져요', '분필이 멈추면 얼른 떼세요', '선생님이 곧 돌아본다는 신호예요', '돌아봤을 때 읽고 있으면 들켜요', '4쪽을 잃어요. 더 많이 읽은 쪽이 승리', '↑ ↓로 펫이 청소할 곳을 고르세요', '상대에게는 안 보여요. 시간이 되면 함께 공개돼요', '← →로 다른 펫을 고르세요', '두 마리를 한곳에 보내도, 나눠 보내도 돼요', '더 많이 보낸 쪽이 먼지를 다 가져가요', '같은 수면 비김! 그 먼지는 다음 차례에 쌓여요', '먼저 물건들의 자리를 외우세요', '9초가 지나면 물건이 모두 사라져요', '방향키로 칸을 고르고 스페이스로 놓기', '세 개 놓고 윗줄에서 ↑로 한 번 다시 보기', '다 놓았으면 스페이스로 제출하기', '많이 맞힌 쪽이 승리, 같으면 먼저 낸 쪽이 승리', '↑ ↓로 각도, ← →로 힘을 맞추세요', '점선이 날아갈 방향을 조금 보여 줘요', '시간이 다 되면 저절로 날아가요', '표적에 더 가까우면 1점, 한가운데면 1점 더', '바람이 미는 만큼 반대로 겨누세요', '화살표가 많을수록 바람이 세요', '방향키로 찢어진 선까지 가세요', '스페이스를 떼고 움직이면 붙지 않아요', '스페이스를 누른 채 선을 따라가세요', '찢어진 곳을 많이 붙일수록 점수가 올라요', '글자를 가리면 5점을 잃어요', '글자 옆에서는 잠깐 떼고 지나가세요', '위에 나온 목도리를 한 펫만 세세요', '다른 목도리는 무시하세요. 색과 무늬가 달라요', '↑ ↓ 하나씩, ← → 다섯씩, 스페이스로 결정', '결정하지 않으면 시간이 끝났을 때의 수를 내요', '딱 맞히면 2점, 하나 차이는 1점', '네 번 세어서 점수가 높은 쪽이 승리', '← →로 방향, ↑ ↓로 지우개 고르기', '점선 쪽으로 튕겨요. 한 번씩 번갈아 해요', '스페이스를 누르고 ← →로 미세 조준 후 떼기', '오래 누를수록 세져요. 상대 지우개를 밀어 내세요', '너무 세면 내 지우개도 떨어져요', '상대 지우개 셋을 먼저 떨어뜨리면 승리'];
/** 단계마다 보여 줄 키. */
const LESSONKEY: int[] = [3, 19, 16, 19, 16, 16, 16, 16, 16, 15, 15, 31, 4, 8, 20, 15, 15, 15, 3, 8, 3, 16, 16, 16, 15, 15, 15, 7, 16, 16, 16, 16, 16, 12, 15, 0, 0, 31, 31, 15, 0, 15, 15, 31, 31, 0, 28, 0, 15, 16, 16];
let lessonStep: int = 0;
let lessonAt: int = 0; // 이 단계에서 지난 틱
let lessonFrom: int = 0; // 이 단계가 시작된 틱(창의 시계)
let lessonSeen: boolean = false; // 세 단계를 다 보았는지
let lessonA: int = 0; // 이번 틱에 내가, 상대가 누르는 키
let lessonB: int = 0;

function lessonStart(which: int): void {
  game = which;
  names = blank(2);
  names[0] = '나';
  names[1] = '상대';
  lessonFrom = 0;
  lessonSeen = false;
  lessonSet(0);
}
/** a가 from부터 span틱 동안이면 key, 아니면 0. */
function tap(a: int, from: int, span: int, key: int): int { return a >= from && a < from + span ? key : 0; }
function lessonTime(at: int): void {
  tick = at;
  myTick = at - 1;
}
/** 단계의 첫 장면을 차립니다. */
function lessonSet(n: int): void {
  lessonStep = n;
  lessonAt = 0;
  start(game, 20231 + game * 31, 0);
  shownKeys = 0;
  if (game === 1) {
    s[VSIDE] = 0;
    s[BX] = n === 0 ? 12000 : 8000;
    s[VX] = n === 0 ? 4500 : 8000;
  }
  if (game === 2 && n === 2) { s[HEAT] = 90; }
  if (game === 3) {
    s[CX] = n === 1 ? 7000 : 4000;
    s[CY] = 15900;
    s[CY + 1] = 15900;
    s[CX + 1] = n === 0 ? 28000 : n === 1 ? 17000 : 10000;
    s[KX] = 13500;
    s[KY] = 15900;
    if (n > 0) { s[CROWNED] = 2; s[1] = 120; }
  }
  if (game === 4) {
    for (let i = 0; i < BLOCKS; i++) {
      s[BLOCK + i] = i === 0 ? 300 : i === 1 && n < 2 ? 480 : 99999;
      s[BLOCKKIND + i] = n;
    }
    if (n === 2) { s[CHARGE] = 92; }
  }
  if (game === 5) { lessonChalk(n); }
  if (game === 6) { lessonPages(n); }
  if (game === 7) {
    for (let i = 0; i < ITEMS; i++) { fishPut(i, 0, 0, 1, 0); s[ITEM + i * IS + 3] = 9999; }
    if (n === 0) { fishPut(0, 11300, 9500, 1, 0); fishPut(1, 7600, 11200, 2, 0); fishPut(2, 21000, 10000, 1, 0); fishPut(3, 25000, 13500, 2, 0); }
    if (n === 1) { fishPut(0, 5200, 9000, 1, 0); fishPut(1, 11700, 11900, 2, 0); fishPut(2, 18500, 13200, 3, 0); fishPut(3, 26000, 11000, 4, 0); }
    if (n === 2) { fishPut(0, 11400, 10800, 4, 0); fishPut(1, 20000, 9800, 1, 0); s[0] = 7; }
  }
  if (game === 8 && n === 2) { s[HX + 1] = 12; s[HY + 1] = 3; }
  if (game === 9 && n > 0) {
    s[BKKIND] = 0;
    s[BKX] = n === 1 ? 3 : 7;
    s[BKY] = 6;
    s[BKTURN] = n === 1 ? 0 : 1;
    const first = n === 1 ? 19 : 16;
    for (let y = first; y < SHELFH; y++) {
      for (let x = 0; x < SHELFW; x++) {
        if (n === 1 ? x < 3 || x > 6 : x < 9) { s[BKGRID + y * SHELFW + x] = 1 + div(x + y * 2, 3) % 7; }
      }
    }
    for (let y = 15; y < SHELFH; y++) {
      for (let x = 0; x < SHELFW; x++) {
        if ((x * 5 + y * 3) % 7 > 1) { s[BKGRID + (SHELFH + y) * SHELFW + x] = 1 + (x + y) % 7; }
      }
    }
  }
  if (game === 10) {
    s[TLEFT] = n === 0 ? 400 : n === 1 ? 62 : 34;
    if (n === 2) { s[TMODE] = 1; s[0] = PAGES * 10; }
  }
  if (game === 11) {
    lessonTime(n === 2 ? SEND - 24 : 30);
    if (n === 1) { u[UPUT + 1] = 2; }
    if (n === 2) { u[UPUT + 1] = 0; }
  }
  if (game === 12) { lessonDesk(n); }
  if (game === 13) {
    s[WIND] = n === 2 ? -3 : 1;
    s[AIM] = n === 2 ? 144 : 226;
    lessonTime(n === 0 ? 20 : THROW - 34);
    if (n > 0) { u[UPOWER] = n === 1 ? 57 : 62; }
  }
  if (game === 14) {
    if (n === 0) { s[TX] = 3000; s[TY] = 12600; }
    if (n === 2) { s[TX] = s[WORD + 6] * 100 - 3600; s[TY] = s[WORD + 7] * 100; }
  }
  if (game === 15) {
    if (n === 2) { u[UCOUNT] = s[RIGHTS]; lessonTime(CALL - 37); }
  }
  if (game === 16) {
    s[ETURN] = 0;
    s[ELAY] = 3;
    s[EX + 1] = n === 1 ? 16800 : n === 2 ? 22500 : 9000;
    s[EY + 1] = 10400;
    s[EX + 4] = n === 1 ? 24300 : 9500;
    s[EY + 4] = n === 0 ? 7000 : 10400;
    if (n === 2) { s[EY + 4] = 7000; }
  }
}
function lessonChalk(n: int): void {
  for (let i = 0; i < CW * CH; i++) { s[BOARD + i] = 0; }
  s[PAUSE] = 14;
  s[HX] = n === 0 ? 10 : n === 1 ? 14 : 26;
  s[HY] = n === 0 ? 20 : n === 1 ? 12 : 10;
  s[HX + 1] = n === 0 ? 52 : n === 1 ? 27 : 17;
  s[HY + 1] = n === 0 ? 12 : n === 1 ? 28 : 16;
  s[DIR] = 1;
  s[DIR + 1] = n === 0 ? 3 : n === 1 ? 0 : 1;
  for (let p = 0; p < 2; p++) { s[BOARD + s[HY + p] * CW + s[HX + p]] = p + 1; }
}
function lessonPages(n: int): void {
  for (let r = 0; r < 24; r++) {
    for (let k = 0; k < 4; k++) { pageSet(r, k, 0); }
    if (r > 1) {
      if (n === 0) { pageSet(r, r % 2 === 0 ? 2 : 3, 1); }
      if (n === 1) { pageSet(r, 2, r < 7 ? 2 : 1); }
      if (n === 2) { pageSet(r, r === 2 ? 2 : 3, r === 3 ? 3 : 1); }
    }
  }
  if (n === 2) { pageSet(2, 0, 1); pageSet(4, 0, 1); }
}
function lessonDesk(n: int): void {
  // 문구 여덟 개의 자리: 연필 3번째, 지우개 9번째 …
  const laid = 2 + 8 * 12;
  s[SPOT] = laid % 12;
  s[SPOT + 1] = div(laid, 12);
  s[SPOT + 2] = 0;
  s[SPOT + 3] = 5;
  s[SPOT + 4] = 7;
  s[SPOT + 5] = 3;
  s[SPOT + 6] = 10;
  s[SPOT + 7] = 11;
  if (n === 0) { return; }
  lessonTime(VIEW + 60);
  if (n === 2) {
    for (let i = 0; i < THINGS - 1; i++) { u[UPLACE + i] = s[SPOT + i] + 1; }
    u[UHAND] = THINGS;
    u[UCURSOR] = 10;
  }
}
/** 이번 틱에 두 사람이 누르는 키를 정합니다. */
function lessonKeys(a: int): void {
  const n = lessonStep;
  lessonA = 0;
  lessonB = 0;
  if (game === 0) {
    if (n === 0) { lessonA = tap(a, 40, 9, LEFT) + tap(a, 104, 9, RIGHT); lessonB = tap(a, 16, 5, SPACE) + tap(a, 66, 5, LEFT) + tap(a, 78, 5, SPACE); }
    if (n === 1) { lessonA = tap(a, 22, 9, SPACE) + tap(a, 88, 9, RIGHT) + tap(a, 104, 9, SPACE); lessonB = tap(a, 80, 5, RIGHT); }
    if (n === 2) { lessonA = tap(a, 51, 9, SPACE) + tap(a, 131, 9, SPACE); lessonB = tap(a, 17, 5, SPACE) + tap(a, 97, 5, SPACE); }
  }
  if (game === 1) {
    if (n === 0) { lessonA = tap(a, 8, 25, RIGHT) + tap(a, 56, 6, SPACE); lessonB = tap(a, 68, 15, LEFT) + tap(a, 99, 5, SPACE); }
    if (n === 1) { lessonA = tap(a, 56, 6, SPACE); }
    if (n === 2) { lessonA = tap(a, 42, 21, SPACE); }
  }
  if (game === 2) {
    if (n === 0) { lessonA = tap(a, 14, 56, SPACE) + tap(a, 104, 46, SPACE); lessonB = tap(a, 30, 20, SPACE); }
    if (n === 1) { lessonA = tap(a, 6, 74, SPACE) + tap(a, 122, 40, SPACE); lessonB = tap(a, 20, 30, SPACE) + tap(a, 84, 30, SPACE); }
    if (n === 2) { lessonA = tap(a, 6, 74, SPACE); lessonB = tap(a, 66, 74, SPACE); }
  }
  if (game === 3) {
    if (n === 0) { lessonA = tap(a, 14, 42, RIGHT) + tap(a, 66, 20, UP) + tap(a, 104, 40, LEFT); lessonB = tap(a, 40, 34, LEFT) + tap(a, 80, 18, UP); }
    if (n === 1) { lessonA = tap(a, 24, 80, RIGHT) + tap(a, 104, 34, UP); }
    if (n === 2) { lessonA = tap(a, 10, 90, RIGHT) + tap(a, 26, 9, SPACE) + tap(a, 63, 9, SPACE) + tap(a, 104, 34, UP); lessonB = tap(a, 0, 54, RIGHT); }
  }
  if (game === 4) {
    if (n === 0) { lessonA = tap(a, 71, 9, UP) + tap(a, 116, 9, UP); lessonB = tap(a, 70, 5, UP); }
    if (n === 1) { lessonA = tap(a, 71, 9, DOWN) + tap(a, 116, 9, DOWN); lessonB = tap(a, 70, 5, DOWN); }
    if (n === 2) { lessonA = tap(a, 63, 5, UP) + tap(a, 71, 6, UP) + tap(a, 100, 9, SPACE); lessonB = tap(a, 63, 5, UP) + tap(a, 71, 5, UP); }
  }
  if (game === 5) {
    if (n === 0) { lessonA = tap(a, 40, 9, UP) + tap(a, 72, 9, RIGHT) + tap(a, 110, 9, DOWN); lessonB = tap(a, 50, 5, DOWN) + tap(a, 92, 5, LEFT); }
    if (n === 1) { lessonA = tap(a, 90, 9, UP); }
    if (n === 2) { lessonA = tap(a, 46, 9, DOWN); }
  }
  if (game === 6) {
    if (n === 0) { lessonA = tap(a, 18, 8, RIGHT) + tap(a, 56, 8, LEFT) + tap(a, 92, 8, RIGHT) + tap(a, 126, 8, LEFT); }
    if (n === 1) { lessonA = tap(a, 18, 8, DOWN) + tap(a, 48, 8, DOWN) + tap(a, 78, 8, DOWN) + tap(a, 108, 8, DOWN); }
    if (n === 2) { lessonA = tap(a, 30, 8, RIGHT); }
    // 상대는 거울처럼 움직입니다.
    lessonB = (lessonA & DOWN) + ((lessonA & LEFT) !== 0 ? RIGHT : 0) + ((lessonA & RIGHT) !== 0 ? LEFT : 0);
    if (n === 2) { lessonB = tap(a, 60, 8, RIGHT); }
  }
  if (game === 7) { lessonA = tap(a, 31, 9, SPACE); lessonB = tap(a, 82, 5, SPACE); }
  if (game === 8) {
    if (n === 0) { lessonA = tap(a, 16, 9, RIGHT) + tap(a, 66, 9, UP) + tap(a, 100, 9, RIGHT); lessonB = tap(a, 26, 5, LEFT) + tap(a, 60, 5, DOWN); }
    if (n === 1) { lessonA = tap(a, 10, 9, RIGHT) + tap(a, 46, 9, UP) + tap(a, 70, 9, LEFT) + tap(a, 101, 9, DOWN); lessonB = tap(a, 40, 5, UP); }
    if (n === 2) { lessonA = tap(a, 16, 9, RIGHT) + tap(a, 104, 9, LEFT); lessonB = tap(a, 48, 5, DOWN); }
  }
  if (game === 9) {
    if (n === 0) { lessonA = tap(a, 18, 5, RIGHT) + tap(a, 32, 5, RIGHT) + tap(a, 54, 6, UP) + tap(a, 76, 5, LEFT) + tap(a, 90, 5, LEFT) + tap(a, 112, 6, UP); lessonB = tap(a, 40, 5, LEFT) + tap(a, 70, 5, UP); }
    if (n === 1) { lessonA = tap(a, 46, 9, SPACE); }
    if (n === 2) { lessonA = tap(a, 36, 9, SPACE); lessonB = tap(a, 96, 5, SPACE); }
  }
  if (game === 10) {
    if (n === 0) { lessonA = tap(a, 18, 150, SPACE); lessonB = tap(a, 60, 50, SPACE); }
    if (n === 1) { lessonA = tap(a, 0, 72, SPACE) + tap(a, 142, 30, SPACE); lessonB = tap(a, 10, 58, SPACE); }
    if (n === 2) { lessonA = tap(a, 0, 46, SPACE); lessonB = tap(a, 0, 14, SPACE); }
  }
  if (game === 11) {
    if (n === 0) { lessonA = tap(a, 28, 8, DOWN) + tap(a, 62, 8, DOWN) + tap(a, 104, 8, UP); }
    if (n === 1) { lessonA = tap(a, 28, 8, RIGHT) + tap(a, 62, 8, UP) + tap(a, 104, 8, LEFT); }
  }
  if (game === 12) {
    if (n === 1) { lessonA = tap(a, 16, 7, RIGHT) + tap(a, 34, 7, RIGHT) + tap(a, 54, 8, SPACE) + tap(a, 86, 7, DOWN) + tap(a, 106, 8, SPACE); }
    if (n === 2) { lessonA = tap(a, 18, 7, RIGHT) + tap(a, 44, 8, SPACE) + tap(a, 88, 8, SPACE); }
  }
  if (game === 13 && n === 0) { lessonA = tap(a, 18, 24, UP) + tap(a, 58, 24, RIGHT) + tap(a, 98, 30, LEFT); }
  if (game === 14) {
    if (n < 2) { lessonFollow(n === 0 ? 44 : 0, n === 1); } else { lessonA = tap(a, 20, 80, RIGHT) + tap(a, 20, 80, SPACE); }
  }
  if (game === 15 && n === 1) {
    for (let i = 0; i < s[RIGHTS]; i++) { lessonA += tap(a, 16 + i * 13, 7, UP); }
    lessonA += tap(a, 30 + s[RIGHTS] * 13, 9, SPACE);
  }
  if (game === 16) {
    if (n === 0) { lessonA = tap(a, 16, 20, RIGHT) + tap(a, 58, 8, DOWN) + tap(a, 88, 22, LEFT) + tap(a, 126, 8, UP); }
    if (n === 1) { lessonA = tap(a, 26, 41, SPACE); }
    if (n === 2) { lessonA = tap(a, 26, 41, SPACE); }
  }
}
/** 찢어진 선을 따라가는 방향키. from번째 점부터 갑니다. */
function lessonFollow(from: int, stick: boolean): void {
  let i = from;
  while (i < STEM - 1 && (near(s[TX] - s[TEAR + i * 2] * 100, s[TY] - s[TEAR + i * 2 + 1] * 100, 260) || (s[COVER + i] & 1) !== 0)) { i += 1; }
  if (from > 0 && i > from) { return; }
  const dx = s[TEAR + i * 2] * 100 - s[TX];
  const dy = s[TEAR + i * 2 + 1] * 100 - s[TY];
  if (abs(dx) > 120) { lessonA += dx > 0 ? RIGHT : LEFT; }
  if (abs(dy) > 120) { lessonA += dy > 0 ? DOWN : UP; }
  if (stick) { lessonA += SPACE; }
}
/** 비공개 종목에서 상대가 내는 답. */
function lessonFoe(): int {
  if (game === 11) { return 3; }
  if (game === 13) { return 45 + 68 * 128; }
  if (game === 15) { return s[RIGHTS] + 2 + 300 * 64; }
  return 0;
}
function lessonTick(): void {
  lessonKeys(lessonAt);
  if (OPENLY[game] === 1) {
    s[KEY] = lessonA;
    s[KEY + 1] = lessonB;
  } else {
    for (let k = 0; k < 5; k++) {
      const key = 1 << k;
      if ((shownKeys & key) !== (lessonA & key)) { uiKey(key, (lessonA & key) !== 0); }
    }
    const turn = sealTurn();
    if (sealTick(turn) === tick && !hasSeal(0, turn)) { unseal(0, turn, uiAnswer()); unseal(1, turn, lessonFoe()); }
    uiTick(tick);
  }
  shownKeys = lessonA;
  outCount = 0;
  // 꼬리잡기는 부딪힌 장면에서 멈춰 둡니다.
  if (game === 5 && s[CRASH] !== 0) { s[PAUSE] = 9; }
  step();
  lessonAt += 1;
}
/** 앞뒤 단계로 넘깁니다. 마지막에서 더 넘기면 처음으로 돌아갑니다. */
function lessonMove(by: int): void {
  const next = lessonStep + by;
  if (next < 0) { lessonFrom += lessonAt; lessonSet(0); return; }
  if (next >= STEPS) { lessonSeen = true; }
  lessonFrom += lessonAt;
  lessonSet(next % STEPS);
}
/** 튜토리얼 한 화면. now는 lessonStart부터의 밀리초입니다. */
function lessonScene(now: int): void {
  const total = div(now, 100) * 3 + div(now % 100 * 3, 100);
  // 창이 오래 멈춰 있었으면 보던 단계를 처음부터 다시 보여 줍니다.
  if (total - lessonFrom > STEPLONG * 2) { lessonFrom = total; lessonSet(lessonStep); }
  while (total - lessonFrom >= STEPLONG) {
    lessonFrom += STEPLONG;
    if (lessonStep === STEPS - 1) { lessonSeen = true; }
    lessonSet((lessonStep + 1) % STEPS);
  }
  while (lessonAt < total - lessonFrom) { lessonTick(); }
  part = now * 3 % 100;
  draw(tick);
  lessonMarks();
  lessonBoard();
}
/** 경기에는 없는 표시: 물건의 점수, 세어야 할 펫의 번호. */
function lessonMarks(): void {
  if (game === 7 && lessonStep === 1) {
    for (let i = 0; i < 4; i++) {
      const o = ITEM + i * IS;
      const x = div(s[o], 100);
      if (s[o + 3] === 0) { text((i === 3 ? '-2' : i === 0 ? '1' : i === 1 ? '3' : '5') + '점', x, div(s[o + 1], 100) + 10, i === 3 ? REDC : INK, 1, 1); }
    }
  }
  if (game === 15 && lessonStep === 0) {
    for (let i = 0; i < s[RIGHTS]; i++) {
      const o = CROWD + i * 5;
      if (lessonAt > 24 + i * 14) {
        const x = div(glide(o), 100);
        const y = div(glide(o + 1), 100);
        box(x - 9, y - 46, 18, 16, GOLD, INK);
        text(str(i + 1), x, y - 44, INK, 1, 1);
      }
    }
  }
}
/** 안내판: 왼쪽에 ‘조작법’, 가운데에 키, 오른쪽에 단계, 그 아래 설명 두 줄. */
function lessonBoard(): void {
  floorY = DEEP;
  rect(0, H, div(W * lessonAt, STEPLONG), 2, GOLD);
  box(5, 184, 38, 14, BLUE, INK);
  text('조작법', 24, 186, WHITE, 1, 0);
  for (let i = 0; i < STEPS; i++) { box(W - 40 + i * 12, 187, 9, 9, i === lessonStep ? GOLD : CARD, INK); }
  const keys = LESSONKEY[game * STEPS + lessonStep];
  if (keys > 0) { caps(keys, 160 - div(caps(keys, 0, -1, 0), 2), 184, shownKeys); }
  text(LESSON[(game * STEPS + lessonStep) * 2], 160, keys > 0 ? 200 : 192, INK, 1, 1);
  text(LESSON[(game * STEPS + lessonStep) * 2 + 1], 160, keys > 0 ? 213 : 208, 0x7a6350, 1, 0);
  floorY = H;
}
/** 자체 검사: 튜토리얼을 15초 돌린 그림의 값. Windows와 Mac이 원본과 같아야 합니다. */
function lessonDigest(which: int): int {
  lessonStart(which);
  let h = 7;
  for (let i = 1; i < 16; i++) {
    lessonScene(i * 1010);
    h = (h * 31 + inkDigest() + textCount) % 1000003;
  }
  return h;
}
