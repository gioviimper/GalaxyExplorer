import Combine
import CoreLocation
import Foundation
import UIKit
import UserNotifications

// IMCCE receives the rounded observer coordinates only after explicit opt-in in Settings.
@MainActor
final class LocalSkyEventService: NSObject, ObservableObject, CLLocationManagerDelegate {
    static let shared = LocalSkyEventService()
    @Published private(set) var isEnabled = UserDefaults.standard.bool(forKey: "skyEventsEnabled")
    @Published private(set) var events: [SkyEvent] = []
    @Published private(set) var warnings: [String] = []
    @Published private(set) var isLoading = false
    @Published private(set) var locationMessage: String?
    @Published private(set) var lastUpdated: Date?
    @Published var selectedEvent: SkyEvent?
    private let manager = CLLocationManager()
    private let client = SkyCalendarClient()
    private let center = UNUserNotificationCenter.current()
    private let defaults = UserDefaults.standard
    private var task: Task<Void, Never>?
    private var updateID: UUID?
    private var observer: SkyObserver?
    private let prefix = "sky-event-"

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
        if let data = defaults.data(forKey: "skyObserver") {
            observer = try? JSONDecoder().decode(SkyObserver.self, from: data)
        }
        if let data = defaults.data(forKey: "skyEventCache") {
            events = (try? JSONDecoder().decode([SkyEvent].self, from: data)) ?? []
        }
        lastUpdated = defaults.object(forKey: "skyLastUpdated") as? Date
        restoreLocationMonitoring()
    }

    func setEnabled(_ enabled: Bool) {
        isEnabled = enabled
        defaults.set(enabled, forKey: "skyEventsEnabled")
        if enabled {
            Task {
                await AppNotificationService.shared.requestPermission()
                guard isEnabled else { return }
                enableBackgroundLocation()
            }
        } else {
            manager.stopUpdatingLocation()
            manager.stopMonitoringSignificantLocationChanges()
            cancelAlerts()
        }
    }

    var canEnableBackgroundLocation: Bool {
        manager.authorizationStatus != .authorizedAlways
            && CLLocationManager.significantLocationChangeMonitoringAvailable()
    }

    func enableBackgroundLocation() {
        guard isEnabled else { return }
        switch manager.authorizationStatus {
        case .notDetermined, .authorizedWhenInUse:
            if canEnableBackgroundLocation { manager.requestAlwaysAuthorization() }
        default:
            break
        }
        if manager.authorizationStatus != .notDetermined || !canEnableBackgroundLocation {
            useCurrentLocation()
        }
    }

    func restoreLocationMonitoring() {
        guard isEnabled, manager.authorizationStatus == .authorizedAlways,
            CLLocationManager.significantLocationChangeMonitoringAvailable()
        else { return }
        manager.startMonitoringSignificantLocationChanges()
    }

    func refreshLocationOnActive() {
        guard isEnabled, hasLocationAccess else { return }
        restoreLocationMonitoring()
        if manager.authorizationStatus != .authorizedAlways || observer == nil
            || !CLLocationManager.significantLocationChangeMonitoringAvailable()
        {
            useCurrentLocation()
        }
    }

    private var hasLocationAccess: Bool {
        manager.authorizationStatus == .authorizedAlways
            || manager.authorizationStatus == .authorizedWhenInUse
    }

    private var areaStatus: String {
        if manager.authorizationStatus == .authorizedAlways,
            CLLocationManager.significantLocationChangeMonitoringAvailable()
        {
            return "Your area updates automatically after significant moves, even in the background."
        }
        return "Your area updates when you open Astron. Choose Always in iOS Settings for background updates where supported."
    }

    func useCurrentLocation() {
        guard isEnabled else { return }
        guard CLLocationManager.locationServicesEnabled() else {
            locationMessage =
                "Location Services are disabled. Enable them in iOS Settings to check local events."
            cancelAlerts()
            return
        }
        switch manager.authorizationStatus {
        case .notDetermined:
            manager.requestWhenInUseAuthorization()
        case .authorizedAlways, .authorizedWhenInUse:
            locationMessage = "Finding your area…"
            manager.requestLocation()
        default:
            locationMessage = "Location access is unavailable. No local event alerts will be sent."
            cancelAlerts()
        }
    }

    func refreshIfNeeded(force: Bool = false) {
        guard isEnabled, !isLoading else { return }
        guard hasLocationAccess else {
            cancelAlerts()
            locationMessage = "Allow location access in iOS Settings to check events in your area."
            return
        }
        guard let observer else {
            locationMessage = "Waiting for your location to check events in your area."
            return
        }
        if !force, let lastUpdated, Date.now.timeIntervalSince(lastUpdated) < 86400 { return }
        update(observer)
    }

    func forgetLocation() {
        setEnabled(false)
        observer = nil
        events = []
        lastUpdated = nil
        locationMessage = nil
        for key in ["skyObserver", "skyEventCache", "skyLastUpdated"] { defaults.removeObject(forKey: key) }
    }

    private func update(_ area: SkyObserver) {
        let previous = task
        previous?.cancel()
        isLoading = true
        warnings = []
        let id = UUID()
        updateID = id
        task = Task {
            await previous?.value
            guard !Task.isCancelled, isEnabled, hasLocationAccess else { return }
            var backgroundTask = UIBackgroundTaskIdentifier.invalid
            @MainActor func endBackgroundTask() {
                guard backgroundTask != .invalid else { return }
                UIApplication.shared.endBackgroundTask(backgroundTask)
                backgroundTask = .invalid
            }
            backgroundTask = UIApplication.shared.beginBackgroundTask {
                endBackgroundTask()
                guard self.updateID == id else { return }
                self.task?.cancel()
                self.isLoading = false
            }
            defer { endBackgroundTask() }
            do {
                let batch = try await client.fetch(observer: area)
                try Task.checkCancellation()
                guard isEnabled else { return }
                events = batch.events
                warnings = batch.warnings
                let pending = await center.pendingNotificationRequests()
                center.removePendingNotificationRequests(
                    withIdentifiers: pending.map(\.identifier).filter { $0.hasPrefix(prefix) })
                let authorization = await center.notificationSettings().authorizationStatus
                if authorization == .authorized || authorization == .provisional {
                    for event in events {
                        try Task.checkCancellation()
                        let content = UNMutableNotificationContent()
                        content.title = event.title
                        content.body =
                            "A viewing opportunity near your saved location begins in about an hour. Open Galaxy Explorer for the time and source. Weather and obstructions may affect visibility."
                        content.sound = .default
                        content.threadIdentifier = "sky-events"
                        content.userInfo = ["skyEvent": try JSONEncoder().encode(event)]
                        let delivery = event.startsAt.addingTimeInterval(-3600)
                        guard delivery > .now else { continue }
                        let trigger = UNTimeIntervalNotificationTrigger(
                            timeInterval: delivery.timeIntervalSinceNow, repeats: false)
                        try await center.add(
                            UNNotificationRequest(
                                identifier: prefix + event.id, content: content, trigger: trigger))
                    }
                }
                try Task.checkCancellation()
                lastUpdated = .now
                defaults.set(try JSONEncoder().encode(events), forKey: "skyEventCache")
                defaults.set(lastUpdated, forKey: "skyLastUpdated")
                isLoading = false
            } catch is CancellationError {
                // A newer location or the off switch owns the next update.
            } catch {
                guard !Task.isCancelled else { return }
                warnings = [error.localizedDescription]
                isLoading = false
            }
        }
    }

    private func cancelAlerts() {
        updateID = nil
        let previous = task
        previous?.cancel()
        isLoading = false
        task = Task {
            await previous?.value
            // Cleanup must finish even when a replacement update cancels this task.
            let pending = await center.pendingNotificationRequests()
            center.removePendingNotificationRequests(
                withIdentifiers: pending.map(\.identifier).filter { $0.hasPrefix(prefix) })
            let delivered = await center.deliveredNotifications()
            center.removeDeliveredNotifications(
                withIdentifiers: delivered.map { $0.request.identifier }.filter { $0.hasPrefix(prefix) })
        }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in
            guard self.isEnabled else { return }
            if self.hasLocationAccess {
                self.restoreLocationMonitoring()
                self.locationMessage = self.areaStatus
                if UIApplication.shared.applicationState == .active {
                    self.refreshLocationOnActive()
                }
            } else if self.manager.authorizationStatus != .notDetermined {
                self.manager.stopMonitoringSignificantLocationChanges()
                self.locationMessage = "Location access is unavailable. No local event alerts will be sent."
                self.cancelAlerts()
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation])
    {
        guard let location = locations.last, location.horizontalAccuracy >= 0,
            abs(location.timestamp.timeIntervalSinceNow) < 300
        else {
            Task { @MainActor in
                guard self.isEnabled, self.hasLocationAccess, self.observer == nil else { return }
                self.locationMessage = "Waiting for a current location."
            }
            return
        }
        let latitude = (location.coordinate.latitude * 100).rounded() / 100
        let longitude = (location.coordinate.longitude * 100).rounded() / 100
        Task { @MainActor in
            guard self.isEnabled, self.hasLocationAccess else { return }
            let area = SkyObserver(latitude: latitude, longitude: longitude)
            guard area.isValid else { return }
            self.locationMessage = self.areaStatus
            guard self.observer != area else {
                self.refreshIfNeeded()
                return
            }
            self.events = []
            self.lastUpdated = nil
            self.defaults.removeObject(forKey: "skyEventCache")
            self.defaults.removeObject(forKey: "skyLastUpdated")
            self.observer = area
            self.defaults.set(try? JSONEncoder().encode(area), forKey: "skyObserver")
            // Remove alerts for the old area before fetching replacements.
            self.cancelAlerts()
            self.update(area)
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in
            guard self.isEnabled, self.hasLocationAccess, self.observer == nil else { return }
            self.locationMessage = "Your location could not be updated. Please try again."
        }
    }
}
