import SwiftUI

struct ContentView: View {
    @StateObject private var mochiState = MochiState()
    @Environment(\.scenePhase) private var scenePhase

    @State private var showFeeding = false
    @State private var showTreasures = false
    @State private var showBedtimeSettings = false

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [AccentColors.nlSky.opacity(0.25), Color(.systemBackground)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            VStack {
                Spacer()
                MochiView(state: mochiState)
                Spacer()

                energyBar

                controlBar
                    .padding(.bottom, 24)
            }

            if mochiState.showDreamGiftReveal, let gift = mochiState.lastDreamGift {
                DreamGiftRevealView(gift: gift) {
                    mochiState.dismissDreamGiftReveal()
                }
            }
        }
        .sheet(isPresented: $showFeeding) { FeedingView(state: mochiState) }
        .sheet(isPresented: $showTreasures) { TreasuresView(state: mochiState) }
        .sheet(isPresented: $showBedtimeSettings) { BedtimeSettingsView(state: mochiState) }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active: mochiState.handleBecameActive()
            case .background, .inactive: mochiState.handleWillResignActive()
            @unknown default: break
            }
        }
    }

    private var energyBar: some View {
        VStack(spacing: 4) {
            HStack {
                Text("Energy")
                    .font(.caption.bold())
                Spacer()
                Text("\(Int(mochiState.energy))/100")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(.thinMaterial)
                    Capsule()
                        .fill(AccentColors.nlGreenSkyGradient)
                        .frame(width: geo.size.width * mochiState.energy / 100)
                }
            }
            .frame(height: 10)
        }
        .padding(.horizontal, 32)
    }

    private var controlBar: some View {
        VStack(spacing: 10) {
            HStack(spacing: 14) {
                glassButton("fork.knife", label: "Feed") { showFeeding = true }
                glassButton("figure.play", label: "Play") { mochiState.requestPlay() }
                glassButton("heart.fill", label: "Hug") { mochiState.requestHug() }
            }
            HStack(spacing: 14) {
                glassButton("gift", label: "Treasures") { showTreasures = true }
                glassButton(mochiState.isAsleep ? "sun.max" : "moon.stars", label: mochiState.isAsleep ? "Wake" : "Sleep") {
                    if mochiState.isAsleep {
                        mochiState.wakeUpNow()
                    } else {
                        mochiState.goToSleepNow()
                    }
                }
                glassButton("alarm", label: "Bedtime") { showBedtimeSettings = true }
            }
        }
        .padding(.horizontal)
    }

    private func glassButton(_ systemImage: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: systemImage)
                    .font(.title3)
                Text(label)
                    .font(.caption2)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
        }
        .buttonStyle(.plain)
    }
}

private struct DreamGiftRevealView: View {
    let gift: GiftItem
    let onDismiss: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.35).ignoresSafeArea()
            VStack(spacing: 16) {
                Text("Mochi brought something back from his dream...")
                    .font(.headline)
                    .multilineTextAlignment(.center)
                Text(gift.emoji)
                    .font(.system(size: 64))
                Text(gift.name)
                    .font(.title3.bold())
                Text(gift.rarity.rawValue)
                    .font(.caption.bold())
                    .foregroundStyle(.secondary)
                Button("Nice!", action: onDismiss)
                    .buttonStyle(.borderedProminent)
                    .tint(AccentColors.nlGreen)
            }
            .padding(28)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 28))
            .padding(40)
        }
    }
}

private struct BedtimeSettingsView: View {
    @ObservedObject var state: MochiState
    @Environment(\.dismiss) private var dismiss
    @State private var selectedTime: Date = Date()

    var body: some View {
        NavigationStack {
            Form {
                DatePicker("Bedtime", selection: $selectedTime, displayedComponents: .hourAndMinute)
            }
            .navigationTitle("Bedtime")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        let comps = Calendar.current.dateComponents([.hour, .minute], from: selectedTime)
                        state.updateBedtime(hour: comps.hour ?? 21, minute: comps.minute ?? 0)
                        dismiss()
                    }
                }
            }
            .onAppear {
                var comps = DateComponents()
                comps.hour = state.bedtimeHour
                comps.minute = state.bedtimeMinute
                selectedTime = Calendar.current.date(from: comps) ?? Date()
            }
        }
    }
}

#Preview {
    ContentView()
}
