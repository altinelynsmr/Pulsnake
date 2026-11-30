import SwiftUI
import Combine
import QuartzCore

/// Ekranın yenileme hızıyla (CADisplayLink) çalışan sayaç. Oyun adımları bu sayaçtan tetiklenir:
/// Timer'ın sapması ve ek iş parçacığı sıçraması olmadan adımlar çizimle aynı ritimde ilerler.
@MainActor
private final class FrameDriver: NSObject {
    private var link: CADisplayLink?
    private let onFrame: @MainActor () -> Bool      // false dönerse sayaç kendini kapatır

    init(onFrame: @escaping @MainActor () -> Bool) {
        self.onFrame = onFrame
        super.init()
        let l = CADisplayLink(target: self, selector: #selector(step))
        l.preferredFrameRateRange = CAFrameRateRange(minimum: 30, maximum: 60, preferred: 60)
        l.add(to: .main, forMode: .common)
        link = l
    }

    @objc private func step() {
        if !onFrame() { stop() }
    }

    func stop() {
        link?.invalidate()
        link = nil
    }
}

@MainActor
final class GameEngine: ObservableObject {
    enum State { case ready, running, paused, over }
    enum Event { case eat, bonus, levelUp, die, win, boss, shield }

    static let cols = 16
    static let rows = 24
    static let timeAttackDuration: TimeInterval = 90
    static let timeAttackCap: TimeInterval = 120
    static let comboWindow: TimeInterval = 2.5
    static let ghostDuration: TimeInterval = 5

    let mode: GameMode
    /// Macera modu bölümü (yoksa normal mod).
    let adventure: AdventureLevel?
    private(set) var difficulty = Difficulty.normal

    @Published private(set) var state: State = .ready
    @Published private(set) var snake: [GridPoint] = []
    @Published private(set) var previousSnake: [GridPoint] = []
    @Published private(set) var food = Food(point: GridPoint(x: 0, y: 0), kind: .normal)
    @Published private(set) var bonus: Food?
    @Published private(set) var obstacles: Set<GridPoint> = []
    @Published private(set) var blocks: [MovingBlock] = []
    private var tickCount = 0
    @Published private(set) var score = 0
    @Published private(set) var eaten = 0
    @Published private(set) var best: Int
    @Published private(set) var isNewBest = false
    @Published private(set) var slowUntil: Date?
    @Published private(set) var doubleUntil: Date?
    @Published private(set) var ghostUntil: Date?
    @Published private(set) var combo = 0
    @Published private(set) var comboDeadline: Date?
    @Published private(set) var bursts: [Burst] = []
    @Published private(set) var newAchievements: [Achievement] = []
    @Published private(set) var completedMissions: [Mission] = []
    @Published private(set) var chestEarned = false
    @Published private(set) var rankUp: PlayerRank?
    @Published private(set) var newThemes: [Theme] = []
    @Published private(set) var xpGained = 0
    @Published private(set) var timeUp = false
    @Published private(set) var settled = false      // oyun bitişi animasyonu bitti, çizim durabilir

    // Macera modu
    @Published private(set) var won = false
    @Published private(set) var goalProgress = 0
    @Published private(set) var axpGained = 0
    @Published private(set) var shields = 0
    private var loadout = AdventureLoadout()
    private var pendingSlow = false
    private var extraTime = false
    private var bonusEaten = 0

    // Her kare okunan değerler (Canvas'ta kullanılır), yayınlanmasına gerek yok.
    private(set) var direction: Direction = .right
    private(set) var lastTick = Date()
    private(set) var currentInterval: TimeInterval = 0.18

    var onEvent: ((Event) -> Void)?

    private var queue: [Direction] = []
    private var driver: FrameDriver?
    private var nextTickAt = Date.distantFuture
    private var rng = GameRNG()

    // Zaman yarışı
    private var timeEndsAt: Date?
    private var timeStored: TimeInterval = GameEngine.timeAttackDuration
    private var pausedAt: Date?

