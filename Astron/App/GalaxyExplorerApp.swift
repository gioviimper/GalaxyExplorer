//
//  GalaxyExplorerApp.swift
//  Galaxy Explorer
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
struct GalaxyExplorerApp: App {
    @UIApplicationDelegateAdaptor(AstronAppDelegate.self) private var appDelegate
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            SolarSystemHomeView()
        }
        .onChange(of: scenePhase, initial: true) { _, phase in
            if phase == .active { LocalSkyEventService.shared.refreshLocationOnActive() }
        }
    }
}
