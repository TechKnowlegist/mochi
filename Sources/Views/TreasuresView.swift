import SwiftUI

struct TreasuresView: View {
    @ObservedObject var state: MochiState
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Group {
                if state.inventory.isEmpty {
                    ContentUnavailableView(
                        "Nothing yet",
                        systemImage: "moon.zzz",
                        description: Text("Let Mochi get a full night's sleep — he sometimes brings something back from his dreams.")
                    )
                } else {
                    ScrollView {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 110), spacing: 14)], spacing: 14) {
                            ForEach(state.inventory) { gift in
                                GiftCell(gift: gift, isEquipped: state.equippedHat?.id == gift.id) {
                                    guard gift.type == .wearable else { return }
                                    if state.equippedHat?.id == gift.id {
                                        state.equippedHat = nil
                                    } else {
                                        state.equippedHat = gift
                                    }
                                }
                            }
                        }
                        .padding()
                    }
                }
            }
            .background(.ultraThinMaterial)
            .navigationTitle("Treasures")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}

private struct GiftCell: View {
    let gift: GiftItem
    let isEquipped: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 6) {
                Text(gift.emoji)
                    .font(.system(size: 36))
                Text(gift.name)
                    .font(.caption)
                    .multilineTextAlignment(.center)
                Text(gift.rarity.rawValue)
                    .font(.caption2.bold())
                    .foregroundStyle(rarityColor)
                if gift.type == .wearable {
                    Text(isEquipped ? "Equipped" : "Tap to wear")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 110)
            .padding(10)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20))
            .overlay(
                RoundedRectangle(cornerRadius: 20)
                    .strokeBorder(isEquipped ? AccentColors.nlGreen : Color.white.opacity(0.25), lineWidth: isEquipped ? 2 : 1)
            )
        }
        .buttonStyle(.plain)
        .disabled(gift.type != .wearable)
    }

    private var rarityColor: Color {
        switch gift.rarity {
        case .common: return .secondary
        case .rare: return AccentColors.nlSky
        case .superRare: return AccentColors.nlPurple
        }
    }
}

#Preview {
    TreasuresView(state: MochiState())
}
