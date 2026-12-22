// tools/duel/*.ts에서 만든 파일입니다. 고치려면 그쪽을 고치고 node tools/build-duel.mjs를 돌리세요.
import Foundation

/// 1대1 대결 한 경기의 규칙·조작·그림. Windows의 DuelGame.cs와 같은 원본에서 나와 결과가 같습니다.
final class DuelGame {
    private func div(_ a: Int, _ b: Int) -> Int { a / b }
    private func str(_ n: Int) -> String { String(n) }
    private func zeros(_ n: Int) -> [Int] { [Int](repeating: 0, count: n) }
    private func blank(_ n: Int) -> [String] { [String](repeating: "", count: n) }
    private func join(_ at: Int, _ value: Int) -> String { String(at + 1024 * value) }
    /// 원본을 Node에서 돌린 값(종목 × 씨앗 4개)과 그림의 값. 자체 검사가 견줍니다.
    static let golden: [Int] = [1977610, 1834165, 109334, 2449525, 3538065, 2053753, 3104382, 668425, 3373630, 238406, 1916921, 2656929, 798695, 3232865, 588129, 359779, 1235922, 475002, 811065, 3071317, 2773338, 1702761, 3515061, 1137445, 1407383, 925741, 2498279, 3958661, 3027961, 1720890, 2039181, 2795253, 1958255, 100186, 2930939, 2199010, 2479014, 1234579, 1727361, 1297810, 962982, 1716178, 1527538, 1963693, 3224777, 189045, 2196849, 1502927, 668697, 2549509, 1188045, 1245586, 1278774, 2880586, 1727566, 345410, 2622409, 541934, 678498, 2734873, 2808307, 3294597, 815719, 3847237]
    static let goldenInk: [Int] = [775037, 61215, 713929, 933596, 113786, 887759, 46442, 787183, 567781, 708239, 791317, 630816, 717967, 170017, 547703, 164646, 731330, 83277, 293183, 847190, 865035, 545321, 121009, 725344, 609377, 609377, 364683, 929928, 154432, 809833, 530227, 530227]

    // 1대1 대결 16종의 규칙·조작·그림. Windows(Sources/DuelGame.cs)와 Mac(mac/Sources/DuelGame.swift)은 이 폴더에서 만듭니다:
    //   node tools/build-duel.mjs            다시 만들기 (만든 두 파일은 손으로 고치지 마세요)
    //   node --test tools/duel.test.mjs      규칙 검사
    // 두 기기가 같은 입력으로 같은 결과를 내야 하므로 정수만 씁니다. 시간은 1초 30틱, 위치는 대부분 1/100칸입니다.
    // 문법은 build-duel.mjs가 옮길 수 있는 것만 씁니다: const/let/while/for/중괄호 있는 if, 삼항, div(), str(), zeros().

    static let TPS: Int = 30
    static let W: Int = 320
    static let H: Int = 180
    static let GAMES: Int = 16
    /** 규칙이 바뀌면 올립니다. 규칙 버전이 다른 두 기기는 대결을 시작하지 않습니다. */
    static let RULES: Int = 2

    // ---- 종목표 ---------------------------------------------------------------------------------------------------
    static let TITLES: [String] = ["쪽지 피구", "종이공 배구", "전자석 줄다리기", "왕관 뺏기", "장애물 경주", "분필 꼬리잡기", "사라지는 책갈피", "문구 낚시", "땅따먹기", "매점 눈치싸움", "만화책 단속", "청소 당번", "기억력 대결", "종이비행기 착륙", "포스터 수선", "펫 출석 체크"]
    static let SECONDS: [Int] = [25, 25, 20, 30, 30, 25, 30, 30, 30, 18, 30, 30, 20, 24, 15, 24]
    static let GROUPS: [String] = ["맞대결", "순발력", "심리전", "집중력"]
    static let GOALS: [String] = ["먼저 3번 맞히면 승리", "먼저 3점을 내면 승리", "필통을 내 선까지 끌어오면 승리", "왕관을 더 오래 쓰면 승리", "먼저 완주하면 승리", "먼저 3점을 내면 승리", "실수가 적으면 승리", "문구 점수가 높으면 승리", "칸을 더 많이 차지하면 승리", "간식을 더 모으면 승리", "더 많이 읽으면 승리", "통로 두 곳을 먼저 치우면 승리", "제자리를 더 많이 찾으면 승리", "표적에 더 가까우면 승리", "더 꼼꼼히 고치면 승리", "센 수의 오차가 적으면 승리"]
    static let CONTROLS: [String] = ["← → 이동 · 스페이스 던지기 (닿기 직전엔 받아치기)", "← → 이동 · 스페이스 짧게 넘기기, 길게 강타 (↓와 함께 떼면 짧은 공)", "스페이스를 눌러 당기고, 뜨거워지면 떼서 식히기", "방향키 이동 · 스페이스 돌진해서 왕관 뺏기", "↑ 필통 뛰어넘기 · ↓ 자 아래로 미끄러지기", "← → 방향 전환 · 스페이스 지우개 (한 번)", "← → 이동 · ↓ 아래로 내려가기 (금 간 발판은 접혀요)", "스페이스로 자석 내리기 · 클립 1점, 금색 집게 3점", "방향키로 선을 그어 내 땅으로 돌아오기", "1 · 2 · 3 바구니 고르기 (겹치면 둘 다 빈손)", "읽을 땐 스페이스 유지 · 단속할 땐 클릭 (우클릭은 속임수)", "1 · 2 · 3 통로 고르기 · 스페이스 대걸레 (한 번)", "문구를 누르고, 원래 있던 칸을 누르기", "끌어서 방향과 힘 정하기 (바람을 보세요)", "찢어진 선을 따라 테이프 끌어 붙이기 (글자는 피하기)", "우리 반이 들어오면 ↑ · 나가면 ↓"]

    @discardableResult func seconds(_ which: Int) -> Int { return Self.SECONDS[which]; }
    @discardableResult func category(_ which: Int) -> Int { return div(which, 4); }

    // ---- 한 경기의 상태 -------------------------------------------------------------------------------------------
    // s는 두 기기가 같아야 하는 상태, u는 이 기기에서만 쓰는 조작 중 상태입니다.
    var s: [Int] = []
    var u: [Int] = []
    var game: Int = 0
    var tick: Int = 0
    var me: Int = 0
    var startSeed: Int = 0
    var duration: Int = 0

    static let OVER: Int = 2// 0 진행 중, 1 첫째 승, 2 둘째 승, 3 비김
    static let RNG: Int = 3
    static let KEY: Int = 4
    static let OLD: Int = 6
    static let LEFT: Int = 1
    static let RIGHT: Int = 2
    static let UP: Int = 4
    static let DOWN: Int = 8
    static let SPACE: Int = 16
    /** 두 사람이 마주 보는 종목은 둘째 사람 화면을 좌우로 뒤집어 누구나 왼쪽에서 겨룹니다. 피구는 위아래로 봅니다. */
    static let MIRROR: [Int] = [0, 1, 1, 1, 0, 1, 0, 1, 1, 0, 0, 1, 0, 0, 0, 0]

    @discardableResult func rnd(_ n: Int) -> Int {
      var x = s[Self.RNG]
      x = 48271 * (x % 44488) - 3399 * div(x, 44488)
      if (x <= 0) { x += 2147483647; }
      s[Self.RNG] = x
      return div(x, 16) % n
    }
    @discardableResult func on(_ yes: Bool) -> Int { return yes ? 1 : 0; }
    @discardableResult func held(_ p: Int, _ key: Int) -> Bool { return (s[Self.KEY + p] & key) != 0; }
    @discardableResult func pressed(_ p: Int, _ key: Int) -> Bool { return (s[Self.KEY + p] & key) != 0 && (s[Self.OLD + p] & key) == 0; }
    @discardableResult func released(_ p: Int, _ key: Int) -> Bool { return (s[Self.KEY + p] & key) == 0 && (s[Self.OLD + p] & key) != 0; }
    @discardableResult func clamp(_ v: Int, _ low: Int, _ high: Int) -> Int { return max(low, min(high, v)); }
    /** 점수가 높은 쪽 승리. low가 참이면 낮은 쪽(오차·실수) 승리. */
    func finish(_ a: Int, _ b: Int, _ low: Bool) {
      if (s[Self.OVER] != 0) { return; }
      s[Self.OVER] = a == b ? 3 : (a > b) != low ? 1 : 2
    }
    @discardableResult func isqrt(_ n: Int) -> Int {
      var r = 0
      var bit = 1 << 14
      while (bit > 0) {
        let next = r + bit
        if (next <= 46340 && next * next <= n) { r = next; }
        bit = bit >> 1
      }
      return r
    }

    // ---- 입력 기록 ------------------------------------------------------------------------------------------------
    // 입력은 틱 번호와 함께 남기고, 늦게 온 입력이 있으면 처음부터 다시 계산합니다(한 경기 900틱이라 충분히 빠릅니다).
    static let INPUTS: Int = 1500
    var inTick: [Int] = []
    var inValue: [Int] = []
    var inCount: [Int] = []
    var sealValue: [Int] = []
    var feedFrom: [Int] = []
    var stale: Bool = false

    func start(_ which: Int, _ seed: Int, _ side: Int) {
      game = which
      startSeed = max(1, seed % 2147483646)
      me = side
      duration = Self.SECONDS[which] * Self.TPS
      inTick = zeros(Self.INPUTS * 2)
      inValue = zeros(Self.INPUTS * 2)
      inCount = zeros(2)
      sealValue = zeros(64)
      stale = false
      reset()
      uiStart()
    }
    func reset() {
      tick = 0
      feedFrom = zeros(2)
      s = zeros(Self.STATE[game])
      s[Self.RNG] = startSeed
      for i in stride(from: 0, to: 5, by: 1) { rnd(2); }
      if (game == 0) { dodgeStart(); }
      if (game == 1) { volleyStart(); }
      if (game == 3) { crownStart(); }
      if (game == 4) { raceStart(); }
      if (game == 5) { chalkStart(); }
      if (game == 6) { pageStart(); }
      if (game == 7) { fishStart(); }
      if (game == 8) { landStart(); }
      if (game == 9) { snackStart(); }
      if (game == 11) { s[Self.MOP] = 1; s[Self.MOP + 1] = 1; }
      if (game == 12) { memoryStart(); }
      if (game == 13) { planeStart(); }
      if (game == 14) { posterStart(); }
      if (game == 15) { rollStart(); }
    }
    /** 한쪽의 입력을 더합니다. 이미 지나간 틱이면 다음 run에서 처음부터 다시 계산합니다. */
    func feed(_ side: Int, _ at: Int, _ value: Int) {
      var n = inCount[side]
      if (n >= Self.INPUTS) { return; }
      while (n > 0 && inTick[side * Self.INPUTS + n - 1] > at) {
        inTick[side * Self.INPUTS + n] = inTick[side * Self.INPUTS + n - 1]
        inValue[side * Self.INPUTS + n] = inValue[side * Self.INPUTS + n - 1]
        n -= 1
      }
      inTick[side * Self.INPUTS + n] = at
      inValue[side * Self.INPUTS + n] = value
      inCount[side] += 1
      if (at < tick) { stale = true; }
    }
    /** 받은 입력을 모두 지웁니다. 서버의 기록으로 다시 채울 때 씁니다. */
    func forget() {
      inCount = zeros(2)
      sealValue = zeros(64)
      stale = true
    }
    /** 비공개 선택 하나. 값은 0부터이고 두 사람 것이 다 모여야 그 틱을 지나갑니다. */
    func unseal(_ side: Int, _ turn: Int, _ value: Int) { sealValue[turn * 2 + side] = value + 1; }
    @discardableResult func hasSeal(_ side: Int, _ turn: Int) -> Bool { return sealValue[turn * 2 + side] != 0; }
    /** 비공개 선택을 마감하는 틱. 그런 차례가 없으면 -1입니다. */
    @discardableResult func sealTick(_ turn: Int) -> Int {
      if (game == 9 && turn < 6) { return turn * 90 + 66; }
      if (game == 11 && turn < 15) { return turn * 60 + 42; }
      if (game == 12 && turn < 1) { return 585; }
      if (game == 13 && turn < 3) { return turn * 240 + 150; }
      if (game == 15 && turn < 3) { return turn * 240 + 216; }
      return -1
    }
    @discardableResult func sealTurn() -> Int {
      if (game == 9) { return div(tick, 90); }
      if (game == 11) { return div(tick, 60); }
      if (game == 13 || game == 15) { return div(tick, 240); }
      return 0
    }
    /** 지금 틱이 공개를 기다리는 자리인지. */
    @discardableResult func waiting() -> Bool {
      let turn = sealTurn()
      return s[Self.OVER] == 0 && sealTick(turn) == tick && (!hasSeal(0, turn) || !hasSeal(1, turn))
    }
    /** 목표 틱까지 계산합니다. 상대의 비공개 선택이 아직 없으면 그 앞에서 기다립니다. */
    func run(_ target: Int) {
      var goal = target
      if (stale) {
        stale = false
        goal = max(target, tick)
        reset()
      }
      while (tick < goal && s[Self.OVER] == 0 && !waiting()) { step(); }
    }
    /** 끊긴 자리로 되돌립니다. 그 틱까지 다시 계산하고 멈춥니다. */
    func rewind(_ target: Int) {
      reset()
      stale = false
      while (tick < target && s[Self.OVER] == 0 && !waiting()) { step(); }
    }
    func step() {
      for p in stride(from: 0, to: 2, by: 1) {
        while (feedFrom[p] < inCount[p] && inTick[p * Self.INPUTS + feedFrom[p]] <= tick) {
          let value = inValue[p * Self.INPUTS + feedFrom[p]]
          feedFrom[p] += 1
          if (game == 14) { posterTape(p, value); } else if (value < 100) { s[Self.KEY + p] = value; } else if (game == 10) { comicLook(p, value - 100); }
        }
      }
      if (game == 0) { dodgeStep(); }
      if (game == 1) { volleyStep(); }
      if (game == 2) { magnetStep(); }
      if (game == 3) { crownStep(); }
      if (game == 4) { raceStep(); }
      if (game == 5) { chalkStep(); }
      if (game == 6) { pageStep(); }
      if (game == 7) { fishStep(); }
      if (game == 8) { landStep(); }
      if (game == 9) { snackStep(); }
      if (game == 10) { comicStep(); }
      if (game == 11) { cleanStep(); }
      if (game == 12) { memoryStep(); }
      if (game == 13) { planeStep(); }
      if (game == 14) { posterStep(); }
      if (game == 15) { rollStep(); }
      s[Self.OLD] = s[Self.KEY]
      s[Self.OLD + 1] = s[Self.KEY + 1]
      tick += 1
      if (tick >= duration) { timeUp(); }
    }
    func timeUp() {
      if (game == 2) { finish(-s[Self.ROPE], s[Self.ROPE], false); } else if (game == 4) { finish(s[Self.DIST], s[Self.DIST + 1], false); } else { finish(s[0], s[1], game == 6 || game == 15); }
    }
    /** 0 진행 중, 1 첫째 승, 2 둘째 승, 3 비김. */
    @discardableResult func result() -> Int { return s[Self.OVER]; }
    /** 두 기기의 상태가 같은지 견주는 값. */
    @discardableResult func digest() -> Int {
      var h = 7
      for i in stride(from: 0, to: s.count, by: 1) { h = (h * 31 + s[i] % 1000003 + 1000003) % 1000003; }
      return (h * 31 + tick) % 1000003
    }

    static let STATE: [Int] = [64, 32, 16, 32, 72, 2080, 560, 96, 1632, 32, 32, 32, 24, 48, 480, 128]

    // ---- 0 쪽지 피구 ----------------------------------------------------------------------------------------------
    static let DLANE: Int = 8
    static let DCOOL: Int = 10
    static let DSAFE: Int = 12
    static let DARM: Int = 14
    static let DHIT: Int = 16
    static let NOTE: Int = 20// 8장 × [던진 사람 1/2, 칸, 남은 틱, 전체 틱]
    static let FLIGHT: Int = 27

    func dodgeStart() { s[Self.DLANE] = 1; s[Self.DLANE + 1] = 1; }
    func dodgeStep() {
      for p in stride(from: 0, to: 2, by: 1) {
        s[Self.DCOOL + p] = max(0, s[Self.DCOOL + p] - 1)
        s[Self.DSAFE + p] = max(0, s[Self.DSAFE + p] - 1)
        s[Self.DARM + p] = max(0, s[Self.DARM + p] - 1)
        s[Self.DHIT + p] = max(0, s[Self.DHIT + p] - 1)
        s[Self.DLANE + p] = clamp(s[Self.DLANE + p] + on(pressed(p, Self.RIGHT)) - on(pressed(p, Self.LEFT)), 0, 2)
      }
      for p in stride(from: 0, to: 2, by: 1) {
        if (pressed(p, Self.SPACE)) {
          var back = -1
          var empty = -1
          for i in stride(from: 0, to: 8, by: 1) {
            let n = Self.NOTE + i * 4
            if (s[n] == 2 - p && s[n + 1] == s[Self.DLANE + p] && s[n + 2] <= 7) { back = n; }
            if (s[n] == 0) { empty = n; }
          }
          if (back >= 0) {
            // 닿기 직전에 누르면 더 빠르게 되돌아갑니다.
            s[back] = p + 1
            s[back + 2] = 17
            s[back + 3] = 17
            s[Self.DARM + p] = 8
          } else if (s[Self.DCOOL + p] == 0 && empty >= 0) {
            s[empty] = p + 1
            s[empty + 1] = s[Self.DLANE + p]
            s[empty + 2] = Self.FLIGHT
            s[empty + 3] = Self.FLIGHT
            s[Self.DCOOL + p] = 20
            s[Self.DARM + p] = 8
          }
        }
      }
      for i in stride(from: 0, to: 8, by: 1) {
        let n = Self.NOTE + i * 4
        if (s[n] != 0) {
          s[n + 2] -= 1
          if (s[n + 2] <= 0) {
            let from = s[n] - 1
            let to = 1 - from
            if (s[Self.DLANE + to] == s[n + 1] && s[Self.DSAFE + to] == 0) {
              s[from] += 1
              s[Self.DSAFE + to] = 20
              s[Self.DHIT + to] = 18
            }
            s[n] = 0
          }
        }
      }
      if (s[0] >= 3 || s[1] >= 3) { finish(s[0], s[1], false); }
    }

    // ---- 1 종이공 배구 --------------------------------------------------------------------------------------------
    static let VX: Int = 8
    static let VHOLD: Int = 10
    static let VSWING: Int = 12
    static let VHARD: Int = 14
    static let BX: Int = 16
    static let BY: Int = 17
    static let BDX: Int = 18
    static let BDY: Int = 19
    static let VWAIT: Int = 20
    static let VSIDE: Int = 21// 공이 떨어지는 쪽
    static let VRALLY: Int = 22
    static let VLAST: Int = 23// 방금 점수를 낸 사람 1/2
    static let FLOOR: Int = 15800
    static let FALL: Int = 28

    func volleyStart() {
      s[Self.VX] = 8000
      s[Self.VX + 1] = 24000
      volleyServe(rnd(2))
    }
    func volleyServe(_ side: Int) {
      s[Self.VSIDE] = side
      s[Self.VWAIT] = 26
      s[Self.BX] = side == 0 ? 8000 : 24000
      s[Self.BY] = 5000
      s[Self.BDX] = 0
      s[Self.BDY] = 0
      s[Self.VRALLY] = 0
    }
    func volleyStep() {
      for p in stride(from: 0, to: 2, by: 1) {
        let low = p == 0 ? 1700 : 18000
        s[Self.VX + p] = clamp(s[Self.VX + p] + (on(held(p, Self.RIGHT)) - on(held(p, Self.LEFT))) * 300, low, low + 12300)
        if (held(p, Self.SPACE)) { s[Self.VHOLD + p] = min(30, s[Self.VHOLD + p] + 1); }
        s[Self.VSWING + p] = max(0, s[Self.VSWING + p] - 1)
        if (released(p, Self.SPACE)) {
          s[Self.VSWING + p] = 6
          s[Self.VHARD + p] = s[Self.VHOLD + p] >= 8 && !held(p, Self.DOWN) ? 1 : 0 // ↓: 강타인 척하다 떼는 순간 짧은 공으로
          s[Self.VHOLD + p] = 0
        }
      }
      if (s[Self.VWAIT] > 0) { s[Self.VWAIT] -= 1; return; }
      // 타격을 착지보다 먼저 봅니다. 같은 틱이면 친 것으로 칩니다.
      let side = s[Self.VSIDE]
      if (s[Self.VSWING + side] > 0 && abs(s[Self.BX] - s[Self.VX + side]) <= 2600 && s[Self.BY] >= 9000) {
        let hard = s[Self.VHARD + side]
        let time = max(22, (hard == 1 ? 31 : 42) - s[Self.VRALLY])
        let reach = hard == 1 ? 13000 : 3600
        let goal = side == 0 ? 16000 + reach : 16000 - reach
        s[Self.BDX] = div(goal - s[Self.BX], time)
        s[Self.BDY] = div(Self.FLOOR - s[Self.BY] - div(Self.FALL * time * (time + 1), 2), time)
        s[Self.VSIDE] = 1 - side
        s[Self.VSWING + side] = 0
        s[Self.VRALLY] = min(12, s[Self.VRALLY] + 1)
      }
      s[Self.BDY] += Self.FALL
      s[Self.BX] += s[Self.BDX]
      s[Self.BY] += s[Self.BDY]
      if (s[Self.BY] >= Self.FLOOR) {
        let lost = s[Self.VSIDE]
        s[1 - lost] += 1
        s[Self.VLAST] = 2 - lost
        if (s[1 - lost] >= 3) { finish(s[0], s[1], false); return; }
        volleyServe(lost)
      }
    }

    // ---- 2 전자석 줄다리기 ----------------------------------------------------------------------------------------
    static let ROPE: Int = 8// 음수면 첫째 쪽으로 끌려옴
    static let PULL: Int = 9
    static let HEAT: Int = 10
    static let COLD: Int = 12
    static let LINE: Int = 7000

    func magnetStep() {
      var force = 0
      for p in stride(from: 0, to: 2, by: 1) {
        var f = 0
        if (s[Self.COLD + p] > 0) {
          s[Self.COLD + p] -= 1
          s[Self.HEAT + p] = div(s[Self.COLD + p] * 200, 60)
        } else if (held(p, Self.SPACE)) {
          // 뜨거울수록 세지만 끝까지 가면 2초 동안 꺼집니다.
          f = s[Self.HEAT + p] > 120 ? 80 : 50
          s[Self.HEAT + p] += 3
          if (s[Self.HEAT + p] >= 200) { s[Self.COLD + p] = 60; f = 0; }
        } else {
          s[Self.HEAT + p] = max(0, s[Self.HEAT + p] - 4)
        }
        force += p == 0 ? -f : f
      }
      s[Self.PULL] = div(s[Self.PULL] * 9 + force, 10)
      s[Self.ROPE] += s[Self.PULL]
      if (abs(s[Self.ROPE]) >= Self.LINE) { finish(-s[Self.ROPE], s[Self.ROPE], false); }
    }

    // ---- 3 왕관 뺏기 ----------------------------------------------------------------------------------------------
    static let CX: Int = 8
    static let CY: Int = 10
    static let FACEX: Int = 12
    static let FACEY: Int = 14
    static let DASH: Int = 16
    static let REST: Int = 18
    static let CROWNED: Int = 20// 0 바닥, 1/2 쓴 사람
    static let GUARD: Int = 21
    static let KX: Int = 22
    static let KY: Int = 23
    static let DESKS: [Int] = [88, 88, 32, 16, 200, 88, 32, 16, 144, 46, 32, 16, 144, 134, 32, 16]

