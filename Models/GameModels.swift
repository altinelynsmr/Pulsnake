import SwiftUI

// MARK: - Grid

struct GridPoint: Hashable {
    var x: Int
    var y: Int

    static func + (l: GridPoint, r: GridPoint) -> GridPoint {
        GridPoint(x: l.x + r.x, y: l.y + r.y)
    }
}

enum Direction {
    case up, down, left, right

    var vector: GridPoint {
        switch self {
        case .up:    return GridPoint(x: 0, y: -1)
        case .down:  return GridPoint(x: 0, y: 1)
        case .left:  return GridPoint(x: -1, y: 0)
        case .right: return GridPoint(x: 1, y: 0)
        }
    }

    var opposite: Direction {
        switch self {
        case .up: return .down
        case .down: return .up
        case .left: return .right
        case .right: return .left
        }
    }
}

// MARK: - Modes

enum GameMode: String, CaseIterable, Identifiable {
    case classic, wrap, obstacles, moving, dark, timeAttack, daily

    var id: String { rawValue }

    /// Menüde (ve mod rekorlarında) görünme sırası. Sırayı değiştirmek için yalnızca burayı düzenle.
    /// Tüm modlar burada yer almalı; enum'un kendi sırası kayıtları etkilemez.
    static let menuOrder: [GameMode] = [.daily, .classic, .timeAttack, .dark, .obstacles, .moving, .wrap]

    var title: String {
        switch self {
        case .classic:    return L("Klasik")
        case .wrap:       return L("Sınırsız")
        case .obstacles:  return L("Labirent")
        case .moving:     return L("Hareketli Engeller")
        case .dark:       return L("Karanlık")
        case .timeAttack: return L("Zaman Yarışı")
        case .daily:      return L("Günlük Meydan Okuma")
        }
    }

    var subtitle: String {
        switch self {
        case .classic:    return L("Duvara çarparsan oyun biter")
        case .wrap:       return L("Duvarlardan geçersin, kendine dikkat et")
        case .obstacles:  return L("Sahada engeller var")
        case .moving:     return L("Labirent, ama engeller yerinde durmuyor")
        case .dark:       return L("Yalnızca başının çevresini görürsün")
        case .timeAttack: return L("90 saniye. Her yem süre kazandırır")
        case .daily:      return L("Herkes için aynı labirent, her gün yeni")
        }
    }

    var icon: String {
        switch self {
        case .classic:    return "square.dashed"
        case .wrap:       return "arrow.left.arrow.right"
        case .obstacles:  return "square.grid.3x3.fill"
        case .moving:     return "arrow.left.and.right.square.fill"
        case .dark:       return "moon.stars.fill"
        case .timeAttack: return "timer"
        case .daily:      return "calendar"
        }
    }

    var tags: [String] {
        switch self {
        case .classic:    return [L("Duvar öldürür"), L("Saf deneyim")]
        case .wrap:       return [L("Duvardan geçer"), L("Rahat tempo")]
        case .obstacles:  return [L("Engeller"), L("Taktik")]
        case .moving:     return [L("Hareketli"), L("Zor")]
        case .dark:       return [L("Sis"), L("Pusula oku")]
        case .timeAttack: return [L("90 sn"), L("Yem = süre")]
        case .daily:      return [L("Her gün yeni"), L("Ortak harita")]
        }
    }

    var hasObstacles: Bool { self == .obstacles || self == .daily || self == .moving }
    var hasMovingObstacles: Bool { self == .moving }
    var isDark: Bool { self == .dark }
    var wrapsAround: Bool { self == .wrap }
}

// MARK: - Difficulty

enum Difficulty: String, CaseIterable, Identifiable {
    case easy, normal, hard

    var id: String { rawValue }

    var title: String {
        switch self {
        case .easy: return L("Kolay")
        case .normal: return "Normal"
        case .hard: return L("Zor")
        }
    }

    var icon: String {
        switch self {
        case .easy: return "leaf.fill"
        case .normal: return "flame.fill"
        case .hard: return "bolt.fill"
        }
    }

    /// Tick süresi çarpanı (küçük = daha hızlı)
    var speedFactor: Double {
        switch self {
        case .easy: return 1.3
        case .normal: return 1.0
        case .hard: return 0.8
        }
    }