    // Oyun sonu istatistikleri
    private var maxLength = 3
    private var goldenEaten = 0
    private var ghostsUsed = 0
    private var slowEaten = 0
    private var doublesEaten = 0
    private var maxCombo = 0
    private var playTime: TimeInterval = 0

    var level: Int { eaten / 5 + 1 }
    var multiplier: Int { combo >= 6 ? 3 : (combo >= 3 ? 2 : 1) }

    // MARK: Lifecycle

    init(mode: GameMode, adventure: AdventureLevel? = nil, loadout: AdventureLoadout = AdventureLoadout()) {
        self.mode = adventure?.baseMode ?? mode
        self.adventure = adventure
        self.loadout = loadout
        self.best = ScoreStore.best(for: adventure?.baseMode ?? mode)
        reset()
    }

    /// Macera bölümlerinde yılanın seçili görünümü (yoksa temanın renkleri).
    var skinColors: (head: RGB, tail: RGB)? {
        guard adventure != nil, let skin = AdventureStore.equippedSkin else { return nil }
        return (skin.head, skin.tail)
    }

    private var usesTimer: Bool { mode == .timeAttack || adventure?.timeLimit != nil }

    private var timerDuration: TimeInterval {
        if let limit = adventure?.timeLimit { return Double(limit) + (extraTime ? 15 : 0) }
        return Self.timeAttackDuration
    }

    private var obstacleTarget: Int {
        adventure?.obstacleCount ?? (mode == .daily ? 26 : (mode == .moving ? 14 : 22))
    }

    private var blockTarget: Int { adventure?.blockCount ?? 4 }

    func reset() {
        stopLoop()
        rng = mode == .daily ? GameRNG(seed: Daily.seed) : GameRNG()
        difficulty = adventure == nil ? Difficulty.current : .normal
        extraTime = loadout.time
        pendingSlow = loadout.slow
        shields = loadout.shield ? 1 : 0
        loadout = AdventureLoadout()          // yardımlar yalnızca ilk denemede geçerlidir
        won = false
        goalProgress = 0
        axpGained = 0
        bonusEaten = 0

        let cx = Self.cols / 2, cy = Self.rows / 2
        snake = [GridPoint(x: cx, y: cy), GridPoint(x: cx - 1, y: cy), GridPoint(x: cx - 2, y: cy)]
        previousSnake = snake
        direction = .right
        queue = []
        score = 0
        eaten = 0
        isNewBest = false
        slowUntil = nil
        doubleUntil = nil
        ghostUntil = nil
        combo = 0
        comboDeadline = nil
        bursts = []
        newAchievements = []
        completedMissions = []
        chestEarned = false
        rankUp = nil
        newThemes = []
        xpGained = 0
        timeUp = false
        settled = false
        timeEndsAt = nil
        timeStored = timerDuration
        pausedAt = nil
        maxLength = snake.count
        goldenEaten = 0
        ghostsUsed = 0
        slowEaten = 0
        doublesEaten = 0
        maxCombo = 0
        playTime = 0
        bonus = nil
        tickCount = 0
        blocks = []
        obstacles = mode.hasObstacles ? makeObstacles(target: obstacleTarget) : []
        blocks = mode.hasMovingObstacles ? makeBlocks(count: blockTarget) : []
        food = Food(point: randomFreePoint() ?? GridPoint(x: 0, y: 0), kind: .normal)
        lastTick = Date()
        currentInterval = interval
        state = .ready
    }

    func start() {
        guard state == .ready else { return }
        let now = Date()
        state = .running
        lastTick = now
        if adventure != nil { AdventureStore.levelInProgress = true }   // uygulama kapatılırsa can düşsün
        if usesTimer { timeEndsAt = now.addingTimeInterval(timeStored) }
        if pendingSlow { slowUntil = now.addingTimeInterval(10); pendingSlow = false }
        scheduleNext()
    }

    func pause() {
        guard state == .running else { return }
        stopLoop()
        let now = Date()
        timeStored = timeRemaining(at: now)     // durum değişmeden önce hesaplanmalı
        pausedAt = now
        state = .paused
    }