    func crownStart() {
      s[Self.CX] = 4000
      s[Self.CX + 1] = 28000
      s[Self.CY] = 9800
      s[Self.CY + 1] = 9800
      s[Self.FACEX] = 1
      s[Self.FACEX + 1] = -1
      s[Self.KX] = 16000
      s[Self.KY] = 9800
    }
    @discardableResult func crownFree(_ x: Int, _ y: Int) -> Bool {
      if (x < 1700 || x > 30300 || y < 3800 || y > 16900) { return false; }
      for i in stride(from: 0, to: 4, by: 1) {
        let d = i * 4
        if (x > (Self.DESKS[d] - 7) * 100 && x < (Self.DESKS[d] + Self.DESKS[d + 2] + 7) * 100 && y > (Self.DESKS[d + 1] - 6) * 100 && y < (Self.DESKS[d + 1] + Self.DESKS[d + 3] + 6) * 100) { return false; }
      }
      return true
    }
    @discardableResult func near(_ dx: Int, _ dy: Int, _ reach: Int) -> Bool { return abs(dx) <= reach && abs(dy) <= reach && dx * dx + dy * dy <= reach * reach; }
    func crownStep() {
      s[Self.GUARD] = max(0, s[Self.GUARD] - 1)
      for p in stride(from: 0, to: 2, by: 1) {
        let wears = s[Self.CROWNED] == p + 1
        if (s[Self.REST + p] > 0) {
          s[Self.REST + p] -= 1
        } else {
          var dx = on(held(p, Self.RIGHT)) - on(held(p, Self.LEFT))
          var dy = on(held(p, Self.DOWN)) - on(held(p, Self.UP))
          var speed = wears ? 165 : 205
          if (s[Self.DASH + p] > 0) {
            dx = s[Self.FACEX + p]
            dy = s[Self.FACEY + p]
            speed = wears ? 400 : 520
            s[Self.DASH + p] -= 1
            if (s[Self.DASH + p] == 0) { s[Self.REST + p] = 11; }
          } else {
            if (dx != 0 || dy != 0) { s[Self.FACEX + p] = dx; s[Self.FACEY + p] = dy; }
            if (pressed(p, Self.SPACE)) { s[Self.DASH + p] = 8; }
          }
          if (dx != 0 && dy != 0) { speed = div(speed * 7, 10); }
          if (dx != 0 && crownFree(s[Self.CX + p] + dx * speed, s[Self.CY + p])) { s[Self.CX + p] += dx * speed; }
          if (dy != 0 && crownFree(s[Self.CX + p], s[Self.CY + p] + dy * speed)) { s[Self.CY + p] += dy * speed; }
        }
      }
      if (s[Self.CROWNED] == 0) {
        let a = near(s[Self.CX] - s[Self.KX], s[Self.CY] - s[Self.KY], 1400)
        let b = near(s[Self.CX + 1] - s[Self.KX], s[Self.CY + 1] - s[Self.KY], 1400)
        if (a && b) {
          // 둘이 동시에 집으면 왕관이 튕겨 나갑니다.
          s[Self.KX] = 16000
          s[Self.KY] = s[Self.KY] < 9800 ? 16200 : 4000
        } else if (a || b) {
          s[Self.CROWNED] = a ? 1 : 2
          s[Self.GUARD] = 30
        }
      } else if (s[Self.GUARD] == 0) {
        let thief = 2 - s[Self.CROWNED]
        if (s[Self.DASH + thief] > 0 && near(s[Self.CX] - s[Self.CX + 1], s[Self.CY] - s[Self.CY + 1], 1600)) {
          s[Self.CROWNED] = thief + 1
          s[Self.GUARD] = 30
          s[Self.DASH + thief] = 0
        }
      }
      if (s[Self.CROWNED] != 0) { s[s[Self.CROWNED] - 1] += 1; }
    }

    // ---- 4 장애물 경주 --------------------------------------------------------------------------------------------
    static let DIST: Int = 8
    static let PACE: Int = 10
    static let AIR: Int = 12
    static let SLIDE: Int = 14
    static let TRIP: Int = 16
    static let NEXT: Int = 18
    static let BLOCK: Int = 24// 위치(칸)
    static let BLOCKKIND: Int = 48// 0 필통(뛰기), 1 자(미끄러지기)
    static let COURSE: Int = 2700
    static let BLOCKS: Int = 18

    func raceStart() {
      var x = 180
      for i in stride(from: 0, to: Self.BLOCKS, by: 1) {
        s[Self.BLOCK + i] = x
        s[Self.BLOCKKIND + i] = rnd(2)
        x += 108 + rnd(64)
      }
      s[Self.PACE] = 330
      s[Self.PACE + 1] = 330
    }
    func raceStep() {
      for p in stride(from: 0, to: 2, by: 1) {
        s[Self.AIR + p] = max(0, s[Self.AIR + p] - 1)
        s[Self.SLIDE + p] = max(0, s[Self.SLIDE + p] - 1)
        if (s[Self.TRIP + p] > 0) {
          s[Self.TRIP + p] -= 1
        } else {
          if (pressed(p, Self.UP) && s[Self.AIR + p] == 0) { s[Self.AIR + p] = 20; s[Self.SLIDE + p] = 0; }
          if (pressed(p, Self.DOWN)) { s[Self.SLIDE + p] = 18; s[Self.AIR + p] = 0; }
          s[Self.DIST + p] += s[Self.PACE + p]
          let n = s[Self.NEXT + p]
          if (n < Self.BLOCKS && s[Self.DIST + p] >= s[Self.BLOCK + n] * 100) {
            s[Self.NEXT + p] += 1
            let clear = s[Self.BLOCKKIND + n] == 0 ? s[Self.AIR + p] >= 3 && s[Self.AIR + p] <= 18 : s[Self.SLIDE + p] > 0
            if (clear) {
              // 바로 앞에서 아슬아슬하게 피하면 더 빨라집니다.
              let close = s[Self.BLOCKKIND + n] == 0 ? s[Self.AIR + p] >= 14 : s[Self.SLIDE + p] >= 13
              s[Self.PACE + p] = min(450, s[Self.PACE + p] + (close ? 14 : 6))
            } else {
              s[Self.PACE + p] = 330
              s[Self.TRIP + p] = 22
              s[Self.AIR + p] = 0
              s[Self.SLIDE + p] = 0
            }
          }
        }
        s[p] = min(100, div(s[Self.DIST + p], Self.COURSE))
      }
      let a = s[Self.DIST] >= Self.COURSE * 100
      let b = s[Self.DIST + 1] >= Self.COURSE * 100
      if (a || b) { finish(on(a), on(b), false); }
    }

    // ---- 5 분필 꼬리잡기 ------------------------------------------------------------------------------------------
    static let HX: Int = 8
    static let HY: Int = 10
    static let DIR: Int = 12// 0 위, 1 오른쪽, 2 아래, 3 왼쪽
    static let RUB: Int = 14
    static let TURNS: Int = 16
    static let PAUSE: Int = 18
    static let BEAT: Int = 19
    static let CRASH: Int = 20// 부딪힌 사람 비트
    static let AGE: Int = 21// 이번 차례가 시작하고 지난 틱
    static let BOARD: Int = 24
    static let CW: Int = 64
    static let CH: Int = 32
    static let DX4: [Int] = [0, 1, 0, -1]
    static let DY4: [Int] = [-1, 0, 1, 0]

    func chalkStart() {
      s[Self.RUB] = 1
      s[Self.RUB + 1] = 1
      chalkRound()
    }
    func chalkRound() {
      for i in stride(from: 0, to: Self.CW * Self.CH, by: 1) { s[Self.BOARD + i] = 0; }
      let y = 10 + rnd(12)
      s[Self.HX] = 8
      s[Self.HX + 1] = Self.CW - 9
      s[Self.HY] = y
      s[Self.HY + 1] = y
      s[Self.DIR] = 1
      s[Self.DIR + 1] = 3
      s[Self.TURNS] = 0
      s[Self.TURNS + 1] = 0
      s[Self.BOARD + y * Self.CW + s[Self.HX]] = 1
      s[Self.BOARD + y * Self.CW + s[Self.HX + 1]] = 2
      s[Self.PAUSE] = 24
      s[Self.BEAT] = 0
      s[Self.AGE] = 0
    }
    func chalkStep() {
      for p in stride(from: 0, to: 2, by: 1) {
        for k in stride(from: 0, to: 2, by: 1) {
          if (pressed(p, k == 0 ? Self.LEFT : Self.RIGHT) && !pressed(p, k == 0 ? Self.RIGHT : Self.LEFT)) {
            if (s[Self.TURNS + p] == 0) { s[Self.TURNS + p] = k + 1; } else if (s[Self.TURNS + p] < 3) { s[Self.TURNS + p] += (k + 1) * 3; }
          }
        }
      }
      if (s[Self.PAUSE] > 0) {
        s[Self.PAUSE] -= 1
        if (s[Self.PAUSE] == 0 && s[Self.CRASH] != 0) { s[Self.CRASH] = 0; chalkRound(); }
        return
      }
      for p in stride(from: 0, to: 2, by: 1) {
        if (pressed(p, Self.SPACE) && s[Self.RUB + p] > 0) {
          s[Self.RUB + p] = 0
          let d = s[Self.DIR + p]
          for i in stride(from: 1, to: 6, by: 1) {
            for k in stride(from: -1, to: 2, by: 1) {
              let x = s[Self.HX + p] + Self.DX4[d] * i + Self.DY4[d] * k
              let y = s[Self.HY + p] + Self.DY4[d] * i + Self.DX4[d] * k
              if (x >= 0 && x < Self.CW && y >= 0 && y < Self.CH) { s[Self.BOARD + y * Self.CW + x] = 0; }
            }
          }
        }
      }
      s[Self.BEAT] += 1
      s[Self.AGE] += 1
      // 4초마다 빨라집니다. 피하기만 하면 25초 안에 승부가 나지 않습니다.
      if (s[Self.BEAT] < max(1, 3 - div(s[Self.AGE], 120))) { return; }
      s[Self.BEAT] = 0
      for p in stride(from: 0, to: 2, by: 1) {
        let turn = s[Self.TURNS + p] % 3
        s[Self.TURNS + p] = div(s[Self.TURNS + p], 3)
        if (turn == 1) { s[Self.DIR + p] = (s[Self.DIR + p] + 3) % 4; }
        if (turn == 2) { s[Self.DIR + p] = (s[Self.DIR + p] + 1) % 4; }
        s[Self.HX + p] += Self.DX4[s[Self.DIR + p]]
        s[Self.HY + p] += Self.DY4[s[Self.DIR + p]]
      }
      var crash = s[Self.HX] == s[Self.HX + 1] && s[Self.HY] == s[Self.HY + 1] ? 3 : 0
      for p in stride(from: 0, to: 2, by: 1) {
        if (s[Self.HX + p] < 0 || s[Self.HX + p] >= Self.CW || s[Self.HY + p] < 0 || s[Self.HY + p] >= Self.CH) { crash = crash | (p + 1); } else if (s[Self.BOARD + s[Self.HY + p] * Self.CW + s[Self.HX + p]] != 0) { crash = crash | (p + 1); }
      }
      for p in stride(from: 0, to: 2, by: 1) {
        s[Self.HX + p] = clamp(s[Self.HX + p], 0, Self.CW - 1)
        s[Self.HY + p] = clamp(s[Self.HY + p], 0, Self.CH - 1)
        if ((crash & (p + 1)) == 0) { s[Self.BOARD + s[Self.HY + p] * Self.CW + s[Self.HX + p]] = p + 1; }
      }
      if (crash != 0) {
        // 동시에 부딪히면 그 차례는 무득점입니다.
        if (crash == 1) { s[1] += 1; }
        if (crash == 2) { s[0] += 1; }
        s[Self.CRASH] = crash
        s[Self.PAUSE] = 26
        if (s[0] >= 3 || s[1] >= 3) { finish(s[0], s[1], false); }
      }
    }

    // ---- 6 사라지는 책갈피 ----------------------------------------------------------------------------------------
    static let PX: Int = 8
    static let PY: Int = 10
    static let PDY: Int = 12
    static let PROW: Int = 14// 서 있는 줄 + 1, 떨어지는 중이면 0
    static let PSAFE: Int = 16
    static let SCROLL: Int = 18
    static let PAGE: Int = 24// 48줄 × 5칸: 0 없음, 1 단단함, 2 금 감
    static let CREAK: Int = 264// 밟고 선 틱
    static let SOLID: Int = 504// 줄마다 남겨 둔 단단한 칸
    static let ROWS: Int = 48

    func pageStart() {
      var path = 2
      for r in stride(from: 0, to: Self.ROWS, by: 1) {
        path = r == 2 ? 2 : clamp(path + rnd(3) - 1, 0, 4)
        s[Self.SOLID + r] = path
        for k in stride(from: 0, to: 5, by: 1) {
          let roll = rnd(100)
          s[Self.PAGE + r * 5 + k] = k == path ? 1 : roll < 38 ? 0 : 2
        }
      }
      s[Self.PAGE + 11] = 1
      s[Self.PAGE + 13] = 1
      s[Self.PX] = 9600
      s[Self.PX + 1] = 22400
      s[Self.PY] = 6000
      s[Self.PY + 1] = 6000
      s[Self.PROW] = 3
      s[Self.PROW + 1] = 3
    }
    /** 그 줄에서 발밑의 칸. 발판 사이 틈이면 -1입니다. */
    @discardableResult func pageUnder(_ row: Int, _ x: Int) -> Int {
      let k = div(x, 6400)
      let inside = x - k * 6400
      return x >= 0 && k < 5 && row >= 0 && row < Self.ROWS && inside >= 300 && inside <= 6100 && s[Self.PAGE + row * 5 + k] != 0 ? k : -1
    }
    func pageStep() {
      s[Self.SCROLL] += 60 + div(tick, 6)
      var fold = zeros(2)
      for p in stride(from: 0, to: 2, by: 1) {
        s[Self.PSAFE + p] = max(0, s[Self.PSAFE + p] - 1)
        let was = s[Self.PROW + p] - 1
        let slot = was >= 0 ? div(s[Self.PX + p], 6400) : 0
        let dx = on(held(p, Self.RIGHT)) - on(held(p, Self.LEFT))
        s[Self.PX + p] = clamp(s[Self.PX + p] + dx * 280, 1200, 30800)
        if (was >= 0) {
          if (pressed(p, Self.DOWN)) { s[Self.PROW + p] = 0; s[Self.PDY + p] = 200; s[Self.PY + p] += 100; } else if (pageUnder(was, s[Self.PX + p]) < 0) { s[Self.PROW + p] = 0; s[Self.PDY + p] = 0; s[Self.PY + p] += 1; }
          let now = s[Self.PROW + p] == 0 ? -1 : div(s[Self.PX + p], 6400)
          if (now != slot && s[Self.PAGE + was * 5 + slot] == 2) { fold[p] = was * 5 + slot + 1; }
        } else {
          s[Self.PDY + p] = min(620, s[Self.PDY + p] + 45)
          let row = div(s[Self.PY + p] + 2999, 3000)
          s[Self.PY + p] += s[Self.PDY + p]
          if (s[Self.PY + p] >= row * 3000 && pageUnder(row, s[Self.PX + p]) >= 0) {
            s[Self.PY + p] = row * 3000
            s[Self.PDY + p] = 0
            s[Self.PROW + p] = row + 1
          }
        }
      }
      // 접히는 일은 두 사람이 다 움직인 뒤에 한꺼번에 합니다. 같은 틱의 착지와 접힘이 순서를 타지 않습니다.
      for p in stride(from: 0, to: 2, by: 1) {
        if (fold[p] > 0) { s[Self.PAGE + fold[p] - 1] = 0; }
      }
      for p in stride(from: 0, to: 2, by: 1) {
        let row = s[Self.PROW + p] - 1
        if (row >= 0) {
          let at = row * 5 + div(s[Self.PX + p], 6400)
          if (s[Self.PAGE + at] == 2) {
            s[Self.CREAK + at] += 1
            if (s[Self.CREAK + at] >= 40) { s[Self.PAGE + at] = 0; }
          }
        }
      }
      for p in stride(from: 0, to: 2, by: 1) {
        let row = s[Self.PROW + p] - 1
        if (row >= 0 && pageUnder(row, s[Self.PX + p]) < 0) { s[Self.PROW + p] = 0; s[Self.PDY + p] = 0; s[Self.PY + p] += 1; }
        let y = s[Self.PY + p] - s[Self.SCROLL]
        if (y < 600 || y > 16000) {
          s[p] += 1
          var back = 0
          while (back < Self.ROWS - 1 && back * 3000 - s[Self.SCROLL] < 6500) { back += 1; }
          s[Self.PROW + p] = back + 1
          s[Self.PY + p] = back * 3000
          s[Self.PX + p] = s[Self.SOLID + back] * 6400 + 3200
          s[Self.PDY + p] = 0
          s[Self.PSAFE + p] = 30
        }
      }
    }

    // ---- 7 문구 낚시 ----------------------------------------------------------------------------------------------
    static let SWING: Int = 8
    static let SDIR: Int = 10
    static let ROD: Int = 12
    static let FMODE: Int = 14// 0 흔들림, 1 내려감, 2 올라옴
    static let LOAD: Int = 16// 물건 번호 + 1
    static let MISS: Int = 18// 겹쳐서 놓친 표시
    static let ITEM: Int = 20// 14개 × [x, y, 종류 1/2, 다시 나올 틱(-1 끌려가는 중)]
    static let ITEMS: Int = 14
    static let SIN: [Int] = [-914, -891, -866, -839, -809, -777, -743, -707, -669, -629, -588, -545, -500, -454, -407, -358, -309, -259, -208, -156, -105, -52, 0, 52, 105, 156, 208, 259, 309, 358, 407, 454, 500, 545, 588, 629, 669, 707, 743, 777, 809, 839, 866, 891, 914]
    static let COS: [Int] = [407, 454, 500, 545, 588, 629, 669, 707, 743, 777, 809, 839, 866, 891, 914, 934, 951, 966, 978, 988, 995, 999, 1000, 999, 995, 988, 978, 966, 951, 934, 914, 891, 866, 839, 809, 777, 743, 707, 669, 629, 588, 545, 500, 454, 407]

    func fishStart() {
      for i in stride(from: 0, to: 7, by: 1) {
        let x = 18 + i * 20 + rnd(10)
        let y = 84 + rnd(4) * 22 + rnd(8)
        let kind = i == 2 || i == 5 ? 2 : 1
        fishPut(i * 2, x, y, kind)
        fishPut(i * 2 + 1, Self.W - x, y, kind)
      }
      s[Self.SWING + 1] = 44
      s[Self.SDIR] = 1
      s[Self.SDIR + 1] = -1
    }
    func fishPut(_ i: Int, _ x: Int, _ y: Int, _ kind: Int) {
      s[Self.ITEM + i * 4] = x
      s[Self.ITEM + i * 4 + 1] = y
      s[Self.ITEM + i * 4 + 2] = kind
      s[Self.ITEM + i * 4 + 3] = 0
    }
    @discardableResult func hookX(_ p: Int) -> Int { return (p == 0 ? 10500 : 21500) + div(Self.SIN[s[Self.SWING + p]] * s[Self.ROD + p], 1000); }
    @discardableResult func hookY(_ p: Int) -> Int { return 4000 + div(Self.COS[s[Self.SWING + p]] * s[Self.ROD + p], 1000); }
    func fishStep() {
      var grab = zeros(2)
      for p in stride(from: 0, to: 2, by: 1) {
        s[Self.MISS + p] = max(0, s[Self.MISS + p] - 1)
        if (s[Self.FMODE + p] == 0) {
          s[Self.ROD + p] = 1200
          s[Self.SWING + p] += s[Self.SDIR + p]
          if (s[Self.SWING + p] <= 0) { s[Self.SDIR + p] = 1; }
          if (s[Self.SWING + p] >= 44) { s[Self.SDIR + p] = -1; }
          if (pressed(p, Self.SPACE)) { s[Self.FMODE + p] = 1; }
        } else if (s[Self.FMODE + p] == 1) {
          s[Self.ROD + p] += 520
          let x = hookX(p)
          let y = hookY(p)
          for i in stride(from: 0, to: Self.ITEMS, by: 1) {
            let o = Self.ITEM + i * 4
            if (s[o + 3] == 0 && grab[p] == 0 && near(x - s[o] * 100, y - s[o + 1] * 100, s[o + 2] == 2 ? 1100 : 900)) { grab[p] = i + 1; }
          }
          if (x < 600 || x > 31400 || y > 17600) { s[Self.FMODE + p] = 2; }
        } else {
          let load = s[Self.LOAD + p]
          let kind = load > 0 ? s[Self.ITEM + load * 4 - 2] : 0
          s[Self.ROD + p] -= kind == 2 ? 170 : kind == 1 ? 420 : 760
          if (s[Self.ROD + p] <= 1200) {
            s[Self.ROD + p] = 1200
            s[Self.FMODE + p] = 0
            if (load > 0) {
              s[p] += kind == 2 ? 3 : 1
              fishPut(load - 1, 16 + rnd(288), 84 + rnd(86), kind)
              s[Self.ITEM + load * 4 - 1] = 45
              s[Self.LOAD + p] = 0
            }
          }
        }
      }
      if (grab[0] != 0 && grab[0] == grab[1]) {
        // 같은 물건을 동시에 잡으면 둘 다 놓치고 물건은 제자리에 남습니다.
        for p in stride(from: 0, to: 2, by: 1) { s[Self.FMODE + p] = 2; s[Self.MISS + p] = 20; }
      } else {
        for p in stride(from: 0, to: 2, by: 1) {
          if (grab[p] != 0) { s[Self.FMODE + p] = 2; s[Self.LOAD + p] = grab[p]; s[Self.ITEM + grab[p] * 4 - 1] = -1; }
        }
      }
      for i in stride(from: 0, to: Self.ITEMS, by: 1) {
        if (s[Self.ITEM + i * 4 + 3] > 0) { s[Self.ITEM + i * 4 + 3] -= 1; }
      }
    }

    // ---- 8 땅따먹기 -----------------------------------------------------------------------------------------------
    static let TRAIL: Int = 14// 그리는 중인 선의 길이
    static let LBEAT: Int = 16
    static let LCUT: Int = 18// 방금 선이 끊긴 표시
    static let LAND: Int = 24
    static let PATH: Int = 824
    static let LW: Int = 40
    static let LH: Int = 20