    static var current: Difficulty {
        Difficulty(rawValue: UserDefaults.standard.string(forKey: "difficulty") ?? "") ?? .normal
    }
}

// MARK: - Daily challenge

enum Daily {
    static func string(for date: Date) -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d%02d%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    static var dayString: String { string(for: Date()) }

    static var yesterdayString: String {
        string(for: Calendar.current.date(byAdding: .day, value: -1, to: Date()) ?? Date())
    }

    static var seed: UInt64 { UInt64(dayString) ?? 1 }
}

// MARK: - Food

enum FoodKind {
    case normal   // +10
    case golden   // +50, süreli
    case slow     // +20, yavaşlatır
    case double   // +20, 2x puan
    case ghost    // +20, 5 sn hayalet: duvar/engel/kendinden geçer

    var points: Int {
        switch self {
        case .normal: return 10
        case .golden: return 50
        case .slow, .double, .ghost: return 20
        }
    }
}

struct Food {
    static let bonusLifetime: TimeInterval = 7

    var point: GridPoint
    var kind: FoodKind
    var expiresAt: Date? = nil
}

/// Hareketli engel: hareket eksenine dik uzanan 2-3 hücrelik "kapı". Yılana, yeme veya duvara çarpınca yön değiştirir.
struct MovingBlock: Identifiable {
    let id: Int
    var cells: [GridPoint]
    var previous: [GridPoint]      // son adımdan önceki konum (akıcı çizim için)
    var direction: GridPoint
}

/// Yem yenince / ölünce çıkan parçacık patlaması (kind == nil → ölüm).
struct Burst: Identifiable {
    let id = UUID()
    let point: GridPoint
    let kind: FoodKind?
    let start: Date
    var value: Int = 0
}

// MARK: - Theme

struct RGB {
    var r: Double, g: Double, b: Double

    var color: Color { Color(red: r, green: g, blue: b) }

    func mixed(with other: RGB, _ t: Double) -> RGB {
        RGB(r: r + (other.r - r) * t,
            g: g + (other.g - g) * t,
            b: b + (other.b - b) * t)
    }
}

private func c(_ r: Double, _ g: Double, _ b: Double) -> Color {
    Color(red: r, green: g, blue: b)
}

enum GridStyle { case dots, lines, checker, tiles }
enum SnakeStyle { case round, blocky }

/// Her tema renk paleti, yazı tipi ve yılan biçimiyle ayrışır; zemin deseni, köşe yuvarlaklığı ve arka plan kurgusu hepsinde aynıdır.
enum Theme: String, CaseIterable, Identifiable {
    case neon, sunset, matrix, midnight, ocean, lava, forest, synthwave, coal, rose, desert, sapphire, ice, coral, coffee, retro, paper

    var id: String { rawValue }

    var title: String {
        switch self {
        case .neon: return L("Neon")
        case .sunset: return L("Gün Batımı")
        case .matrix: return L("Matrix")
        case .midnight: return L("Gece Yarısı")
        case .ocean: return L("Okyanus")
        case .lava: return L("Lav")
        case .forest: return L("Orman")
        case .synthwave: return L("Synthwave")
        case .coal: return L("Kömür")
        case .rose: return L("Gül")
        case .desert: return L("Çöl")
        case .sapphire: return L("Safir")
        case .ice: return L("Buz")
        case .coral: return L("Mercan")
        case .coffee: return L("Kahve")
        case .retro: return L("Retro LCD")
        case .paper: return L("Parşömen")
        }
    }

    var tagline: String {
        switch self {
        case .neon: return L("Parlayan klasik")
        case .sunset: return L("Sıcak akşam tonları")
        case .matrix: return L("Dijital yağmur")
        case .midnight: return L("Saf siyah, OLED dostu")
        case .ocean: return L("Derin mavi sular")
        case .lava: return L("Kızıl ve parlayan")
        case .forest: return L("Yosun ve çam gölgesi")
        case .synthwave: return L("80'lerin gece ufku")
        case .coal: return L("Antrasit ve turuncu")
        case .rose: return L("Gül kurusu ve şarap")
        case .desert: return L("Sıcak kum ve kil")
        case .sapphire: return L("Derin mavi ve altın")
        case .ice: return L("Don tutmuş sabah")
        case .coral: return L("Mercan ve turkuaz")
        case .coffee: return L("Sıcak kahve köpüğü")
        case .retro: return L("Eski telefon ekranı")
        case .paper: return L("Parşömen ve mürekkep")
        }
    }