    func resume() {
        guard state == .paused else { return }
        let now = Date()
        let delta = now.timeIntervalSince(pausedAt ?? now)

        // Duraklatma süresince tüm geri sayımlar donar
        slowUntil = slowUntil?.addingTimeInterval(delta)
        doubleUntil = doubleUntil?.addingTimeInterval(delta)
        ghostUntil = ghostUntil?.addingTimeInterval(delta)
        comboDeadline = comboDeadline?.addingTimeInterval(delta)
        if var b = bonus, let e = b.expiresAt {
            b.expiresAt = e.addingTimeInterval(delta)
            bonus = b
        }
        if usesTimer { timeEndsAt = now.addingTimeInterval(timeStored) }

        pausedAt = nil
        lastTick = now
        state = .running
        scheduleNext()
    }

    /// Zaman yarışı için kalan süre (diğer modlarda anlamsız).
    func timeRemaining(at now: Date) -> TimeInterval {
        guard state == .running, let end = timeEndsAt else { return timeStored }
        return max(0, end.timeIntervalSince(now))
    }

    // MARK: Input

    func turn(_ new: Direction) {
        switch state {
        case .over, .paused:
            return
        case .ready:
            guard new != direction.opposite else { return }
            direction = new
            start()
        case .running:
            let last = queue.last ?? direction
            guard new != last, new != last.opposite, queue.count < 2 else { return }
            queue.append(new)
        }
    }

    // MARK: Loop

    /// Yem başına hızlanma. Macera'da daha yumuşak: uzun hedefli bölümlerde yılan aşırı hızlanmasın.
    private var speedRamp: Double { adventure != nil ? 0.006 : 0.009 }

    /// Macera'da en kısa adım süresi (saniyede en fazla 12,5 adım).
    private static let adventureMinInterval: TimeInterval = 0.08

    private var interval: TimeInterval {
        var base = max(0.075, 0.18 - Double(level - 1) * speedRamp) * difficulty.speedFactor * (adventure?.speed ?? 1)
        if adventure != nil { base = max(base, Self.adventureMinInterval) }
        if slowUntil != nil { base *= 1.6 }
        return base
    }

    /// Bir sonraki adımın zamanını belirler. Zaman, bir önceki adımın "olması gereken" anından hesaplanır;
    /// böylece ufak gecikmeler birikmez ve yılanın hareketi düzgün kalır.
    private func scheduleNext() {
        currentInterval = interval
        nextTickAt = lastTick.addingTimeInterval(currentInterval)
        if driver == nil {
            driver = FrameDriver { [weak self] in
                guard let self else { return false }
                self.frame()
                return true
            }
        }
    }

    private func stopLoop() {
        driver?.stop()
        driver = nil
    }

    /// Oyun ekranı kapanırken çağrılır: sayaç arka planda boşuna çalışmasın.
    func shutdown() { stopLoop() }

    /// Macera: başlamış ve bitmemiş bir bölümden vazgeçmek (yeniden başlatmak ya da haritaya dönmek) bir can götürür.
    var abandonCostsLife: Bool { adventure != nil && (state == .running || state == .paused) }

    /// Macera bölümünü yarıda bırakır. Bölüm başlamışsa bir can düşer. Bölüm başlamadıysa ya da bittiyse bir şey yapmaz.
    func abandon() {
        guard abandonCostsLife else { return }
        stopLoop()
        AdventureStore.loseLife()
        state = .ready              // ikinci kez çağrılırsa (ör. onDisappear) yeniden can düşmesin
    }

    private func frame() {
        guard state == .running, Date() >= nextTickAt else { return }
        tick()
    }

    private func tick() {
        #if DEBUG
        let t0 = CFAbsoluteTimeGetCurrent()
        defer {
            let ms = (CFAbsoluteTimeGetCurrent() - t0) * 1000
            if ms > 8 { print("⏱ tick \(Int(ms)) ms (yenen: \(eaten))") }
        }
        #endif
        tickBody()
    }