    func landStart() {
      s[Self.HX] = 3
      s[Self.HX + 1] = Self.LW - 4
      s[Self.HY] = 10
      s[Self.HY + 1] = 10
      s[Self.DIR] = 4
      s[Self.DIR + 1] = 4
      landPatch(0)
      landPatch(1)
      landCount()
    }
    func landPatch(_ p: Int) {
      for j in stride(from: -1, to: 2, by: 1) {
        for i in stride(from: -1, to: 2, by: 1) {
          let x = s[Self.HX + p] + i
          let y = s[Self.HY + p] + j
          if (x >= 0 && x < Self.LW && y >= 0 && y < Self.LH) { s[Self.LAND + y * Self.LW + x] = p + 1; }
        }
      }
    }
    func landCount() {
      s[0] = 0
      s[1] = 0
      for i in stride(from: 0, to: Self.LW * Self.LH, by: 1) {
        if (s[Self.LAND + i] > 0) { s[s[Self.LAND + i] - 1] += 1; }
      }
    }
    func landErase(_ p: Int) {
      for i in stride(from: 0, to: Self.LW * Self.LH, by: 1) {
        if (s[Self.PATH + i] == p + 1) { s[Self.PATH + i] = 0; }
      }
      s[Self.TRAIL + p] = 0
    }
    /** 바깥에서 닿는 칸에 1을 표시합니다. 0으로 남는 칸이 내 땅과 선으로 둘러싸인 곳입니다. */
    @discardableResult func landOutside(_ p: Int) -> [Int] {
      var seen = zeros(Self.LW * Self.LH)
      var queue = zeros(Self.LW * Self.LH)
      var n = 0
      for i in stride(from: 0, to: Self.LW * Self.LH, by: 1) {
        let x = i % Self.LW
        let y = div(i, Self.LW)
        if ((x == 0 || y == 0 || x == Self.LW - 1 || y == Self.LH - 1) && s[Self.LAND + i] != p + 1 && s[Self.PATH + i] != p + 1) { seen[i] = 1; queue[n] = i; n += 1; }
      }
      var from = 0
      while (from < n) {
        let c = queue[from]
        from += 1
        for d in stride(from: 0, to: 4, by: 1) {
          let x = c % Self.LW + Self.DX4[d]
          let y = div(c, Self.LW) + Self.DY4[d]
          let k = y * Self.LW + x
          if (x >= 0 && x < Self.LW && y >= 0 && y < Self.LH) {
            if (seen[k] == 0 && s[Self.LAND + k] != p + 1 && s[Self.PATH + k] != p + 1) { seen[k] = 1; queue[n] = k; n += 1; }
          }
        }
      }
      return seen
    }
    func landStep() {
      for p in stride(from: 0, to: 2, by: 1) {
        s[Self.LCUT + p] = max(0, s[Self.LCUT + p] - 1)
        var want = s[Self.DIR + p]
        // 마주 보는 두 키를 함께 누르면 어느 쪽도 고르지 않습니다. 그래야 두 자리가 똑같이 유리합니다.
        let dx = on(pressed(p, Self.RIGHT)) - on(pressed(p, Self.LEFT))
        let dy = on(pressed(p, Self.DOWN)) - on(pressed(p, Self.UP))
        if (dy != 0) { want = 1 + dy; }
        if (dx != 0) { want = 2 - dx; }
        // 선을 그리는 중에 바로 뒤로 돌면 내 선을 밟으므로 받지 않습니다.
        if (s[Self.TRAIL + p] == 0 || s[Self.DIR + p] == 4 || (want + 2) % 4 != s[Self.DIR + p]) { s[Self.DIR + p] = want; }
      }
      s[Self.LBEAT] += 1
      if (s[Self.LBEAT] < 4) { return; }
      s[Self.LBEAT] = 0
      var cell = zeros(2)
      var moved = zeros(2)
      var closing = zeros(2)
      for p in stride(from: 0, to: 2, by: 1) {
        let d = s[Self.DIR + p]
        if (d < 4) {
          let x = clamp(s[Self.HX + p] + Self.DX4[d], 0, Self.LW - 1)
          let y = clamp(s[Self.HY + p] + Self.DY4[d], 0, Self.LH - 1)
          moved[p] = x != s[Self.HX + p] || y != s[Self.HY + p] ? 1 : 0
          s[Self.HX + p] = x
          s[Self.HY + p] = y
        }
        cell[p] = s[Self.HY + p] * Self.LW + s[Self.HX + p]
        if (moved[p] == 1 && s[Self.TRAIL + p] > 0 && s[Self.LAND + cell[p]] == p + 1) { closing[p] = 1; }
      }
      // 닫기가 끊기보다 먼저입니다. 두 사람이 동시에 닫으면 겹치는 칸은 원래 주인에게 둡니다.
      let outA = closing[0] == 1 ? landOutside(0) : zeros(1)
      let outB = closing[1] == 1 ? landOutside(1) : zeros(1)
      var cut = 0
      for p in stride(from: 0, to: 2, by: 1) {
        if (moved[p] == 1 && s[Self.PATH + cell[p]] != 0) {
          let owner = s[Self.PATH + cell[p]] - 1
          if (closing[owner] == 0) { cut = cut | (owner + 1); }
        }
      }
      let closed = closing[0] == 1 || closing[1] == 1
      if (closed) {
        for i in stride(from: 0, to: Self.LW * Self.LH, by: 1) {
          let a = closing[0] == 1 ? outA[i] == 0 : false
          let b = closing[1] == 1 ? outB[i] == 0 : false
          if (a != b) { s[Self.LAND + i] = a ? 1 : 2; }
        }
      }
      for p in stride(from: 0, to: 2, by: 1) {
        if (closing[p] == 1) { landErase(p); }
        if ((cut & (p + 1)) != 0) { landErase(p); s[Self.LCUT + p] = 15; }
      }
      for p in stride(from: 0, to: 2, by: 1) {
        if (moved[p] == 1 && closing[p] == 0 && s[Self.LAND + cell[p]] != p + 1 && cell[0] != cell[1]) { s[Self.PATH + cell[p]] = p + 1; s[Self.TRAIL + p] += 1; }
      }
      if (closed) {
        landCount()
        for p in stride(from: 0, to: 2, by: 1) {
          if (s[p] == 0) { landPatch(p); }
        }
        landCount()
      }
    }

    // ---- 9 매점 눈치싸움 ------------------------------------------------------------------------------------------
    static let BASKET: Int = 8
    static let PICK: Int = 12
    static let GAIN: Int = 14

    func snackStart() {
      let first = rnd(3)
      let way = rnd(2) + 1
      for i in stride(from: 0, to: 3, by: 1) { s[Self.BASKET + (first + i * way) % 3] = i + 1; }
    }
    func snackStep() {
      let turn = div(tick, 90)
      if (tick == turn * 90) { s[Self.PICK] = 0; s[Self.PICK + 1] = 0; s[Self.GAIN] = 0; s[Self.GAIN + 1] = 0; }
      if (tick != sealTick(turn)) { return; }
      let a = sealValue[turn * 2] - 1
      let b = sealValue[turn * 2 + 1] - 1
      s[Self.PICK] = a
      s[Self.PICK + 1] = b
      for i in stride(from: 1, to: 4, by: 1) {
        let o = Self.BASKET + i - 1
        if (a == i && b == i) {
          // 겹치면 둘 다 빈손이고 바구니는 그대로입니다.
          s[Self.GAIN] = 0
        } else if (a == i) {
          s[Self.GAIN] = s[o]
          s[0] += s[o]
          s[o] = 1
        } else if (b == i) {
          s[Self.GAIN + 1] = s[o]
          s[1] += s[o]
          s[o] = 1
        } else {
          s[o] += 1
        }
      }
    }

    // ---- 10 만화책 단속 -------------------------------------------------------------------------------------------
    static let LOOKS: Int = 8// 남은 진짜
    static let FAKES: Int = 9
    static let LOOK: Int = 10// 돌아보기 진행: 0 없음, 양수면 남은 틱
    static let REAL: Int = 11
    static let LEAD: Int = 12// 어깨가 움직이는 틱
    static let CAUGHT: Int = 13
    static let STARE: Int = 16

    @discardableResult func comicReader() -> Int { return tick < 450 ? 0 : 1; }
    func comicTurn() {
      s[Self.LOOKS] = 3
      s[Self.FAKES] = 1
      s[Self.LOOK] = 0
      s[Self.CAUGHT] = 0
    }
    func comicLook(_ p: Int, _ fake: Int) {
      if (tick % 450 == 0) { comicTurn(); }
      if (p == comicReader() || s[Self.LOOK] > 0 || tick % 450 > 416) { return; }
      if (fake == 0 && s[Self.LOOKS] > 0) { s[Self.LOOKS] -= 1; s[Self.REAL] = 1; } else if (fake == 1 && s[Self.FAKES] > 0) { s[Self.FAKES] -= 1; s[Self.REAL] = 0; } else { return; }
      // 어깨짓의 길이는 매번 달라 박자를 외울 수 없습니다. 진짜와 속임수의 시작은 똑같습니다.
      s[Self.LEAD] = 10 + rnd(8)
      s[Self.LOOK] = s[Self.LEAD] + Self.STARE
      s[Self.CAUGHT] = 0
    }
    func comicStep() {
      if (tick % 450 == 0 && s[Self.LOOK] == 0) { comicTurn(); }
      let p = comicReader()
      let staring = s[Self.LOOK] > 0 && s[Self.REAL] == 1 && s[Self.LOOK] <= Self.STARE
      if (held(p, Self.SPACE) && s[Self.CAUGHT] == 0) {
        if (staring) { s[p] = max(0, s[p] - 60); s[Self.CAUGHT] = 1; } else { s[p] += 1; }
      }
      if (s[Self.LOOK] > 0) {
        s[Self.LOOK] -= 1
        if (s[Self.LOOK] == 0) { s[Self.CAUGHT] = 0; }
      }
    }

    // ---- 11 청소 당번 ---------------------------------------------------------------------------------------------
    static let DUST: Int = 8// 통로 셋: 첫째가 밀면 +, 둘째가 밀면 -
    static let MOP: Int = 11
    static let CPICK: Int = 13

    func cleanStep() {
      let turn = div(tick, 60)
      if (tick == turn * 60) { s[Self.CPICK] = 0; s[Self.CPICK + 1] = 0; }
      if (tick != sealTick(turn)) { return; }
      var push = zeros(3)
      for p in stride(from: 0, to: 2, by: 1) {
        let v = sealValue[turn * 2 + p] - 1
        let lane = v % 4
        let mop = v >= 4 && s[Self.MOP + p] > 0
        s[Self.CPICK + p] = lane + (mop ? 4 : 0)
        if (lane > 0) {
          if (abs(s[Self.DUST + lane - 1]) < 2) {
            if (mop) { s[Self.MOP + p] = 0; }
            push[lane - 1] += (p == 0 ? 1 : -1) * (mop ? 2 : 1)
          }
        }
      }
      s[0] = 0
      s[1] = 0
      for i in stride(from: 0, to: 3, by: 1) {
        s[Self.DUST + i] = clamp(s[Self.DUST + i] + push[i], -2, 2)
        if (s[Self.DUST + i] == 2) { s[0] += 1; }
        if (s[Self.DUST + i] == -2) { s[1] += 1; }
      }
      if (s[0] >= 2 || s[1] >= 2) { finish(s[0], s[1], false); }
    }

    // ---- 12 기억력 대결 -------------------------------------------------------------------------------------------
    static let SPOT: Int = 8// 문구 8개가 놓인 칸 (0~9)
    static let ANSWER: Int = 16
    static let THINGS: Int = 8
    static let VIEW: Int = 150

    func memoryStart() {
      var used = zeros(10)
      for i in stride(from: 0, to: Self.THINGS, by: 1) {
        var k = rnd(10)
        while (used[k] != 0) { k = (k + 1) % 10; }
        used[k] = 1
        s[Self.SPOT + i] = k
      }
    }
    /** 답은 문구마다 칸 + 1(안 놓았으면 0)을 11진수로 묶은 수입니다. */
    @discardableResult func memoryRight(_ answer: Int) -> Int {
      var right = 0
      var rest = answer
      for i in stride(from: 0, to: Self.THINGS, by: 1) {
        if (rest % 11 == s[Self.SPOT + i] + 1) { right += 1; }
        rest = div(rest, 11)
      }
      return right
    }
    func memoryStep() {
      if (tick != sealTick(0)) { return; }
      for p in stride(from: 0, to: 2, by: 1) {
        s[Self.ANSWER + p] = sealValue[p] - 1
        s[p] = memoryRight(s[Self.ANSWER + p])
      }
    }

    // ---- 13 종이비행기 착륙 ---------------------------------------------------------------------------------------
    static let WIND: Int = 8
    static let AIM: Int = 11// 차례마다 표적의 기준 위치
    static let AX: Int = 14
    static let AY: Int = 16
    static let ADX: Int = 18
    static let ADY: Int = 20
    static let FLY: Int = 22// 0 대기, 1 나는 중, 2 내림, 3 던지지 않음
    static let OFF: Int = 24
    static let SENT: Int = 26// 이번 차례의 방향과 힘 (공개 뒤)
    static let SILL: Int = 15600
    static let TOSS: Int = 11700// 던지는 높이

    func planeStart() {
      for i in stride(from: 0, to: 3, by: 1) {
        let w = rnd(9) - 4
        s[Self.WIND + i] = w == 0 ? 2 : w
        s[Self.AIM + i] = 190 + rnd(60)
      }
    }
    @discardableResult func planeTarget(_ at: Int) -> Int {
      let turn = min(2, div(at, 240))
      let phase = at % 240 % 120
      let swing = phase < 60 ? phase - 30 : 90 - phase
      return s[Self.AIM + turn] * 100 + swing * 130
    }
    func planeStep() {
      let turn = div(tick, 240)
      if (tick == turn * 240) {
        for p in stride(from: 0, to: 2, by: 1) { s[Self.FLY + p] = 0; s[Self.OFF + p] = 0; s[Self.AX + p] = 2600; s[Self.AY + p] = Self.TOSS; s[Self.SENT + p] = 0; }
      }
      if (tick == sealTick(turn)) {
        for p in stride(from: 0, to: 2, by: 1) {
          let v = sealValue[turn * 2 + p] - 1
          s[Self.FLY + p] = v == 0 ? 3 : 1
          s[Self.SENT + p] = v
          s[Self.ADX + p] = v % 128 * 5
          s[Self.ADY + p] = div(v, 128) * -4
        }
      }
      for p in stride(from: 0, to: 2, by: 1) {
        if (s[Self.FLY + p] == 1) {
          s[Self.ADX + p] += s[Self.WIND + turn]
          s[Self.ADY + p] += 14
          s[Self.AX + p] += s[Self.ADX + p]
          s[Self.AY + p] += s[Self.ADY + p]
          if (s[Self.AY + p] >= Self.SILL) {
            s[Self.AY + p] = Self.SILL
            s[Self.FLY + p] = 2
            s[Self.OFF + p] = abs(s[Self.AX + p] - planeTarget(tick))
          }
        }
      }
      if (tick == turn * 240 + 228) {
        let a = s[Self.FLY] == 2 ? s[Self.OFF] : 99999
        let b = s[Self.FLY + 1] == 2 ? s[Self.OFF + 1] : 99999
        if (a < b) { s[0] += 1; }
        if (b < a) { s[1] += 1; }
      }
    }

    // ---- 14 포스터 수선 -------------------------------------------------------------------------------------------
    static let TAPE: Int = 8
    static let STRIPS: Int = 10
    static let TEAR: Int = 16// 101점의 x, y
    static let WORD: Int = 220// 글자 7개의 x, y
    static let STRIP: Int = 236// 사람마다 12장 × 4
    static let COVER: Int = 332// 100구간의 덮임 비트
    static let WORDS: Int = 7
    static let TAPES: Int = 230

    func posterStart() {
      var x = 30 + rnd(20)
      var y = 12
      var lean = 0
      for i in stride(from: 0, to: 101, by: 1) {
        s[Self.TEAR + i * 2] = x
        s[Self.TEAR + i * 2 + 1] = y
        if (i % 12 == 0) { lean = rnd(5) - 1; }
        x = clamp(x + on(lean > 0 && i % 2 == 0) + on(lean > 1 && i % 3 == 0) - on(lean < 0), 8, 118)
        y = min(116, y + 1 + on(i % 25 == 7))
      }
      for i in stride(from: 0, to: Self.WORDS, by: 1) {
        let at = Self.TEAR + (8 + i * 13) * 2
        s[Self.WORD + i * 2] = clamp(s[at] + (rnd(2) == 0 ? -1 : 1) * (10 + rnd(5)), 8, 118)
        s[Self.WORD + i * 2 + 1] = s[at + 1]
      }
      s[Self.TAPE] = Self.TAPES
      s[Self.TAPE + 1] = Self.TAPES
    }
    /** 점이 테이프(선분)에서 reach 안에 있는지. */
    @discardableResult func posterOn(_ strip: Int, _ x: Int, _ y: Int, _ reach: Int) -> Bool {
      let ax = s[strip]
      let ay = s[strip + 1]
      let dx = s[strip + 2] - ax
      let dy = s[strip + 3] - ay
      let len = dx * dx + dy * dy
      let dot = (x - ax) * dx + (y - ay) * dy
      if (dot < 0 || dot > len || len == 0) { return false; }
      let cross = (x - ax) * dy - (y - ay) * dx
      return cross * cross <= reach * reach * len
    }
    /** 양 끝의 좌표 넷(각 0~127)을 한 수로 묶은 테이프 한 장. */
    func posterTape(_ p: Int, _ value: Int) {
      let n = s[Self.STRIPS + p]
      if (n >= 12) { return; }
      let o = Self.STRIP + p * 48 + n * 4
      s[o] = value % 128
      s[o + 1] = div(value, 128) % 128
      s[o + 2] = div(value, 16384) % 128
      s[o + 3] = div(value, 2097152) % 128
      let dx = s[o + 2] - s[o]
      let dy = s[o + 3] - s[o + 1]
      let length = isqrt(dx * dx + dy * dy)
      if (length < 5 || length > s[Self.TAPE + p]) { return; }
      s[Self.TAPE + p] -= length
      s[Self.STRIPS + p] = n + 1
      var score = 0
      for i in stride(from: 0, to: 100, by: 1) {
        let x = div(s[Self.TEAR + i * 2] + s[Self.TEAR + i * 2 + 2], 2)
        let y = div(s[Self.TEAR + i * 2 + 1] + s[Self.TEAR + i * 2 + 3], 2)
        if (posterOn(o, x, y, 5)) { s[Self.COVER + i] = s[Self.COVER + i] | (p + 1); }
        if ((s[Self.COVER + i] & (p + 1)) != 0) { score += 1; }
      }
      for i in stride(from: 0, to: Self.WORDS, by: 1) {
        if (posterHidden(p, i)) { score -= 3; }
      }
      s[p] = score
    }
    @discardableResult func posterHidden(_ p: Int, _ word: Int) -> Bool {
      for k in stride(from: 0, to: s[Self.STRIPS + p], by: 1) {
        if (posterOn(Self.STRIP + p * 48 + k * 4, s[Self.WORD + word * 2], s[Self.WORD + word * 2 + 1], 7)) { return true; }
      }
      return false
    }
    func posterStep() {
      if (s[Self.TAPE] < 5 && s[Self.TAPE + 1] < 5) { finish(s[0], s[1], false); }
    }

    // ---- 15 펫 출석 체크 ------------------------------------------------------------------------------------------
    static let FIRST: Int = 8// 차례마다 처음 인원
    static let CLASS: Int = 11
    static let RIGHTS: Int = 14// 차례마다 정답
    static let COUNTED: Int = 18
    static let WALK: Int = 24// 3차례 × 10마리 × [나오는 틱, 방향 1/-1, 목도리]
    static let WALKERS: Int = 10

    func rollStart() {
      for r in stride(from: 0, to: 3, by: 1) {
        s[Self.FIRST + r] = 3 + rnd(5)
        s[Self.CLASS + r] = rnd(3)
        var inside = s[Self.FIRST + r]
        var at = 32
        for i in stride(from: 0, to: Self.WALKERS, by: 1) {
          let o = Self.WALK + (r * Self.WALKERS + i) * 3
          let mine = rnd(100) < 58
          s[o] = at
          s[o + 1] = rnd(2) == 0 || inside < 2 ? 1 : -1
          s[o + 2] = mine ? s[Self.CLASS + r] : (s[Self.CLASS + r] + 1 + rnd(2)) % 3
          if (mine) { inside += s[o + 1]; }
          at += 9 + rnd(8 - r * 2)
        }
        s[Self.RIGHTS + r] = inside
      }
    }
    func rollStep() {
      let turn = div(tick, 240)
      if (tick != sealTick(turn)) { return; }
      for p in stride(from: 0, to: 2, by: 1) {
        s[Self.COUNTED + p] = sealValue[turn * 2 + p] - 1
        s[p] += abs(s[Self.COUNTED + p] - s[Self.RIGHTS + turn])
      }
    }

    // ---- 이 기기의 조작 -------------------------------------------------------------------------------------------
    // 보낼 입력은 outValue에 쌓입니다. outTurn이 0보다 크면 비공개 선택(차례 + 1)입니다.
    var outCount: Int = 0
    var outValue: [Int] = []
    var outTurn: [Int] = []
    var sealedTurns: Int = 0
    var mouseX: Int = -1
    var mouseY: Int = -1
    var myTick: Int = 0

    static let UMASK: Int = 0
    static let UPICK: Int = 1// 고른 바구니·통로
    static let UMOP: Int = 2
    static let UCOUNT: Int = 3
    static let UHAND: Int = 4// 들고 있는 문구 + 1
    static let UDRAG: Int = 5
    static let UX0: Int = 6
    static let UY0: Int = 7
    static let UAIM: Int = 8
    static let UPLACE: Int = 16// 문구를 놓은 칸 + 1