    // MARK: Kilitler (XP seviyesiyle açılır)

    /// Kapatmak için false yap: tüm temalar baştan açık olur.
    static let lockingEnabled = true

    /// Her tema bir öncekinden 4 seviye sonra açılır (Neon baştan açık: 1, 4, 8, 12 ...).
    static let unlockStep = 4

    var unlockLevel: Int {
        guard Theme.lockingEnabled else { return 1 }
        let index = Theme.allCases.firstIndex(of: self) ?? 0
        return index == 0 ? 1 : index * Theme.unlockStep
    }

    func isUnlocked(level: Int) -> Bool { level >= unlockLevel }

    /// Verilen seviyeden sonra açılacak ilk tema (yoksa nil).
    static func nextUnlock(after level: Int) -> Theme? {
        allCases.filter { $0.unlockLevel > level }.min { $0.unlockLevel < $1.unlockLevel }
    }

    // MARK: Karakter

    /// Orta tonlu (açık) zeminli temalar: yazı koyu, parıltı yok. Hiçbiri parlak beyaz değildir.
    var isLight: Bool {
        switch self {
        case .retro, .paper: return true
        default: return false
        }
    }
    var glows: Bool { !isLight }
    /// Tüm temalarda yılan kareli.
    var squareSnake: Bool { true }

    var fontDesign: Font.Design {
        switch self {
        case .neon: return .rounded
        case .sunset: return .serif
        case .matrix: return .monospaced
        case .midnight: return .default
        case .ocean: return .rounded
        case .lava: return .default
        case .forest: return .serif
        case .synthwave: return .default
        case .coal: return .default
        case .rose: return .rounded
        case .desert: return .serif
        case .sapphire: return .default
        case .ice: return .default
        case .coral: return .rounded
        case .coffee: return .serif
        case .retro: return .monospaced
        case .paper: return .serif
        }
    }

    /// Tüm temalarda aynı: kart ve düğme köşeleri.
    var cornerRadius: CGFloat { 20 }

    /// Oyun alanı çerçevesi keskin köşeli.
    var boardRadius: CGFloat { 0 }

    /// Tüm temalarda aynı zemin deseni: yuvarlatılmış kareler.
    var gridStyle: GridStyle { .tiles }

    var snakeStyle: SnakeStyle { squareSnake ? .blocky : .round }

    // Arayüz ölçüleri
    var cardRadius: CGFloat { min(cornerRadius, 24) }
    var cardFill: Color { card }
    var cardStrokeWidth: CGFloat { squareSnake ? 1.5 : 1 }

    // MARK: Renkler

    var backgroundGradient: [Color] {
        switch self {
        case .neon: return [c(0.03, 0.03, 0.09), c(0.07, 0.03, 0.16)]
        case .sunset: return [c(0.12, 0.04, 0.14), c(0.32, 0.09, 0.15)]
        case .matrix: return [c(0.00, 0.03, 0.01), c(0.00, 0.09, 0.03)]
        case .midnight: return [c(0.00, 0.00, 0.00), c(0.02, 0.02, 0.04)]
        case .ocean: return [c(0.00, 0.07, 0.14), c(0.00, 0.16, 0.26)]
        case .lava: return [c(0.05, 0.02, 0.02), c(0.17, 0.05, 0.02)]
        case .forest: return [c(0.02, 0.07, 0.04), c(0.05, 0.13, 0.07)]
        case .synthwave: return [c(0.05, 0.00, 0.12), c(0.22, 0.02, 0.30)]
        case .coal: return [c(0.10, 0.11, 0.13), c(0.17, 0.18, 0.21)]
        case .rose: return [c(0.14, 0.03, 0.08), c(0.30, 0.06, 0.16)]
        case .desert: return [c(0.20, 0.15, 0.10), c(0.30, 0.22, 0.14)]
        case .sapphire: return [c(0.02, 0.04, 0.20), c(0.05, 0.10, 0.38)]
        case .ice: return [c(0.13, 0.17, 0.24), c(0.20, 0.27, 0.37)]
        case .coral: return [c(0.02, 0.13, 0.13), c(0.04, 0.22, 0.20)]
        case .coffee: return [c(0.10, 0.06, 0.04), c(0.20, 0.12, 0.07)]
        case .retro: return [c(0.42, 0.50, 0.30), c(0.38, 0.46, 0.27)]
        case .paper: return [c(0.74, 0.70, 0.60), c(0.66, 0.62, 0.52)]
        }
    }

