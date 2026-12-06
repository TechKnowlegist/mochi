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
    @Published private(set) var mood: MochiMood = .neutral
    @Published private(set) var energy: Double = 72 // 0...100, feeding system fills this in later

    // The view observes these to trigger a one-shot animation + sound/haptic
    // each time they change, via onChange(of:).
    @Published private(set) var currentIdleAction: IdleAction?
    @Published private(set) var idleActionID = 0
    @Published private(set) var isBlinking = false

    private var idleActionTimer: AnyCancellable?
    private var blinkTimer: AnyCancellable?

    init() {
        scheduleNextIdleAction()
        scheduleNextBlink()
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
        currentIdleAction = IdleAction.randomWeighted()
        idleActionID += 1
        scheduleNextIdleAction()
    }

    // MARK: - Blink loop (separate, faster cycle — independent of the
    // bigger idle actions so he never looks frozen between them)

    private func scheduleNextBlink() {
        let delay = Double.random(in: 2.5...5.5)
        blinkTimer = Just(())
            .delay(for: .seconds(delay), scheduler: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.fireBlink()
            }
    }

    private func fireBlink() {
        isBlinking = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { [weak self] in
            self?.isBlinking = false
        }
        scheduleNextBlink()
    }

    // MARK: - Interaction hooks (feeding/sleep/energy system lands later —
    // this just gives the view something real to call for now)

    func registerPet() {
        mood = .happy
    }
}