    func uiStart() {
      outCount = 0
      outValue = zeros(64)
      outTurn = zeros(64)
      sealedTurns = 0
      mouseX = -1
      mouseY = -1
      myTick = -1
      u = zeros(64)
    }
    func emit(_ value: Int, _ turn: Int) {
      if (outCount < 64) { outValue[outCount] = value; outTurn[outCount] = turn; outCount += 1; }
    }
    /** 만화책 단속에서 지금 내 역할: 0 독자, 1 단속자. 누르는 순간의 시각으로 정합니다. */
    @discardableResult func comicSide() -> Int { return on((myTick >= 450) == (me == 0)); }
    /** 방향키와 스페이스는 1·2·4·8·16, 숫자 1·2·3은 101·102·103입니다. */
    func uiKey(_ code: Int, _ down: Bool) {
      var key = code
      if (me == 1 && (Self.MIRROR[game] == 1 || game == 0)) { key = code == Self.LEFT ? Self.RIGHT : code == Self.RIGHT ? Self.LEFT : code; }
      if (key < 100) {
        let mask = down ? u[Self.UMASK] | key : u[Self.UMASK] & (31 - key)
        if (mask == u[Self.UMASK]) { return; }
        u[Self.UMASK] = mask
        if (game < 9) { emit(mask, 0); }
        if (game == 10) {
          if (comicSide() == 0) { emit(mask, 0); } else if (down && key == Self.SPACE) { emit(100, 0); } else if (down && key == Self.DOWN) { emit(101, 0); }
        }
      }
      if (!down) { return; }
      if (game == 9 || game == 11) {
        if (code > 100 && code < 104) { u[Self.UPICK] = code - 100; }
        if (game == 11 && key == Self.SPACE) { uiMop(); }
      }
      if (game == 15) {
        if (key == Self.UP) { u[Self.UCOUNT] = min(30, u[Self.UCOUNT] + 1); }
        if (key == Self.DOWN) { u[Self.UCOUNT] = max(0, u[Self.UCOUNT] - 1); }
      }
    }
    func uiMop() { u[Self.UMOP] = s[Self.MOP + me] > 0 ? 1 - u[Self.UMOP] : 0; }
    /** kind: 0 누름, 1 움직임, 2 뗌, 3 우클릭. 좌표는 320 × 180 칸입니다. */
    func uiMouse(_ kind: Int, _ x: Int, _ y: Int) {
      mouseX = x
      mouseY = y
      if (kind == 0 && game == 9) {
        for i in stride(from: 0, to: 3, by: 1) {
          if (x >= 43 + i * 82 && x < 113 + i * 82 && y >= 58 && y < 134) { u[Self.UPICK] = i + 1; }
        }
      }
      if (kind == 0 && game == 11) {
        for i in stride(from: 0, to: 3, by: 1) {
          if (y >= 28 + i * 40 && y < 66 + i * 40) { u[Self.UPICK] = i + 1; }
        }
        if (y >= 152 && x >= 112 && x < 208) { uiMop(); }
      }
      if (game == 10 && comicSide() == 1) {
        if (kind == 0) { emit(x >= 222 && y >= 152 ? 101 : 100, 0); }
        if (kind == 3) { emit(101, 0); }
      }
      if (game == 12 && kind == 0 && myTick >= Self.VIEW) { memoryClick(x, y); }
      if (game == 13) {
        if (kind == 0) { u[Self.UDRAG] = 1; u[Self.UX0] = x; u[Self.UY0] = y; }
        if (kind == 2 && u[Self.UDRAG] == 1) { u[Self.UDRAG] = 0; u[Self.UAIM] = planeAim(x, y); }
      }
      if (game == 14) {
        if (kind == 0 && x >= 16 && x < 144 && y >= 34 && y < 162) { u[Self.UDRAG] = 1; u[Self.UX0] = x - 16; u[Self.UY0] = y - 34; }
        if (kind == 2 && u[Self.UDRAG] == 1) {
          u[Self.UDRAG] = 0
          let end = posterEnd(x, y)
          if (end != u[Self.UX0] + u[Self.UY0] * 128) { emit(u[Self.UX0] + u[Self.UY0] * 128 + end * 16384, 0); }
        }
      }
    }
    /** 끈 만큼이 힘입니다. 위로 끌수록 높이, 오른쪽으로 끌수록 멀리 갑니다. */
    @discardableResult func planeAim(_ x: Int, _ y: Int) -> Int { return clamp(x - u[Self.UX0], 0, 120) + clamp(u[Self.UY0] - y, 0, 120) * 128; }
    /** 남은 길이를 넘지 않게 테이프 끝을 당깁니다. x + y × 128. */
    @discardableResult func posterEnd(_ x: Int, _ y: Int) -> Int {
      var ex = clamp(x - 16, 0, 127)
      var ey = clamp(y - 34, 0, 127)
      let dx = ex - u[Self.UX0]
      let dy = ey - u[Self.UY0]
      let length = isqrt(dx * dx + dy * dy) + 1
      if (length > s[Self.TAPE + me]) {
        ex = u[Self.UX0] + div(dx * s[Self.TAPE + me], length)
        ey = u[Self.UY0] + div(dy * s[Self.TAPE + me], length)
      }
      return ex + ey * 128
    }
    @discardableResult func memoryCellX(_ k: Int) -> Int { return 46 + k % 5 * 46; }
    @discardableResult func memoryCellY(_ k: Int) -> Int { return 40 + div(k, 5) * 46; }
    func memoryClick(_ x: Int, _ y: Int) {
      if (sealedTurns > 0) { return; }
      for i in stride(from: 0, to: Self.THINGS, by: 1) {
        if (y >= 144 && y < 174 && x >= 24 + i * 34 && x < 56 + i * 34 && u[Self.UPLACE + i] == 0) { u[Self.UHAND] = i + 1; return; }
      }
      for k in stride(from: 0, to: 10, by: 1) {
        if (x >= memoryCellX(k) && x < memoryCellX(k) + 44 && y >= memoryCellY(k) && y < memoryCellY(k) + 44) {
          var there = 0
          for i in stride(from: 0, to: Self.THINGS, by: 1) {
            if (u[Self.UPLACE + i] == k + 1) { there = i + 1; }
          }
          if (there > 0) { u[Self.UPLACE + there - 1] = 0; }
          if (u[Self.UHAND] > 0) { u[Self.UPLACE + u[Self.UHAND] - 1] = k + 1; u[Self.UHAND] = 0; } else if (there > 0) { u[Self.UHAND] = there; }
          return
        }
      }
    }
    /** 화면을 그릴 때마다 부릅니다. now는 공통 시계의 틱입니다. 마감이 되면 고른 답을 비공개로 냅니다. */
    func uiTick(_ now: Int) {
      let before = myTick
      if (now <= before) { return; }
      myTick = now
      // 역할이 바뀌는 순간 누르고 있던 키는 놓은 것으로 칩니다.
      if (game == 10 && before < 450 && now >= 450) { u[Self.UMASK] = 0; emit(0, 0); }
      if (game == 15 && now < duration) {
        if (before < 0 || div(before, 240) != div(now, 240)) { u[Self.UCOUNT] = s[Self.FIRST + div(now, 240)]; }
      }
      var due = sealTick(sealedTurns)
      while (due >= 0 && now >= due) {
        emit(uiAnswer(), sealedTurns + 1)
        sealedTurns += 1
        u[Self.UPICK] = 0
        u[Self.UMOP] = 0
        u[Self.UAIM] = 0
        u[Self.UDRAG] = 0
        due = sealTick(sealedTurns)
      }
    }
    @discardableResult func uiAnswer() -> Int {
      if (game == 9) { return u[Self.UPICK]; }
      if (game == 11) { return u[Self.UPICK] + (u[Self.UPICK] > 0 ? u[Self.UMOP] * 4 : 0); }
      if (game == 13) { return u[Self.UDRAG] == 1 ? planeAim(mouseX, mouseY) : u[Self.UAIM]; }
      if (game == 15) { return u[Self.UCOUNT]; }
      if (game == 12) {
        var answer = 0
        for i in stride(from: 0, to: Self.THINGS, by: 1) { answer = answer * 11 + u[Self.UPLACE + Self.THINGS - 1 - i]; }
        return answer
      }
      return 0
    }
    /** 멈췄다 이어 갈 때 이미 낸 차례 수를 맞추고, 누르고 있던 키는 모두 놓은 것으로 합니다. */
    func uiResume(_ now: Int, _ turns: Int) {
      myTick = now
      sealedTurns = turns
      outCount = 0
      u[Self.UDRAG] = 0
      u[Self.UMASK] = 0
      if (game == 15 && now < duration) { u[Self.UCOUNT] = s[Self.FIRST + div(max(0, now), 240)]; }
      if (game < 9 || game == 10) { emit(0, 0); }
    }

    // ---- 연습 상대이자 검사용 무작위 조작 -------------------------------------------------------------------------
    var botSeed: Int = 1
    var botMask: Int = 0
    @discardableResult func botRnd(_ n: Int) -> Int {
      botSeed = 48271 * (botSeed % 44488) - 3399 * div(botSeed, 44488)
      if (botSeed <= 0) { botSeed += 2147483647; }
      return div(botSeed, 16) % n
    }
    /** 연습 상대가 이 틱에 낼 입력. 낼 것이 없으면 -1입니다. */
    @discardableResult func botInput(_ side: Int, _ at: Int) -> Int {
      if (game == 14) { return at % 40 == 20 ? botTape() : -1; }
      if (sealTick(0) >= 0) { return -1; }
      if (game == 10 && on(at >= 450) != side) { return botRnd(90) == 0 ? 100 + div(botRnd(4), 3) : -1; }
      if (botRnd(9) != 0) { return -1; }
      let next = botRnd(32)
      if (next == botMask) { return -1; }
      botMask = next
      return next
    }
    @discardableResult func botTape() -> Int {
      let i = botRnd(80)
      let a = Self.TEAR + i * 2
      let b = Self.TEAR + (i + 12 + botRnd(8)) * 2
      return s[a] + s[a + 1] * 128 + s[b] * 16384 + s[b + 1] * 2097152
    }
    @discardableResult func botSeal(_ turn: Int) -> Int {
      if (game == 9) { return 1 + botRnd(3); }
      if (game == 11) { return 1 + botRnd(3) + (botRnd(5) == 0 ? 4 : 0); }
      if (game == 13) { return 60 + botRnd(40) + (70 + botRnd(40)) * 128; }
      if (game == 15) { return max(0, s[Self.RIGHTS + turn] + botRnd(5) - 2); }
      var answer = 0
      for i in stride(from: 0, to: Self.THINGS, by: 1) { answer = answer * 11 + (botRnd(2) == 0 ? s[Self.SPOT + Self.THINGS - 1 - i] + 1 : 0); }
      return answer
    }
    /** 씨앗 하나로 두 사람을 무작위로 움직여 끝까지 돌린 결과. 두 플랫폼의 계산이 같은지 견줍니다. */
    @discardableResult func rehearse(_ which: Int, _ seed: Int, _ until: Int, _ side: Int) -> Int {
      start(which, seed * 7919 + 13, side)
      botSeed = seed * 104729 + 7
      var masks = zeros(2)
      var turn = 0
      while (result() == 0 && tick < until) {
        let at = tick
        for p in stride(from: 0, to: 2, by: 1) {
          botMask = masks[p]
          let v = botInput(p, at)
          if (v >= 0) { feed(p, at, v); }
          masks[p] = botMask
        }
        if (sealTick(turn) == at) {
          let a = botSeal(turn)
          let b = botSeal(turn)
          unseal(0, turn, a)
          unseal(1, turn, b)
          turn += 1
        }
        run(at + 1)
      }
      return digest() * 4 + result()
    }

    // ---- 종목 순서와 연전 -----------------------------------------------------------------------------------------
    var round: Int = 0// 지금 판 (0부터)
    var winsA: Int = 0
    var winsB: Int = 0
    var playing: Int = 0// 이번에 겨룰 종목, 끝났으면 -1
    var replay: Int = 0// 이번 판의 동점 재경기 번호

    @discardableResult func mix(_ seed: Int, _ n: Int) -> Int {
      let y = (seed % 2147000000) + n * 97
      let x = 48271 * (y % 44488) - 3399 * div(y, 44488)
      return x > 0 ? x : x + 2147483647
    }
    @discardableResult func matchSeed(_ seed: Int, _ match: Int) -> Int { return mix(seed, 1000 + match); }
    /** 지금까지의 결과(1·2 승, 3 비김)로 연전의 위치를 정합니다. 두 기기가 같은 씨앗을 쓰므로 재경기 종목도 같습니다. */
    func series(_ order: [Int], _ best: Int, _ seed: Int, _ results: [Int], _ count: Int) {
      round = 0
      winsA = 0
      winsB = 0
      replay = 0
      playing = order[0]
      let need = div(best, 2) + 1
      var used = zeros(Self.GAMES)
      var planned = zeros(Self.GAMES)
      for i in stride(from: 0, to: best, by: 1) { used[order[i]] = 1; planned[order[i]] = 1; }
      for i in stride(from: 0, to: count, by: 1) {
        if (results[i] == 3) {
          var left = 0
          for g in stride(from: 0, to: Self.GAMES, by: 1) { left += 1 - used[g]; }
          if (left == 0) {
            // 재경기 후보를 다 쓰면 처음 순서표와 방금 겨룬 종목만 뺍니다.
            for g in stride(from: 0, to: Self.GAMES, by: 1) {
              used[g] = planned[g] == 1 || g == playing ? 1 : 0
              left += 1 - used[g]
            }
          }
          var skip = div(mix(seed, i + 1), 16) % left
          var pick = -1
          for g in stride(from: 0, to: Self.GAMES, by: 1) {
            if (used[g] == 0) {
              if (skip == 0) { pick = g; }
              skip -= 1
            }
          }
          playing = pick
          used[pick] = 1
          replay += 1
        } else {
          if (results[i] == 1) { winsA += 1; } else { winsB += 1; }
          round += 1
          replay = 0
          if (winsA >= need || winsB >= need) { playing = -1; return; }
          playing = order[round]
        }
      }
    }
    /** 고정하지 않은 판(-1)을 서로 겹치지 않게 뽑아 채웁니다. */
    @discardableResult func draft(_ chosen: [Int], _ count: Int, _ seed: Int) -> [Int] {
      var order = zeros(count)
      var used = zeros(Self.GAMES)
      for i in stride(from: 0, to: count, by: 1) {
        order[i] = chosen[i]
        if (chosen[i] >= 0) { used[chosen[i]] = 1; }
      }
      botSeed = max(1, seed % 2147483646)
      for i in stride(from: 0, to: count, by: 1) {
        if (order[i] < 0) {
          var g = botRnd(Self.GAMES)
          while (used[g] != 0) { g = (g + 1 + botRnd(3)) % Self.GAMES; }
          used[g] = 1
          order[i] = g
        }
      }
      return order
    }

    // ---- 그림 도구 ------------------------------------------------------------------------------------------------
    // 320 × 180 칸의 색 배열(px)에 직접 그립니다. 글자는 text*에 모아 두고 플랫폼이 그 위에 씁니다.
    var px: [Int] = []
    /** 두 사람의 책상 펫: 사람 2 × 자세 5(앉기·걷기·걷기·기쁨·엎드림) × 12줄 × 17칸, 빈칸은 -1. */
    var petPx: [Int] = []
    var names: [String] = []
    var textCount: Int = 0
    var textX: [Int] = []
    var textY: [Int] = []
    var textColor: [Int] = []
    var textAlign: [Int] = []// 0 왼쪽, 1 가운데, 2 오른쪽
    var textBig: [Int] = []
    var textWhat: [String] = []

    static let INK: Int = 0x4a3426
    static let PAPER: Int = 0xf6ebd3
    static let CARD: Int = 0xfff9ec
    static let WHITE: Int = 0xfffdf5
    static let GOLD: Int = 0xffd34d
    static let REDC: Int = 0xd9534f
    static let BLUE: Int = 0x4a7fb5
    static let GREEN: Int = 0x5a9a5f
    static let CHALK: Int = 0x2f5d50
    static let WOOD: Int = 0xc99668
    static let DARKWOOD: Int = 0xa8744a
    static let MINE: Int = 0xffd34d// 내 색은 노랑, 상대는 하늘색
    static let THEIRS: Int = 0x8fc3ea

