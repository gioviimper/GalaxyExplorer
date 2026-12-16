import SwiftUI

struct AstronSplashView: View {
    let onFinished: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hasLaunched = false
    @State private var sparkle = false

    private let iconBlue = Color(.sRGB, red: 0, green: 63 / 255, blue: 221 / 255)

    var body: some View {
        ZStack {
            iconBlue.ignoresSafeArea()

            Text(verbatim: "Astron")
                .font(.system(size: 42, weight: .bold, design: .rounded))
                .tracking(1.2)
                .foregroundStyle(.white)
                .offset(y: -182)

            ZStack {
                HelmetMark.shell.fill(.white)

                ZStack {
                    HelmetMark.letter.fill(.white)
                    HelmetMark.star
                        .fill(iconBlue)
                        .overlay {
                            HelmetMark.star
                                .fill(.white)
                                .scaleEffect(sparkle ? 0.78 : 0.18, anchor: UnitPoint(x: 0.81, y: 0.535))
                                .shadow(color: .cyan, radius: 2)
                                .opacity(sparkle ? 0.95 : 0)
                        }
                }
                .opacity(hasLaunched ? 1 : 0)
                .offset(
                    x: hasLaunched || reduceMotion ? 0 : -34,
                    y: hasLaunched || reduceMotion ? 0 : 88)
            }
            .frame(width: 200, height: 200)
            .shadow(color: .cyan.opacity(0.25), radius: 20)
            .offset(y: -44)
            .accessibilityHidden(true)

            Text("Be an astronaut")
                .font(.system(size: 22, weight: .medium, design: .rounded))
                .tracking(1.2)
                .foregroundStyle(.white)
                .offset(y: 76)
                .opacity(hasLaunched ? 1 : 0)
                .animation(.easeInOut(duration: 0.65).delay(0.78), value: hasLaunched)
        }
        .task {
            do {
                try await Task.sleep(for: .milliseconds(150))
                withAnimation(.timingCurve(0.22, 0.65, 0.25, 1, duration: reduceMotion ? 0.3 : 1.05)) {
                    hasLaunched = true
                }
                try await Task.sleep(for: .milliseconds(1020))
                if !reduceMotion {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        sparkle = true
                    }
                    try await Task.sleep(for: .milliseconds(200))
                    withAnimation(.easeOut(duration: 0.4)) {
                        sparkle = false
                    }
                }
                try await Task.sleep(for: .milliseconds(reduceMotion ? 1120 : 920))
                onFinished()
            } catch {
                return
            }
        }
    }
}

// All three paths share the same 200-point coordinate space as the original artwork.
private enum HelmetMark {
    static let shell = Path { path in
        path.move(to: .init(x: 35, y: 69))
        path.addCurve(to: .init(x: 63, y: 24), control1: .init(x: 33, y: 50), control2: .init(x: 45, y: 37))
        path.addLine(to: .init(x: 53, y: 24))
        path.addCurve(to: .init(x: 151, y: 40), control1: .init(x: 84, y: 5), control2: .init(x: 126, y: 11))
        path.addQuadCurve(to: .init(x: 86, y: 55), control: .init(x: 112, y: 42))
        path.addCurve(
            to: .init(x: 159, y: 47), control1: .init(x: 111, y: 50), control2: .init(x: 144, y: 45))
        path.addQuadCurve(to: .init(x: 171, y: 66), control: .init(x: 171, y: 49))
        path.addCurve(to: .init(x: 76, y: 71), control1: .init(x: 159, y: 59), control2: .init(x: 99, y: 65))
        path.addQuadCurve(to: .init(x: 58, y: 98), control: .init(x: 57, y: 76))
        path.addCurve(
            to: .init(x: 81, y: 151), control1: .init(x: 58, y: 126), control2: .init(x: 61, y: 139))
        path.addCurve(
            to: .init(x: 164, y: 149), control1: .init(x: 102, y: 165), control2: .init(x: 147, y: 166))
        path.addQuadCurve(to: .init(x: 138, y: 175), control: .init(x: 157, y: 174))
        path.addCurve(
            to: .init(x: 47, y: 145), control1: .init(x: 94, y: 179), control2: .init(x: 63, y: 172))
        path.addCurve(
            to: .init(x: 40, y: 112), control1: .init(x: 59, y: 140), control2: .init(x: 52, y: 114))
        path.addCurve(to: .init(x: 35, y: 69), control1: .init(x: 51, y: 105), control2: .init(x: 45, y: 73))
        path.closeSubpath()
        path.move(to: .init(x: 28, y: 71))
        path.addCurve(to: .init(x: 36, y: 111), control1: .init(x: 39, y: 66), control2: .init(x: 48, y: 107))
        path.addLine(to: .init(x: 31, y: 111))
        path.addQuadCurve(to: .init(x: 28, y: 71), control: .init(x: 40, y: 92))
        path.closeSubpath()
        path.move(to: .init(x: 36, y: 115))
        path.addCurve(
            to: .init(x: 44, y: 143), control1: .init(x: 47, y: 109), control2: .init(x: 55, y: 142))
        path.addLine(to: .init(x: 40, y: 143))
        path.addQuadCurve(to: .init(x: 36, y: 115), control: .init(x: 48, y: 133))
        path.closeSubpath()
    }

    static let letter = Path { path in
        path.move(to: .init(x: 103, y: 154))
        path.addCurve(
            to: .init(x: 168, y: 67), control1: .init(x: 131, y: 135), control2: .init(x: 159, y: 94))
        path.addQuadCurve(to: .init(x: 157, y: 148), control: .init(x: 181, y: 110))
        path.addQuadCurve(to: .init(x: 139, y: 155), control: .init(x: 151, y: 153))
        path.addQuadCurve(to: .init(x: 156, y: 122), control: .init(x: 148, y: 139))
        path.addQuadCurve(to: .init(x: 130, y: 155), control: .init(x: 144, y: 141))
        path.addQuadCurve(to: .init(x: 103, y: 154), control: .init(x: 118, y: 158))
        path.closeSubpath()
    }

    static let star = Path { path in
        path.move(to: .init(x: 167.5, y: 92))
        path.addCurve(
            to: .init(x: 169, y: 109), control1: .init(x: 165, y: 103), control2: .init(x: 165, y: 106))
        path.addCurve(
            to: .init(x: 156, y: 120), control1: .init(x: 163, y: 109), control2: .init(x: 161, y: 111))
        path.addCurve(
            to: .init(x: 155, y: 104), control1: .init(x: 159.5, y: 110), control2: .init(x: 159, y: 108))
        path.addCurve(
            to: .init(x: 167.5, y: 92), control1: .init(x: 161, y: 105), control2: .init(x: 163, y: 102))
        path.closeSubpath()
    }
}

#Preview("Astron Splash") {
    @Previewable @State var replay = false

    AstronSplashView {}
        .id(replay)
        .onTapGesture {
            replay.toggle()
        }
}