    var background: Color { backgroundGradient[0] }

    /// Arka plandaki iki ışık lekesi (her temada vardır).
    var orbs: [Color] {
        switch self {
        case .neon: return [c(0.20, 1.00, 0.80), c(0.45, 0.25, 1.00)]
        case .sunset: return [c(1.00, 0.45, 0.25), c(0.95, 0.20, 0.50)]
        case .matrix: return [c(0.00, 0.90, 0.30), c(0.00, 0.50, 0.20)]
        case .midnight: return [c(0.45, 0.50, 0.80), c(0.30, 0.30, 0.45)]
        case .ocean: return [c(0.00, 0.75, 0.85), c(0.10, 0.40, 0.90)]
        case .lava: return [c(1.00, 0.30, 0.05), c(0.80, 0.10, 0.05)]
        case .forest: return [c(0.20, 0.75, 0.35), c(0.55, 0.45, 0.15)]
        case .synthwave: return [c(1.00, 0.15, 0.65), c(0.20, 0.85, 1.00)]
        case .coal: return [c(1.00, 0.60, 0.20), c(0.50, 0.55, 0.65)]
        case .rose: return [c(1.00, 0.35, 0.55), c(0.80, 0.20, 0.40)]
        case .desert: return [c(0.90, 0.60, 0.30), c(0.70, 0.45, 0.25)]
        case .sapphire: return [c(0.25, 0.45, 1.00), c(0.50, 0.30, 1.00)]
        case .ice: return [c(0.55, 0.80, 1.00), c(0.70, 0.85, 0.95)]
        case .coral: return [c(1.00, 0.45, 0.40), c(0.20, 0.80, 0.70)]
        case .coffee: return [c(0.80, 0.50, 0.25), c(0.50, 0.30, 0.20)]
        case .retro: return [c(0.30, 0.40, 0.22), c(0.55, 0.62, 0.40)]
        case .paper: return [c(0.60, 0.50, 0.35), c(0.50, 0.50, 0.45)]
        }
    }

    var board: Color {
        switch self {
        case .neon: return c(0.06, 0.06, 0.15)
        case .sunset: return c(0.13, 0.05, 0.14)
        case .matrix: return c(0.00, 0.06, 0.02)
        case .midnight: return c(0.02, 0.02, 0.03)
        case .ocean: return c(0.00, 0.10, 0.19)
        case .lava: return c(0.08, 0.03, 0.03)
        case .forest: return c(0.03, 0.09, 0.05)
        case .synthwave: return c(0.08, 0.02, 0.16)
        case .coal: return c(0.13, 0.14, 0.17)
        case .rose: return c(0.17, 0.04, 0.10)
        case .desert: return c(0.26, 0.20, 0.14)
        case .sapphire: return c(0.03, 0.06, 0.26)
        case .ice: return c(0.17, 0.22, 0.31)
        case .coral: return c(0.03, 0.17, 0.17)
        case .coffee: return c(0.14, 0.09, 0.06)
        case .retro: return c(0.52, 0.60, 0.38)
        case .paper: return c(0.82, 0.78, 0.68)
        }
    }

    var grid: Color { isLight ? Color.black.opacity(0.06) : Color.white.opacity(0.05) }

    var text: Color {
        switch self {
        case .matrix: return c(0.72, 1.00, 0.78)
        case .forest: return c(0.80, 0.95, 0.82)
        case .desert: return c(0.96, 0.92, 0.84)
        case .ice: return c(0.92, 0.96, 1.00)
        case .retro: return c(0.07, 0.12, 0.07)
        case .paper: return c(0.14, 0.12, 0.10)
        default: return .white
        }
    }