    static let NOTEART: [Int] = [9, 7, -1, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, -1, 4863014, 16776693, 16776693, 16776693, 16776693, 16776693, 16776693, 16776693, 4863014, 4863014, 16776693, 4863014, 4863014, 16776693, 4863014, 4863014, 16776693, 4863014, 4863014, 16776693, 16776693, 16776693, 16776693, 16776693, 16776693, 16776693, 4863014, 4863014, 16776693, 4863014, 4863014, 4863014, 4863014, 16776693, 16776693, 4863014, 4863014, 16776693, 16776693, 16776693, 16776693, 16776693, 16776693, 16776693, 4863014, -1, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, -1]
    static let BALLART: [Int] = [10, 10, -1, -1, -1, 4863014, 4863014, 4863014, 4863014, -1, -1, -1, -1, 4863014, 4863014, 16776693, 16776693, 16776693, 13620182, 4863014, 4863014, -1, -1, 4863014, 16776693, 16776693, 13620182, 16776693, 16776693, 16776693, 4863014, -1, 4863014, 16776693, 16776693, 16776693, 16776693, 13620182, 16776693, 16776693, 13620182, 4863014, 4863014, 16776693, 13620182, 16776693, 16776693, 16776693, 16776693, 13620182, 16776693, 4863014, 4863014, 16776693, 16776693, 16776693, 13620182, 16776693, 16776693, 16776693, 16776693, 4863014, 4863014, 13620182, 16776693, 16776693, 16776693, 16776693, 13620182, 16776693, 16776693, 4863014, -1, 4863014, 16776693, 16776693, 13620182, 16776693, 16776693, 13620182, 4863014, -1, -1, 4863014, 4863014, 13620182, 16776693, 16776693, 16776693, 4863014, 4863014, -1, -1, -1, -1, 4863014, 4863014, 4863014, 4863014, -1, -1, -1]
    static let CASEART: [Int] = [20, 12, -1, -1, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, -1, -1, -1, 4863014, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4863014, -1, 4863014, 4882357, 4882357, 11129838, 11129838, 11129838, 11129838, 11129838, 11129838, 11129838, 11129838, 11129838, 11129838, 11129838, 11129838, 4882357, 4882357, 4882357, 4882357, 4863014, 4863014, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4863014, 4863014, 16765773, 16765773, 16765773, 16765773, 16765773, 16765773, 16765773, 16765773, 16765773, 16765773, 16765773, 16765773, 16765773, 16765773, 16765773, 16765773, 16765773, 16765773, 4863014, 4863014, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4863014, 4863014, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 16776693, 16776693, 16776693, 16776693, 16776693, 16776693, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4863014, 4863014, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 16776693, 4863014, 4863014, 4863014, 4863014, 16776693, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4863014, 4863014, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 16776693, 16776693, 16776693, 16776693, 16776693, 16776693, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4863014, 4863014, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4863014, -1, 4863014, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4882357, 4863014, -1, -1, -1, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, -1, -1]
    static let MAGNETART: [Int] = [14, 11, 4863014, 4863014, 4863014, 4863014, 4863014, -1, -1, -1, -1, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 13620182, 13620182, 13620182, 4863014, -1, -1, -1, -1, 4863014, 13620182, 13620182, 13620182, 4863014, 4863014, 13620182, 13620182, 13620182, 4863014, -1, -1, -1, -1, 4863014, 13620182, 13620182, 13620182, 4863014, 4863014, 14242639, 14242639, 14242639, 4863014, -1, -1, -1, -1, 4863014, 14242639, 14242639, 14242639, 4863014, 4863014, 14242639, 14242639, 14242639, 4863014, -1, -1, -1, -1, 4863014, 14242639, 14242639, 14242639, 4863014, 4863014, 14242639, 14242639, 14242639, 4863014, -1, -1, -1, -1, 4863014, 14242639, 14242639, 14242639, 4863014, 4863014, 14242639, 14242639, 14242639, 14242639, 4863014, 4863014, 4863014, 4863014, 14242639, 14242639, 14242639, 14242639, 4863014, 4863014, 14242639, 14242639, 14242639, 14242639, 14242639, 14242639, 14242639, 14242639, 14242639, 14242639, 14242639, 14242639, 4863014, -1, 4863014, 14242639, 14242639, 14242639, 14242639, 14242639, 14242639, 14242639, 14242639, 14242639, 14242639, 4863014, -1, -1, -1, 4863014, 4863014, 14242639, 14242639, 14242639, 14242639, 14242639, 14242639, 4863014, 4863014, -1, -1, -1, -1, -1, -1, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, -1, -1, -1, -1]
    static let CROWNART: [Int] = [11, 8, 4863014, -1, -1, -1, -1, 4863014, -1, -1, -1, -1, 4863014, 4863014, 4863014, -1, -1, 4863014, 16765773, 4863014, -1, -1, 4863014, 4863014, 4863014, 16765773, 4863014, -1, 4863014, 16765773, 4863014, -1, 4863014, 16765773, 4863014, 4863014, 16765773, 16765773, 4863014, 16765773, 16765773, 16765773, 4863014, 16765773, 16765773, 4863014, 4863014, 16765773, 16765773, 16765773, 16765773, 16765773, 16765773, 16765773, 16765773, 16765773, 4863014, 4863014, 16765773, 14242639, 16765773, 16765773, 4882357, 16765773, 16765773, 14242639, 16765773, 4863014, 4863014, 16765773, 16765773, 16765773, 16765773, 16765773, 16765773, 16765773, 16765773, 16765773, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014]
    static let CLIPART: [Int] = [6, 9, -1, 4863014, 4863014, 4863014, 4863014, -1, 4863014, 4882357, 4882357, 4882357, 4882357, 4863014, 4863014, 4882357, 16776693, 16776693, 4882357, 4863014, 4863014, 4882357, 16776693, 16776693, 4882357, 4863014, 4863014, 4882357, 4863014, 16776693, 4882357, 4863014, 4863014, 4882357, 4863014, 16776693, 4882357, 4863014, 4863014, 4882357, 4863014, 16776693, 4882357, 4863014, 4863014, 4882357, 4882357, 4882357, 4882357, 4863014, -1, 4863014, 4863014, 4863014, 4863014, -1]
    static let CLAMPART: [Int] = [12, 10, -1, -1, -1, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, -1, -1, -1, -1, -1, 4863014, 16765773, 16765773, 4863014, 4863014, 16765773, 16765773, 4863014, -1, -1, -1, -1, 4863014, 16765773, 4863014, -1, -1, 4863014, 16765773, 4863014, -1, -1, -1, -1, 4863014, 16765773, 16765773, 4863014, 4863014, 16765773, 16765773, 4863014, -1, -1, -1, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, -1, 4863014, 16765773, 16765773, 16765773, 16765773, 16765773, 16765773, 16765773, 16765773, 16765773, 16765773, 4863014, 4863014, 16765773, 16776693, 16765773, 16765773, 16765773, 16765773, 16765773, 16765773, 16765773, 16765773, 4863014, 4863014, 16765773, 16765773, 16765773, 16765773, 16765773, 16765773, 16765773, 16765773, 16765773, 15241530, 4863014, 4863014, 15241530, 15241530, 15241530, 15241530, 15241530, 15241530, 15241530, 15241530, 15241530, 15241530, 4863014, -1, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, -1]
    static let BREADART: [Int] = [10, 7, -1, -1, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, -1, -1, -1, 4863014, 13211240, 13211240, 13211240, 13211240, 13211240, 13211240, 4863014, -1, 4863014, 13211240, 16776693, 13211240, 13211240, 13211240, 13211240, 13211240, 13211240, 4863014, 4863014, 13211240, 13211240, 13211240, 13211240, 13211240, 13211240, 13211240, 13211240, 4863014, 4863014, 11039818, 13211240, 13211240, 13211240, 13211240, 13211240, 13211240, 11039818, 4863014, 4863014, 11039818, 11039818, 11039818, 11039818, 11039818, 11039818, 11039818, 11039818, 4863014, -1, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, -1]
    static let COMICART: [Int] = [15, 8, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 14242639, 14242639, 16776693, 16776693, 16776693, 16776693, 4863014, 16776693, 16776693, 16776693, 16776693, 14242639, 14242639, 4863014, 4863014, 16776693, 16776693, 16776693, 4863014, 4863014, 16776693, 4863014, 16776693, 4863014, 4863014, 16776693, 16776693, 16776693, 4863014, 4863014, 16776693, 4863014, 4863014, 16776693, 16776693, 16776693, 4863014, 16776693, 16776693, 16776693, 4863014, 4863014, 16776693, 4863014, 4863014, 16776693, 16776693, 16776693, 4863014, 4863014, 16776693, 4863014, 16776693, 4863014, 4863014, 16776693, 16776693, 16776693, 4863014, 4863014, 16776693, 4863014, 4863014, 16776693, 16776693, 16776693, 4863014, 16776693, 16776693, 16776693, 4863014, 4863014, 16776693, 4863014, 4863014, 16776693, 16776693, 16776693, 16776693, 16776693, 16776693, 4863014, 16776693, 16776693, 16776693, 16776693, 16776693, 16776693, 4863014, -1, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, -1]
    static let DUSTART: [Int] = [16, 8, -1, -1, -1, -1, -1, -1, 4863014, 4863014, 4863014, 4863014, -1, -1, -1, -1, -1, -1, -1, -1, -1, 4863014, 4863014, 4863014, 8225929, 8225929, 8225929, 8225929, 4863014, 4863014, -1, -1, -1, -1, -1, -1, 4863014, 8225929, 8225929, 13620182, 8225929, 8225929, 8225929, 8225929, 13620182, 8225929, 4863014, -1, -1, -1, -1, 4863014, 8225929, 8225929, 8225929, 8225929, 8225929, 13620182, 8225929, 8225929, 8225929, 8225929, 4863014, 4863014, 4863014, -1, 4863014, 8225929, 13620182, 8225929, 8225929, 8225929, 8225929, 8225929, 8225929, 8225929, 8225929, 13620182, 8225929, 8225929, 8225929, 4863014, 4863014, 8225929, 8225929, 8225929, 8225929, 13620182, 8225929, 8225929, 8225929, 8225929, 8225929, 8225929, 8225929, 8225929, 13620182, 4863014, 4863014, 8225929, 8225929, 8225929, 8225929, 8225929, 8225929, 8225929, 13620182, 8225929, 8225929, 8225929, 8225929, 8225929, 4863014, -1, -1, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, -1, -1]
    static let BROOMART: [Int] = [9, 10, -1, -1, -1, -1, -1, -1, -1, 4863014, 4863014, -1, -1, -1, -1, -1, -1, 4863014, 11039818, 4863014, -1, -1, -1, -1, -1, 4863014, 11039818, 4863014, -1, -1, -1, -1, -1, 4863014, 11039818, 4863014, -1, -1, -1, -1, -1, 4863014, 11039818, 4863014, -1, -1, -1, -1, 4863014, 4863014, 11039818, 4863014, -1, -1, -1, -1, 4863014, 16765773, 16765773, 16765773, 4863014, -1, -1, -1, -1, 4863014, 16765773, 15241530, 16765773, 16765773, 4863014, -1, -1, -1, 4863014, 16765773, 15241530, 16765773, 15241530, 16765773, 4863014, -1, -1, -1, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, -1, -1]
    static let MOPART: [Int] = [8, 10, -1, -1, -1, -1, -1, -1, 4863014, 4863014, -1, -1, -1, -1, -1, 4863014, 11039818, 4863014, -1, -1, -1, -1, 4863014, 11039818, 4863014, -1, -1, -1, -1, 4863014, 11039818, 4863014, -1, -1, -1, -1, 4863014, 11039818, 4863014, -1, -1, -1, 4863014, 4863014, 4863014, 4863014, 4863014, -1, -1, -1, 4863014, 11129838, 11129838, 11129838, 11129838, 4863014, -1, -1, 4863014, 11129838, 16776693, 11129838, 16776693, 11129838, 4863014, -1, 4863014, 11129838, 16776693, 11129838, 11129838, 16776693, 4863014, -1, -1, 4863014, 4863014, 4863014, 4863014, 4863014, -1, -1]
    static let PLANEART: [Int] = [13, 8, 4863014, 4863014, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, 4863014, 16776693, 4863014, 4863014, 4863014, -1, -1, -1, -1, -1, -1, -1, -1, -1, 4863014, 16776693, 16776693, 16776693, 4863014, 4863014, 4863014, -1, -1, -1, -1, -1, -1, 4863014, 16776693, 16776693, 16776693, 16776693, 16776693, 16776693, 4863014, 4863014, 4863014, -1, -1, -1, -1, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, -1, -1, 4863014, 13620182, 13620182, 13620182, 13620182, 4863014, 4863014, 4863014, -1, -1, -1, -1, -1, 4863014, 13620182, 4863014, 4863014, 4863014, -1, -1, -1, -1, -1, -1, -1, -1, 4863014, 4863014, -1, -1, -1, -1, -1, -1, -1, -1, -1]
    static let ERASERART: [Int] = [10, 5, -1, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, -1, 4863014, 16033456, 16033456, 16033456, 16033456, 4882357, 4882357, 4882357, 4882357, 4863014, 4863014, 16033456, 16033456, 16033456, 16033456, 4882357, 4882357, 4882357, 4882357, 4863014, 4863014, 16033456, 16033456, 16033456, 16033456, 4882357, 4882357, 4882357, 4882357, 4863014, -1, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, -1]
    static let PENCILART: [Int] = [12, 12, -1, -1, -1, -1, -1, -1, -1, -1, -1, 4863014, 4863014, -1, -1, -1, -1, -1, -1, -1, -1, -1, 4863014, 16033456, 16033456, 4863014, -1, -1, -1, -1, -1, -1, -1, 4863014, 13620182, 16033456, 4863014, -1, -1, -1, -1, -1, -1, -1, 4863014, 16765773, 13620182, 4863014, -1, -1, -1, -1, -1, -1, -1, 4863014, 16765773, 16765773, 4863014, -1, -1, -1, -1, -1, -1, -1, 4863014, 16765773, 16765773, 4863014, -1, -1, -1, -1, -1, -1, -1, 4863014, 16765773, 16765773, 4863014, -1, -1, -1, -1, -1, -1, -1, 4863014, 16765773, 16765773, 4863014, -1, -1, -1, -1, -1, -1, -1, 4863014, 16776693, 16765773, 4863014, -1, -1, -1, -1, -1, -1, -1, -1, 4863014, 16776693, 4863014, -1, -1, -1, -1, -1, -1, -1, -1, -1, 4863014, 4863014, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1]
    static let RULERART: [Int] = [12, 12, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 11129838, 11129838, 4863014, 11129838, 4863014, 11129838, 11129838, 4863014, 11129838, 11129838, 4863014, 4863014, 11129838, 11129838, 4863014, 11129838, 4863014, 11129838, 11129838, 4863014, 11129838, 11129838, 4863014, 4863014, 11129838, 11129838, 11129838, 11129838, 11129838, 11129838, 11129838, 11129838, 11129838, 11129838, 4863014, 4863014, 11129838, 11129838, 11129838, 11129838, 11129838, 11129838, 11129838, 11129838, 11129838, 11129838, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1]
    static let SCISSORSART: [Int] = [12, 12, 4863014, -1, -1, -1, -1, -1, -1, -1, -1, -1, 4863014, -1, 4863014, 13620182, -1, -1, -1, -1, -1, -1, -1, 13620182, 4863014, -1, -1, 4863014, 13620182, -1, -1, -1, -1, -1, 13620182, 4863014, -1, -1, -1, -1, 4863014, 13620182, -1, -1, -1, 13620182, 4863014, -1, -1, -1, -1, -1, -1, 4863014, 13620182, -1, 13620182, 4863014, -1, -1, -1, -1, -1, -1, -1, -1, 4863014, 13620182, 4863014, -1, -1, -1, -1, -1, -1, -1, -1, 4863014, 4863014, 13620182, 4863014, 4863014, -1, -1, -1, -1, -1, 4863014, 4863014, 4863014, -1, -1, -1, 4863014, 4863014, 4863014, -1, -1, 4863014, 14242639, 14242639, 4863014, -1, -1, -1, 4863014, 14242639, 14242639, 4863014, -1, 4863014, 14242639, -1, 14242639, 4863014, -1, 4863014, 14242639, -1, 14242639, 4863014, -1, 4863014, 14242639, 14242639, 4863014, -1, -1, -1, 4863014, 14242639, 14242639, 4863014, -1, -1, 4863014, 4863014, -1, -1, -1, -1, -1, 4863014, 4863014, -1, -1]
    static let GLUEART: [Int] = [12, 12, -1, -1, -1, -1, 4863014, 4863014, 4863014, 4863014, -1, -1, -1, -1, -1, -1, -1, -1, 4863014, 14242639, 14242639, 4863014, -1, -1, -1, -1, -1, -1, -1, -1, 4863014, 14242639, 14242639, 4863014, -1, -1, -1, -1, -1, -1, -1, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, -1, -1, -1, -1, -1, -1, 4863014, 16776693, 16776693, 16776693, 16776693, 4863014, -1, -1, -1, -1, -1, -1, 4863014, 16776693, 16776693, 16776693, 16776693, 4863014, -1, -1, -1, -1, -1, -1, 4863014, 5937759, 5937759, 5937759, 5937759, 4863014, -1, -1, -1, -1, -1, -1, 4863014, 5937759, 5937759, 5937759, 5937759, 4863014, -1, -1, -1, -1, -1, -1, 4863014, 5937759, 5937759, 5937759, 5937759, 4863014, -1, -1, -1, -1, -1, -1, 4863014, 16776693, 16776693, 16776693, 16776693, 4863014, -1, -1, -1, -1, -1, -1, 4863014, 16776693, 16776693, 16776693, 16776693, 4863014, -1, -1, -1, -1, -1, -1, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, -1, -1, -1]
    static let TAPEART: [Int] = [12, 12, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, -1, -1, -1, -1, -1, 4863014, 16765773, 16765773, 16765773, 16765773, 16765773, 16765773, 4863014, -1, -1, -1, 4863014, 16765773, 16765773, 16776693, 16776693, 16776693, 16776693, 16765773, 16765773, 4863014, -1, -1, 4863014, 16765773, 16776693, -1, -1, -1, -1, 16776693, 16765773, 4863014, -1, -1, 4863014, 16765773, 16776693, -1, -1, -1, -1, 16776693, 16765773, 4863014, -1, -1, 4863014, 16765773, 16776693, -1, -1, -1, -1, 16776693, 16765773, 4863014, 4863014, -1, 4863014, 16765773, 16765773, 16776693, 16776693, 16776693, 16776693, 16765773, 16765773, 16765773, 4863014, -1, -1, 4863014, 16765773, 16765773, 16765773, 16765773, 16765773, 16765773, 16765773, 16765773, 4863014, -1, -1, -1, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1]
    static let CUPART: [Int] = [12, 12, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, -1, -1, -1, -1, 4863014, 16776693, 16776693, 16776693, 16776693, 16776693, 16776693, 16776693, 4863014, -1, -1, -1, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, -1, -1, 4863014, 16033456, 16033456, 16033456, 16033456, 16033456, 16033456, 16033456, 4863014, -1, 4863014, -1, 4863014, 16033456, 16033456, 16033456, 16033456, 16033456, 16033456, 16033456, 4863014, -1, 4863014, -1, 4863014, 16033456, 16033456, 14242639, 16033456, 14242639, 16033456, 16033456, 4863014, -1, 4863014, -1, 4863014, 16033456, 16033456, 16033456, 14242639, 16033456, 16033456, 16033456, 4863014, 4863014, -1, -1, 4863014, 16033456, 16033456, 16033456, 16033456, 16033456, 16033456, 16033456, 4863014, -1, -1, -1, -1, 4863014, 16033456, 16033456, 16033456, 16033456, 16033456, 4863014, -1, -1, -1, -1, -1, -1, 4863014, 4863014, 4863014, 4863014, 4863014, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1]
    static let STAPLERART: [Int] = [12, 12, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, 4863014, 4863014, 4863014, -1, -1, -1, -1, -1, -1, 4863014, 4863014, 4863014, 10124480, 10124480, 4863014, -1, -1, -1, 4863014, 4863014, 4863014, 10124480, 10124480, 10124480, 10124480, 10124480, 4863014, -1, -1, 4863014, 10124480, 10124480, 10124480, 10124480, 10124480, 10124480, 10124480, 4863014, -1, -1, -1, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, -1, -1, -1, -1, 4863014, 13620182, 13620182, 13620182, 13620182, 4863014, -1, -1, -1, -1, -1, -1, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, -1, -1, 4863014, 8225929, 8225929, 8225929, 8225929, 8225929, 8225929, 8225929, 8225929, 4863014, -1, -1, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, 4863014, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1]

    func clear(_ c: Int) {
      if (px.count == 0) { px = zeros(Self.W * Self.H); }
      rect(0, 0, Self.W, Self.H, c)
      textCount = 0
      if (textX.count == 0) {
        textX = zeros(80)
        textY = zeros(80)
        textColor = zeros(80)
        textAlign = zeros(80)
        textBig = zeros(80)
        textWhat = blank(80)
      }
    }
    func rect(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ c: Int) {
      let x0 = max(0, x)
      let x1 = min(Self.W, x + w)
      let y0 = max(0, y)
      let y1 = min(Self.H, y + h)
      var j = y0
      while (j < y1) {
        var i = x0 + j * Self.W
        let end = x1 + j * Self.W
        while (i < end) { px[i] = c; i += 1; }
        j += 1
      }
    }
    func box(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ c: Int, _ edge: Int) {
      rect(x, y, w, h, edge)
      rect(x + 1, y + 1, w - 2, h - 2, c)
    }
    func pic(_ a: [Int], _ x: Int, _ y: Int, _ scale: Int, _ flip: Bool) {
      let w = a[0]
      for j in stride(from: 0, to: a[1], by: 1) {
        for i in stride(from: 0, to: w, by: 1) {
          let c = a[2 + j * w + (flip ? w - 1 - i : i)]
          if (c >= 0) { rect(x + i * scale, y + j * scale, scale, scale, c); }
        }
      }
    }
    /** 펫의 가운데 아래를 (x, y)에 놓습니다. frame: 0 앉기, 1·2 걷기, 3 기쁨, 4 엎드림. 걷는 그림은 원래 왼쪽을 봅니다. */
    func pet(_ p: Int, _ frame: Int, _ x: Int, _ y: Int, _ scale: Int, _ right: Bool) {
      if (petPx.count < 2040) { rect(x - 6 * scale, y - 9 * scale, 12 * scale, 9 * scale, p == me ? Self.GOLD : Self.BLUE); return; }
      let from = (p * 5 + frame) * 204
      for j in stride(from: 0, to: 12, by: 1) {
        for i in stride(from: 0, to: 17, by: 1) {
          let c = petPx[from + j * 17 + (right ? 16 - i : i)]
          if (c >= 0) { rect(x + (i - 8) * scale, y + (j - 12) * scale, scale, scale, c); }
        }
      }
    }
    func line(_ x0: Int, _ y0: Int, _ x1: Int, _ y1: Int, _ size: Int, _ c: Int) {
      let n = max(1, max(abs(x1 - x0), abs(y1 - y0)))
      for i in stride(from: 0, through: n, by: 1) { rect(x0 + div((x1 - x0) * i, n) - div(size, 2), y0 + div((y1 - y0) * i, n) - div(size, 2), size, size, c); }
    }
    func text(_ what: String, _ x: Int, _ y: Int, _ c: Int, _ align: Int, _ big: Int) {
      if (textCount >= 80) { return; }
      textWhat[textCount] = what
      textX[textCount] = x
      textY[textCount] = y
      textColor[textCount] = c
      textAlign[textCount] = align
      textBig[textCount] = big
      textCount += 1
    }
    /** 지금까지 그린 것을 좌우로 뒤집습니다. 글자는 자리만 옮깁니다. */
    func mirror() {
      for j in stride(from: 0, to: Self.H, by: 1) {
        for i in stride(from: 0, to: 160, by: 1) {
          let a = px[j * Self.W + i]
          px[j * Self.W + i] = px[j * Self.W + Self.W - 1 - i]
          px[j * Self.W + Self.W - 1 - i] = a
        }
      }
      for i in stride(from: 0, to: textCount, by: 1) {
        textX[i] = Self.W - textX[i]
        textAlign[i] = 2 - textAlign[i]
      }
    }
    @discardableResult func tint(_ p: Int) -> Int { return p == me ? Self.MINE : Self.THEIRS; }
    @discardableResult func gait(_ moving: Bool) -> Int { return moving ? 1 + div(tick, 5) % 2 : 0; }

    // ---- 한 장면 --------------------------------------------------------------------------------------------------
    func draw(_ now: Int) {
      clear(Self.PAPER)
      if (game == 0) { dodgeDraw(); }
      if (game == 1) { volleyDraw(); }
      if (game == 2) { magnetDraw(); }
      if (game == 3) { crownDraw(); }
      if (game == 4) { raceDraw(); }
      if (game == 5) { chalkDraw(); }
      if (game == 6) { pageDraw(); }
      if (game == 7) { fishDraw(); }
      if (game == 8) { landDraw(); }
      if (game == 9) { snackDraw(now); }
      if (game == 10) { comicDraw(); }
      if (game == 11) { cleanDraw(now); }
      if (game == 12) { memoryDraw(now); }
      if (game == 13) { planeDraw(now); }
      if (game == 14) { posterDraw(); }
      if (game == 15) { rollDraw(now); }
      if (Self.MIRROR[game] == 1 && me == 1) { mirror(); }
      hud(now)
    }
    func hud(_ now: Int) {
      rect(0, 0, Self.W, 19, Self.CHALK)
      rect(0, 19, Self.W, 2, Self.DARKWOOD)
      rect(4, 4, 4, 11, Self.MINE)
      rect(Self.W - 8, 4, 4, 11, Self.THEIRS)
      if (names.count > 1) {
        text(names[0], 11, 3, Self.WHITE, 0, 0)
        text(names[1], Self.W - 11, 3, Self.WHITE, 2, 0)
      }
      let points = game == 0 || game == 1 || game == 5
      text(points ? str(firm(me, now)) : scoreText(me), 132, 3, Self.MINE, 2, 1)
      text(points ? str(firm(1 - me, now)) : scoreText(1 - me), 188, 3, Self.THEIRS, 0, 1)
      let left = clamp(div(duration - now + Self.TPS - 1, Self.TPS), 0, Self.SECONDS[game])
      box(145, 2, 30, 15, left <= 5 ? Self.REDC : Self.CARD, Self.INK)
      text(str(left), 160, 3, left <= 5 ? Self.WHITE : Self.INK, 1, 1)
    }
    // 상대가 막 받아친 입력이 늦게 오면 점수가 났다가 되돌아갑니다. 점수판에는 0.2초 동안 그대로인 점수만 올립니다.
    var firmScore: [Int] = [0, 0]
    var firmTick: [Int] = [0, 0]
    var firmGame: Int = -1
    var firmLast: Int = 0
    @discardableResult func firm(_ p: Int, _ now: Int) -> Int {
      if (game != firmGame || now < firmLast || s[Self.OVER] != 0) { firmGame = game; firmScore[0] = s[0]; firmScore[1] = s[1]; firmTick[0] = now; firmTick[1] = now; }
      firmLast = now
      if (s[p] == firmScore[p]) { firmTick[p] = now; } else if (now - firmTick[p] >= 6) { firmScore[p] = s[p]; }
      return firmScore[p]
    }
    @discardableResult func scoreText(_ p: Int) -> String {
      if (game == 2) { return str(clamp(50 + div((p == 0 ? -s[Self.ROPE] : s[Self.ROPE]) * 50, Self.LINE), 0, 100)) + "%"; }
      if (game == 3) { return str(div(s[p], 30)) + "초"; }
      if (game == 4) { return str(s[p]) + "%"; }
      if (game == 6) { return "실수 " + str(s[p]); }
      if (game == 8) { return str(s[p]) + "칸"; }
      if (game == 10) { return str(div(s[p], 30)) + "쪽"; }
      if (game == 15) { return "오차 " + str(s[p]); }
      return str(s[p])
    }
    /** 결과 화면에 적는 이 경기의 점수. */
    @discardableResult func finalText(_ p: Int) -> String {
      // 한 틱 차이로 갈린 승부도 같은 수로 보이지 않게 잘게 적습니다.
      if (game == 3 || game == 10) { let part = div(s[p] % 30 * 10, 3); return str(div(s[p], 30)) + (part < 10 ? ".0" : ".") + str(part) + (game == 3 ? "초" : "쪽"); }
      if (game == 4) { let part = min(1000, div(s[Self.DIST + p] * 10, Self.COURSE)); return str(div(part, 10)) + "." + str(part % 10) + "%"; }
      if (game == 2) {
        let pull = p == 0 ? -s[Self.ROPE] : s[Self.ROPE]
        let away = min(500, div(max(pull, -pull) * 500 + Self.LINE - 1, Self.LINE))
        let part = pull < 0 ? 500 - away : 500 + away
        return str(div(part, 10)) + "." + str(part % 10) + "%"
      }
      return scoreText(p)
    }

