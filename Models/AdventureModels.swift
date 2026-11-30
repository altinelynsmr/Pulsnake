import SwiftUI

// MARK: - Macera modu: bölümler, dünyalar, mağaza

/// Bölüm hedefi türleri. Her bölüm bunlardan birini ister.
enum GoalKind: String {
    case eat        // X yem ye
    case score      // X puana ulaş
    case length     // Yılanı X hücreye uzat
    case survive    // X saniye hayatta kal
    case bonus      // X bonus yem ye (altın, yavaşlatma, çift puan, hayalet)
    case combo      // X'lik kombo yap

    var icon: String {
        switch self {
        case .eat:     return "fork.knife"
        case .score:   return "star.fill"
        case .length:  return "arrow.left.and.right"
        case .survive: return "timer"
        case .bonus:   return "sparkles"
        case .combo:   return "flame.fill"
        }
    }
}

/// Bölüme girerken seçilen tek kullanımlık yardımlar.
struct AdventureLoadout: Equatable {
    var shield = false      // Bir çarpışmayı affeder
    var slow = false        // Başlangıçta 10 sn yavaşlatır
    var time = false        // Süreli bölümde +15 sn
}

struct AdventureLevel: Identifiable, Equatable {
    let id: Int                // 1...100
    let world: Int             // 0...9
    let baseMode: GameMode     // oyun kuralları (duvar, engel, karanlık...)
    let goal: GoalKind
    let target: Int
    let timeLimit: Int?        // saniye; yoksa süre sınırı yok
    let speed: Double          // adım süresi çarpanı (küçük = hızlı)
    let obstacleCount: Int
    let blockCount: Int
    let isBoss: Bool

    var indexInWorld: Int { (id - 1) % AdventureCatalog.perWorld + 1 }

    /// İlk geçişte kazanılan Macera XP'si.
    var reward: Int { 10 + id / 5 + (isBoss ? 25 : 0) }

    var goalText: String {
        switch goal {
        case .eat:     return L("%d yem ye", target)
        case .score:   return L("%d puana ulaş", target)
        case .length:  return L("Yılanı %d uzunluğa çıkar", target)
        case .survive: return L("%d saniye hayatta kal", target)
        case .bonus:   return L("%d bonus yem ye", target)
        case .combo:   return L("%d'lik kombo yap", target)
        }
    }

    /// HUD'da "7/20" gibi gösterilen ilerleme etiketi için birim.
    var unitText: String {
        switch goal {
        case .survive: return L("sn")
        default:       return ""
        }
    }
}

struct AdventureWorld: Identifiable {
    let id: Int
    let name: String
    let subtitle: String
    let icon: String
    let top: Color
    let bottom: Color
}

enum AdventureCatalog {
    static let menuTag = "adventure"
    static let count = 100
    static let perWorld = 10
    static let replayReward = 3

    static var worlds: [AdventureWorld] {
        func c(_ r: Double, _ g: Double, _ b: Double) -> Color { Color(red: r, green: g, blue: b) }
        return [
            AdventureWorld(id: 0, name: L("Yeşil Vadi"), subtitle: L("Isınma turu"),
                           icon: "leaf.fill", top: c(0.20, 0.75, 0.45), bottom: c(0.05, 0.25, 0.20)),
            AdventureWorld(id: 1, name: L("Rüzgârlı Çöl"), subtitle: L("Duvarlar yok"),
                           icon: "wind", top: c(0.95, 0.70, 0.30), bottom: c(0.35, 0.18, 0.10)),
            AdventureWorld(id: 2, name: L("Taş Labirent"), subtitle: L("Yolunu bul"),
                           icon: "square.grid.3x3.fill", top: c(0.55, 0.60, 0.75), bottom: c(0.14, 0.16, 0.25)),
            AdventureWorld(id: 3, name: L("Gölge Ormanı"), subtitle: L("Işık yok"),
                           icon: "moon.stars.fill", top: c(0.45, 0.35, 0.80), bottom: c(0.08, 0.06, 0.20)),
            AdventureWorld(id: 4, name: L("Buz Zirvesi"), subtitle: L("Zamana karşı"),
                           icon: "snowflake", top: c(0.55, 0.85, 0.98), bottom: c(0.08, 0.20, 0.35)),
            AdventureWorld(id: 5, name: L("Lav Ocağı"), subtitle: L("Engeller hareketli"),
                           icon: "flame.fill", top: c(1.00, 0.45, 0.15), bottom: c(0.30, 0.06, 0.05)),
            AdventureWorld(id: 6, name: L("Neon Şehir"), subtitle: L("Her şey karışık"),
                           icon: "building.2.fill", top: c(0.95, 0.30, 0.75), bottom: c(0.12, 0.06, 0.28)),
            AdventureWorld(id: 7, name: L("Yıldız Yolu"), subtitle: L("Hızlanıyoruz"),
                           icon: "sparkles", top: c(0.35, 0.55, 1.00), bottom: c(0.04, 0.06, 0.22)),
            AdventureWorld(id: 8, name: L("Kristal Mağara"), subtitle: L("Keskin köşeler"),
                           icon: "diamond.fill", top: c(0.20, 0.85, 0.80), bottom: c(0.04, 0.18, 0.22)),
            AdventureWorld(id: 9, name: L("Son Kale"), subtitle: L("Büyük final"),
                           icon: "crown.fill", top: c(1.00, 0.80, 0.25), bottom: c(0.25, 0.10, 0.12)),
        ]
    }