    var accent: Color {
        switch self {
        case .neon: return c(0.20, 1.00, 0.80)
        case .sunset: return c(1.00, 0.55, 0.30)
        case .matrix: return c(0.15, 1.00, 0.40)
        case .midnight: return c(0.80, 0.85, 1.00)
        case .ocean: return c(0.25, 0.85, 0.95)
        case .lava: return c(1.00, 0.42, 0.12)
        case .forest: return c(0.45, 0.90, 0.40)
        case .synthwave: return c(1.00, 0.25, 0.75)
        case .coal: return c(1.00, 0.62, 0.20)
        case .rose: return c(1.00, 0.45, 0.62)
        case .desert: return c(0.95, 0.75, 0.45)
        case .sapphire: return c(0.95, 0.80, 0.35)
        case .ice: return c(0.65, 0.85, 1.00)
        case .coral: return c(1.00, 0.55, 0.45)
        case .coffee: return c(0.95, 0.75, 0.50)
        case .retro: return c(0.07, 0.12, 0.07)
        case .paper: return c(0.15, 0.12, 0.10)
        }
    }

    /// Dolgulu (accent) zemin üzerindeki yazı/simge rengi.
    var onAccent: Color {
        switch self {
        case .retro, .paper: return board
        default: return c(0.03, 0.03, 0.09)
        }
    }

    var card: Color { isLight ? Color.black.opacity(0.06) : Color.white.opacity(0.07) }
    var cardStroke: Color { isLight ? Color.black.opacity(0.08) : Color.white.opacity(0.10) }

    var headRGB: RGB {
        switch self {
        case .neon: return RGB(r: 0.20, g: 1.00, b: 0.80)
        case .sunset: return RGB(r: 1.00, g: 0.72, b: 0.25)
        case .matrix: return RGB(r: 0.80, g: 1.00, b: 0.85)
        case .midnight: return RGB(r: 1.00, g: 1.00, b: 1.00)
        case .ocean: return RGB(r: 0.55, g: 0.95, b: 1.00)
        case .lava: return RGB(r: 1.00, g: 0.85, b: 0.35)
        case .forest: return RGB(r: 0.75, g: 1.00, b: 0.45)
        case .synthwave: return RGB(r: 0.30, g: 0.95, b: 1.00)
        case .coal: return RGB(r: 1.00, g: 0.62, b: 0.18)
        case .rose: return RGB(r: 1.00, g: 0.60, b: 0.72)
        case .desert: return RGB(r: 0.97, g: 0.85, b: 0.58)
        case .sapphire: return RGB(r: 1.00, g: 0.88, b: 0.40)
        case .ice: return RGB(r: 0.92, g: 0.98, b: 1.00)
        case .coral: return RGB(r: 1.00, g: 0.55, b: 0.48)
        case .coffee: return RGB(r: 1.00, g: 0.92, b: 0.78)
        case .retro: return RGB(r: 0.07, g: 0.12, b: 0.07)
        case .paper: return RGB(r: 0.12, g: 0.10, b: 0.08)
        }
    }

    var tailRGB: RGB {
        switch self {
        case .neon: return RGB(r: 0.45, g: 0.25, b: 1.00)
        case .sunset: return RGB(r: 0.92, g: 0.22, b: 0.48)
        case .matrix: return RGB(r: 0.00, g: 0.50, b: 0.18)
        case .midnight: return RGB(r: 0.35, g: 0.40, b: 0.55)
        case .ocean: return RGB(r: 0.05, g: 0.35, b: 0.80)
        case .lava: return RGB(r: 0.85, g: 0.10, b: 0.05)
        case .forest: return RGB(r: 0.10, g: 0.45, b: 0.20)
        case .synthwave: return RGB(r: 1.00, g: 0.15, b: 0.65)
        case .coal: return RGB(r: 0.95, g: 0.82, b: 0.55)
        case .rose: return RGB(r: 0.85, g: 0.20, b: 0.45)
        case .desert: return RGB(r: 0.78, g: 0.42, b: 0.25)
        case .sapphire: return RGB(r: 0.95, g: 0.55, b: 0.15)
        case .ice: return RGB(r: 0.45, g: 0.68, b: 0.90)
        case .coral: return RGB(r: 1.00, g: 0.82, b: 0.50)
        case .coffee: return RGB(r: 0.78, g: 0.50, b: 0.25)
        case .retro: return RGB(r: 0.18, g: 0.26, b: 0.14)
        case .paper: return RGB(r: 0.45, g: 0.40, b: 0.34)
        }
    }