    @discardableResult func dodgeX(_ lane: Int) -> Int { return 160 + (me == 0 ? lane - 1 : 1 - lane) * 84; }
    func dodgeDraw() {
      rect(0, 21, Self.W, 159, 0xe9d3ab)
      for i in stride(from: 0, to: 8, by: 1) { rect(0, 40 + i * 20, Self.W, 1, 0xdcc190); }
      for i in stride(from: 0, to: 3, by: 1) {
        let x = 160 + (i - 1) * 84
        rect(x - 34, 21, 68, 159, 0xf1dfbd)
        rect(x - 34, 100, 68, 2, 0xd9bd8b)
        box(x - 30, 160, 60, 14, Self.WOOD, Self.INK)
        box(x - 30, 27, 60, 12, Self.WOOD, Self.INK)
      }
      for i in stride(from: 0, to: 8, by: 1) {
        let n = Self.NOTE + i * 4
        if (s[n] == 2 - me && s[n + 2] <= 7) { box(dodgeX(s[n + 1]) - 30, 160, 60, 14, s[n + 1] == s[Self.DLANE + me] ? Self.GOLD : Self.WOOD, Self.INK); }
      }
      let them = 1 - me
      pet(them, s[Self.DHIT + them] > 0 ? 4 : s[Self.DARM + them] > 0 ? 3 : 0, dodgeX(s[Self.DLANE + them]), 60, 2, false)
      for i in stride(from: 0, to: 8, by: 1) {
        let n = Self.NOTE + i * 4
        if (s[n] != 0) {
          let mine = s[n] == me + 1
          let gone = s[n + 3] - s[n + 2]
          let y = mine ? 142 - div(gone * 90, s[n + 3]) : 52 + div(gone * 92, s[n + 3])
          let x = dodgeX(s[n + 1])
          rect(x - 9, y + 14, 18, 2, 0xd2b584)
          pic(Self.NOTEART, x - 9, y - 6, 2, div(tick, 4) % 2 == 0)
          rect(x - 9, y - 9, 18, 2, mine ? Self.MINE : Self.THEIRS)
        }
      }
      pet(me, s[Self.DHIT + me] > 0 ? 4 : s[Self.DARM + me] > 0 ? 3 : 0, dodgeX(s[Self.DLANE + me]), 162, 2, false)
      for p in stride(from: 0, to: 2, by: 1) {
        if (s[Self.DHIT + p] > 0) { text("맞았다!", dodgeX(s[Self.DLANE + p]), p == me ? 122 : 64, Self.REDC, 1, 1); }
      }
    }
    func volleyDraw() {
      rect(0, 21, Self.W, 137, 0xdfe9e2)
      for i in stride(from: 0, to: 5, by: 1) { box(14 + i * 62, 34, 44, 34, 0xbfe0f2, 0x9fb7b0); }
      rect(0, 158, Self.W, 22, Self.WOOD)
      rect(0, 158, Self.W, 2, Self.INK)
      rect(0, 166, Self.W, 1, Self.DARKWOOD)
      box(157, 128, 6, 31, 0xd9534f, Self.INK)
      rect(158, 134, 4, 2, Self.WHITE)
      rect(158, 144, 4, 2, Self.WHITE)
      if (s[Self.VWAIT] == 0) {
        // 내 쪽으로 오는 공은 떨어질 자리를 바닥에 보여 줍니다.
        var x = s[Self.BX]
        var y = s[Self.BY]
        var v = s[Self.BDY]
        while (y < Self.FLOOR) { v += Self.FALL; y += v; x += s[Self.BDX]; }
        if (s[Self.VSIDE] == me) { rect(div(x, 100) - 12, 159, 24, 3, Self.GOLD); }
      }
      for p in stride(from: 0, to: 2, by: 1) {
        let x = div(s[Self.VX + p], 100)
        let moving = held(p, Self.LEFT) || held(p, Self.RIGHT)
        pet(p, s[Self.VSWING + p] > 0 ? 3 : gait(moving), x, 159, 2, held(p, Self.RIGHT))
        if (s[Self.VHOLD + p] > 0) {
          box(x - 14, 126, 28, 5, Self.CARD, Self.INK)
          rect(x - 13, 127, div(min(8, s[Self.VHOLD + p]) * 26, 8), 3, s[Self.VHOLD + p] >= 8 ? Self.REDC : Self.GOLD)
        }
      }
      let bx = div(s[Self.BX], 100)
      rect(bx - 6, 156, 12, 2, 0xb5815a)
      pic(Self.BALLART, bx - 8, div(s[Self.BY], 100) - 18, 2, div(tick, 6) % 2 == 0)
      if (s[Self.VWAIT] > 8 && s[0] + s[1] > 0) { text(s[Self.VLAST] == me + 1 ? "내 점수!" : "상대 점수", 160, 82, s[Self.VLAST] == me + 1 ? Self.BLUE : Self.REDC, 1, 1); }
    }
    func magnetDraw() {
      rect(0, 21, Self.W, 159, 0xe7d8bd)
      box(12, 92, 296, 50, Self.WOOD, Self.INK)
      rect(13, 93, 294, 4, 0xe0b98f)
      rect(159, 86, 2, 60, Self.INK)
      for p in stride(from: 0, to: 2, by: 1) {
        let goal = p == 0 ? 90 : 230
        line(goal, 94, goal, 138, 2, tint(p))
        let x = p == 0 ? 34 : 286
        pet(p, s[Self.COLD + p] > 0 ? 4 : held(p, Self.SPACE) ? 3 : 0, x, 90, 2, p == 0)
        pic(Self.MAGNETART, p == 0 ? 40 : 252, 106, 2, false)
        box(x - 24, 148, 48, 10, Self.CARD, Self.INK)
        let heat = div(min(200, s[Self.HEAT + p]) * 46, 200)
        rect(x - 23, 149, heat, 8, s[Self.COLD + p] > 0 ? 0x9fb7c4 : s[Self.HEAT + p] > 120 ? Self.REDC : 0xf0a04b)
        rect(x - 23 + 27, 149, 1, 8, Self.INK)
        if (s[Self.COLD + p] > 0) { text("과열! 식히는 중", x, 162, Self.REDC, 1, 0); }
      }
      let cx = 160 + div(s[Self.ROPE], 100)
      for p in stride(from: 0, to: 2, by: 1) {
        if (held(p, Self.SPACE) && s[Self.COLD + p] == 0) {
          for i in stride(from: 0, to: 4, by: 1) {
            let a = p == 0 ? 72 : 248
            let at = a + div((cx - a) * ((i * 10 + tick * 2) % 40), 40)
            rect(at, 114 + i % 2 * 6, 4, 2, tint(p))
          }
        }
      }
      pic(Self.CASEART, cx - 20, 104, 2, false)
    }
    func crownDraw() {
      rect(0, 21, Self.W, 159, 0xe9d3ab)
      for i in stride(from: 0, to: 10, by: 1) { rect(i * 32, 21, 1, 159, 0xdcc190); }
      for i in stride(from: 0, to: 6, by: 1) { rect(0, 26 + i * 28, Self.W, 1, 0xdcc190); }
      for i in stride(from: 0, to: 4, by: 1) {
        let d = i * 4
        rect(Self.DESKS[d] + 2, Self.DESKS[d + 1] + 4, Self.DESKS[d + 2], Self.DESKS[d + 3], 0xcdb07e)
        box(Self.DESKS[d], Self.DESKS[d + 1], Self.DESKS[d + 2], Self.DESKS[d + 3], Self.WOOD, Self.INK)
        rect(Self.DESKS[d] + 1, Self.DESKS[d + 1] + 1, Self.DESKS[d + 2] - 2, 3, 0xe0b98f)
      }
      if (s[Self.CROWNED] == 0) { pic(Self.CROWNART, div(s[Self.KX], 100) - 11, div(s[Self.KY], 100) - 8 - div(tick, 8) % 2, 2, false); }
      for k in stride(from: 0, to: 2, by: 1) {
        let p = s[Self.CY] <= s[Self.CY + 1] ? k : 1 - k
        let x = div(s[Self.CX + p], 100)
        let y = div(s[Self.CY + p], 100)
        let moving = held(p, Self.LEFT) || held(p, Self.RIGHT) || held(p, Self.UP) || held(p, Self.DOWN)
        rect(x - 12, y + 7, 24, 3, tint(p))
        if (s[Self.DASH + p] > 0) {
          for i in stride(from: 1, to: 4, by: 1) { rect(x - s[Self.FACEX + p] * i * 9 - 3, y - s[Self.FACEY + p] * i * 9 - 3, 6, 6, 0xf7ecd6); }
        }
        pet(p, s[Self.REST + p] > 0 ? 4 : s[Self.DASH + p] > 0 ? 3 : gait(moving), x, y + 9, 2, s[Self.FACEX + p] > 0)
        if (s[Self.CROWNED] == p + 1) {
          pic(Self.CROWNART, x - 11, y - 30, 2, false)
          if (s[Self.GUARD] > 0 && div(tick, 3) % 2 == 0) { rect(x - 16, y - 12, 2, 18, Self.WHITE); rect(x + 14, y - 12, 2, 18, Self.WHITE); }
        }
      }
    }
    func raceDraw() {
      for row in stride(from: 0, to: 2, by: 1) {
        let p = row == 1 ? me : 1 - me
        let top = row == 1 ? 104 : 22
        let floor = top + 60
        let from = div(s[Self.DIST + p], 100) - 70
        rect(0, top, Self.W, 62, row == 1 ? 0xdcebf5 : 0xe4eee6)
        for i in stride(from: 0, to: 8, by: 1) {
          let w = i * 48 - ((from % 48 + 48) % 48)
          box(w, top + 6, 34, 24, 0xc4def0, 0xa9bcc4)
        }
        rect(0, floor, Self.W, 14, Self.WOOD)
        rect(0, floor, Self.W, 2, Self.INK)
        let flag = Self.COURSE - from
        if (flag < Self.W + 20) {
          for i in stride(from: 0, to: 10, by: 1) { rect(flag + i % 2 * 5, top + 2 + i * 6, 5, 6, Self.INK); rect(flag + 5 - i % 2 * 5, top + 2 + i * 6, 5, 6, Self.WHITE); }
        }
        for i in stride(from: 0, to: Self.BLOCKS, by: 1) {
          let x = s[Self.BLOCK + i] - from
          if (x > -30 && x < Self.W + 30) {
            if (s[Self.BLOCKKIND + i] == 0) { pic(Self.CASEART, x - 6, floor - 11, 1, false); } else {
              box(x - 3, top, 14, floor - top - 16, 0xa9d3ee, Self.INK)
              for k in stride(from: 0, to: 6, by: 1) { rect(x - 2, top + 4 + k * 7, k % 2 == 0 ? 6 : 4, 1, Self.INK); }
            }
          }
        }
        let air = 20 - s[Self.AIR + p]
        let up = s[Self.AIR + p] > 0 ? div(air * (20 - air) * 34, 100) : 0
        rect(60, floor - 1, 20, 2, Self.DARKWOOD)
        pet(p, s[Self.TRIP + p] > 0 || s[Self.SLIDE + p] > 0 ? 4 : s[Self.AIR + p] > 0 ? 3 : gait(true), 70, floor + 1 - up, 2, true)
        if (s[Self.TRIP + p] > 0) { text("꽈당!", 70, top + 14, Self.REDC, 1, 1); }
        if (s[Self.PACE + p] > 400 && s[Self.TRIP + p] == 0) { for i in stride(from: 0, to: 3, by: 1) { rect(30 - i * 6, floor - 8 - i * 7, 14, 2, Self.WHITE); } }
      }
      box(60, 97, 200, 8, Self.CARD, Self.INK)
      for k in stride(from: 0, to: 2, by: 1) {
        let p = k == 0 ? 1 - me : me
        rect(61 + div(min(Self.COURSE, div(s[Self.DIST + p], 100)) * 192, Self.COURSE), 95, 6, 12, Self.INK)
        rect(62 + div(min(Self.COURSE, div(s[Self.DIST + p], 100)) * 192, Self.COURSE), 96, 4, 10, tint(p))
      }
    }
    func chalkDraw() {
      rect(0, 21, Self.W, 159, 0x2c574b)
      for i in stride(from: 1, to: 8, by: 1) { rect(i * 40, 21, 1, 159, 0x33604f); }
      for y in stride(from: 0, to: Self.CH, by: 1) {
        for x in stride(from: 0, to: Self.CW, by: 1) {
          let c = s[Self.BOARD + y * Self.CW + x]
          if (c > 0) { rect(x * 5, 20 + y * 5, 5, 5, tint(c - 1)); rect(x * 5 + 1, 21 + y * 5, 2, 2, Self.WHITE); }
        }
      }
      for p in stride(from: 0, to: 2, by: 1) {
        let x = s[Self.HX + p] * 5 + 2
        let y = 20 + s[Self.HY + p] * 5 + 2
        let hit = (s[Self.CRASH] & (p + 1)) != 0
        pet(p, hit ? 4 : gait(s[Self.PAUSE] == 0), x, y + 7, 1, s[Self.DIR + p] == 1)
        if (hit) { text("쿵!", x, max(24, y - 20), Self.WHITE, 1, 1); }
        if (s[Self.RUB + p] > 0) { pic(Self.ERASERART, p == 0 ? 4 : Self.W - 14, 172, 1, false); }
      }
      if (s[Self.PAUSE] > 0 && s[Self.CRASH] == 3) { text("동시에 쿵! 무득점", 160, 90, Self.WHITE, 1, 1); }
    }
    func pageDraw() {
      rect(0, 21, Self.W, 159, 0xf4ead2)
      for i in stride(from: 0, to: 9, by: 1) { rect(0, 30 + (i * 20 - div(s[Self.SCROLL], 200) % 20 + 20) % 180, Self.W, 1, 0xe3d6b8); }
      rect(159, 21, 2, 159, 0xe3d6b8)
      for r in stride(from: 0, to: Self.ROWS, by: 1) {
        let y = 20 + r * 30 - div(s[Self.SCROLL], 100)
        if (y > 16 && y < Self.H) {
          for k in stride(from: 0, to: 5, by: 1) {
            let kind = s[Self.PAGE + r * 5 + k]
            let old = s[Self.CREAK + r * 5 + k]
            if (kind == 1) { box(k * 64 + 3, y, 58, 6, Self.BLUE, Self.INK); rect(k * 64 + 5, y + 1, 54, 1, 0x86b2de); }
            if (kind == 2 && (old < 22 || div(old, 3) % 2 == 0)) {
              box(k * 64 + 3, y, 58, 5, old > 0 ? 0xf0a04b : 0xe8c88f, Self.INK)
              line(k * 64 + 20, y, k * 64 + 24, y + 4, 1, Self.INK)
              line(k * 64 + 40, y + 4, k * 64 + 43, y, 1, Self.INK)
            }
          }
        }
      }
      for k in stride(from: 0, to: 2, by: 1) {
        let p = k == 0 ? 1 - me : me
        let y = 20 + div(s[Self.PY + p] - s[Self.SCROLL], 100)
        let moving = held(p, Self.LEFT) || held(p, Self.RIGHT)
        if (s[Self.PSAFE + p] == 0 || div(tick, 3) % 2 == 0) { pet(p, s[Self.PROW + p] == 0 ? 3 : gait(moving), div(s[Self.PX + p], 100), y + 1, 2, held(p, Self.RIGHT)); }
        rect(div(s[Self.PX + p], 100) - 5, y - 26, 10, 2, tint(p))
      }
      rect(0, 21, Self.W, 5, 0x8c4a3a)
      for i in stride(from: 0, to: 20, by: 1) { rect(i * 16, 26, 8, 3, 0x8c4a3a); }
      rect(0, 177, Self.W, 3, 0x6d5a45)
    }
    func fishDraw() {
      rect(0, 21, Self.W, 32, 0xe7d8bd)
      box(4, 52, 312, 126, 0xcfe4ea, Self.INK)
      rect(5, 53, 310, 6, 0xe3f1f4)
      rect(5, 160, 310, 17, 0xbcd6de)
      for i in stride(from: 0, to: Self.ITEMS, by: 1) {
        let o = Self.ITEM + i * 4
        if (s[o + 3] == 0 || (s[o + 3] > 0 && s[o + 3] < 15)) {
          if (s[o + 2] == 2) { pic(Self.CLAMPART, s[o] - 6, s[o + 1] - 5, 1, false); } else { pic(Self.CLIPART, s[o] - 3, s[o + 1] - 5, 1, false); }
        }
      }
      for p in stride(from: 0, to: 2, by: 1) {
        let ax = p == 0 ? 105 : 215
        let x = div(hookX(p), 100)
        let y = div(hookY(p), 100)
        pet(p, s[Self.FMODE + p] == 0 ? 0 : 3, p == 0 ? 72 : 248, 52, 2, p == 0)
        box(p == 0 ? 86 : 212, 38, 22, 5, Self.WOOD, Self.INK)
        line(ax, 40, x, y - 4, 1, Self.INK)
        let load = s[Self.LOAD + p]
        if (load > 0) {
          if (s[Self.ITEM + load * 4 - 2] == 2) { pic(Self.CLAMPART, x - 6, y + 3, 1, false); } else { pic(Self.CLIPART, x - 3, y + 3, 1, false); }
        }
        box(x - 5, y - 4, 10, 6, Self.REDC, Self.INK)
        rect(x - 4, y + 1, 3, 3, 0xcfd3d6)
        rect(x + 1, y + 1, 3, 3, 0xcfd3d6)
        rect(x - 5, y - 6, 10, 2, tint(p))
        if (s[Self.MISS + p] > 0) { text("같이 잡아서 놓쳤다!", 160, 62, Self.REDC, 1, 1); }
      }
    }
    func landDraw() {
      rect(0, 20, Self.W, 160, 0xf1e6cf)
      for y in stride(from: 0, to: Self.LH, by: 1) {
        for x in stride(from: 0, to: Self.LW, by: 1) {
          let i = y * Self.LW + x
          let land = s[Self.LAND + i]
          let path = s[Self.PATH + i]
          if (land > 0) { rect(x * 8, 20 + y * 8, 8, 8, land == me + 1 ? ((x + y) % 2 == 0 ? 0xffe08a : 0xffd970) : ((x + y) % 2 == 0 ? 0xb9dcf5 : 0xa9d3ee)); } else if ((x + y) % 2 == 0) { rect(x * 8, 20 + y * 8, 8, 8, 0xeadcc0); }
          if (path > 0) { rect(x * 8 + 2, 22 + y * 8, 4, 4, path == me + 1 ? 0xe8913a : Self.BLUE); }
        }
      }
      for k in stride(from: 0, to: 2, by: 1) {
        let p = k == 0 ? 1 - me : me
        let x = s[Self.HX + p] * 8 + 4
        let y = 28 + s[Self.HY + p] * 8
        pet(p, s[Self.LCUT + p] > 0 ? 4 : gait(s[Self.DIR + p] < 4), x, y + 1, 1, s[Self.DIR + p] == 1)
        if (s[Self.LCUT + p] > 0) { text("선이 끊겼다!", clamp(x, 40, 280), max(24, y - 26), Self.REDC, 1, 0); }
      }
    }
    /** 고르는 시간이 얼마나 남았는지. */
    func pickBar(_ now: Int, _ length: Int, _ choose: Int, _ y: Int) {
      let left = max(0, choose - now % length)
      box(110, y, 100, 6, Self.CARD, Self.INK)
      rect(111, y + 1, div(left * 98, choose), 4, left < 15 ? Self.REDC : Self.GOLD)
    }
    func snackDraw(_ now: Int) {
      rect(0, 21, Self.W, 159, 0xf2dfc4)
      rect(0, 134, Self.W, 46, Self.WOOD)
      rect(0, 134, Self.W, 2, Self.INK)
      for i in stride(from: 0, to: 16, by: 1) { rect(i * 20, 21, 10, 12, Self.REDC); rect(i * 20 + 10, 21, 10, 12, Self.WHITE); }
      let shown = tick % 90 > 66
      for i in stride(from: 0, to: 3, by: 1) {
        let x = 78 + i * 82
        let picked = u[Self.UPICK] == i + 1 && !shown
        if (picked) { box(x - 37, 56, 74, 80, 0xffe8a6, Self.INK); }
        let count = s[Self.BASKET + i]
        for k in stride(from: 0, to: min(9, count), by: 1) { pic(Self.BREADART, x - 27 + k % 3 * 18, 102 - div(k, 3) * 13, 2, false); }
        box(x - 30, 112, 60, 22, 0xd8a86a, Self.INK)
        for k in stride(from: 0, to: 7, by: 1) { rect(x - 26 + k * 8, 114, 1, 18, Self.DARKWOOD); }
        text(str(count) + "개", x, 116, Self.INK, 1, 1)
        text(str(i + 1), x, 138, picked ? Self.INK : Self.WHITE, 1, 1)
      }
      for p in stride(from: 0, to: 2, by: 1) {
        let pick = shown ? s[Self.PICK + p] : 0
        let side = p == me ? -1 : 1
        pet(p, shown && s[Self.GAIN + p] > 0 ? 3 : shown ? 4 : 0, pick > 0 ? 78 + (pick - 1) * 82 + side * 14 : 160 + side * 142, pick > 0 ? 172 : 176, 2, p == me)
        if (shown) { text(pick == 0 ? "못 골랐어요" : s[Self.GAIN + p] > 0 ? "+" + str(s[Self.GAIN + p]) : "빈손!", pick > 0 ? 78 + (pick - 1) * 82 + side * 16 : 160 + side * 120, pick > 0 ? 40 : 100, s[Self.GAIN + p] > 0 ? Self.BLUE : Self.REDC, 1, 1); }
      }
      if (!shown) { pickBar(now, 90, 66, 44); }
      text(str(min(6, div(now, 90) + 1)) + "/6", 8, 36, Self.INK, 0, 0)
    }
    func comicDraw() {
      let reader = comicReader()
      let watcher = 1 - reader
      rect(0, 21, Self.W, 159, 0xe9e2cf)
      box(150, 32, 150, 70, Self.CHALK, Self.DARKWOOD)
      rect(160, 44, 60, 2, 0x7fa294)
      rect(160, 54, 84, 2, 0x7fa294)
      rect(160, 64, 44, 2, 0x7fa294)
      rect(0, 146, Self.W, 34, 0xd9bd8b)
      let looking = s[Self.LOOK] > 0
      let lead = looking && s[Self.LOOK] > Self.STARE
      let staring = looking && !lead && s[Self.REAL] == 1
      let sway = lead ? (div(tick, 3) % 2 == 0 ? 3 : -3) : 0
      // 단속자는 칠판을 보고 있다가 어깨를 들썩이고, 진짜일 때만 돌아봅니다.
      if (staring) {
        for i in stride(from: 0, to: 9, by: 1) { rect(214 - i * 14, 124 - i, 14, 4 + i * 4, 0xfff1b8); }
        pet(watcher, 0, 236, 148, 3, false)
        text("!", 236, 92, Self.REDC, 1, 1)
      } else {
        pet(watcher, 1, 236 + sway, 148, 3, true)
        if (lead) { text("?", 236, 92, Self.INK, 1, 1); }
      }
      let reading = held(reader, Self.SPACE) && s[Self.CAUGHT] == 0
      box(34, 134, 92, 14, Self.WOOD, Self.INK)
      rect(42, 148, 8, 11, Self.DARKWOOD)
      rect(110, 148, 8, 11, Self.DARKWOOD)
      pet(reader, s[Self.CAUGHT] > 0 ? 4 : reading ? 3 : 0, 80, 136, 3, true)
      if (reading) { pic(Self.COMICART, 65, 122, 2, div(tick, 8) % 2 == 0); } else { box(70, 128, 24, 7, Self.REDC, Self.INK); }
      if (s[Self.CAUGHT] > 0) { text("들켰다! 두 쪽 잃음", 80, 74, Self.REDC, 1, 1); }
      for i in stride(from: 0, to: 3, by: 1) { box(152 + i * 12, 108, 10, 8, i < s[Self.LOOKS] ? Self.REDC : 0xd9d2c0, Self.INK); }
      if (me == reader) {
        text("내 차례: 스페이스를 누르는 동안 읽어요", 160, 162, Self.INK, 1, 0)
      } else {
        text("클릭: 돌아보기 " + str(s[Self.LOOKS]) + "번", 116, 162, Self.INK, 1, 0)
        box(222, 154, 92, 22, s[Self.FAKES] > 0 ? 0xffe8a6 : 0xd9d2c0, Self.INK)
        text("어깨짓 (속임수) " + str(s[Self.FAKES]), 268, 160, Self.INK, 1, 0)
      }
      text(tick < 450 ? "앞 차례" : "뒤 차례", 8, 24, Self.INK, 0, 0)
    }
    func cleanDraw(_ now: Int) {
      rect(0, 21, Self.W, 159, 0xdfe5df)
      let shown = tick % 60 > 42
      for i in stride(from: 0, to: 3, by: 1) {
        let y = 28 + i * 40
        let at = s[Self.DUST + i]
        let mine = u[Self.UPICK] == i + 1 && !shown
        box(30, y, 260, 36, at == 2 ? (me == 0 ? 0xffe08a : 0xb9dcf5) : at == -2 ? (me == 1 ? 0xffe08a : 0xb9dcf5) : mine ? 0xfff1c4 : 0xf4efe2, mine ? 0xe8913a : Self.INK)
        for k in stride(from: 0, to: 5, by: 1) { rect(159 + (k - 2) * 52, y + 2, 2, 32, k == 2 ? 0x9a9a90 : 0xd3ccb8); }
        text(str(i + 1), Self.MIRROR[game] == 1 && me == 1 ? Self.W - 14 : 14, y + 11, mine ? Self.REDC : Self.INK, 1, 1)
        if (abs(at) < 2) { pic(Self.DUSTART, 144 + at * 52, y + 12, 2, false); } else { text("깨끗!", 160 + (at > 0 ? 60 : -60), y + 10, (at == 2) == (me == 0) ? Self.BLUE : Self.REDC, 1, 1); }
      }
      for p in stride(from: 0, to: 2, by: 1) {
        let pick = shown ? s[Self.CPICK + p] : 0
        let lane = pick % 4
        let x = p == 0 ? 44 : 276
        if (lane > 0) {
          let y = 28 + (lane - 1) * 40
          let step = min(24, (tick % 60 - 42) * 3)
          pet(p, 3, p == 0 ? x + step : x - step, y + 34, 2, p == 0)
          if (pick >= 4) { pic(Self.MOPART, p == 0 ? x + step + 14 : x - step - 30, y + 10, 2, p == 1); } else { pic(Self.BROOMART, p == 0 ? x + step + 14 : x - step - 32, y + 10, 2, p == 1); }
        } else {
          pet(p, 0, p == 0 ? 24 : 296, 176, 2, p == 0)
        }
      }
      box(112, 152, 96, 20, s[Self.MOP + me] == 0 ? 0xd9d2c0 : u[Self.UMOP] == 1 ? Self.GOLD : Self.CARD, Self.INK)
      text(s[Self.MOP + me] == 0 ? "대걸레 다 씀" : u[Self.UMOP] == 1 ? "대걸레 준비!" : "대걸레 (스페이스)", 160, 156, Self.INK, 1, 0)
      if (!shown) { pickBar(now, 60, 42, 173); }
    }
    func thing(_ i: Int, _ x: Int, _ y: Int, _ scale: Int) {
      if (i == 0) { pic(Self.PENCILART, x, y, scale, false); }
      if (i == 1) { pic(Self.ERASERART, x + scale, y + 4 * scale, scale, false); }
      if (i == 2) { pic(Self.RULERART, x, y, scale, false); }
      if (i == 3) { pic(Self.SCISSORSART, x, y, scale, false); }
      if (i == 4) { pic(Self.GLUEART, x, y, scale, false); }
      if (i == 5) { pic(Self.TAPEART, x, y, scale, false); }
      if (i == 6) { pic(Self.CUPART, x, y, scale, false); }
      if (i == 7) { pic(Self.STAPLERART, x, y, scale, false); }
    }
    func memoryDraw(_ now: Int) {
      rect(0, 21, Self.W, 159, 0xe7d8bd)
      box(38, 32, 244, 106, Self.WOOD, Self.INK)
      let looking = now < Self.VIEW
      let done = tick > 585
      var answer = s[Self.ANSWER + me] // 채점할 때는 낸 답을 보입니다: 다시 들어와 놓던 자리가 비어 있어도 같습니다.
      for k in stride(from: 0, to: 10, by: 1) {
        let x = memoryCellX(k)
        let y = memoryCellY(k)
        let over = !looking && mouseX >= x && mouseX < x + 44 && mouseY >= y && mouseY < y + 44
        box(x, y, 44, 44, over && u[Self.UHAND] > 0 ? 0xffe8a6 : 0xf3e4c6, Self.DARKWOOD)
      }
      for i in stride(from: 0, to: Self.THINGS, by: 1) {
        let spot = s[Self.SPOT + i]
        if (looking) { thing(i, memoryCellX(spot) + 10, memoryCellY(spot) + 10, 2); } else {
          let at = (done ? answer % 11 : u[Self.UPLACE + i]) - 1
          answer = div(answer, 11)
          if (at >= 0) {
            if (done) { box(memoryCellX(at), memoryCellY(at), 44, 44, at == spot ? 0xcfe8c4 : 0xf5c6bf, Self.INK); }
            thing(i, memoryCellX(at) + 10, memoryCellY(at) + 10, 2)
          } else {
            box(24 + i * 34, 144, 32, 30, u[Self.UHAND] == i + 1 ? Self.GOLD : Self.CARD, Self.INK)
            thing(i, 28 + i * 34, 147, 2)
          }
        }
      }
      if (looking) { text("자리를 외우세요! " + str(div(Self.VIEW - now + 29, 30)), 160, 150, Self.INK, 1, 1); }
      if (done) { text("나 " + str(s[me]) + "개 · 상대 " + str(s[1 - me]) + "개", 160, 150, Self.INK, 1, 1); }
    }
    func planeDraw(_ now: Int) {
      let turn = min(2, div(tick, 240))
      rect(0, 21, Self.W, 135, 0xcfe7f5)
      rect(0, 21, Self.W, 30, 0xb9dcf0)
      for i in stride(from: 0, to: 3, by: 1) { rect(60 + i * 96, 38 + i % 2 * 12, 26, 6, Self.WHITE); rect(66 + i * 96, 34 + i % 2 * 12, 14, 4, Self.WHITE); }
      rect(0, 156, Self.W, 24, 0xe8dcc6)
      rect(0, 156, Self.W, 2, Self.INK)
      box(0, 146, 44, 12, Self.WOOD, Self.INK)
      let w = s[Self.WIND + turn]
      text("바람", 128, 26, Self.INK, 2, 0)
      for i in stride(from: 0, to: abs(w), by: 1) {
        let x = w > 0 ? 136 + i * 14 : 180 - i * 14
        line(x, 33, x + 8, 33, 2, Self.BLUE)
        line(w > 0 ? x + 8 : x, 33, x + 4, 29, 2, Self.BLUE)
        line(w > 0 ? x + 8 : x, 33, x + 4, 37, 2, Self.BLUE)
      }
      let t = div(planeTarget(min(tick, duration - 1)), 100)
      box(t - 14, 154, 28, 5, Self.REDC, Self.INK)
      rect(t - 5, 155, 10, 3, Self.WHITE)
      rect(t, 138, 1, 16, Self.INK)
      rect(t + 1, 138, 9, 6, Self.GOLD)
      for p in stride(from: 0, to: 2, by: 1) {
        if (s[Self.FLY + p] == 1 || s[Self.FLY + p] == 2) {
          var x = 2600
          var y = Self.TOSS
          var vx = s[Self.SENT + p] % 128 * 5
          var vy = div(s[Self.SENT + p], 128) * -4
          var n = 0
          while (y < Self.SILL && n <= tick - sealTick(turn)) {
            vx += w
            vy += 14
            x += vx
            y += vy
            n += 1
            if (n % 3 == 0) { rect(div(x, 100), div(y, 100), 2, 2, tint(p)); }
          }
          pic(Self.PLANEART, div(s[Self.AX + p], 100) - 12, div(s[Self.AY + p], 100) - 12, 2, false)
          rect(div(s[Self.AX + p], 100) - 6, div(s[Self.AY + p], 100) + 2, 12, 2, tint(p))
        }
        if (s[Self.FLY + p] == 2) { text((p == me ? "나 " : "상대 ") + str(div(s[Self.OFF + p], 100)) + "칸", p == me ? 60 : 260, 162, p == me ? Self.INK : Self.BLUE, 1, 0); }
        if (s[Self.FLY + p] == 3) { text(p == me ? "던지지 못했어요" : "상대가 못 던졌어요", p == me ? 60 : 260, 162, Self.REDC, 1, 0); }
      }
      if (now % 240 < 150) {
        pic(Self.PLANEART, 14, 105, 2, false)
        let aim = u[Self.UDRAG] == 1 ? planeAim(mouseX, mouseY) : u[Self.UAIM]
        if (aim > 0) {
          let ax = aim % 128
          let ay = div(aim, 128)
          line(26, 117, 26 + div(ax * 2, 3), 117 - div(ay * 2, 3), 2, u[Self.UDRAG] == 1 ? 0xe8913a : Self.INK)
          box(24 + div(ax * 2, 3), 115 - div(ay * 2, 3), 6, 6, Self.GOLD, Self.INK)
        }
        pickBar(now, 240, 150, 170)
      }
      pet(me, now % 240 >= 150 && now % 240 < 170 ? 3 : 0, 22, 147, 2, true)
      text(str(turn + 1) + "/3", 8, 24, Self.INK, 0, 0)
    }
    func posterDraw() {
      rect(0, 21, Self.W, 159, 0xcdb99a)
      for k in stride(from: 0, to: 2, by: 1) {
        let p = k == 0 ? me : 1 - me
        let left = k == 0 ? 16 : 176
        rect(left - 2, 34, 134, 132, 0xb29d7c)
        box(left - 4, 30, 136, 134, Self.WHITE, Self.INK)
        rect(left + 8, 40, 112, 10, 0xf7c9a9)
        box(left + 36, 74, 56, 40, 0xd9ecf6, 0xb8cdd8)
        rect(left + 14, 128, 100, 3, 0xe4dccb)
        rect(left + 14, 136, 76, 3, 0xe4dccb)
        for i in stride(from: 0, to: 100, by: 1) {
          let x = left + s[Self.TEAR + i * 2]
          let y = 34 + s[Self.TEAR + i * 2 + 1]
          rect(x - 1, y, 3, 2, 0x7a6350)
        }
        for i in stride(from: 0, to: s[Self.STRIPS + p], by: 1) {
          let o = Self.STRIP + p * 48 + i * 4
          line(left + s[o], 34 + s[o + 1], left + s[o + 2], 34 + s[o + 3], 9, k == 0 ? 0xf5df8f : 0xb9dcf0)
        }
        for i in stride(from: 0, to: 100, by: 1) {
          if ((s[Self.COVER + i] & (p + 1)) != 0) { rect(left + s[Self.TEAR + i * 2], 34 + s[Self.TEAR + i * 2 + 1], 1, 1, 0xc9a24b); }
        }
        for i in stride(from: 0, to: Self.WORDS, by: 1) {
          let x = left + s[Self.WORD + i * 2]
          let y = 34 + s[Self.WORD + i * 2 + 1]
          let hidden = posterHidden(p, i)
          if (hidden) { box(x - 8, y - 8, 16, 16, 0xf5c6bf, Self.REDC); }
          text(Self.LETTERS[i], x, y - 7, hidden ? Self.REDC : Self.INK, 1, 0)
        }
        box(left - 4, 167, 136, 12, Self.CARD, Self.INK)
        rect(left - 3, 168, div(s[Self.TAPE + p] * 134, Self.TAPES), 10, k == 0 ? Self.GOLD : Self.THEIRS)
        text("남은 테이프", left + 64, 168, Self.INK, 1, 0)
      }
      if (u[Self.UDRAG] == 1) {
        let end = posterEnd(mouseX, mouseY)
        line(16 + u[Self.UX0], 34 + u[Self.UY0], 16 + end % 128, 34 + div(end, 128), 9, 0xfff1b8)
        line(16 + u[Self.UX0], 34 + u[Self.UY0], 16 + end % 128, 34 + div(end, 128), 1, Self.INK)
      }
    }
    static let LETTERS: [String] = ["우", "리", "반", "도", "서", "관", "날"]
    /** 목도리: 0 민무늬, 1 줄무늬, 2 방울무늬. 색뿐 아니라 무늬로도 구별됩니다. */
    func scarf(_ kind: Int, _ x: Int, _ y: Int, _ scale: Int) {
      let cloth = kind == 0 ? Self.REDC : kind == 1 ? Self.BLUE : Self.GREEN
      rect(x - 6 * scale, y, 12 * scale, 2 * scale, cloth)
      rect(x + 2 * scale, y + 2 * scale, 3 * scale, 3 * scale, cloth)
      for i in stride(from: 0, to: 3, by: 1) {
        if (kind == 1) { rect(x + (i * 4 - 5) * scale, y, scale, 2 * scale, Self.WHITE); }
        if (kind == 2) { rect(x + (i * 4 - 5) * scale, y + scale * (i % 2), scale, scale, Self.GOLD); }
      }
    }
    func rollDraw(_ now: Int) {
      let turn = min(2, div(tick, 240))
      let at = tick % 240
      let mine = s[Self.CLASS + turn]
      rect(0, 21, Self.W, 159, 0xe6eee4)
      rect(0, 136, Self.W, 44, 0xd9bd8b)
      rect(0, 136, Self.W, 2, Self.INK)
      box(236, 56, 70, 82, 0xb5815a, Self.INK)
      box(244, 64, 54, 74, 0x6d5a45, Self.INK)
      text("우리 반", 271, 42, Self.INK, 1, 1)
      for i in stride(from: 0, to: Self.WALKERS, by: 1) {
        let o = Self.WALK + (turn * Self.WALKERS + i) * 3
        let gone = at - s[o]
        if (gone >= 0 && gone < 45 && tick < duration) {
          let into = s[o + 1] == 1
          let x = into ? 10 + gone * 6 : 274 - gone * 6
          pet(i % 2, 1 + div(gone, 4) % 2, x, 138 + i % 3 * 8, 2, into)
          scarf(s[o + 2], x, 129 + i % 3 * 8, 2)
        }
      }
      box(8, 44, 86, 48, Self.CARD, Self.INK)
      text("우리 반 목도리", 51, 48, Self.INK, 1, 0)
      scarf(mine, 51, 68, 3)
      box(116, 44, 96, 48, Self.GOLD, Self.INK)
      if (at < 30) { text("처음 " + str(s[Self.FIRST + turn]) + "마리", 164, 60, Self.INK, 1, 1); } else if (at > 216) {
        text("정답 " + str(s[Self.RIGHTS + turn]) + "마리", 164, 50, Self.REDC, 1, 1)
        text("나 " + str(s[Self.COUNTED + me]) + " · 상대 " + str(s[Self.COUNTED + 1 - me]), 164, 70, Self.INK, 1, 0)
      } else {
        text(str(u[Self.UCOUNT]) + "마리", 164, 60, Self.INK, 1, 1)
      }
      text(str(turn + 1) + "/3", 8, 24, Self.INK, 0, 0)
    }

