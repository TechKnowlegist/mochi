import SwiftUI

struct ContentView: View {
    @StateObject private var mochiState = MochiState()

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
                Text("Tap to pet · drag to move · pinch to squish")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .padding(.bottom, 24)
            }
        }
    }
}

#Preview {
    ContentView()
}
