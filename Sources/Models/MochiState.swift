import Foundation
import Combine

enum MochiMood {
    case happy, hungry, sleepy, excited, sad, neutral
}

// A deliberately large set of idle actions — the whole point is that he
// never settles into an obviously-looping routine. `weight` controls how
// often each one gets picked; small/subtle actions are common, the
// delightful rare ones (peekHide) are intentionally uncommon so they stay
// a surprise instead of becoming just another animation you tune out.
enum IdleAction: CaseIterable {
    case lookLeft
    case lookRight
    case lookUp
    case bounce
    case twitch
    case squish
    case stretch
    case wiggle
    case spin
    case pretendPlay
    case peekHide

    var weight: Double {
        switch self {
        case .lookLeft, .lookRight, .lookUp: return 3
        case .bounce, .twitch, .wiggle: return 2.5
        case .squish, .stretch: return 2
        case .spin, .pretendPlay: return 1
        case .peekHide: return 0.4
        }
    }

    static func randomWeighted() -> IdleAction {
        let total = allCases.reduce(0) { $0 + $1.weight }
        var roll = Double.random(in: 0..<total)
        for action in allCases {
            if roll < action.weight { return action }
            roll -= action.weight
        }
        return .lookLeft
    }
}

@MainActor
final class MochiState: ObservableObject {
    // MARK: - Core published state

    @Published private(set) var mood: MochiMood = .neutral
    @Published private(set) var energy: Double = 72 // 0...100

    @Published private(set) var mealsEatenToday = 0
    @Published private(set) var snacksEatenToday = 0
    @Published private(set) var dessertsEatenToday = 0

    @Published private(set) var isAsleep = false
    @Published var bedtimeHour = 21
    @Published var bedtimeMinute = 0

    @Published private(set) var inventory: [GiftItem] = []
    @Published var equippedHat: GiftItem?
    @Published private(set) var lastDreamGift: GiftItem?
    @Published private(set) var showDreamGiftReveal = false

    // The view observes these to trigger a one-shot animation + sound/haptic
    // each time they change, via onChange(of:).
    @Published private(set) var currentIdleAction: IdleAction?
    @Published private(set) var idleActionID = 0
    @Published private(set) var isBlinking = false
    @Published private(set) var specialReactionID = 0
    @Published private(set) var lastSpecialReaction: SpecialReaction?
    @Published private(set) var playRequestID = 0
    @Published private(set) var hugRequestID = 0

    enum SpecialReaction {
        case rapidPetGiggle
        case midnightOwl
    }

    // MARK: - Tuning constants

    private let awakeDecayPerHour = 5.0
    private let sleepRegenPerHour = 12.0
    private let sleepGoalHours = 8.0
    private let giftRollMinHours = 2.0
    private let giftRollChance = 0.22
    private let sadAfterHours = 10.0

    // MARK: - Private tracking

    private var lastInteractionDate = Date()
    private var sleepStartedAt: Date?
    private var lastMidnightEggDay: String?
    private var recentPetTimestamps: [Date] = []

    private var idleActionTimer: AnyCancellable?
    private var blinkTimer: AnyCancellable?

    private let defaults = UserDefaults.standard

    init() {
        load()
        catchUpElapsedTime()
        scheduleNextIdleAction()
        scheduleNextBlink()
        NotificationManager.shared.requestPermission()
        NotificationManager.shared.scheduleBedtime(hour: bedtimeHour, minute: bedtimeMinute)
        rescheduleStateNotifications()
    }

    // MARK: - Idle action loop

    private func scheduleNextIdleAction() {
        let delay = Double.random(in: 3.5...8.5)
        idleActionTimer = Just(())
            .delay(for: .seconds(delay), scheduler: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.fireIdleAction()
            }
    }

    private func fireIdleAction() {
        guard !isAsleep else {
            scheduleNextIdleAction()
            return
        }
        currentIdleAction = IdleAction.randomWeighted()
        idleActionID += 1
        scheduleNextIdleAction()
    }

    private func scheduleNextBlink() {
        let delay = Double.random(in: 2.5...5.5)
        blinkTimer = Just(())
            .delay(for: .seconds(delay), scheduler: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.fireBlink()
            }
    }

    private func fireBlink() {
        if !isAsleep {
            isBlinking = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { [weak self] in
                self?.isBlinking = false
            }
        }
        scheduleNextBlink()
    }

    // MARK: - Petting

    func registerPet() {
        guard !isAsleep else { return }
        lastInteractionDate = Date()
        recomputeMood()

        let now = Date()
        recentPetTimestamps.append(now)
        recentPetTimestamps.removeAll { now.timeIntervalSince($0) > 2.5 }
        if recentPetTimestamps.count >= 5 {
            recentPetTimestamps.removeAll()
            lastSpecialReaction = .rapidPetGiggle
            specialReactionID += 1
        }

        NotificationManager.shared.cancelCheckIn()
        save()
    }

    // MARK: - Feeding

    func dailyCount(for category: FoodCategory) -> Int {
        switch category {
        case .meals: return mealsEatenToday
        case .snacks: return snacksEatenToday
        case .desserts: return dessertsEatenToday
        }
    }