    static func world(of levelID: Int) -> AdventureWorld {
        let w = min(max((levelID - 1) / perWorld, 0), 9)
        return worlds[w]
    }

    /// Bölümleri kural tablosundan üretir: aynı numara her zaman aynı bölümü verir.
    static func level(_ rawID: Int) -> AdventureLevel {
        let id = min(max(rawID, 1), count)
        let w = (id - 1) / perWorld
        let i = (id - 1) % perWorld + 1
        let boss = i == perWorld
        // Efektif zorluk: 40. bölüme kadar bölüm numarasıyla birlikte artar, sonra yavaşlar
        // (40–70 arası yarı hızla, 70'ten sonra üçte bir hızla). 100. bölüm = 65.
        // Böylece geç dünyalar yeni kurallarla (hareketli engel, karanlık, karışık modlar) zorlaşır,
        // ama hedefler, hız ve süre aynı anda tırmanıp oynanamaz hâle gelmez.
        let e = effectiveDifficulty(id)
        let E = Int(e.rounded())
        let d = (e - 1) / (effectiveDifficulty(count) - 1)   // 0...1 genel zorluk

        // Oyun kuralı: ilk dünyalar tek tek tanıtılır, sonrası karışık gider.
        let mixed: [GameMode] = [.obstacles, .moving, .dark, .wrap, .classic]
        let base: GameMode
        switch w {
        case 0:  base = .classic
        case 1:  base = .wrap
        case 2:  base = .obstacles
        case 3:  base = .dark
        case 4:  base = .classic
        case 5:  base = .moving
        default: base = mixed[(i + w) % mixed.count]
        }

        // Hedef türü: dünyaya ve sıraya göre döner; her dünyanın sonu büyük yem hedefi.
        let kinds: [GoalKind] = [.eat, .score, .bonus, .length, .survive, .combo, .eat, .score, .length, .eat]
        let goal: GoalKind = boss ? .eat : kinds[(i - 1 + w) % kinds.count]

        // Hedefler (bölüm 1 → 50 → 100):
        // yem 6 → 19 → 25, puan 60 → 170 → 220, uzunluk 7 → 16 → 20, hayatta kal 20 → 38 → 46 sn,
        // bonus en fazla 4 (bonus yemler rastgele ve kısa ömürlü), kombo en fazla 5.
        let target: Int
        switch goal {
        case .eat:     target = 6 + E * 3 / 10 + (boss ? 5 : 0)
        case .score:   target = 10 * (6 + E / 4)
        case .bonus:   target = min(4, 1 + E / 20)
        case .length:  target = 7 + E / 5
        case .survive: target = 20 + E * 2 / 5
        case .combo:   target = min(5, 3 + E / 30)
        }

        // Süre sınırı: Buz Zirvesi'nde her bölüm, sonraki dünyalarda her 3. bölüm ve patron bölümleri.
        // Yem başına 3,6 sn'den 2,9 sn'ye iner; engelli, hareketli ve karanlık bölümlerde %15 fazladır
        // (yol uzar, yem görünmez).
        var limit: Int? = nil
        let timed = w == 4 || (w >= 5 && i % 3 == 0) || (boss && w >= 1)
        if timed, let foods = estimatedFoods(goal: goal, target: target) {
            var perFood = 3.6 - 0.7 * d
            if base == .obstacles || base == .moving || base == .dark { perFood *= 1.15 }
            limit = Int(Double(foods) * perFood) + 12
        }

        // Adım süresi çarpanı: en fazla %22 hızlanır (eskiden %38 + patronda %6).
        let speed = 1.0 - 0.22 * d - (boss ? 0.03 : 0)

        var obstacles = 0
        var blocks = 0
        if base == .obstacles {
            obstacles = min(24, 10 + E / 5)
        } else if base == .moving {
            obstacles = 5 + E / 12
            blocks = min(3, 2 + E / 40)
        }

        return AdventureLevel(id: id, world: w, baseMode: base, goal: goal, target: target,
                              timeLimit: limit, speed: speed, obstacleCount: obstacles,
                              blockCount: blocks, isBoss: boss)
    }