    /// Engeller: zeminden ve yılandan belirgin biçimde ayrışan, temaya özel renk.
    var obstacle: Color {
        switch self {
        case .neon: return c(0.55, 0.60, 0.95)
        case .sunset: return c(0.62, 0.52, 0.72)
        case .matrix: return c(0.14, 0.40, 0.22)
        case .midnight: return c(0.50, 0.52, 0.58)
        case .ocean: return c(0.80, 0.70, 0.50)
        case .lava: return c(0.52, 0.48, 0.48)
        case .forest: return c(0.38, 0.48, 0.40)
        case .synthwave: return c(0.38, 0.30, 0.80)
        case .coal: return c(0.50, 0.55, 0.62)
        case .rose: return c(0.85, 0.70, 0.40)
        case .desert: return c(0.62, 0.45, 0.36)
        case .sapphire: return c(0.55, 0.70, 1.00)
        case .ice: return c(0.58, 0.64, 0.78)
        case .coral: return c(0.85, 0.78, 0.60)
        case .coffee: return c(0.52, 0.38, 0.30)
        case .retro: return c(0.10, 0.16, 0.10)
        case .paper: return c(0.42, 0.33, 0.22)
        }
    }

    /// Engelin kenar çizgisi: koyu zeminde açık, açık zeminde koyu.
    var obstacleEdge: Color { isLight ? Color.black.opacity(0.35) : Color.white.opacity(0.40) }

    /// Hareketli engellerin rengi (yılandan, yemden ve sabit engellerden ayrışır).
    var hazard: Color {
        switch self {
        case .neon: return c(1.00, 0.45, 0.20)
        case .sunset: return c(1.00, 0.20, 0.25)
        case .matrix: return c(1.00, 0.35, 0.30)
        case .midnight: return c(1.00, 0.30, 0.20)
        case .ocean: return c(1.00, 0.30, 0.30)
        case .lava: return c(1.00, 0.50, 0.05)
        case .forest: return c(0.78, 0.62, 0.38)
        case .synthwave: return c(1.00, 0.55, 0.15)
        case .coal: return c(0.95, 0.90, 0.80)
        case .rose: return c(0.30, 0.80, 1.00)
        case .desert: return c(0.95, 0.25, 0.25)
        case .sapphire: return c(1.00, 0.30, 0.45)
        case .ice: return c(1.00, 0.62, 0.20)
        case .coral: return c(0.75, 0.30, 1.00)
        case .coffee: return c(0.85, 0.25, 0.15)
        case .retro: return c(0.07, 0.12, 0.07)
        case .paper: return c(0.20, 0.26, 0.45)
        }
    }

    func color(for kind: FoodKind) -> Color {
        if self == .retro { return c(0.07, 0.12, 0.07) }
        if kind == .normal {
            switch self {
        case .neon: return c(1.00, 0.25, 0.50)
        case .sunset: return c(0.40, 0.90, 0.90)
        case .matrix: return c(0.95, 1.00, 0.95)
        case .midnight: return c(1.00, 0.22, 0.30)
        case .ocean: return c(1.00, 0.60, 0.35)
        case .lava: return c(0.55, 0.95, 1.00)
        case .forest: return c(1.00, 0.45, 0.30)
        case .synthwave: return c(1.00, 0.92, 0.25)
        case .coal: return c(0.85, 0.92, 1.00)
        case .rose: return c(0.45, 0.95, 0.75)
        case .desert: return c(0.30, 0.85, 0.80)
        case .sapphire: return c(0.35, 1.00, 0.85)
        case .ice: return c(1.00, 0.50, 0.45)
        case .coral: return c(0.55, 0.90, 1.00)
        case .coffee: return c(0.30, 0.80, 0.75)
        case .retro: return c(0.07, 0.12, 0.07)
        case .paper: return c(0.65, 0.15, 0.12)
            }
        }
        if isLight {
            switch kind {
            case .golden: return c(0.80, 0.50, 0.05)
            case .slow:   return c(0.20, 0.45, 0.85)
            case .double: return c(0.15, 0.55, 0.28)
            default:      return c(0.55, 0.32, 0.85)
            }
        }
        switch kind {
        case .golden: return c(1.00, 0.85, 0.20)
        case .slow:   return c(0.40, 0.70, 1.00)
        case .double: return c(0.60, 1.00, 0.40)
        default:      return c(0.80, 0.60, 1.00)
        }
    }
}