    // ---- 종목 그림 ------------------------------------------------------------------------------------------------
    /** 목록에 쓰는 48 × 30칸 그림을 px의 왼쪽 위에 그립니다. */
    func icon(_ which: Int) {
      clear(Self.PAPER)
      let g = category(which)
      rect(0, 0, 48, 30, g == 0 ? 0xfbdcc4 : g == 1 ? 0xd7ebd3 : g == 2 ? 0xe5dcf3 : 0xd3e6f5)
      if (which == 0) { pic(Self.NOTEART, 6, 4, 2, false); pic(Self.NOTEART, 26, 13, 2, true); }
      if (which == 1) { pic(Self.BALLART, 4, 4, 2, false); box(30, 10, 5, 20, Self.REDC, Self.INK); }
      if (which == 2) { pic(Self.MAGNETART, 2, 5, 1, false); pic(Self.MAGNETART, 32, 5, 1, false); pic(Self.CASEART, 14, 15, 1, false); }
      if (which == 3) { pic(Self.CROWNART, 13, 7, 2, false); }
      if (which == 4) { pic(Self.CASEART, 4, 17, 1, false); box(32, 0, 8, 17, 0xa9d3ee, Self.INK); rect(0, 28, 48, 2, Self.INK); }
      if (which == 5) { rect(0, 0, 48, 30, Self.CHALK); line(4, 6, 24, 6, 3, Self.MINE); line(24, 6, 24, 22, 3, Self.MINE); line(44, 14, 32, 14, 3, Self.THEIRS); pic(Self.ERASERART, 30, 21, 1, false); }
      if (which == 6) { box(4, 6, 24, 5, Self.BLUE, Self.INK); box(22, 15, 22, 5, 0xe8c88f, Self.INK); box(6, 24, 20, 5, Self.BLUE, Self.INK); }
      if (which == 7) { line(24, 0, 16, 12, 1, Self.INK); box(11, 11, 10, 6, Self.REDC, Self.INK); pic(Self.CLIPART, 30, 16, 1, false); pic(Self.CLAMPART, 6, 19, 1, false); }
      if (which == 8) { rect(4, 4, 18, 14, 0xffd970); rect(28, 12, 16, 14, 0xa9d3ee); line(22, 10, 27, 10, 2, 0xe8913a); line(27, 10, 27, 4, 2, 0xe8913a); }
      if (which == 9) { for i in stride(from: 0, to: 3, by: 1) { box(2 + i * 15, 18, 14, 10, 0xd8a86a, Self.INK); pic(Self.BREADART, 4 + i * 15, 11, 1, false); } }
      if (which == 10) { pic(Self.COMICART, 9, 7, 2, false); }
      if (which == 11) { pic(Self.BROOMART, 4, 5, 2, false); pic(Self.DUSTART, 26, 18, 1, false); }
      if (which == 12) { thing(0, 4, 3, 1); thing(3, 20, 14, 1); thing(6, 33, 4, 1); }
      if (which == 13) { pic(Self.PLANEART, 6, 4, 2, false); box(30, 25, 14, 4, Self.REDC, Self.INK); }
      if (which == 14) { box(9, 2, 30, 26, Self.WHITE, Self.INK); line(16, 4, 30, 26, 2, 0x7a6350); line(14, 10, 30, 16, 5, 0xf5df8f); }
      if (which == 15) { scarf(0, 12, 4, 1); scarf(1, 32, 4, 1); scarf(2, 22, 16, 2); }
    }
    /** 그림이 두 플랫폼에서 같은지 견주는 값. */
    @discardableResult func inkDigest() -> Int {
      var h = 7
      for i in stride(from: 0, to: Self.W * Self.H, by: 1) { h = (h * 31 + px[i]) % 1000003; }
      return h
    }

    // ---- 두 기기 잇기 ---------------------------------------------------------------------------------------------
    // 서버의 duels/<대결>을 그대로 옮겨 담은 뒤, 그 내용만으로 지금 장면과 보낼 것을 정합니다. 그래서 앱을 다시 켜도 이어집니다.
    //   now                      지금 구간 번호 n
    //   seg/s<n>                 구간: k 몇 번째 경기, tick 이어 갈 틱, by 기다린 사람(1/2), at 멈춘 때, r0·r1 준비한 때
    //   in/s<n>/p<사람>/i<번호>   입력: 틱 + 1024 × 값
    //   beat/p<사람>              살아 있음: at, seg, tick 여기까지는 입력을 다 보냈음, n 그 구간에서 보낸 입력 수
    //   lock/m<k>/t<차례>/p<사람>  비공개 답을 냈다는 표시. 답은 duelSecrets에 있고 내 답을 낸 뒤에만 읽힙니다
    //   out/m<k>/p<사람>          경기 결과 × 확인값. 둘이 같아야 인정합니다
    //   final                    w 이긴 사람(0 보류), why 까닭, a·b 이긴 판 수
    // 두 사람이 준비하면 3초 뒤 시작합니다. 상대가 3초 넘게 조용하면 새 구간을 만들어 마지막으로 확인한 틱에서 멈추고 30초를 기다립니다.
    // 시각은 모두 대결을 만든 때부터 잰 밀리초(서버 시계)입니다.
    static let KINDS: [String] = ["now", "seg", "in", "beat", "out", "lock", "final", "accept"]
    static let FIELDS: [String] = ["k", "tick", "by", "at", "r0", "r1", "seg", "n", "w", "why", "a", "b", "v", "dev"]
    static let FK: Int = 0
    static let FTICK: Int = 1
    static let FBY: Int = 2
    static let FAT: Int = 3
    static let FREADY: Int = 4
    static let FSEG: Int = 6
    static let FCOUNT: Int = 7
    static let FW: Int = 8
    static let FWHY: Int = 9
    static let FWINSA: Int = 10
    static let PLAYED: Int = 1
    static let QUIT: Int = 2
    static let GONE: Int = 3
    static let CANCEL: Int = 4
    static let CLASH: Int = 5
    static let BOTHGONE: Int = 6
    static let STAMP: String = "{\".sv\":\"timestamp\"}"
    static let PLUSONE: String = "{\".sv\":{\"increment\":1}}"
    static let COUNTDOWN: Int = 3000
    static let SILENT: Int = 3000
    static let WAIT: Int = 30000
    static let LAG: Int = 3
    static let SEGS: Int = 300
    static let MATCHES: Int = 64
    static let LOGS: Int = 9000

    var duelId: String = ""
    var hostId: String = ""
    var guestId: String = ""
    var best: Int = 1
    var order: [Int] = []
    var seriesSeed: Int = 1
    var accepted: Bool = false
    var nowSeg: Int = 0
    var sg: [Int] = []
    var bt: [Int] = []
    var ot: [Int] = []
    var lk: [Int] = []
    var fn: [Int] = []
    var logCount: Int = 0
    var logSeg: [Int] = []
    var logSide: [Int] = []
    var logSeq: [Int] = []
    var logTick: [Int] = []
    var logValue: [Int] = []
    var logSeen: Int = 0
    var loaded: Int = -1
    var loadedSeg: Int = -1
    var answers: [Int] = []
    var sealSent: [Int] = []
    var mySeq: Int = 0
    var mark: Int = 0
    var pendSeq: [Int] = []
    var pendTick: [Int] = []
    var pendValue: [Int] = []
    var pendState: [Int] = []// 0 보낼 것, 1 보내는 중, 2 서버가 받음, 3 버림
    var pendCount: Int = 0
    var settledCount: Int = 0
    var clash: Bool = false
    var wantReady: Bool = false
    var wantQuit: Bool = false
    var settledAt: Int = 0
    var beatAt: Int = 0
    var overBeat: Bool = false
    var heardAt: Int = 0
    var asked: Int = 0
    var askedWhat: Int = 0
    var message: Int = 0
    var messageKind: [Int] = []
    var messageFrom: [Int] = []
    var messageTo: [Int] = []
    var flying: Int = 0
    var body: String = ""

    func linkStart(_ id: String, _ host: String, _ guest: String, _ side: Int, _ rounds: Int, _ games: [Int], _ seed: Int) {
      duelId = id
      hostId = host
      guestId = guest
      best = rounds
      order = games
      seriesSeed = seed
      me = side
      loaded = -1
      loadedSeg = -1
      wantReady = false
      wantQuit = false
      message = 0
      messageKind = zeros(64)
      messageFrom = zeros(64)
      messageTo = zeros(64)
      flying = 0
      heardAt = 0
      beatAt = 0
      asked = 0
      askedWhat = 0
      answers = zeros(64)
      sealSent = zeros(64)
      pendCount = 0
      linkClear()
    }
    /** 서버가 전체 내용을 다시 보내기 직전에 부릅니다. */
    func linkClear() {
      accepted = false
      nowSeg = 0
      sg = zeros(Self.SEGS * 8)
      bt = zeros(16)
      ot = zeros(Self.MATCHES * 2)
      lk = zeros(Self.MATCHES * 64)
      fn = zeros(16)
      logCount = 0
      logSeen = 0
      if (logSeg.count == 0) {
        logSeg = zeros(Self.LOGS)
        logSide = zeros(Self.LOGS)
        logSeq = zeros(Self.LOGS)
        logTick = zeros(Self.LOGS)
        logValue = zeros(Self.LOGS)
      }
      settledCount = 0
      clash = false
      loadedSeg = -1
    }
    /** 서버의 값 하나. 경로의 이름은 KINDS·FIELDS의 번호로, s3·p0 같은 이름은 뒤의 수로 바꿔 넣습니다. */
    func put(_ kind: Int, _ a: Int, _ b: Int, _ c: Int, _ value: Int, _ at: Int) {
      if (kind == 0) { nowSeg = min(Self.SEGS - 2, value); }
      if (kind == 1 && a < Self.SEGS && b < 8) { sg[a * 8 + b] = value; }
      if (kind == 2 && b < 2) { logInput(a, b, c, value, at); }
      if (kind == 3 && a < 2 && b < 8) { bt[a * 8 + b] = value; }
      if (kind == 4 && a < Self.MATCHES && b < 2) { ot[a * 2 + b] = value + 1; }
      if (kind == 5 && a < Self.MATCHES && b < 32 && c < 2) { lk[a * 64 + b * 2 + c] = 1; }
      if (kind == 6 && a < 16) { fn[a] = value; }
      if (kind == 7) { accepted = true; }
    }
    func logInput(_ segment: Int, _ side: Int, _ seq: Int, _ value: Int, _ at: Int) {
      if (logCount >= Self.LOGS) { return; }
      for i in stride(from: 0, to: logCount, by: 1) {
        if (logSeq[i] == seq && logSide[i] == side && logSeg[i] == segment) { return; }
      }
      logSeg[logCount] = segment
      logSide[logCount] = side
      logSeq[logCount] = seq
      logTick[logCount] = at
      logValue[logCount] = value
      logCount += 1
    }
    /** 상대의 비공개 답을 읽어 왔을 때. */
    func reveal(_ match: Int, _ turn: Int, _ side: Int, _ value: Int) {
      if (match != loaded || turn >= 32) { return; }
      answers[turn * 2 + side] = value + 1
      unseal(side, turn, value)
    }
    /** 지금 읽어 와야 할 비공개 답: 차례 × 2 + 사람 + 1, 없으면 0. */
    @discardableResult func wanted() -> Int {
      if (loaded < 0) { return 0; }
      for t in stride(from: 0, to: 16, by: 1) {
        let at = loaded * 64 + t * 2
        if (lk[at + me] == 1 && answers[t * 2 + me] == 0) { return t * 2 + me + 1; }
        if (lk[at + me] == 1 && lk[at + 1 - me] == 1 && answers[t * 2 + 1 - me] == 0) { return t * 2 + 2 - me; }
      }
      return 0
    }