    /// Bölüm numarasını zorluk ölçeğine çevirir: 1...40 aynen, 40...70 yarı hızla, 70...100 üçte bir hızla.
    static func effectiveDifficulty(_ id: Int) -> Double {
        let x = Double(min(max(id, 1), count))
        if x <= 40 { return x }
        if x <= 70 { return 40 + (x - 40) * 0.5 }
        return 55 + (x - 70) / 3
    }

    private static func estimatedFoods(goal: GoalKind, target: Int) -> Int? {
        switch goal {
        case .eat:    return target
        case .score:  return target / 10
        case .length: return max(1, target - 3)
        default:      return nil
        }
    }

    static var all: [AdventureLevel] { (1...count).map { level($0) } }
}

// MARK: - Mağaza

enum PowerUp: String, CaseIterable, Identifiable {
    case shield, slow, time

    var id: String { rawValue }

    var title: String {
        switch self {
        case .shield: return L("Kalkan")
        case .slow:   return L("Yavaşlatıcı")
        case .time:   return L("Ek süre")
        }
    }

    var detail: String {
        switch self {
        case .shield: return L("Bir çarpışmayı affeder, 2,5 sn hayalet olursun")
        case .slow:   return L("Bölüm başında 10 sn yavaşlatır")
        case .time:   return L("Süreli bölümde +15 saniye")
        }
    }

    var icon: String {
        switch self {
        case .shield: return "shield.lefthalf.filled"
        case .slow:   return "tortoise.fill"
        case .time:   return "clock.badge.plus.fill"
        }
    }

    var price: Int {
        switch self {
        case .shield: return 40
        case .slow:   return 25
        case .time:   return 30
        }
    }
}

struct SnakeSkin: Identifiable, Equatable {
    let id: String
    let name: String
    let price: Int
    let head: RGB
    let tail: RGB

    static func == (l: SnakeSkin, r: SnakeSkin) -> Bool { l.id == r.id }

    static var all: [SnakeSkin] {
        [
            SnakeSkin(id: "gold", name: L("Altın"), price: 80,
                      head: RGB(r: 1.00, g: 0.82, b: 0.20), tail: RGB(r: 0.80, g: 0.45, b: 0.10)),
            SnakeSkin(id: "ember", name: L("Kor"), price: 120,
                      head: RGB(r: 1.00, g: 0.35, b: 0.15), tail: RGB(r: 0.55, g: 0.10, b: 0.10)),
            SnakeSkin(id: "frost", name: L("Kırağı"), price: 120,
                      head: RGB(r: 0.70, g: 0.95, b: 1.00), tail: RGB(r: 0.25, g: 0.55, b: 0.90)),
            SnakeSkin(id: "toxic", name: L("Zümrüt"), price: 160,
                      head: RGB(r: 0.40, g: 1.00, b: 0.55), tail: RGB(r: 0.05, g: 0.45, b: 0.30)),
            SnakeSkin(id: "royal", name: L("Kraliyet"), price: 200,
                      head: RGB(r: 0.80, g: 0.55, b: 1.00), tail: RGB(r: 0.30, g: 0.15, b: 0.65)),
            SnakeSkin(id: "sunset", name: L("Alacakaranlık"), price: 260,
                      head: RGB(r: 1.00, g: 0.60, b: 0.35), tail: RGB(r: 0.70, g: 0.20, b: 0.70)),
            SnakeSkin(id: "ghost", name: L("Hayalet"), price: 320,
                      head: RGB(r: 0.95, g: 0.97, b: 1.00), tail: RGB(r: 0.45, g: 0.50, b: 0.60)),
            SnakeSkin(id: "legend", name: L("Efsane"), price: 500,
                      head: RGB(r: 1.00, g: 0.85, b: 0.30), tail: RGB(r: 0.95, g: 0.25, b: 0.55)),
        ]
    }