    private func tickBody() {
        guard state == .running else { return }
        let now = Date()
        let due = nextTickAt

        if let end = timeEndsAt, end <= now {
            timeUp = true
            return gameOver()
        }

        // Süresi dolanları temizle
        if let b = bonus, let exp = b.expiresAt, exp <= now { bonus = nil }
        if let s = slowUntil, s <= now { slowUntil = nil }
        if let d = doubleUntil, d <= now { doubleUntil = nil }
        if let g = ghostUntil, g <= now { ghostUntil = nil }
        if let c = comboDeadline, c <= now { comboDeadline = nil; combo = 0 }
        if !bursts.isEmpty { bursts.removeAll { now.timeIntervalSince($0.start) > 0.9 } }

        if !queue.isEmpty { direction = queue.removeFirst() }

        var ghost = ghostUntil != nil
        var head = snake[0] + direction.vector
        if mode.wrapsAround || ghost {
            head.x = (head.x + Self.cols) % Self.cols
            head.y = (head.y + Self.rows) % Self.rows
        } else if head.x < 0 || head.y < 0 || head.x >= Self.cols || head.y >= Self.rows {
            guard absorbHit(now) else { return gameOver() }       // kalkan varsa duvardan geçer
            ghost = true
            head.x = (head.x + Self.cols) % Self.cols
            head.y = (head.y + Self.rows) % Self.rows
        }

        let grows = head == food.point
        if !ghost {
            let body = grows ? snake : Array(snake.dropLast())   // kuyruk çekilecekse çarpma sayılmaz
            if body.contains(head) || obstacles.contains(head) || blockCells.contains(head) {
                guard absorbHit(now) else { return gameOver() }
                ghost = true
            }
        }

        previousSnake = snake
        snake.insert(head, at: 0)
        if !grows { snake.removeLast() }
        maxLength = max(maxLength, snake.count)
        playTime += min(now.timeIntervalSince(lastTick), 1)
        // Adım zamanlaması sabit tutulur; bir kare geç kalındıysa bile bir sonraki adım "olması gereken" andan sayılır.
        // Gecikme bir adımdan uzunsa (ağır bir takılma) zamanlama şimdiye göre yeniden hizalanır.
        lastTick = now.timeIntervalSince(due) < currentInterval ? due : now

        if grows {
            eaten += 1
            registerEat(now)
            let gain = addScore(food.kind.points)
            bursts.append(Burst(point: head, kind: .normal, start: now, value: gain))
            extendTime(by: 2, now)
            onEvent?(.eat)
            if eaten % 5 == 0 { onEvent?(.levelUp) }
            guard let p = randomFreePoint() else { return gameOver() }   // tahta doldu = kazandın
            food = Food(point: p, kind: .normal)
            if bonus == nil, Int.random(in: 0..<4, using: &rng) == 0 { spawnBonus(now) }
        } else if let b = bonus, b.point == head {
            registerEat(now)
            applyBonus(b.kind, at: head, now)
            bonus = nil
        }

        advanceBlocks()
        if updateGoal() { return }
        scheduleNext()
    }

    private func gameOver() {
        stopLoop()
        let now = Date()
        timeStored = timeUp ? 0 : timeRemaining(at: now)
        bursts.append(Burst(point: snake[0], kind: nil, start: now))

        if adventure != nil {
            AdventureStore.loseLife()               // geçilemeyen bölüm bir can götürür
        } else {
            ScoreStore.save(score, for: mode, ranked: difficulty != .easy)
            if difficulty != .easy {
                GameCenter.shared.submit(score: score, mode: mode)
            }
            let result = StatsStore.record(GameSummary(mode: mode, difficulty: difficulty, score: score,
                                                       eaten: eaten, level: level, maxLength: maxLength,
                                                       goldenEaten: goldenEaten, ghostsUsed: ghostsUsed,
                                                       slowEaten: slowEaten, doublesEaten: doublesEaten,
                                                       maxCombo: maxCombo, duration: playTime))
            newAchievements = result.achievements
            completedMissions = result.missions
            chestEarned = result.chestEarned
            rankUp = result.rankUp
            newThemes = result.newThemes
            xpGained = result.xpGained
        }
        state = .over
        onEvent?(.die)

        Task { [weak self] in
            try? await Task.sleep(for: .seconds(1.3))
            self?.settle()
        }
    }

