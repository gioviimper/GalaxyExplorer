import SwiftUI

/// Keep the main interface mounted but inaccessible until the launch animation finishes.
struct AstronAppView<Content: View>: View {
    @ViewBuilder let content: () -> Content
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showSplash = true

    var body: some View {
        ZStack {
            content()
                .allowsHitTesting(!showSplash)
                .accessibilityHidden(showSplash)

            if showSplash {
                AstronSplashView {
                    withAnimation(.easeInOut(duration: reduceMotion ? 0.4 : 0.8)) {
                        showSplash = false
                    }
                }
                .transition(.opacity.combined(with: .scale(scale: reduceMotion ? 1 : 1.08)))
                .zIndex(1)
            }
        }
        .preferredColorScheme(.dark)
    }
}