    static func find(_ id: String) -> SnakeSkin? { all.first { $0.id == id } }
}

// MARK: - Kayıt

/// Macera modunun ilerlemesi ve para birimi (Macera XP). Genel XP'den ayrıdır.
enum AdventureStore {
    private static let d = UserDefaults.standard
    private enum Key {
        static let completed = "adv_completed"
        static let axp = "adv_axp"
        static let earned = "adv_earned"
        static let skins = "adv_skins"
        static let skin = "adv_skin"
        static let lives = "adv_lives"
        static let livesDay = "adv_lives_day"
        static let spent = "adv_spent"
        static let inProgress = "adv_inProgress"
        static func item(_ p: PowerUp) -> String { "adv_item_\(p.rawValue)" }
        static func bought(_ p: PowerUp) -> String { "adv_bought_\(p.rawValue)" }
        static func used(_ p: PowerUp) -> String { "adv_used_\(p.rawValue)" }
    }

    /// En yüksek tamamlanan bölüm (0...100). Bölümler sırayla açılır.
    static var completed: Int {
        get { min(max(d.integer(forKey: Key.completed), 0), AdventureCatalog.count) }
        set { d.set(min(max(newValue, 0), AdventureCatalog.count), forKey: Key.completed) }
    }

    /// Harcanabilir bakiye.
    /// Harcanabilir bakiye = toplam kazanılan − toplam harcanan. İki sayaç da yalnızca artar,
    /// bu yüzden iCloud ile birleştirilirken hiçbir şey kaybolmaz.
    static var axp: Int {
        migrate()
        return max(0, earned - spent)
    }

    /// Toplam harcanan Macera XP.
    static var spent: Int {
        get { max(0, d.integer(forKey: Key.spent)) }
        set { d.set(max(0, newValue), forKey: Key.spent) }
    }

    /// Eski kayıt biçiminden (bakiye + stok) sayaç biçimine tek seferlik geçiş.
    private static func migrate() {
        if d.object(forKey: Key.spent) == nil {
            d.set(max(0, earned - d.integer(forKey: Key.axp)), forKey: Key.spent)
        }
        for p in PowerUp.allCases where d.object(forKey: Key.bought(p)) == nil {
            d.set(max(0, d.integer(forKey: Key.item(p))), forKey: Key.bought(p))
            d.set(0, forKey: Key.used(p))
        }
    }

    private static func push() { CloudSync.shared.sync() }

    /// Şimdiye kadar kazanılan toplam.
    static var earned: Int {
        get { max(0, d.integer(forKey: Key.earned)) }
        set { d.set(max(0, newValue), forKey: Key.earned) }
    }

    static func isUnlocked(_ levelID: Int) -> Bool { levelID <= completed + 1 }

    // MARK: Günlük canlar

    static let maxLives = 5

    /// Yeni güne geçildiyse canlar yenilenir.
    private static func rollDay() {
        let today = Daily.dayString
        if d.string(forKey: Key.livesDay) != today {
            d.set(today, forKey: Key.livesDay)
            d.set(maxLives, forKey: Key.lives)
        }
    }

    /// Bugün kalan can (0...5). Yalnızca Macera moduna özeldir.
    static var lives: Int {
        rollDay()
        return min(max(d.integer(forKey: Key.lives), 0), maxLives)
    }

