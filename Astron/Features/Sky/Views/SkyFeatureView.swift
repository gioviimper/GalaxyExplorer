import SwiftUI

/// Provides the observer coordinates for the Sky Map tab.
struct SkyFeatureView: View {
    @State private var location = LocationManager()

    var body: some View {
        SkyMapView(
            latitudeDeg: location.latitude,
            longitudeDeg: location.longitude,
            hasFix: location.hasFix
        )
        // A hidden tab keeps its state but no longer needs location updates.
        .onAppear { location.start() }
        .onDisappear { location.stop() }
        .background(Color.black)
        .toolbar(.hidden, for: .navigationBar)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarColorScheme(.dark, for: .navigationBar)
    }
}

#Preview {
    NavigationStack { SkyFeatureView() }
}
