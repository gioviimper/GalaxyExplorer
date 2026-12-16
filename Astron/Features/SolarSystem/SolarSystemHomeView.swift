import SwiftUI

struct SolarSystemHomeView: View {
    @State private var path: [Planet] = []
    private let notifications = AppNotificationService.shared
    // Reveal the home tab before navigating to a planet from a notification.
    var onPlanetNotification: () -> Void = {}
    @Environment(\.scenePhase) private var scenePhase
    @State private var request: PlanetViewRequest?
    @State private var isActive = true
    @Environment(\.dynamicTypeSize) private var typeSize
    @AppStorage("hapticFeedbackEnabled") private var hapticsEnabled = true

    var body: some View {
        NavigationStack(path: $path) {
            GeometryReader { geometry in
                let division = DisplayDivision(in: geometry)
                let canvas = division?.canvasSize(in: geometry.size) ?? geometry.size
                let panel = division?.controlsSize(in: geometry.size)
                ZStack(alignment: .topLeading) {
                    overview(compact: division != nil || canvas.height < 330)
                        .frame(width: canvas.width, height: canvas.height)
                    if let division, let panel {
                        // Keep the 3D view mounted while the display folds or unfolds.
                        List(SolarSystemSceneFactory.selectableBodies) { planet in
                            Button(planet.name) { select(planet) }
                        }
                        .frame(width: panel.width, height: panel.height)
                        .offset(
                            x: division.isVertical ? canvas.width + division.spacing : 0,
                            y: division.isVertical ? 0 : canvas.height + division.spacing)
                    }
                }
            }
            .background(.black)
            .navigationTitle("Solar System")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Menu {
                        ForEach(SolarSystemSceneFactory.selectableBodies) { planet in
                            Button(planet.name) {
                                isActive = false
                                path.append(planet)
                            }
                        }
                    } label: {
                        Label("Choose celestial body", systemImage: "globe")
                            .frame(minWidth: 44, minHeight: 44)
                    }
                    .accessibilityLabel("Choose celestial body")
                    .accessibilityHint("Choose the Sun or any planet without using the 3D model")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        ForEach(PlanetViewAction.allCases) { action in
                            Button {
                                request = PlanetViewRequest(action: action)
                            } label: {
                                Label(action.title, systemImage: action.symbol)
                            }
                        }
                        NavigationLink {
                            NotificationSettingsView()
                        } label: {
                            Label("Notifications", systemImage: "bell")
                        }
                        Divider()
                        Toggle("Haptic feedback", isOn: $hapticsEnabled)
                    } label: {
                        Label("View controls", systemImage: "slider.horizontal.3")
                            .frame(minWidth: 44, minHeight: 44)
                    }
                    .accessibilityLabel("View controls")
                    .accessibilityHint("Rotate, zoom, reset the model, or change haptic feedback")
                }
            }
            .navigationDestination(for: Planet.self) { planet in
                PlanetDetailView(planet: planet)
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbarVisibility(.hidden, for: .tabBar)
            }
            .task {
                await notifications.refresh()
                openNotificationDestination()
            }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { Task { await notifications.refresh() } }
            }
            .onChange(of: notifications.destination) { _, _ in openNotificationDestination() }
            .onAppear { isActive = true }
            .onDisappear { isActive = false }
        }
        .preferredColorScheme(.dark)
    }

    private func openNotificationDestination() {
        guard let id = notifications.destination,
            let planet = Planet.all.first(where: { $0.id == id })
        else { return }
        onPlanetNotification()
        path = [planet]
        isActive = false
        notifications.destination = nil
    }

    private func select(_ planet: Planet) {
        guard path.isEmpty else { return }
        isActive = false
        path.append(planet)
    }

    private func overview(compact: Bool) -> some View {
        VStack(spacing: compact ? 0 : 12) {
            if !compact && !typeSize.isAccessibilitySize {
                Text("Tap a celestial body to explore")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal)
            }
            SolarSystem3DView(
                isActive: isActive && scenePhase == .active, hapticsEnabled: hapticsEnabled,
                request: request, onSelect: select
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipped()
            .accessibilityHint("Tap a celestial body to explore. Drag to rotate and pinch to zoom.")
            if !compact && !typeSize.isAccessibilitySize {
                VStack(spacing: 4) {
                    Text("Drag to rotate · Pinch to zoom").font(.caption)
                    Text("Not to scale").font(.caption2)
                }
                .foregroundStyle(.secondary)
                .padding(.horizontal)
                .padding(.bottom, 12)
            }
        }
    }
}

#Preview("Solar System Home") { SolarSystemHomeView() }

#Preview("Home - Accessibility Text") {
    SolarSystemHomeView().environment(\.dynamicTypeSize, .accessibility3)
}