    /// Macera: hedef kontrolü. Ulaşıldıysa bölümü bitirir.
    private func updateGoal() -> Bool {
        guard let a = adventure else { return false }
        switch a.goal {
        case .eat:     goalProgress = eaten
        case .score:   goalProgress = score
        case .length:  goalProgress = snake.count
        case .survive: goalProgress = Int(playTime)
        case .bonus:   goalProgress = bonusEaten
        case .combo:   goalProgress = maxCombo
        }
        guard goalProgress >= a.target else { return false }
        victory(a)
        return true
    }

    private func victory(_ a: AdventureLevel) {
        stopLoop()
        let now = Date()
        timeStored = timeRemaining(at: now)
        goalProgress = max(goalProgress, a.target)
        axpGained = AdventureStore.complete(a)
        won = true
        state = .over
        onEvent?(a.isBoss ? .boss : .win)
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(0.6))
            self?.settle()
        }
    }

    /// Kalkan: bir ölümcül çarpışmayı affeder ve kısa süre hayalet yapar.
    private func absorbHit(_ now: Date) -> Bool {
        guard shields > 0 else { return false }
        shields -= 1
        ghostUntil = now.addingTimeInterval(2.5)
        onEvent?(.shield)
        return true
    }

    private func settle() {
        if state == .over { settled = true }
    }

    // MARK: Helpers

    private func registerEat(_ now: Date) {
        if let d = comboDeadline, d > now { combo += 1 } else { combo = 1 }
        comboDeadline = now.addingTimeInterval(Self.comboWindow)
        maxCombo = max(maxCombo, combo)
    }

    @discardableResult
    private func addScore(_ base: Int) -> Int {
        let gain = base * multiplier * (doubleUntil != nil ? 2 : 1)
        score += gain
        if score > best {
            best = score
            isNewBest = true
        }
        return gain
    }

    private func extendTime(by seconds: TimeInterval, _ now: Date) {
        guard mode == .timeAttack, let end = timeEndsAt else { return }
        timeEndsAt = min(end.addingTimeInterval(seconds), now.addingTimeInterval(Self.timeAttackCap))
    }

    private func spawnBonus(_ now: Date) {
        guard let p = randomFreePoint() else { return }
        let kinds: [FoodKind] = [.golden, .slow, .double, .ghost]
        let kind = kinds.randomElement(using: &rng) ?? .golden
        bonus = Food(point: p, kind: kind, expiresAt: now.addingTimeInterval(Food.bonusLifetime))
    }

    private func applyBonus(_ kind: FoodKind, at point: GridPoint, _ now: Date) {
        let gain = addScore(kind.points)
        bonusEaten += 1
        bursts.append(Burst(point: point, kind: kind, start: now, value: gain))
        extendTime(by: 4, now)
        onEvent?(.bonus)
        switch kind {
        case .golden:
            goldenEaten += 1
        case .slow:
            slowUntil = now.addingTimeInterval(6)
            slowEaten += 1
        case .double:
            doubleUntil = now.addingTimeInterval(8)
            doublesEaten += 1
        case .ghost:
            ghostUntil = now.addingTimeInterval(Self.ghostDuration)
            ghostsUsed += 1
        case .normal:
            break
        }
    }

    private func randomFreePoint() -> GridPoint? {
        var occupied = Set(snake)
        occupied.formUnion(obstacles)
        occupied.formUnion(blockCells)
        occupied.insert(food.point)
        if let b = bonus { occupied.insert(b.point) }
        var free: [GridPoint] = []
        for y in 0..<Self.rows {
            for x in 0..<Self.cols {
                let p = GridPoint(x: x, y: y)
                if !occupied.contains(p) { free.append(p) }
            }
        }
        return free.randomElement(using: &rng)
    }

    // MARK: Hareketli engeller

    private var blockCells: Set<GridPoint> { Set(blocks.flatMap { $0.cells }) }

    /// Engeller her 3. adımda (4. seviyeden sonra her 2. adımda) bir hücre ilerler.
    /// Yılana, yeme, duvara veya başka bir engele çarpınca yön değiştirir; yılanı asla ezmez.
    private func advanceBlocks() {
        guard !blocks.isEmpty else { return }
        tickCount += 1
        let fastFrom = adventure != nil ? 6 : 4          // Macera'da engeller daha geç hızlanır
        let moves = tickCount % (level >= fastFrom ? 2 : 3) == 0

        var occupied = Set(snake)
        occupied.formUnion(obstacles)
        occupied.insert(food.point)
        if let b = bonus { occupied.insert(b.point) }

        var updated = blocks
        for i in updated.indices {
            updated[i].previous = updated[i].cells
            guard moves else { continue }

            var others = Set<GridPoint>()
            for j in updated.indices where j != i { others.formUnion(updated[j].cells) }

            let d = updated[i].direction
            let next = updated[i].cells.map { $0 + d }
            let blocked = next.contains { p in
                if p.x < 0 || p.y < 0 || p.x >= Self.cols || p.y >= Self.rows { return true }
                return occupied.contains(p) || others.contains(p)
            }
            if blocked {
                updated[i].direction = GridPoint(x: -d.x, y: -d.y)
            } else {
                updated[i].cells = next
            }
        }
        blocks = updated
    }

    private func makeBlocks(count: Int) -> [MovingBlock] {
        var result: [MovingBlock] = []
        var taken = obstacles
        taken.formUnion(snake)
        let cy = Self.rows / 2
        var attempts = 0
        while result.count < count && attempts < 300 {
            attempts += 1
            let vertical = Bool.random(using: &rng)              // hareket ekseni
            let length = Int.random(in: 2...3, using: &rng)
            let x = Int.random(in: 1..<(Self.cols - 1), using: &rng)
            let y = Int.random(in: 1..<(Self.rows - 1), using: &rng)
            // Kapı gibi: hareket eksenine dik uzanır
            let cells = (0..<length).map { i in
                vertical ? GridPoint(x: x + i, y: y) : GridPoint(x: x, y: y + i)
            }
            let valid = cells.allSatisfy { p in
                guard p.x >= 1, p.x < Self.cols - 1, p.y >= 1, p.y < Self.rows - 1 else { return false }
                return abs(p.y - cy) > 2 && !taken.contains(p)
            }
            guard valid else { continue }
            taken.formUnion(cells)
            let sign = Bool.random(using: &rng) ? 1 : -1
            let dir = vertical ? GridPoint(x: 0, y: sign) : GridPoint(x: sign, y: 0)
            result.append(MovingBlock(id: result.count, cells: cells, previous: cells, direction: dir))
        }
        return result
    }

    private func makeObstacles(target: Int) -> Set<GridPoint> {
        var result = Set<GridPoint>()
        let cy = Self.rows / 2
        var attempts = 0
        while result.count < target && attempts < 200 {
            attempts += 1
            let horizontal = Bool.random(using: &rng)
            let length = Int.random(in: 3...5, using: &rng)
            let start = GridPoint(x: Int.random(in: 1..<(Self.cols - 1), using: &rng),
                                  y: Int.random(in: 1..<(Self.rows - 1), using: &rng))
            for i in 0..<length {
                let p = horizontal ? GridPoint(x: start.x + i, y: start.y)
                                   : GridPoint(x: start.x, y: start.y + i)
                // Kenarlardan ve yılanın başlangıç şeridinden uzak dur
                guard p.x >= 1, p.x < Self.cols - 1, p.y >= 1, p.y < Self.rows - 1,
                      abs(p.y - cy) > 2 else { continue }
                result.insert(p)
            }
        }
        return result
    }
}