    // ---- 지금 장면 ------------------------------------------------------------------------------------------------
    @discardableResult func done() -> Bool { return fn[Self.FWHY] != 0; }
    @discardableResult func readyOf(_ side: Int) -> Int { return sg[nowSeg * 8 + Self.FREADY + side]; }
    /** 이 구간이 시작하는 때. 아직 둘 다 준비하지 않았으면 0입니다. */
    @discardableResult func startsAt() -> Int { return readyOf(0) > 0 && readyOf(1) > 0 ? max(readyOf(0), readyOf(1)) + Self.COUNTDOWN : 0; }
    /** 첫 카운트다운이 시작됐는지. 여기서부터 공부 시계를 멈추고, 나가면 기권입니다. */
    @discardableResult func begun() -> Bool { return nowSeg > 0 || startsAt() > 0; }
    @discardableResult func between() -> Bool { return settledCount > loaded; }
    /** 서버에서 받은 것을 정리합니다. 값이 바뀔 때마다 부릅니다. */
    func refresh(_ now: Int) {
      let match = sg[nowSeg * 8 + Self.FK]
      var results = zeros(Self.MATCHES)
      var n = 0
      clash = false
      while (n < Self.MATCHES && !clash && ot[n * 2] != 0 && ot[n * 2 + 1] != 0) {
        if (ot[n * 2] == ot[n * 2 + 1]) { results[n] = (ot[n * 2] - 1) % 4; n += 1; } else { clash = true; }
      }
      if (loaded != match) {
        series(order, best, seriesSeed, results, min(n, match))
        start(playing, matchSeed(seriesSeed, match), me)
        loaded = match
        loadedSeg = -1
        answers = zeros(64)
        sealSent = zeros(64)
        wantReady = false
        overBeat = false
      }
      if (n > settledCount) { settledAt = now; }
      settledCount = n
      series(order, best, seriesSeed, results, n)
      if (loadedSeg != nowSeg) { enterSegment(); } else if (logSeen < logCount) { takeLog(); }
    }
    /** 새 구간. 서버가 받은 입력만으로 멈춘 틱까지 다시 계산합니다. */
    func enterSegment() {
      loadedSeg = nowSeg
      pendCount = 0
      pendSeq = zeros(Self.INPUTS)
      pendTick = zeros(Self.INPUTS)
      pendValue = zeros(Self.INPUTS)
      pendState = zeros(Self.INPUTS)
      mySeq = 0
      mark = sg[nowSeg * 8 + Self.FTICK] - 1
      for i in stride(from: 0, to: logCount, by: 1) {
        if (logSeg[i] == nowSeg && logSide[i] == me) { mySeq = max(mySeq, logSeq[i] + 1); mark = max(mark, logTick[i]); }
      }
      overBeat = false
      rebuild()
      var turns = 0
      while (turns < 16 && lk[loaded * 64 + turns * 2 + me] == 1) { turns += 1; }
      if (nowSeg > 0 || logCount > 0) { uiResume(sg[nowSeg * 8 + Self.FTICK] - 1, max(turns, sealedTurns)); }
    }
    /** 이 입력이 살아 있는지: 같은 경기의 구간이고, 다음 구간이 잘라 낸 틱보다 앞이어야 합니다. */
    @discardableResult func alive(_ segment: Int, _ at: Int) -> Bool {
      if (sg[segment * 8 + Self.FK] != loaded || at < sg[segment * 8 + Self.FTICK]) { return false; }
      return segment >= nowSeg || at < sg[segment * 8 + 8 + Self.FTICK]
    }
    func rebuild() {
      forget()
      for i in stride(from: 0, to: logCount, by: 1) {
        if (logSeg[i] <= nowSeg && alive(logSeg[i], logTick[i])) { feed(logSide[i], logTick[i], logValue[i]); }
      }
      logSeen = logCount
      for i in stride(from: 0, to: pendCount, by: 1) {
        if (pendState[i] < 2) { feed(me, pendTick[i], pendValue[i]); }
      }
      for t in stride(from: 0, to: 32, by: 1) {
        if (answers[t * 2] != 0) { unseal(0, t, answers[t * 2] - 1); }
        if (answers[t * 2 + 1] != 0) { unseal(1, t, answers[t * 2 + 1] - 1); }
      }
      rewind(sg[nowSeg * 8 + Self.FTICK])
    }
    func takeLog() {
      while (logSeen < logCount) {
        let i = logSeen
        logSeen += 1
        if (logSeg[i] == nowSeg) {
          var mine = false
          if (logSide[i] == me) {
            for k in stride(from: 0, to: pendCount, by: 1) {
              if (pendSeq[k] == logSeq[i]) { pendState[k] = 2; mine = true; }
            }
          }
          if (!mine && alive(nowSeg, logTick[i])) { feed(logSide[i], logTick[i], logValue[i]); }
        }
      }
    }
    @discardableResult func tickAt(_ now: Int) -> Int {
      let from = startsAt()
      let at = sg[nowSeg * 8 + Self.FTICK]
      return from == 0 || now <= from ? at : at + div(min(60000, now - from) * 3, 100)
    }
    /** 내 신호가 3초 넘게 서버에 닿지 않았는지. */
    @discardableResult func offline(_ now: Int) -> Bool { return begun() && !done() && heardAt > 0 && now - heardAt > Self.SILENT; }
    /** 상대를 기다리는 중인지. */
    @discardableResult func holding() -> Bool { return sg[nowSeg * 8 + Self.FBY] == me + 1 && readyOf(1 - me) == 0; }
    /** 0 수락 대기, 1 준비, 2 카운트다운, 3 경기, 4 결과 확인 중, 5 판 결과, 6 상대 복귀 대기, 7 내 연결 끊김, 8 끝. */
    @discardableResult func phase(_ now: Int) -> Int {
      if (done()) { return 8; }
      if (!accepted) { return 0; }
      if (offline(now)) { return 7; }
      if (holding()) { return 6; }
      if (between()) { return 5; }
      let from = startsAt()
      if (from == 0) { return 1; }
      if (now < from) { return 2; }
      return s[Self.OVER] != 0 ? 4 : 3
    }
    /** 화면을 그릴 때마다 부릅니다. 내 조작을 받아 넣고 지금 틱까지 계산합니다. */
    func advance(_ now: Int) {
      if (loaded < 0) { return; }
      let what = phase(now)
      if (what == 3 || what == 4) {
        let at = tickAt(now)
        uiTick(at)
        for i in stride(from: 0, to: outCount, by: 1) {
          if (outTurn[i] > 0) {
            let t = outTurn[i] - 1
            if (answers[t * 2 + me] == 0 && lk[loaded * 64 + t * 2 + me] == 0) { answers[t * 2 + me] = outValue[i] + 1; unseal(me, t, outValue[i]); }
          } else if (pendCount < Self.INPUTS && s[Self.OVER] == 0) {
            let when = max(at + Self.LAG, mark + 1)
            if (when < duration) {
              pendSeq[pendCount] = mySeq
              pendTick[pendCount] = when
              pendValue[pendCount] = outValue[i]
              pendState[pendCount] = 0
              pendCount += 1
              mySeq += 1
              mark = when
              feed(me, when, outValue[i])
            }
          }
        }
        outCount = 0
        run(min(at, duration))
      } else {
        outCount = 0
      }
    }

    // ---- 보낼 것 --------------------------------------------------------------------------------------------------
    func add(_ path: String, _ value: String) {
      if (body != "") { body += ","; }
      body += "\""
      body += path
      body += "\":"
      body += value
    }
    @discardableResult func here(_ tail: String) -> String { return "duels/" + duelId + "/" + tail; }
    @discardableResult func quoted(_ what: String) -> String { return "\"" + what + "\""; }
    @discardableResult func segment(_ n: Int, _ field: String) -> String { return here("seg/s" + str(n) + "/") + field; }
    @discardableResult func mine(_ field: String) -> String { return field + str(me); }
    @discardableResult func post(_ kind: Int, _ from: Int, _ to: Int) -> String {
      message += 1
      messageKind[message % 64] = kind
      messageFrom[message % 64] = from
      messageTo[message % 64] = to
      flying += 1
      let text = "{" + body + "}"
      body = ""
      return text
    }
    /** 같은 요청을 1.5초 안에 되풀이하지 않습니다. 그 뒤에도 필요하면 다시 보냅니다. */
    @discardableResult func ask(_ what: Int, _ now: Int) -> Bool {
      if (askedWhat == what && now - asked < 1500) { return false; }
      askedWhat = what
      asked = now
      return true
    }
    /** 보낸 것의 답: 1 받음, 0 연결 실패, -1 서버가 거절. at은 보낸 때입니다. */
    func ack(_ id: Int, _ answer: Int, _ at: Int) {
      flying = max(0, flying - 1)
      let slot = id % 64
      if (answer == 1) { heardAt = max(heardAt, at); }
      if (messageKind[slot] == 1) {
        var dropped = false
        for i in stride(from: 0, to: pendCount, by: 1) {
          if (pendSeq[i] >= messageFrom[slot] && pendSeq[i] < messageTo[slot] && pendState[i] == 1) {
            if (answer == 1) { pendState[i] = 2; if (loadedSeg == nowSeg) { logInput(nowSeg, me, pendSeq[i], pendValue[i], pendTick[i]); logSeen = min(logSeen, logCount); } }
            if (answer == 0) { pendState[i] = 0; }
            if (answer < 0) { pendState[i] = 3; dropped = true; }
          }
        }
        // 서버가 받지 않은 입력은 상대에게도 없으므로 내 계산에서도 뺍니다.
        if (dropped) { rebuild(); emit(u[Self.UMASK], 0); }
      }
      if (messageKind[slot] == 2 && answer != 1) { sealSent[messageFrom[slot]] = 0; }
    }
    func finalBody(_ w: Int, _ why: Int) {
      var text = "{\"w\":" + str(w) + ",\"why\":"
      text += str(why) + ",\"at\":" + Self.STAMP
      text += ",\"a\":" + str(winsA)
      text += ",\"b\":" + str(winsB) + "}"
      add(here("final"), text)
      if (w > 0) {
        let won = w == 1 ? hostId : guestId
        let lost = w == 1 ? guestId : hostId
        let a = "duelScores/" + won + "/" + lost
        let b = "duelScores/" + lost + "/" + won
        add(a + "/w", Self.PLUSONE)
        add(a + "/id", quoted(duelId))
        add(b + "/l", Self.PLUSONE)
        add(b + "/id", quoted(duelId))
      }
      for i in stride(from: 0, to: 6, by: 1) { add(here(Self.KINDS[i]), "null"); }
      add("duelSecrets/" + duelId, "null")
    }
    /** 지금 서버에 보낼 것 하나(여러 경로를 한 번에 바꾸는 JSON). 없으면 빈 글입니다. 보낸 뒤 ack(message, …)를 부릅니다. */
    @discardableResult func poll(_ now: Int) -> String {
      if (done() || loaded < 0 || flying > 3) { return ""; }
      body = ""
      let peer = 1 - me
      let at = nowSeg * 8
      if (wantQuit) {
        if (!ask(1, now)) { return ""; }
        if (begun()) { finalBody(peer + 1, Self.QUIT); } else { finalBody(0, Self.CANCEL); }
        return post(3, 0, 0)
      }
      if (!accepted) { return ""; }
      let from = startsAt()
      let over = s[Self.OVER] != 0
      let quietPeer = now - bt[peer * 8 + Self.FAT]
      if (clash) {
        if (ask(2, now)) { finalBody(0, Self.CLASH); return post(3, 0, 0); }
        return ""
      }
      let lost = sg[at + Self.FBY]
      let late = lost > 0 && from == 0 && now - sg[at + Self.FAT] > Self.WAIT + 10000
      if (begun() && (late || (quietPeer > Self.WAIT && now - bt[me * 8 + Self.FAT] > Self.WAIT && (lost == 0 || from > 0)))) {
        // 둘 다 끊겨 누가 먼저 떠났는지 가릴 수 없으면 전적 없이 끝냅니다.
        if (ask(3, now)) { finalBody(0, Self.BOTHGONE); return post(3, 0, 0); }
        return ""
      }
      if (lost == peer + 1 && readyOf(me) == 0) {
        if (now - sg[at + Self.FAT] < Self.WAIT && ask(4, now)) {
          add(segment(nowSeg, mine("r")), Self.STAMP)
          addBeat(now)
          return post(3, 0, 0)
        }
        return ""
      }
      if (holding() && now - sg[at + Self.FAT] > Self.WAIT + 150) {
        if (ask(5, now)) { finalBody(me + 1, Self.GONE); return post(3, 0, 0); }
        return ""
      }
      if (between()) {
        if (playing < 0) {
          // 진 쪽이 결과를 확정합니다. 이긴 쪽은 상대가 사라졌을 때만 기다렸다가 확정합니다.
          let winner = winsA > winsB ? 0 : 1
          if (winner == peer) {
            if (ask(6, now)) { finalBody(winner + 1, Self.PLAYED); return post(3, 0, 0); }
            return ""
          }
        } else if (wantReady || now - settledAt > 10000) {
          if (ask(7, now)) {
            add(here("now"), str(nowSeg + 1))
            add(segment(nowSeg + 1, "k"), str(loaded + 1))
            add(segment(nowSeg + 1, "tick"), "0")
            add(segment(nowSeg + 1, mine("r")), Self.STAMP)
            addBeat(now)
            return post(3, 0, 0)
          }
          return ""
        }
      } else if (from == 0 && lost == 0 && readyOf(me) == 0 && (wantReady || (loaded > 0 && now - settledAt > 10000))) {
        if (ask(7, now)) {
          add(segment(nowSeg, mine("r")), Self.STAMP)
          addBeat(now)
          return post(3, 0, 0)
        }
      }
      if (over && !between() && ot[loaded * 2 + me] == 0 && agreed()) {
        if (ask(9, now)) {
          add(here("out/m" + str(loaded) + "/") + mine("p"), str(digest() * 4 + result()))
          addBeat(now)
          return post(3, 0, 0)
        }
      }
      // 상대가 조용하면 상대가 마지막으로 확인해 준 틱에서 멈춥니다. 내 신호는 살아 있어야 합니다.
      let patience = from > 0 && now > from && !over ? Self.SILENT + 400 : 8000
      if (begun() && !holding() && (!between() || playing < 0) && quietPeer > patience && heardAt > 0 && now - heardAt < 2500 && now - max(readyOf(0), readyOf(1)) > patience) {
        if (ask(10, now)) {
          let n = nowSeg + 1
          add(here("now"), str(n))
          add(segment(n, "k"), str(loaded))
          add(segment(n, "tick"), str(bt[peer * 8 + Self.FSEG] == nowSeg ? max(sg[at + Self.FTICK], bt[peer * 8 + Self.FTICK] + 1) : sg[at + Self.FTICK]))
          add(segment(n, "by"), str(me + 1))
          add(segment(n, "at"), Self.STAMP)
          add(segment(n, mine("r")), Self.STAMP)
          return post(3, 0, 0)
        }
      }
      for t in stride(from: 0, to: 16, by: 1) {
        if (answers[t * 2 + me] != 0 && sealSent[t] == 0 && lk[loaded * 64 + t * 2 + me] == 0) {
          sealSent[t] = 1
          let place = "m" + str(loaded) + "/t" + str(t) + "/"
          add("duelSecrets/" + duelId + "/" + place + mine("p"), str(answers[t * 2 + me] - 1))
          add(here("lock/") + place + mine("p"), "true")
          return post(2, t, 0)
        }
      }
      var first = -1
      var last = -1
      for i in stride(from: 0, to: pendCount, by: 1) {
        if (pendState[i] == 0) {
          if (first < 0) { first = pendSeq[i]; }
          last = pendSeq[i]
          pendState[i] = 1
          add(here("in/s" + str(nowSeg) + "/") + mine("p") + "/i" + str(pendSeq[i]), join(pendTick[i], pendValue[i]))
        }
      }
      let pace = from > 0 && !over && !between() ? 1000 : 2000
      let tell = over && !overBeat
      if (first >= 0 || tell || now - beatAt >= pace) {
        if (over) { overBeat = true; }
        addBeat(now)
        return post(1, first, last + 1)
      }
      return ""
    }
    func addBeat(_ now: Int) {
      beatAt = now
      var sent = 0
      for i in stride(from: 0, to: logCount, by: 1) {
        if (logSeg[i] == nowSeg && logSide[i] == me) { sent += 1; }
      }
      for i in stride(from: 0, to: pendCount, by: 1) {
        if (pendState[i] < 2) { sent += 1; }
      }
      // 앞으로 낼 입력은 모두 이 틱보다 뒤입니다.
      if (phase(now) == 3 || phase(now) == 4) { mark = max(mark, tickAt(now) + Self.LAG - 1); }
      var text = "{\"at\":" + Self.STAMP
      text += ",\"seg\":" + str(nowSeg)
      text += ",\"tick\":" + str(clamp(mark, 0, duration))
      text += ",\"n\":" + str(sent) + "}"
      add(here("beat/") + mine("p"), text)
    }
    /** 끝난 틱까지 두 사람의 입력이 모두 모였는지. */
    @discardableResult func agreed() -> Bool {
      let peer = 1 - me
      if (stale || bt[peer * 8 + Self.FSEG] != nowSeg || bt[peer * 8 + Self.FTICK] < tick - 1) { return false; }
      var got = 0
      for i in stride(from: 0, to: logCount, by: 1) {
        if (logSeg[i] == nowSeg && logSide[i] == peer) { got += 1; }
      }
      if (got < bt[peer * 8 + Self.FCOUNT]) { return false; }
      for i in stride(from: 0, to: pendCount, by: 1) {
        if (pendState[i] < 2 && pendTick[i] < tick) { return false; }
      }
      return true
    }

    // ---- 신청과 수락 ----------------------------------------------------------------------------------------------
    /** 신청: 대결을 만들고 상대의 방 스트림에 알립니다. */
    @discardableResult func inviteBody(_ room: String, _ device: String) -> String {
      body = ""
      var list = ""
      for i in stride(from: 0, to: best, by: 1) { list += (i > 0 ? "," : "") + str(order[i]); }
      add(here("meta/room"), quoted(room))
      add(here("meta/host"), quoted(hostId))
      add(here("meta/guest"), quoted(guestId))
      add(here("meta/hostDev"), quoted(device))
      add(here("meta/v"), str(Self.RULES))
      add(here("meta/seed"), str(seriesSeed))
      add(here("meta/best"), str(best))
      add(here("meta/order"), quoted(list))
      add(here("meta/at"), Self.STAMP)
      add(here("now"), "0")
      add(segment(0, "k"), "0")
      add(segment(0, "tick"), "0")
      var invite = "{\"from\":" + quoted(hostId)
      invite += ",\"id\":" + quoted(duelId)
      invite += ",\"at\":" + Self.STAMP + "}"
      add("rooms/" + room + "/duelInvites/" + guestId, invite)
      return "{" + body + "}"
    }
    @discardableResult func acceptBody(_ room: String, _ device: String) -> String {
      body = ""
      var text = "{\"dev\":" + quoted(device)
      text += ",\"v\":" + str(Self.RULES)
      text += ",\"at\":" + Self.STAMP + "}"
      add(here("accept"), text)
      add("rooms/" + room + "/duelInvites/" + guestId, "null")
      return "{" + body + "}"
    }
    /** 시작 전에 신청을 거두거나 거절합니다. 기록은 남지 않습니다. */
    @discardableResult func cancelBody(_ room: String) -> String {
      body = ""
      finalBody(0, Self.CANCEL)
      add("rooms/" + room + "/duelInvites/" + guestId, "null")
      return "{" + body + "}"
    }

    // ---- 연습 -----------------------------------------------------------------------------------------------------
    var solo: Bool = false
    var soloMask: Int = 0
    var soloTurn: Int = 0
    func soloStart(_ which: Int, _ seed: Int) {
      start(which, seed, 0)
      solo = true
      botSeed = max(1, seed % 2147483646)
      soloMask = 0
      soloTurn = 0
    }
    /** 연습 한 화면. now는 시작한 때부터의 밀리초이고 앞의 3초는 카운트다운입니다. */
    func soloTick(_ now: Int) {
      if (now < Self.COUNTDOWN) { return; }
      let goal = min(duration, div((now - Self.COUNTDOWN) * 3, 100))
      while (tick < goal && s[Self.OVER] == 0) {
        let at = tick
        uiTick(at)
        for i in stride(from: 0, to: outCount, by: 1) {
          if (outTurn[i] > 0) { unseal(0, outTurn[i] - 1, outValue[i]); } else { feed(0, at, outValue[i]); }
        }
        outCount = 0
        // 연습 상대는 셋 중 한 번만 조작해 느긋합니다.
        botMask = soloMask
        let v = at % 3 == 0 ? botInput(1, at) : -1
        soloMask = botMask
        if (v >= 0) { feed(1, at, v); }
        if (sealTick(soloTurn) == at) { unseal(1, soloTurn, botSeal(soloTurn)); soloTurn += 1; }
        run(at + 1)
      }
    }

    // ---- 경기 위에 겹치는 안내 ------------------------------------------------------------------------------------
    func panel(_ y: Int, _ h: Int) {
      for j in stride(from: y, to: y + h, by: 1) {
        for i in stride(from: 0, to: Self.W, by: 1) {
          if ((i + j) % 2 == 0) { px[j * Self.W + i] = Self.INK; }
        }
      }
      rect(30, y + 6, Self.W - 60, h - 12, Self.INK)
      rect(31, y + 7, Self.W - 62, h - 14, Self.CARD)
    }
    func say(_ title: String, _ detail: String) {
      // 안내판에 가려지는 글자는 빼고, 이름·점수·시간은 남깁니다.
      var kept = 0
      for i in stride(from: 0, to: textCount, by: 1) {
        if (textY[i] >= 50 && textY[i] < 128) { continue; }
        textWhat[kept] = textWhat[i]
        textX[kept] = textX[i]
        textY[kept] = textY[i]
        textColor[kept] = textColor[i]
        textAlign[kept] = textAlign[i]
        textBig[kept] = textBig[i]
        kept += 1
      }
      textCount = kept
      panel(62, 66)
      text(title, 160, 76, Self.INK, 1, 2)
      text(detail, 160, 102, Self.INK, 1, 0)
    }
    @discardableResult func winText() -> String { return "나 " + str(me == 0 ? winsA : winsB) + " : " + str(me == 0 ? winsB : winsA) + " 상대"; }
    /** 대결 화면 전체. 카운트다운, 끊김, 판 결과까지 그립니다. */
    func scene(_ now: Int) {
      let what = phase(now)
      if (loaded < 0) { clear(Self.PAPER); return; }
      draw(what == 3 || what == 4 ? min(duration, tickAt(now)) : tick)
      if (what == 2) { say(str(clamp(div(startsAt() - now + 999, 1000), 1, 3)), Self.TITLES[game] + " · " + Self.GOALS[game]); }
      if (what == 6) { say("연결이 끊겼어요", "상대의 복귀까지 " + str(clamp(div(sg[nowSeg * 8 + Self.FAT] + Self.WAIT - now + 999, 1000), 0, 30)) + "초"); }
      if (what == 7) { say("연결이 끊겼어요", "내 연결의 복귀까지 " + str(clamp(div(heardAt + Self.SILENT + Self.WAIT - now + 999, 1000), 0, 30)) + "초"); }
      if (what == 5) {
        let r = (ot[loaded * 2] - 1) % 4
        if (r == 3) { say("비겼어요!", (best > 1 ? str(round + 1) + "판 " : "") + "동점 · " + Self.TITLES[game] + " → " + Self.TITLES[max(0, playing)]); } else { say(r == me + 1 ? "이번 판 승리!" : "이번 판은 졌어요", winText()); }
      }
    }
    func soloScene(_ now: Int) {
      draw(tick)
      if (now < Self.COUNTDOWN) { say(str(clamp(div(Self.COUNTDOWN - now + 999, 1000), 1, 3)), Self.GOALS[game]); }
      if (s[Self.OVER] != 0) { say(s[Self.OVER] == 3 ? "비겼어요" : s[Self.OVER] == 1 ? "이겼어요!" : "연습 상대가 이겼어요", "연습은 전적에 남지 않아요"); }
    }
}