    /// Geçilemeyen (ya da yarıda bırakılan) bölümde bir can gider.
    static func loseLife() {
        levelInProgress = false
        let now = lives
        d.set(max(0, now - 1), forKey: Key.lives)
        push()
    }

    // MARK: Yarıda kalan bölüm

    /// Bir bölüm başladı ve henüz bitmedi. Bölüm biter ya da yarıda bırakılırsa silinir.
    /// Uygulama bölüm sırasında kapatılırsa açık kalır ve bir sonraki açılışta bir can düşülür.
    /// Cihaza özeldir, iCloud ile eşitlenmez.
    static var levelInProgress: Bool {
        get { d.bool(forKey: Key.inProgress) }
        set { d.set(newValue, forKey: Key.inProgress) }
    }

    private static var interruptedChecked = false

    /// Uygulama açılışında bir kez çağrılır. Önceki oturumda yarıda kalan bölüm varsa bir can düşer.
    static func settleInterruptedLevel() {
        guard !interruptedChecked else { return }
        interruptedChecked = true
        if levelInProgress { loseLife() }
    }

    /// Ödüllü reklamla bir can eklenir (en fazla 5).
    @discardableResult
    static func gainLife() -> Bool {
        let now = lives
        guard now < maxLives else { return false }
        d.set(now + 1, forKey: Key.lives)
        push()
        return true
    }

    /// Mağazadan şimdiye kadar alınan toplam yardımcı sayısı (başarımlar için).
    static var totalBought: Int {
        migrate()
        return PowerUp.allCases.reduce(0) { $0 + max(0, d.integer(forKey: Key.bought($1))) }
    }

    /// Son bölüm sonunda açılan başarımlar (bitiş panelinde gösterilir).
    static var lastUnlocked: [Achievement] = []

    static func count(_ p: PowerUp) -> Int {
        migrate()
        return max(0, d.integer(forKey: Key.bought(p)) - d.integer(forKey: Key.used(p)))
    }

    /// Bölümü tamamlar; kazanılan Macera XP'sini döndürür. Yeniden oynamada az verir.
    @discardableResult
    static func complete(_ level: AdventureLevel) -> Int {
        levelInProgress = false
        let first = level.id == completed + 1
        let reward = first ? level.reward : AdventureCatalog.replayReward
        if first {
            completed = level.id
            Task { @MainActor in GameCenter.shared.submitAdventure(level: level.id) }
        }
        earned += reward
        lastUnlocked = StatsStore.awardAchievements()
        push()
        return reward
    }

    /// Seçilen yardımları stoktan düşer.
    static func consume(_ loadout: AdventureLoadout) {
        func use(_ p: PowerUp) {
            guard count(p) > 0 else { return }
            d.set(d.integer(forKey: Key.used(p)) + 1, forKey: Key.used(p))
        }
        if loadout.shield { use(.shield) }
        if loadout.slow   { use(.slow) }
        if loadout.time   { use(.time) }
        push()
    }

    @discardableResult
    static func buy(_ p: PowerUp) -> Bool {
        guard axp >= p.price else { return false }
        spent += p.price
        d.set(d.integer(forKey: Key.bought(p)) + 1, forKey: Key.bought(p))
        StatsStore.awardAchievements()
        push()
        return true
    }

    static var ownedSkins: Set<String> { Set(d.stringArray(forKey: Key.skins) ?? []) }

    static func owns(_ skin: SnakeSkin) -> Bool { ownedSkins.contains(skin.id) }

    @discardableResult
    static func buy(_ skin: SnakeSkin) -> Bool {
        guard !owns(skin), axp >= skin.price else { return false }
        spent += skin.price
        d.set(Array(ownedSkins.union([skin.id])).sorted(), forKey: Key.skins)
        d.set(skin.id, forKey: Key.skin)       // satın alınan görünüm hemen giyilir
        StatsStore.awardAchievements()
        push()
        return true
    }

    /// Giyilen görünümün kimliği; boşsa temanın kendi renkleri kullanılır.
    static var equippedID: String {
        get { d.string(forKey: Key.skin) ?? "" }
        set { d.set(newValue, forKey: Key.skin); push() }
    }

    static var equippedSkin: SnakeSkin? {
        guard let s = SnakeSkin.find(equippedID), owns(s) else { return nil }
        return s
    }
}
