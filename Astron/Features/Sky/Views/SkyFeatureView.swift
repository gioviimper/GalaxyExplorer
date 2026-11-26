import SwiftUI

/// The single entry point for the rest of your app.
/// Present or push this view from your Home Screen.
struct SkyFeatureView: View {
    @StateObject private var location = LocationManager()

    var body: some View {
        SkyMapView(latitudeDeg: location.latitude,
                   longitudeDeg: location.longitude)
            .background(Color.black)
            .navigationTitle("Sky Map")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(.dark, for: .navigationBar)
    }
}

#Preview {
    NavigationStack { SkyFeatureView() }
}
