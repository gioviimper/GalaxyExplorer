import SwiftUI

/// Give notification-driven details their own dismissal action outside the events list.
struct SkyEventNotificationSheet: View {
    let event: SkyEvent
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            SkyEventDetailView(event: event)
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }
}
