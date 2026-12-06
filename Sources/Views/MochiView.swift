import SwiftUI

struct MochiView: View {
    @ObservedObject var state: MochiState
    private let sound = SoundEffects()
    private let haptics = HapticsConductor()

    @State private var dragOffset: CGSize = .zero
    @State private var pinchScale: CGFloat = 1.0

    // Driven by the current idle action — read by the body to apply the
    // right transform, then reset once the action's little animation ends.
    @State private var bodyRotation: Angle = .zero
    @State private var bodyScaleX: CGFloat = 1.0
    @State private var bodyScaleY: CGFloat = 1.0
    @State private var bodyBounce: CGFloat = 0
    @State private var eyeLookOffset: CGSize = .zero
    @State private var isPeeking = false
    @State private var breathingScale: CGFloat = 1.0

    private let bodySize: CGFloat = 180

    var body: some View {
        ZStack {
            body(for: state.mood)
            if let hat = state.equippedHat {
                Text(hat.emoji)
                    .font(.system(size: bodySize * 0.32))
                    .offset(y: -bodySize * 0.46)
            }
            if state.isAsleep {
                Text("Zzz")
                    .font(.headline.bold())
                    .foregroundStyle(.secondary)
                    .offset(x: bodySize * 0.4, y: -bodySize * 0.5)
            }
        }
        .offset(x: dragOffset.width, y: dragOffset.height + bodyBounce + (isPeeking ? bodySize * 0.55 : 0))
        .scaleEffect(x: bodyScaleX * pinchScale * (state.isAsleep ? breathingScale : 1), y: (state.isAsleep ? 0.75 * breathingScale : bodyScaleY * pinchScale))
        .rotationEffect(bodyRotation)
        .gesture(dragGesture)
        .simultaneousGesture(magnificationGesture)
        .onTapGesture { handleTap() }
        .onChange(of: state.idleActionID) { _, _ in
            if let action = state.currentIdleAction {
                perform(action)
            }
        }
        .onChange(of: state.specialReactionID) { _, _ in
            if let reaction = state.lastSpecialReaction {
                perform(special: reaction)
            }
        }
        .onChange(of: state.playRequestID) { _, _ in performPlay() }
        .onChange(of: state.hugRequestID) { _, _ in performHug() }
        .onChange(of: state.isAsleep) { _, asleep in
            if asleep {
                withAnimation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true)) {
                    breathingScale = 1.04
                }
            } else {
                withAnimation(.easeOut(duration: 0.3)) { breathingScale = 1.0 }
            }
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.6), value: dragOffset)
    }

    // MARK: - Visual body

    @ViewBuilder
    private func body(for mood: MochiMood) -> some View {
        ZStack {
            Circle()
                .fill(gradient(for: mood))
                .opacity(0.55)
                .overlay(Circle().fill(.ultraThinMaterial))
                .overlay(
                    Circle()
                        .trim(from: 0.55, to: 0.95)
                        .stroke(Color.white.opacity(0.5), lineWidth: bodySize * 0.05)
                        .rotationEffect(.degrees(-40))
                        .blur(radius: 2)
                )
                .overlay(Circle().strokeBorder(Color.white.opacity(0.35), lineWidth: 1))
                .frame(width: bodySize, height: bodySize)
                .animation(.easeInOut(duration: 0.6), value: moodKey(mood))

            eyes
        }
    }

    // A stable, Equatable-ish key so SwiftUI can animate the gradient
    // transition instead of snapping instantly between moods.
    private func moodKey(_ mood: MochiMood) -> Int {
        switch mood {
        case .happy: return 0
        case .hungry: return 1
        case .sleepy: return 2
        case .excited: return 3
        case .sad: return 4
        case .neutral: return 5
        }
    }

    // Mood-tinted glass — the translucent fill actually shifts color with
    // how he's feeling, instead of staying one fixed brand gradient.
    private func gradient(for mood: MochiMood) -> LinearGradient {
        let colors: [Color]
        switch mood {
        case .happy: colors = [AccentColors.nlGreen, AccentColors.nlSky]
        case .hungry: colors = [.orange, .yellow]
        case .sleepy: colors = [AccentColors.nlPurple, .indigo]
        case .excited: colors = [.pink, AccentColors.nlSky]
        case .sad: colors = [.gray, .blue.opacity(0.6)]
        case .neutral: colors = [AccentColors.nlGreen, AccentColors.nlSky]
        }
        return LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    private var eyes: some View {
        HStack(spacing: bodySize * 0.22) {
            eye
            eye
        }
        .offset(y: -bodySize * 0.05)
    }

    private var eye: some View {
        Capsule()
            .fill(Color.black.opacity(0.75))
            .frame(
                width: bodySize * 0.1,
                height: (state.isBlinking || state.isAsleep) ? bodySize * 0.02 : bodySize * 0.14
            )
            .offset(eyeLookOffset)
            .animation(.easeInOut(duration: 0.1), value: state.isBlinking)
    }

    // MARK: - Gestures

    private var dragGesture: some Gesture {
        DragGesture()
            .onChanged { value in
                dragOffset = value.translation
            }
            .onEnded { _ in
                withAnimation(.spring(response: 0.5, dampingFraction: 0.55)) {
                    dragOffset = .zero
                }
            }
    }

    private var magnificationGesture: some Gesture {
        MagnificationGesture()
            .onChanged { value in
                // Non-uniform response to a uniform pinch gesture — stretches
                // more horizontally than vertically so it reads as "squish/
                // stretch" rather than a plain zoom.
                let delta = value - 1
                withAnimation(.interactiveSpring()) {
                    bodyScaleX = 1 + delta * 1.3
                    bodyScaleY = 1 + delta * 0.6
                    pinchScale = 1
                }
            }
            .onEnded { _ in
                withAnimation(.spring(response: 0.45, dampingFraction: 0.5)) {
                    bodyScaleX = 1
                    bodyScaleY = 1
                }
            }
    }

    private func handleTap() {
        if state.isAsleep {
            state.wakeUpNow()
            return
        }
        state.registerPet()
        haptics.playPet() // deliberately silent — see HapticsConductor.playPet()
        withAnimation(.spring(response: 0.25, dampingFraction: 0.4)) {
            bodyScaleX = 0.92
            bodyScaleY = 1.08
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.5)) {
                bodyScaleX = 1
                bodyScaleY = 1
            }
        }
    }

    // MARK: - Special (rare) reactions

    private func perform(special reaction: MochiState.SpecialReaction) {
        switch reaction {
        case .rapidPetGiggle:
            sound.playExcitedChirp()
            haptics.playExcited()
            withAnimation(.easeInOut(duration: 0.08).repeatCount(6, autoreverses: true)) {
                bodyRotation = .degrees(8)
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                withAnimation(.easeOut(duration: 0.15)) { bodyRotation = .zero }
            }

        case .midnightOwl:
            sound.playDreamChime()
            withAnimation(.spring(response: 0.3, dampingFraction: 0.5)) {
                bodyScaleX = 1.12
                bodyScaleY = 1.12
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                withAnimation(.spring(response: 0.4, dampingFraction: 0.5)) {
                    bodyScaleX = 1
                    bodyScaleY = 1
                }
            }
        }
    }

    // MARK: - Idle action playback

    private func perform(_ action: IdleAction) {
        switch action {
        case .lookLeft:
            sound.playIdleBlip()
            withAnimation(.easeInOut(duration: 0.3)) { eyeLookOffset = CGSize(width: -bodySize * 0.03, height: 0) }
            resetLookAfter(1.1)

        case .lookRight:
            sound.playIdleBlip()
            withAnimation(.easeInOut(duration: 0.3)) { eyeLookOffset = CGSize(width: bodySize * 0.03, height: 0) }
            resetLookAfter(1.1)

        case .lookUp:
            sound.playIdleBlip()
            withAnimation(.easeInOut(duration: 0.3)) { eyeLookOffset = CGSize(width: 0, height: -bodySize * 0.03) }
            resetLookAfter(1.0)

        case .bounce:
            sound.playIdleBlip()
            haptics.playIdleNudge()
            withAnimation(.interpolatingSpring(stiffness: 220, damping: 8)) { bodyBounce = -bodySize * 0.12 }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
                withAnimation(.interpolatingSpring(stiffness: 220, damping: 8)) { bodyBounce = 0 }
            }

        case .twitch:
            haptics.playIdleNudge()
            withAnimation(.easeInOut(duration: 0.06).repeatCount(3, autoreverses: true)) {
                bodyRotation = .degrees(4)
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                withAnimation(.easeOut(duration: 0.1)) { bodyRotation = .zero }
            }

        case .squish:
            sound.playIdleBlip()
            withAnimation(.spring(response: 0.2, dampingFraction: 0.4)) {
                bodyScaleX = 1.18
                bodyScaleY = 0.82
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) {
                withAnimation(.spring(response: 0.35, dampingFraction: 0.5)) {
                    bodyScaleX = 1
                    bodyScaleY = 1
                }
            }

        case .stretch:
            sound.playIdleBlip()
            withAnimation(.spring(response: 0.3, dampingFraction: 0.5)) {
                bodyScaleX = 0.85
                bodyScaleY = 1.22
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                withAnimation(.spring(response: 0.35, dampingFraction: 0.5)) {
                    bodyScaleX = 1
                    bodyScaleY = 1
                }
            }

        case .wiggle:
            sound.playIdleBlip()
            withAnimation(.easeInOut(duration: 0.12).repeatCount(4, autoreverses: true)) {
                bodyRotation = .degrees(6)
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                withAnimation(.easeOut(duration: 0.15)) { bodyRotation = .zero }
            }

        case .spin:
            sound.playExcitedChirp()
            haptics.playExcited()
            withAnimation(.easeInOut(duration: 0.6)) { bodyRotation = .degrees(360) }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { bodyRotation = .zero }

        case .pretendPlay:
            sound.playExcitedChirp()
            haptics.playExcited()
            withAnimation(.interpolatingSpring(stiffness: 250, damping: 6)) { bodyBounce = -bodySize * 0.18 }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                withAnimation(.interpolatingSpring(stiffness: 250, damping: 6)) { bodyBounce = 0 }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                withAnimation(.interpolatingSpring(stiffness: 250, damping: 6)) { bodyBounce = -bodySize * 0.1 }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
                withAnimation(.interpolatingSpring(stiffness: 250, damping: 6)) { bodyBounce = 0 }
            }

        case .peekHide:
            // The rare one — ducks almost entirely out of view, pauses,
            // then peeks back up. Deliberately not reused anywhere else.
            sound.playIdleBlip()
            withAnimation(.easeIn(duration: 0.35)) { isPeeking = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) {
                sound.playHappyBloop()
                withAnimation(.spring(response: 0.4, dampingFraction: 0.55)) { isPeeking = false }
            }
        }
    }

    private func performPlay() {
        sound.playExcitedChirp()
        haptics.playExcited()
        withAnimation(.interpolatingSpring(stiffness: 250, damping: 6)) { bodyBounce = -bodySize * 0.2 }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            withAnimation(.interpolatingSpring(stiffness: 250, damping: 6)) { bodyBounce = 0 }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            withAnimation(.interpolatingSpring(stiffness: 250, damping: 6)) { bodyBounce = -bodySize * 0.12 }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
            withAnimation(.interpolatingSpring(stiffness: 250, damping: 6)) { bodyBounce = 0 }
        }
    }

    private func performHug() {
        sound.playHappyBloop()
        haptics.playHappy()
        withAnimation(.spring(response: 0.25, dampingFraction: 0.45)) {
            bodyScaleX = 1.15
            bodyScaleY = 1.15
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.5)) {
                bodyScaleX = 1
                bodyScaleY = 1
            }
        }
    }

    private func resetLookAfter(_ delay: Double) {
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
            withAnimation(.easeInOut(duration: 0.3)) { eyeLookOffset = .zero }
        }
    }
}

#Preview {
    MochiView(state: MochiState())
}
