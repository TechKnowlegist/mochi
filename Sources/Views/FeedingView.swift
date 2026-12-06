import SwiftUI

struct FeedingView: View {
    @ObservedObject var state: MochiState
    @Environment(\.dismiss) private var dismiss

    @State private var selectedCategory: FoodCategory = .meals
    @Namespace private var tabNamespace

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                tabBar
                    .padding(.top, 8)

                ScrollView {
                    foodGrid
                        .padding()
                }
                .id(selectedCategory) // forces a fresh transition per tab
                .transition(.asymmetric(
                    insertion: .opacity.combined(with: .scale(scale: 0.96)),
                    removal: .opacity
                ))
            }
            .background(.ultraThinMaterial)
            .navigationTitle("Feed Mochi")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private var tabBar: some View {
        HStack(spacing: 8) {
            ForEach(FoodCategory.allCases) { category in
                Button {
                    withAnimation(.spring(response: 0.45, dampingFraction: 0.75)) {
                        selectedCategory = category
                    }
                } label: {
                    VStack(spacing: 2) {
                        Text(category.rawValue)
                            .font(.subheadline.bold())
                        Text("\(state.dailyCount(for: category))/\(category.dailyLimit) today")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background {
                        if selectedCategory == category {
                            Capsule()
                                .fill(.ultraThinMaterial)
                                .overlay(Capsule().fill(AccentColors.nlGreenSkyGradient.opacity(0.35)))
                                .matchedGeometryEffect(id: "tab", in: tabNamespace)
                        }
                    }
                }
                .buttonStyle(.plain)
                .foregroundStyle(selectedCategory == category ? .primary : .secondary)
            }
        }
        .padding(6)
        .background(Capsule().fill(.thinMaterial))
        .padding(.horizontal)
    }

    private var foodGrid: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 14)], spacing: 14) {
            ForEach(FoodCatalog.items(for: selectedCategory)) { food in
                FoodButton(food: food, isLocked: !state.canFeed(food)) {
                    _ = state.feed(food)
                }
            }
        }
    }
}

private struct FoodButton: View {
    let food: FoodItem
    let isLocked: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Text(food.emoji)
                    .font(.system(size: 36))
                Text(food.name)
                    .font(.caption)
                    .multilineTextAlignment(.center)
                Text("+\(food.energyPoints)")
                    .font(.caption2.bold())
                    .foregroundStyle(AccentColors.nlGreen)
            }
            .frame(maxWidth: .infinity, minHeight: 100)
            .padding(10)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20))
            .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(Color.white.opacity(0.25), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .opacity(isLocked ? 0.35 : 1)
        .disabled(isLocked)
        .animation(.easeOut(duration: 0.2), value: isLocked)
    }
}

#Preview {
    FeedingView(state: MochiState())
}