    func canFeed(_ food: FoodItem) -> Bool {
        guard !isAsleep else { return false }
        guard dailyCount(for: food.category) < food.category.dailyLimit else { return false }
        guard energy + Double(food.energyPoints) <= 100 else { return false }
        return true
    }

    @discardableResult
    func feed(_ food: FoodItem) -> Bool {
        guard canFeed(food) else { return false }
        energy = min(100, energy + Double(food.energyPoints))
        switch food.category {
        case .meals: mealsEatenToday += 1
        case .snacks: snacksEatenToday += 1
        case .desserts: dessertsEatenToday += 1
        }
        lastInteractionDate = Date()
        mood = .happy
        NotificationManager.shared.cancelCheckIn()
        rescheduleStateNotifications()
        save()
        return true
    }

    // MARK: - Sleep

    func goToSleepNow() {
        guard !isAsleep else { return }
        isAsleep = true
        sleepStartedAt = Date()
        mood = .sleepy
        save()
    }

    func wakeUpNow() {
        guard isAsleep, let startedAt = sleepStartedAt else { return }
        let hoursSlept = Date().timeIntervalSince(startedAt) / 3600
        finishSleep(hoursSlept: hoursSlept)
    }

    private func finishSleep(hoursSlept: Double) {
        isAsleep = false
        sleepStartedAt = nil
        lastInteractionDate = Date()

        if hoursSlept >= giftRollMinHours {
            let chance = min(giftRollChance, giftRollChance * (hoursSlept / sleepGoalHours))
            if Double.random(in: 0...1) < chance {
                let gift = GiftCatalog.rollRandomGift()
                inventory.append(gift)
                lastDreamGift = gift
                showDreamGiftReveal = true
            }
        }
        recomputeMood()
        rescheduleStateNotifications()
        save()
    }

    func dismissDreamGiftReveal() {
        showDreamGiftReveal = false
    }

    // MARK: - Time catch-up (the app doesn't run in the background — this
    // replays whatever should have happened since it was last open)

    private func catchUpElapsedTime() {
        let now = Date()
        let last = lastActiveDate ?? now
        guard now > last else {
            lastActiveDate = now
            resetDailyCountsIfNeeded(now: now)
            return
        }

        if isAsleep, let startedAt = sleepStartedAt {
            applySleepRegen(from: last, to: now)
            let hoursSlept = now.timeIntervalSince(startedAt) / 3600
            if hoursSlept >= sleepGoalHours {
                finishSleep(hoursSlept: hoursSlept)
            }
        } else {
            // Did a scheduled bedtime occur between the last time the app
            // was open and now? If so, split the gap: awake decay up to
            // that moment, then sleep regen from that moment to now.
            if let bedtime = mostRecentBedtimeOccurrence(after: last, upTo: now) {
                applyAwakeDecay(from: last, to: bedtime)
                isAsleep = true
                sleepStartedAt = bedtime
                applySleepRegen(from: bedtime, to: now)
                let hoursSlept = now.timeIntervalSince(bedtime) / 3600
                if hoursSlept >= sleepGoalHours {
                    finishSleep(hoursSlept: hoursSlept)
                }
            } else {
                applyAwakeDecay(from: last, to: now)
            }
        }

        resetDailyCountsIfNeeded(now: now)
        lastActiveDate = now
        recomputeMood()
        rescheduleStateNotifications()
        save()
    }

    private func applyAwakeDecay(from start: Date, to end: Date) {
        let hours = max(0, end.timeIntervalSince(start) / 3600)
        energy = max(0, energy - hours * awakeDecayPerHour)
    }

    private func applySleepRegen(from start: Date, to end: Date) {
        let hours = max(0, end.timeIntervalSince(start) / 3600)
        energy = min(100, energy + hours * sleepRegenPerHour)
    }

    // Finds the most recent bedtime (hour:minute, today or the day before)
    // that falls strictly after `last` and at or before `now` — i.e. "did
    // bedtime happen while the app was closed."
    private func mostRecentBedtimeOccurrence(after last: Date, upTo now: Date) -> Date? {
        let calendar = Calendar.current
        for dayOffset in [0, -1, -2] {
            guard let dayBase = calendar.date(byAdding: .day, value: dayOffset, to: now) else { continue }
            var components = calendar.dateComponents([.year, .month, .day], from: dayBase)
            components.hour = bedtimeHour
            components.minute = bedtimeMinute
            guard let candidate = calendar.date(from: components) else { continue }
            if candidate > last && candidate <= now {
                return candidate
            }
        }
        return nil
    }

    private func resetDailyCountsIfNeeded(now: Date) {
        let key = Self.dayKey(for: now)
        if lastResetDay != key {
            mealsEatenToday = 0
            snacksEatenToday = 0
            dessertsEatenToday = 0
            lastResetDay = key
        }
    }

    // MARK: - Mood + notifications

    private func recomputeMood() {
        if isAsleep { mood = .sleepy; return }
        let hoursSinceInteraction = Date().timeIntervalSince(lastInteractionDate) / 3600
        if hoursSinceInteraction > sadAfterHours { mood = .sad; return }
        if energy < 25 { mood = .hungry; return }
        if energy > 80 { mood = .happy; return }
        mood = .neutral
    }

