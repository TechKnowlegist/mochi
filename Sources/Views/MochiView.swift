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

    private let bodySize: CGFloat = 180

    var body: some View {
        ZStack {
            body(for: state.mood)
        }
        .offset(x: dragOffset.width, y: dragOffset.height + bodyBounce + (isPeeking ? bodySize * 0.55 : 0))
        .scaleEffect(x: bodyScaleX * pinchScale, y: bodyScaleY * pinchScale)
        .rotationEffect(bodyRotation)
        .gesture(dragGesture)
        .simultaneousGesture(magnificationGesture)
        .onTapGesture { handleTap() }
        .onChange(of: state.idleActionID) { _, _ in
            if let action = state.currentIdleAction {
                perform(action)
            }
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.6), value: dragOffset)
    }

    // MARK: - Visual body

    @ViewBuilder
    private func body(for mood: MochiMood) -> some View {
        ZStack {
            Circle()
                .fill(AccentColors.nlGreenSkyGradient)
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

            eyes
        }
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
            .frame(width: bodySize * 0.1, height: state.isBlinking ? bodySize * 0.02 : bodySize * 0.14)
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

    private func resetLookAfter(_ delay: Double) {
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
            withAnimation(.easeInOut(duration: 0.3)) { eyeLookOffset = .zero }
        }
    }
}

#Preview {
    MochiView(state: MochiState())
}
