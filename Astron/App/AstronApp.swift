//
//  AstronApp.swift
//  Astron
//
//  Created by Giovanna Imperatore on 06/11/2026.
//

import SwiftUI
import UIKit

final class AstronAppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        _ = LocalSkyEventService.shared
        return true
    }
}

@main
struct AstronApp: App {
    @UIApplicationDelegateAdaptor(AstronAppDelegate.self) private var appDelegate
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            AstronAppView {
                ExplorerTabs()
            }
        }
        .onChange(of: scenePhase, initial: true) { _, phase in
            if phase == .active { LocalSkyEventService.shared.refreshLocationOnActive() }
        }
    }
}

// Each tab owns its navigation history so switching tabs preserves the current view.
private struct ExplorerTabs: View {
    private enum Section { case solarSystem, skyMap }

    @State private var selection: Section = .solarSystem
    // The sheet writes back to the shared selection when dismissed.
    @Bindable private var sky = LocalSkyEventService.shared

    var body: some View {
        TabView(selection: $selection) {
            Tab("Solar System", systemImage: "sun.max", value: Section.solarSystem) {
                SolarSystemHomeView(onPlanetNotification: { selection = .solarSystem })
            }
            Tab("Sky Map", systemImage: "moon.stars", value: Section.skyMap) {
                NavigationStack {
                    SkyFeatureView()
                }
            }
        }
        .tint(Color(.sRGB, red: 0, green: 63 / 255, blue: 221 / 255))
        .preferredColorScheme(.dark)
        // Sky event notifications can arrive while either tab is visible.
        .sheet(item: $sky.selectedEvent) { event in
            SkyEventNotificationSheet(event: event)
        }
    }
}

#Preview { ExplorerTabs() }
