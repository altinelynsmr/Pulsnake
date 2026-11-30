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

    static func string(daysAgo n: Int) -> String {
        string(for: Calendar.current.date(byAdding: .day, value: -n, to: Date()) ?? Date())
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
    case lcd   // Retro LCD: ilk tema, baştan açık
    case neon, sunset, matrix, midnight, ocean, lava, forest, synthwave, coal, rose, desert, sapphire, ice, coral, coffee, retro, paper
    case mustard, copper

    var id: String { rawValue }

    var title: String {
        switch self {
        case .neon: return L("Gece Moru")
        case .sunset: return L("Alacakaranlık")
        case .matrix: return L("Zeytin")
        case .midnight: return L("Siyah Beyaz")
        case .ocean: return L("Lagün")
        case .lava: return L("Vişne")
        case .forest: return L("Zümrüt")
        case .synthwave: return L("Lavanta")
        case .coal: return L("Fırtına")
        case .rose: return L("Toz Pembe")
        case .desert: return L("Kil")
        case .sapphire: return L("Safir")
        case .ice: return L("Deniz Camı")
        case .coral: return L("Mercan")
        case .coffee: return L("Kahve")
        case .retro: return L("Arduvaz")
        case .paper: return L("Erik")
        case .lcd: return L("Retro LCD")
        case .mustard: return L("Hardal")
        case .copper: return L("Bakır")
        }
    }

    var tagline: String {
        switch self {
        case .neon: return L("Derin mor ve parlayan lavanta")
        case .sunset: return L("Lacivert gökyüzü, kehribar ışık")
        case .matrix: return L("Zeytin yeşili ve altın")
        case .midnight: return L("Siyah, gri ve beyaz")
        case .ocean: return L("Koyu turkuaz ve deniz mavisi")
        case .lava: return L("Koyu vişne ve krem")
        case .forest: return L("Zümrüt ve nane yeşili")
        case .synthwave: return L("Çivit moru ve lavanta")
        case .coal: return L("Fırtına bulutu grisi")
        case .rose: return L("Gül kurusu ve şarap")
        case .desert: return L("Pişmiş kil ve sıcak kum")
        case .sapphire: return L("Safir ve buz mavisi")
        case .ice: return L("Deniz camı ve nane")
        case .coral: return L("Mercan, pembe ve şeftali")
        case .coffee: return L("Sıcak kahve köpüğü")
        case .retro: return L("Arduvaz ve gümüş")
        case .paper: return L("Erik moru ve pudra")
        case .lcd: return L("Eski telefon ekranı")
        case .mustard: return L("Sıcak hardal ve kum")
        case .copper: return L("Bakır ve koyu turkuaz")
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

    /// Açık zeminli temalar (yalnızca Mercan): yazı koyu, parıltı yok.
    var isLight: Bool { self == .lcd }
    var glows: Bool { !isLight }
    /// Tüm temalarda yılan kareli.
    var squareSnake: Bool { true }

    var fontDesign: Font.Design {
        switch self {
        case .neon: return .rounded
        case .sunset: return .serif
        case .matrix: return .serif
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
        case .retro: return .default
        case .paper: return .serif
        case .lcd: return .monospaced
        case .mustard: return .serif
        case .copper: return .rounded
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

    // Tek kaynak: her temanın renk paleti (hex). Temaları değiştirmek için yalnızca `pal` tablosunu düzenle.
    private struct Pal {
        let bg0, bg1, orb1, orb2, board, text, accent, onAccent, head, tail, obstacle, edge, hazard, food: UInt32
        let golden, slow, double, ghost: UInt32
    }

    private var pal: Pal {
        switch self {
        case .neon:  // Gece Moru
            return Pal(bg0: 0x0B0720, bg1: 0x25134D, orb1: 0x9D71E8, orb2: 0x6A2FC8, board: 0x0B0720,
                       text: 0xD1B8FF, accent: 0x9D71E8, onAccent: 0x0B0720, head: 0xD1B8FF, tail: 0x6A2FC8,
                       obstacle: 0x6A2FC8, edge: 0xD1B8FF, hazard: 0x9D71E8, food: 0xF2E9FF,
                       golden: 0xFFD933, slow: 0x66B2FF, double: 0x99FF66, ghost: 0xCC99FF)
        case .sunset:  // Alacakaranlık
            return Pal(bg0: 0x0B132B, bg1: 0x1C2541, orb1: 0xD97706, orb2: 0x3A506B, board: 0x0B132B,
                       text: 0x5BC0DE, accent: 0xD97706, onAccent: 0x0B132B, head: 0xF4D6B0, tail: 0xD97706,
                       obstacle: 0x3A506B, edge: 0x5BC0DE, hazard: 0x5BC0DE, food: 0xD97706,
                       golden: 0xFFD933, slow: 0x66B2FF, double: 0x99FF66, ghost: 0xCC99FF)
        case .matrix:  // Zeytin
            return Pal(bg0: 0x0B0F0D, bg1: 0x1F2A1F, orb1: 0xB08D57, orb2: 0x3E5A3F, board: 0x0B0F0D,
                       text: 0x8CA98C, accent: 0xB08D57, onAccent: 0x0B0F0D, head: 0xD9C9A3, tail: 0xB08D57,
                       obstacle: 0x3E5A3F, edge: 0x8CA98C, hazard: 0x8CA98C, food: 0xB08D57,
                       golden: 0xFFD933, slow: 0x66B2FF, double: 0x99FF66, ghost: 0xCC99FF)
        case .midnight:  // Siyah Beyaz
            return Pal(bg0: 0x0B0B0B, bg1: 0x1A1A1A, orb1: 0x6B6B6B, orb2: 0x333333, board: 0x0B0B0B,
                       text: 0xD9D9D9, accent: 0x6B6B6B, onAccent: 0x0B0B0B, head: 0xFFFFFF, tail: 0x6B6B6B,
                       obstacle: 0x333333, edge: 0xD9D9D9, hazard: 0xB01E1E, food: 0xD9D9D9,
                       golden: 0xFFD933, slow: 0x66B2FF, double: 0x99FF66, ghost: 0xCC99FF)
        case .ocean:  // Lagün
            return Pal(bg0: 0x04181C, bg1: 0x08323A, orb1: 0x2EC4B6, orb2: 0x1E8F9A, board: 0x062229,
                       text: 0xB8E6E6, accent: 0x2EC4B6, onAccent: 0x04181C, head: 0x9BF0E0, tail: 0x1E8F9A,
                       obstacle: 0x1F5A6B, edge: 0xBDE8EA, hazard: 0xFF4D6D, food: 0xFFB703,
                       golden: 0xFFD933, slow: 0x66B2FF, double: 0x99FF66, ghost: 0xCC99FF)
        case .lava:  // Vişne
            return Pal(bg0: 0x2B0A14, bg1: 0x4A1424, orb1: 0xA63A55, orb2: 0x7A2A3F, board: 0x1F0710,
                       text: 0xF0D4DA, accent: 0xD98597, onAccent: 0x1F0710, head: 0xF3C6CF, tail: 0xA63A55,
                       obstacle: 0x7A2A3F, edge: 0xF0D4DA, hazard: 0x3FB6A8, food: 0xF5E6C8,
                       golden: 0xFFD933, slow: 0x66B2FF, double: 0x99FF66, ghost: 0xCC99FF)
        case .forest:  // Zümrüt
            return Pal(bg0: 0x0F3D2E, bg1: 0x166534, orb1: 0xA8D5BA, orb2: 0x4C956C, board: 0x0F3D2E,
                       text: 0xE6F2EA, accent: 0xA8D5BA, onAccent: 0x0F3D2E, head: 0xF9FCF8, tail: 0xA8D5BA,
                       obstacle: 0x4C956C, edge: 0xE6F2EA, hazard: 0xE6F2EA, food: 0xA8D5BA,
                       golden: 0xFFD933, slow: 0x66B2FF, double: 0x99FF66, ghost: 0xCC99FF)
        case .synthwave:  // Lavanta
            return Pal(bg0: 0x2D1B69, bg1: 0x5B3FB3, orb1: 0xCBB7F6, orb2: 0x8B6FD4, board: 0x2D1B69,
                       text: 0xE9E2FB, accent: 0xCBB7F6, onAccent: 0x2D1B69, head: 0xF8F7FF, tail: 0xCBB7F6,
                       obstacle: 0x8B6FD4, edge: 0xE9E2FB, hazard: 0xE9E2FB, food: 0xCBB7F6,
                       golden: 0xFFD933, slow: 0x66B2FF, double: 0x99FF66, ghost: 0xCC99FF)
        case .coal:  // Fırtına
            return Pal(bg0: 0x06141B, bg1: 0x11212D, orb1: 0x4A5C6A, orb2: 0x253745, board: 0x06141B,
                       text: 0x9BA8AB, accent: 0x9BA8AB, onAccent: 0x06141B, head: 0x9BA8AB, tail: 0x4A5C6A,
                       obstacle: 0x253745, edge: 0x9BA8AB, hazard: 0xE3E7E5, food: 0xFFFFFF,
                       golden: 0xFFD933, slow: 0x66B2FF, double: 0x99FF66, ghost: 0xCC99FF)
        case .rose:  // Toz Pembe
            return Pal(bg0: 0x4B0F1F, bg1: 0x7A3F56, orb1: 0xE8C9D0, orb2: 0xB78793, board: 0x4B0F1F,
                       text: 0xF7EFEF, accent: 0xE8C9D0, onAccent: 0x4B0F1F, head: 0xFFFCFA, tail: 0xE8C9D0,
                       obstacle: 0xB78793, edge: 0xF7EFEF, hazard: 0xF7EFEF, food: 0xE8C9D0,
                       golden: 0xFFD933, slow: 0x66B2FF, double: 0x99FF66, ghost: 0xCC99FF)
        case .desert:  // Kil
            return Pal(bg0: 0x3E2723, bg1: 0xA0522D, orb1: 0xE4C7A1, orb2: 0xD18B47, board: 0x3E2723,
                       text: 0xF6E8D9, accent: 0xE4C7A1, onAccent: 0x3E2723, head: 0xFEFCF8, tail: 0xE4C7A1,
                       obstacle: 0xD18B47, edge: 0xF6E8D9, hazard: 0xF6E8D9, food: 0xE4C7A1,
                       golden: 0xFFD933, slow: 0x66B2FF, double: 0x99FF66, ghost: 0xCC99FF)
        case .sapphire:  // Safir
            return Pal(bg0: 0x0B1D3A, bg1: 0x1E3A8A, orb1: 0x93C5FD, orb2: 0x3B82B8, board: 0x0B1D3A,
                       text: 0xDBEAFE, accent: 0x93C5FD, onAccent: 0x0B1D3A, head: 0xF8FAFC, tail: 0x93C5FD,
                       obstacle: 0x3B82B8, edge: 0xDBEAFE, hazard: 0xDBEAFE, food: 0x93C5FD,
                       golden: 0xFFD933, slow: 0x66B2FF, double: 0x99FF66, ghost: 0xCC99FF)
        case .ice:  // Deniz Camı
            return Pal(bg0: 0x0F4C5C, bg1: 0x187C81, orb1: 0xA8DADC, orb2: 0x2A9D8F, board: 0x0F4C5C,
                       text: 0xE0F7F4, accent: 0xA8DADC, onAccent: 0x0F4C5C, head: 0xF7FFFD, tail: 0xA8DADC,
                       obstacle: 0x2A9D8F, edge: 0xE0F7F4, hazard: 0xE0F7F4, food: 0xA8DADC,
                       golden: 0xFFD933, slow: 0x66B2FF, double: 0x99FF66, ghost: 0xCC99FF)
        case .coral:  // Mercan
            return Pal(bg0: 0x2A0F16, bg1: 0x4D1A26, orb1: 0xFB7185, orb2: 0x8C3A4A, board: 0x200A10,
                       text: 0xFFD9DE, accent: 0xFB7185, onAccent: 0x2A0F16, head: 0xFFE4E8, tail: 0xFB7185,
                       obstacle: 0x8C3A4A, edge: 0xFFD9DE, hazard: 0x5EC8D8, food: 0xFDBA74,
                       golden: 0xFFD933, slow: 0x66B2FF, double: 0x99FF66, ghost: 0xCC99FF)
        case .coffee:  // Kahve
            return Pal(bg0: 0x1A120E, bg1: 0x3A2418, orb1: 0x6B4A2E, orb2: 0x4A4A46, board: 0x1A120E,
                       text: 0xA88462, accent: 0xA88462, onAccent: 0x1A120E, head: 0xD5C4AE, tail: 0x6B4A2E,
                       obstacle: 0x4A4A46, edge: 0xA88462, hazard: 0x6B4A2E, food: 0xFFFFFF,
                       golden: 0xFFD933, slow: 0x66B2FF, double: 0x99FF66, ghost: 0xCC99FF)
        case .retro:  // Arduvaz
            return Pal(bg0: 0x0F172A, bg1: 0x334155, orb1: 0x94A3B8, orb2: 0x64748B, board: 0x0F172A,
                       text: 0xE2E8F0, accent: 0x94A3B8, onAccent: 0x0F172A, head: 0xF8FAFC, tail: 0x94A3B8,
                       obstacle: 0x64748B, edge: 0xE2E8F0, hazard: 0xE2E8F0, food: 0x94A3B8,
                       golden: 0xFFD933, slow: 0x66B2FF, double: 0x99FF66, ghost: 0xCC99FF)
        case .paper:  // Erik
            return Pal(bg0: 0x190019, bg1: 0x2B124C, orb1: 0x854F6C, orb2: 0x522B5B, board: 0x190019,
                       text: 0xDFB6B2, accent: 0x854F6C, onAccent: 0x190019, head: 0xFBE4DB, tail: 0x854F6C,
                       obstacle: 0x522B5B, edge: 0xDFB6B2, hazard: 0xDFB6B2, food: 0xFFF5F0,
                       golden: 0xFFD933, slow: 0x66B2FF, double: 0x99FF66, ghost: 0xCC99FF)
        case .lcd:  // Retro LCD
            return Pal(bg0: 0xA3B07A, bg1: 0x8F9C66, orb1: 0xA3B07A, orb2: 0xA3B07A, board: 0xB4C08C,
                       text: 0x1B2A14, accent: 0x1B2A14, onAccent: 0xB4C08C, head: 0x1B2A14, tail: 0x3F5230,
                       obstacle: 0x5A6B42, edge: 0x000000, hazard: 0x243619, food: 0x1B2E1B,
                       golden: 0x1B2E1B, slow: 0x1B2E1B, double: 0x1B2E1B, ghost: 0x1B2E1B)
        case .mustard:  // Hardal
            return Pal(bg0: 0x1C1A14, bg1: 0x2E2A1C, orb1: 0xD9A441, orb2: 0x6B6240, board: 0x14130E,
                       text: 0xEDE3C4, accent: 0xD9A441, onAccent: 0x14130E, head: 0xF0E6C8, tail: 0xC08A2E,
                       obstacle: 0x6B6240, edge: 0xEDE3C4, hazard: 0xC9573F, food: 0x8FD1B5,
                       golden: 0xFFD933, slow: 0x66B2FF, double: 0x99FF66, ghost: 0xCC99FF)
        case .copper:  // Bakır
            return Pal(bg0: 0x0F1F1E, bg1: 0x1A3330, orb1: 0xC98B5B, orb2: 0x3E6B66, board: 0x0A1615,
                       text: 0xDDEDE9, accent: 0xC98B5B, onAccent: 0x0A1615, head: 0xF1E2D3, tail: 0xC98B5B,
                       obstacle: 0x3E6B66, edge: 0xDDEDE9, hazard: 0xD9654F, food: 0xA8D8C4,
                       golden: 0xFFD933, slow: 0x66B2FF, double: 0x99FF66, ghost: 0xCC99FF)
        }
    }

    var backgroundGradient: [Color] { [hex(pal.bg0), hex(pal.bg1)] }

    var background: Color { backgroundGradient[0] }

    /// Arka plandaki iki ışık lekesi (her temada vardır).
    var orbs: [Color] { [hex(pal.orb1), hex(pal.orb2)] }

    var board: Color { hex(pal.board) }

    var grid: Color { hex(pal.text).opacity(0.07) }

    var text: Color { hex(pal.text) }

    var accent: Color { hex(pal.accent) }

    /// Dolgulu (accent) zemin üzerindeki yazı/simge rengi.
    var onAccent: Color { hex(pal.onAccent) }

    var card: Color { hex(pal.text).opacity(0.08) }
    var cardStroke: Color { hex(pal.text).opacity(0.14) }

    var headRGB: RGB { rgb(pal.head) }

    var tailRGB: RGB { rgb(pal.tail) }

    /// Engeller: zeminden ve yılandan belirgin biçimde ayrışan, temaya özel renk.
    var obstacle: Color { hex(pal.obstacle) }

    /// Engelin kenar çizgisi: koyu zeminde açık, açık zeminde koyu.
    var obstacleEdge: Color { hex(pal.edge).opacity(0.75) }

    /// Yem üzerindeki sembol rengi (zemin rengi).
    var foodSymbol: Color { hex(pal.board) }

    /// Hareketli engellerin rengi (yılandan, yemden ve sabit engellerden ayrışır).
    var hazard: Color { hex(pal.hazard) }

    func color(for kind: FoodKind) -> Color {
        switch kind {
        case .normal: return hex(pal.food)
        case .golden: return hex(pal.golden)
        case .slow:   return hex(pal.slow)
        case .double: return hex(pal.double)
        case .ghost:  return hex(pal.ghost)
        }
    }

    private func hex(_ v: UInt32) -> Color { rgb(v).color }

    private func rgb(_ v: UInt32) -> RGB {
        RGB(r: Double((v >> 16) & 0xFF) / 255, g: Double((v >> 8) & 0xFF) / 255, b: Double(v & 0xFF) / 255)
    }
}