    func triggerExcited() {
        mood = .excited
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) { [weak self] in
            self?.recomputeMood()
        }
    }

    func requestPlay() {
        guard !isAsleep else { return }
        lastInteractionDate = Date()
        triggerExcited()
        playRequestID += 1
        NotificationManager.shared.cancelWantsToPlay()
        NotificationManager.shared.cancelCheckIn()
        save()
    }

    func requestHug() {
        guard !isAsleep else { return }
        lastInteractionDate = Date()
        mood = .happy
        hugRequestID += 1
        NotificationManager.shared.cancelCheckIn()
        save()
    }

    // Checks the real midnight-easter-egg condition when the app becomes
    // active — fires at most once per calendar day.
    func checkMidnightEasterEgg() {
        let now = Date()
        let hour = Calendar.current.component(.hour, from: now)
        let key = Self.dayKey(for: now)
        guard hour == 0, lastMidnightEggDay != key else { return }
        lastMidnightEggDay = key
        lastSpecialReaction = .midnightOwl
        specialReactionID += 1
        save()
    }

    private func rescheduleStateNotifications() {
        if !isAsleep {
            let hoursUntilHungry = max(0, (energy - 20) / awakeDecayPerHour)
            NotificationManager.shared.scheduleHungry(in: hoursUntilHungry)
            NotificationManager.shared.scheduleWantsToPlay(in: 6)
            NotificationManager.shared.scheduleCheckIn(in: 12)
        } else {
            NotificationManager.shared.cancelHungry()
            NotificationManager.shared.cancelWantsToPlay()
        }
    }

    func updateBedtime(hour: Int, minute: Int) {
        bedtimeHour = hour
        bedtimeMinute = minute
        NotificationManager.shared.scheduleBedtime(hour: hour, minute: minute)
        save()
    }

    // MARK: - App lifecycle hook (call from ContentView's scenePhase)

    func handleBecameActive() {
        catchUpElapsedTime()
        checkMidnightEasterEgg()
    }

    func handleWillResignActive() {
        lastActiveDate = Date()
        save()
    }

    // MARK: - Persistence (UserDefaults — small amount of simple data,
    // doesn't need anything heavier like CoreData/SwiftData)

    private static func dayKey(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }

    private var lastActiveDate: Date? {
        get { defaults.object(forKey: "mochi.lastActiveDate") as? Date }
        set { defaults.set(newValue, forKey: "mochi.lastActiveDate") }
    }

    private var lastResetDay: String? {
        get { defaults.string(forKey: "mochi.lastResetDay") }
        set { defaults.set(newValue, forKey: "mochi.lastResetDay") }
    }

    private func load() {
        energy = defaults.object(forKey: "mochi.energy") as? Double ?? 72
        mealsEatenToday = defaults.integer(forKey: "mochi.mealsEatenToday")
        snacksEatenToday = defaults.integer(forKey: "mochi.snacksEatenToday")
        dessertsEatenToday = defaults.integer(forKey: "mochi.dessertsEatenToday")
        isAsleep = defaults.bool(forKey: "mochi.isAsleep")
        sleepStartedAt = defaults.object(forKey: "mochi.sleepStartedAt") as? Date
        bedtimeHour = defaults.object(forKey: "mochi.bedtimeHour") as? Int ?? 21
        bedtimeMinute = defaults.object(forKey: "mochi.bedtimeMinute") as? Int ?? 0
        lastInteractionDate = defaults.object(forKey: "mochi.lastInteractionDate") as? Date ?? Date()
        lastMidnightEggDay = defaults.string(forKey: "mochi.lastMidnightEggDay")

        if let names = defaults.stringArray(forKey: "mochi.inventory") {
            inventory = names.compactMap { name in GiftCatalog.all.first { $0.name == name } }
        }
        if let hatName = defaults.string(forKey: "mochi.equippedHat") {
            equippedHat = GiftCatalog.all.first { $0.name == hatName }
        }
    }

    private func save() {
        defaults.set(energy, forKey: "mochi.energy")
        defaults.set(mealsEatenToday, forKey: "mochi.mealsEatenToday")
        defaults.set(snacksEatenToday, forKey: "mochi.snacksEatenToday")
        defaults.set(dessertsEatenToday, forKey: "mochi.dessertsEatenToday")
        defaults.set(isAsleep, forKey: "mochi.isAsleep")
        defaults.set(sleepStartedAt, forKey: "mochi.sleepStartedAt")
        defaults.set(bedtimeHour, forKey: "mochi.bedtimeHour")
        defaults.set(bedtimeMinute, forKey: "mochi.bedtimeMinute")
        defaults.set(lastInteractionDate, forKey: "mochi.lastInteractionDate")
        defaults.set(lastMidnightEggDay, forKey: "mochi.lastMidnightEggDay")
        defaults.set(inventory.map(\.name), forKey: "mochi.inventory")
        defaults.set(equippedHat?.name, forKey: "mochi.equippedHat")
    }
}
