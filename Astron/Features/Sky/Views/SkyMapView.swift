import SwiftUI

struct SkyMapView: View {
    var latitudeDeg: Double
    var longitudeDeg: Double
    var hasFix = true

    @State private var motion = MotionManager()
    @State private var followPhone = false
    @State private var selectedStar: SkyStarSelection?
    @State private var timeOffsetHours: Double = 0
    @State private var centerAz: Double = 0  // radians
    @State private var centerAlt: Double = 45 * .pi / 180  // radians
    @State private var fovDeg: Double = 90
    @State private var baseFov: Double = 90
    @State private var lastDrag: CGSize = .zero
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var labels = true
    @State private var lines = true
    @State private var panorama = true
    @State private var atmosphere = true
    @State private var night = false
    @State private var clock = false
    @State private var searching = false
    @State private var query = ""
    @State private var info = ""
    @State private var destination: SkyBodyDestination?
    @State private var showInfo = false
    @State private var credits = false
    @State private var focused: SkyStar?

    var body: some View {
        GeometryReader { geometry in
            let division = DisplayDivision(in: geometry)
            let canvas = division?.canvasSize(in: geometry.size) ?? geometry.size
            let panel = division?.controlsSize(in: geometry.size)
            TimelineView(.periodic(from: .now, by: reduceMotion ? 1 : 0.15)) { tick in
                let scene = makeScene(tick.date, canvas)
                ZStack {
                    Rectangle().fill(scene.sky(atmosphere: atmosphere, panorama: panorama))
                    Canvas { context, _ in
                        scene.render(
                            &context, labels: labels, lines: lines, atmosphere: atmosphere,
                            animate: !reduceMotion)
                    }
                }
                .clipped()
                .colorMultiply(night ? .red : .white)
                .contentShape(Rectangle())
                .onTapGesture { point in select(at: point, scene: scene) }
                .gesture(dragGesture)
                .simultaneousGesture(zoomGesture)
            }
            .frame(width: canvas.width, height: canvas.height)
            .overlay(alignment: .top) {
                VStack {
                    Text(
                        "\(Int(AstroCore.normalize360(centerAz*180 / .pi)))°  ·  Alt \(Int(centerAlt*180 / .pi))°"
                    )
                    .monospacedDigit()
                    if !hasFix { Text("Preview location · 45° N, 0° E") }
                    if let focused { Text(focused.displayName).bold() }
                }
                .font(.caption).padding(10).background(.thinMaterial, in: RoundedRectangle(cornerRadius: 18))
                .padding(.top, 8).allowsHitTesting(false)
            }
            .frame(width: geometry.size.width, height: geometry.size.height, alignment: .topLeading)
            .overlay(alignment: .bottomTrailing) {
                if let panel {
                    ScrollView {
                        controls.padding(10).frame(maxWidth: .infinity)
                    }
                    .frame(width: panel.width, height: panel.height)
                } else {
                    controls.padding(12).frame(maxWidth: .infinity)
                }
            }
            .sheet(isPresented: $searching) { search(size: canvas) }
        }
        .navigationDestination(item: $destination) { detail in
            PlanetDetailView(planet: detail.planet, observation: detail.observation)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar(.visible, for: .navigationBar)
                .toolbarVisibility(.hidden, for: .tabBar)
        }
        .background(.black)
        .foregroundStyle(night ? Color.red : .white)
        .environment(\.colorScheme, .dark)
        .sensoryFeedback(.selection, trigger: selectedStar?.id)
        .sensoryFeedback(.selection, trigger: showInfo)
        .sensoryFeedback(.selection, trigger: destination?.planet.id)
        .sheet(isPresented: $credits) { SkyCreditsView() }
        .alert(info, isPresented: $showInfo) { Button("OK") {} }
        .onChange(of: followPhone) { _, on in
            if on { motion.start() } else { motion.stop() }
        }
        .onChange(of: motion.pointing) { _, p in
            if followPhone && selectedStar == nil {
                centerAz = p.x
                centerAlt = p.y
            }
        }
        // TabView preserves the tracking preference while the map is offscreen.
        .onAppear {
            if followPhone { motion.start() }
        }
        .onDisappear { motion.stop() }
        .sheet(item: $selectedStar) { selection in
            SkyStarDetailSheet(selection: selection)
                .preferredColorScheme(.dark)
        }
    }

    private func makeScene(_ date: Date, _ size: CGSize) -> SkyScene {
        let instant = date.addingTimeInterval(timeOffsetHours * 3600)
        let lst = AstroCore.lst(date: instant, longitudeDeg: longitudeDeg)
        let projection = SkyProjection(centerAz: centerAz, centerAlt: centerAlt, fovDeg: fovDeg, size: size)
        return SkyScene(
            date: instant, latitude: latitudeDeg, lst: lst, projection: projection,
            bodies: SkyEphemeris.objects(date: instant, latitude: latitudeDeg, lst: lst))
    }

    private func select(at point: CGPoint, scene: SkyScene) {
        switch scene.selection(at: point, atmosphere: atmosphere) {
        case .body(let detail):
            destination = detail
        case .star(let selection):
            selectedStar = selection
        case .deepSky(let description):
            info = description
            showInfo = true
        case nil:
            break
        }
    }

    private func search(size: CGSize) -> some View {
        let scene = makeScene(.now, size)
        return SkySearchView(scene: scene, query: $query) { item, position in
            followPhone = false
            centerAz = position.az
            centerAlt = position.alt
            // Reveal a daytime search result that the atmosphere would otherwise hide.
            if atmosphere && scene.sun.z >= 0 && item.body == nil {
                atmosphere = false
            }
            focused = item
        }
    }

    private var controls: some View {
        VStack {
            if clock {
                HStack {
                    Text(
                        Date.now.addingTimeInterval(timeOffsetHours * 3600), format: .dateTime.hour().minute()
                    )
                    Slider(value: $timeOffsetHours, in: -12...12, step: 0.1).accessibilityLabel(
                        "Hours from now")
                    Button("Now") { timeOffsetHours = 0 }
                }.padding(.horizontal)
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 18) { actionButtons }
                HStack(spacing: 4) { actionButtons }
                VStack(spacing: 4) { actionButtons }
            }
            .labelStyle(.iconOnly).buttonStyle(.bordered).buttonBorderShape(.circle).controlSize(.large)
        }
        .tint(night ? .red : .orange)
        .padding(8).background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 28))
    }

    @ViewBuilder private var actionButtons: some View {
        Button("Search", systemImage: "magnifyingglass") { searching = true }
        Button("Follow iPhone", systemImage: followPhone ? "location.fill" : "location") {
            focused = nil
            followPhone.toggle()
        }
        Button("Time", systemImage: timeOffsetHours == 0 ? "clock" : "clock.fill") { clock.toggle() }
        Menu("Sky layers", systemImage: "slider.horizontal.3") {
            Toggle("Atmosphere", isOn: $atmosphere)
            Toggle("Milky Way", isOn: $panorama)
            Toggle("Constellations", isOn: $lines)
            Toggle("Labels", isOn: $labels)
            Toggle("Red night mode", isOn: $night)
            Button("Sky Credits") { credits = true }
        }
    }

    // MARK: - Gestures

    private var dragGesture: some Gesture {
        DragGesture()
            .onChanged { g in
                guard !followPhone else { return }
                focused = nil
                let degPerPx = fovDeg / 600
                let dx = Double(g.translation.width - lastDrag.width)
                let dy = Double(g.translation.height - lastDrag.height)
                centerAz -= dx * degPerPx * .pi / 180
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
