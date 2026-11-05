<div align="center">

```
 ____  _   _ _     ____  _   _    _    _  _______
|  _ \| | | | |   / ___|| \ | |  / \  | |/ / ____|
| |_) | | | | |   \___ \|  \| | / _ \ | ' /|  _|
|  __/| |_| | |___ ___) | |\  |/ ___ \| . \| |___
|_|    \___/|_____|____/|_| \_/_/   \_\_|\_\_____|
```

### Snake. Reimagined with neon, quests and online duels.

![Platform](https://img.shields.io/badge/platform-iOS%2017%2B-black)
![Swift](https://img.shields.io/badge/Swift-5.9-orange)
![SwiftUI](https://img.shields.io/badge/SwiftUI-blue)
![Status](https://img.shields.io/badge/App%20Store-Live-brightgreen)

[**Download on the App Store**](https://apps.apple.com/tr/app/id6822023376)

</div>

> This repository contains a **partial showcase** of Pulsnake: the game engine and the model layer. The full source is proprietary.

## 🎯 About

Pulsnake is a modern take on the classic snake game, built entirely with **SwiftUI** and **Combine**. It adds a 100-level Adventure mode, a daily challenge, online 1v1 duels, 17 themes, XP and ranks, and 79 achievements, all in a game that stays fast and fluid.

<p align="center">
  <img src="Screenshots/menu.png" width="180" />
  <img src="Screenshots/game.png" width="180" />
  <img src="Screenshots/themes.png" width="180" />
</p>

## ✨ Features

### Core Gameplay
- **7 modes:** Classic, Wrap (no walls), Obstacles, Moving Obstacles, Dark, Time Attack, Daily Challenge
- **3 difficulties:** Easy / Normal / Hard
- **5 food types:** normal, golden, slow-down, double points, ghost, plus a combo multiplier (×2, ×3)
- UI-independent engine with a seeded RNG, so the same seed always plays the same

### 🗺️ Adventure Mode
- **100 levels across 10 worlds**, with a boss every 10th level
- Goals that vary: eat, score, length, survive, bonus food, combo
- Lives system (watch a rewarded ad to earn one), Adventure XP and a shop for shields, slow-downs and extra time
- Unlockable snake skins and an Adventure leaderboard (Game Center)
- Progress syncs through **iCloud** with a never-lose merge rule

<p align="center">
  <img src="Screenshots/adventure.png" width="180" />
  <img src="Screenshots/adventure-game.png" width="180" />
  <img src="Screenshots/shop.png" width="180" />
</p>

### 🏁 Online 1v1
- Create a room with a 6-digit code, or join one with the code
- Two snakes race on the same board in real time; a rematch and a streak counter follow each round
- **No server needed:** the room code is a Game Center `playerGroup`, and the lower player ID runs the simulation

### Progression
- XP, levels and ranks (Rookie → Legend)
- 3 daily quests (seeded by date, identical for everyone) with a chest reward
- **79 achievements** in 7 categories and 4 tiers (Bronze / Silver / Gold / Platinum)
- Stats: last 7 days chart, personal bests per mode

### Themes & Polish
- **17 themes** (Neon, Sunset, Matrix, Midnight, Ocean, Lava, Forest, Synthwave and more), unlocked as you level up
- Sound effects, background music, haptics, particle effects
- Home screen widget, Game Center leaderboards, score sharing
- Turkish and English localization

## 🏗️ Architecture

```
Pulsnake/
├── Engine/            # Game logic, independent from the UI (included here)
├── Models/            # Direction, mode, difficulty, food, theme, Adventure catalog (included here)
├── Services/          # Scores, stats and achievements, Game Center, iCloud sync, audio, ads
├── Views/             # SwiftUI screens, Canvas-based board rendering
└── Localization/      # Turkish / English strings
```

**Key patterns**
- `ObservableObject` with `@Published` and Combine
- A game engine decoupled from the UI, fed by a seeded RNG
- Deterministic Adventure catalog: the same level number always produces the same level
- Counter-based progress storage, merged through `NSUbiquitousKeyValueStore` (max for counters, union for sets)

## 🛠️ Tech Stack

| | |
|---|---|
| Language | Swift 5.9 |
| UI | SwiftUI, Canvas |
| Reactive | Combine |
| Online | Game Center (`playerGroup` rooms, no server) |
| Persistence | UserDefaults, iCloud key-value store |
| Ads | Google AdMob (banner, interstitial, rewarded) |
| Minimum | iOS 17 |

## 🗺️ Roadmap

- [x] App Store launch
- [x] Adventure mode (100 levels)
- [x] Online 1v1
- [x] iCloud sync
- [ ] iPad support
- [ ] Android version (Kotlin), in progress

## 👨‍💻 Developer

**Yunus Emre Altınel** · iOS developer

## 📄 License

Proprietary. All rights reserved. The code in this repository is shown for portfolio purposes only and may not be copied, modified or redistributed.

---

<div align="center">Built with ♥ in Swift · Designed for snake lovers</div>
