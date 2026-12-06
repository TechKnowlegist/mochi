import CoreHaptics

final class HapticsConductor {
    private var engine: CHHapticEngine?
    private let supportsHaptics: Bool

    init() {
        supportsHaptics = CHHapticEngine.capabilitiesForHardware().supportsHaptics
        guard supportsHaptics else { return }
        do {
            let engine = try CHHapticEngine()
            engine.resetHandler = { [weak engine] in
                try? engine?.start()
            }
            engine.stoppedHandler = { _ in }
            try engine.start()
            self.engine = engine
        } catch {
            print("Mochi — failed to start haptic engine: \(error)")
        }
    }

    // MARK: - Mood vocabulary (paired with SoundEffects' mood tones)

    func playHappy() {
        playTransient(intensity: 0.6, sharpness: 0.5)
    }

    func playHungry() {
        playTransient(intensity: 0.7, sharpness: 0.7)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.13) { [weak self] in
            self?.playTransient(intensity: 0.7, sharpness: 0.7)
        }
    }

    func playSleepy() {
        playContinuous(intensity: 0.3, sharpness: 0.2, duration: 0.35)
    }

    func playExcited() {
        for i in 0..<3 {
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) * 0.09) { [weak self] in
                self?.playTransient(intensity: 0.5, sharpness: 0.8)
            }
        }
    }

    func playSad() {
        playTransient(intensity: 0.25, sharpness: 0.2)
    }

    // Tapping/petting gets a touch response but deliberately no sound
    // (see SoundEffects — petting is the one interaction that stays quiet),
    // so repeated pets never turn into a barrage of bleeps.
    func playPet() {
        playTransient(intensity: 0.5, sharpness: 0.6)
    }

    func playIdleNudge() {
        playTransient(intensity: 0.2, sharpness: 0.3)
    }

    func playDreamGift() {
        playTransient(intensity: 0.5, sharpness: 0.4)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
            self?.playTransient(intensity: 0.8, sharpness: 0.6)
        }
    }

    // MARK: - Low-level

    func playTransient(intensity: Float, sharpness: Float) {
        guard supportsHaptics, let engine else { return }
        let event = CHHapticEvent(
            eventType: .hapticTransient,
            parameters: [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: intensity),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: sharpness),
            ],
            relativeTime: 0
        )
        play(event)
    }

    func playContinuous(intensity: Float, sharpness: Float, duration: Double) {
        guard supportsHaptics, let engine else { return }
        let event = CHHapticEvent(
            eventType: .hapticContinuous,
            parameters: [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: intensity),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: sharpness),
            ],
            relativeTime: 0,
            duration: duration
        )
        play(event)
    }

    private func play(_ event: CHHapticEvent) {
        guard supportsHaptics, let engine else { return }
        do {
            let pattern = try CHHapticPattern(events: [event], parameters: [])
            let player = try engine.makePlayer(with: pattern)
            try player.start(atTime: CHHapticTimeImmediate)
        } catch {
            print("Mochi — failed to play haptic: \(error)")
        }
    }
}
