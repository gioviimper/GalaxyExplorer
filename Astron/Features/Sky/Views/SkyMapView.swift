import SwiftUI
import simd

/// Stereographic projection of local East-North-Up vectors for a camera
/// looking at (centerAz, centerAlt), both in radians.
struct SkyProjection {
    var centerAz: Double
    var centerAlt: Double
    var fovDeg: Double
    var size: CGSize

    private var forward: SIMD3<Double> {
        SIMD3(cos(centerAlt) * sin(centerAz), cos(centerAlt) * cos(centerAz), sin(centerAlt))
    }
    private var right: SIMD3<Double> { SIMD3(cos(centerAz), -sin(centerAz), 0) }
    private var up: SIMD3<Double> { simd_cross(right, forward) }

    /// Returns a screen point, or nil if the direction is behind the camera.
    func project(_ v: SIMD3<Double>) -> CGPoint? {
        let x = simd_dot(v, right)
        let y = simd_dot(v, up)
        let z = simd_dot(v, forward)
        if z < -0.95 { return nil }

        let k = 2.0 / (1.0 + z)                        // stereographic
        let halfFov = fovDeg * .pi / 180 / 2
        let edge = 2 * tan(halfFov / 2)                // projected radius at the fov edge
        let pxPerUnit = (min(size.width, size.height) / 2) / edge

        return CGPoint(x: size.width / 2 + CGFloat(k * x * pxPerUnit),
                       y: size.height / 2 - CGFloat(k * y * pxPerUnit))
    }
}

struct SkyMapView: View {
    var latitudeDeg: Double
    var longitudeDeg: Double

    @StateObject private var motion = MotionManager()
    @State private var followPhone = false
    @State private var selectedStar: SkyStarSelection?
    @State private var timeOffsetHours: Double = 0
    @State private var centerAz: Double = 0                 // radians
    @State private var centerAlt: Double = 45 * .pi / 180   // radians
    @State private var fovDeg: Double = 90
    @State private var baseFov: Double = 90
    @State private var lastDrag: CGSize = .zero
    @ScaledMetric(relativeTo: .body)
    private var controlsHeight: CGFloat = 190

    // Loaded once, not on every redraw.
    private static let allStars: [SkyStar] = CatalogLoader.loadStars()

    var body: some View {
        GeometryReader { container in
            VStack(spacing: 0) {
                skyCanvas
                    .clipped()
                controls
                    .frame(height: min(controlsHeight, container.size.height * 0.45))
                    .background(.background.secondary)
            }
        }
        .background(Color.black)
        .onChange(of: followPhone) { _, on in
            if on { motion.start() } else { motion.stop() }
        }
        .onChange(of: motion.pointing) { _, p in
            if followPhone && selectedStar == nil { centerAz = p.x; centerAlt = p.y }
        }
        .onDisappear { motion.stop() }
        .sheet(item: $selectedStar) { selection in
            SkyStarDetailSheet(selection: selection)
                .preferredColorScheme(.dark)
        }
    }

    private var skyCanvas: some View {
        TimelineView(.periodic(from: .now, by: 1.0)) { timeline in
            let date = timeline.date.addingTimeInterval(timeOffsetHours * 3600)
            GeometryReader { geometry in
                Canvas { ctx, size in
                    drawSky(&ctx, size: size, date: date)
                }
                .contentShape(Rectangle())
                .onTapGesture { point in
                    selectStar(at: point, size: geometry.size, date: date)
                }
            }
        }
        .gesture(dragGesture)
        .simultaneousGesture(zoomGesture)
    }

    // MARK: - Drawing

    private func drawSky(_ ctx: inout GraphicsContext, size: CGSize, date: Date) {
        ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.black))

        let proj = SkyProjection(centerAz: centerAz, centerAlt: centerAlt,
                                 fovDeg: fovDeg, size: size)
        let lst = AstroCore.lst(date: date, longitudeDeg: longitudeDeg)

        for star in Self.allStars {
            let h = AstroCore.horizontal(raDeg: star.raDeg, decDeg: star.decDeg,
                                         latDeg: latitudeDeg, lstDeg: lst)
            guard h.alt > 0, let p = proj.project(h.enu) else { continue }

            let r = max(0.6, 3.6 - star.mag * 0.6)
            let rect = CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)
            let brightness = min(1.0, max(0.35, 1.1 - star.mag * 0.12))
            ctx.fill(Path(ellipseIn: rect), with: .color(.white.opacity(brightness)))

            if !star.name.isEmpty && star.mag < 2.0 {
                ctx.draw(Text(star.name).font(.caption2).foregroundColor(.gray),
                         at: CGPoint(x: p.x + r + 16, y: p.y))
            }
        }

        // Compass points on the horizon.
        for (label, azDeg) in [("N", 0.0), ("E", 90.0), ("S", 180.0), ("W", 270.0)] {
            let az = azDeg * .pi / 180
            if let p = proj.project(SIMD3(sin(az), cos(az), 0)) {
                ctx.draw(Text(label).font(.footnote.bold()).foregroundColor(.orange), at: p)
            }
        }
    }

    // Match the same projection, horizon and bounds as the visible sky.
    private func selectStar(at point: CGPoint, size: CGSize, date: Date) {
        guard selectedStar == nil, size.width > 0, size.height > 0 else { return }
        let projection = SkyProjection(
            centerAz: centerAz, centerAlt: centerAlt, fovDeg: fovDeg, size: size)
        let lst = AstroCore.lst(date: date, longitudeDeg: longitudeDeg)
        let bounds = CGRect(origin: .zero, size: size)
        var nearest: SkyStarSelection?
        var nearestDistance: CGFloat = 22
        for star in Self.allStars {
            let position = AstroCore.horizontal(
                raDeg: star.raDeg, decDeg: star.decDeg,
                latDeg: latitudeDeg, lstDeg: lst)
            guard position.alt > 0,
                let projected = projection.project(position.enu), bounds.contains(projected)
            else { continue }
            let distance = hypot(projected.x - point.x, projected.y - point.y)
            guard distance <= nearestDistance else { continue }
            nearestDistance = distance
            nearest = SkyStarSelection(star: star, position: position, date: date)
        }
        selectedStar = nearest
    }

    // MARK: - Controls

    private var controls: some View {
        List {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Time")
                            .font(.subheadline)

                        Text(
                            timeOffsetHours == 0
                            ? "Live"
                            : String(
                                format: "%+.1f hours from now",
                                timeOffsetHours
                            )
                        )
                        .font(.caption)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                    }

                    Spacer(minLength: 12)

                    Button("Now") {
                        timeOffsetHours = 0
                    }
                    .buttonStyle(.bordered)
                    .frame(minWidth: 44, minHeight: 44)
                    .accessibilityLabel("Reset to current time")
                }

                Slider(
                    value: $timeOffsetHours,
                    in: -12...12,
                    step: 0.5
                ) {
                    Text("Time offset")
                }
                .accessibilityValue(
                    timeOffsetHours == 0
                    ? "Current time"
                    : String(
                        format: "%+.1f hours from now",
                        timeOffsetHours
                    )
                )
                .accessibilityHint(
                    "Adjusts the sky view up to twelve hours backward or forward."
                )
            }
            .listRowBackground(Color.clear)

            Toggle("Follow iPhone", isOn: $followPhone)
                .toggleStyle(.switch)
                .accessibilityHint(
                    "Moves the sky map as you point your iPhone."
                )
                .listRowBackground(Color.clear)
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .tint(.orange)
        .environment(\.colorScheme, .dark)
    }
    // MARK: - Gestures

    private var dragGesture: some Gesture {
        DragGesture()
            .onChanged { g in
                guard !followPhone else { return }
                let degPerPx = fovDeg / 600
                let dx = Double(g.translation.width  - lastDrag.width)
                let dy = Double(g.translation.height - lastDrag.height)
                centerAz  -= dx * degPerPx * .pi / 180
                centerAlt += dy * degPerPx * .pi / 180
                centerAlt = min(.pi / 2 - 0.01, max(-0.01, centerAlt))
                lastDrag = g.translation
            }
            .onEnded { _ in lastDrag = .zero }
    }

    private var zoomGesture: some Gesture {
        MagnifyGesture()
            .onChanged { v in
                fovDeg = min(120, max(5, baseFov / Double(v.magnification)))
            }
            .onEnded { _ in baseFov = fovDeg }
    }
}
