import SwiftUI

/// Search against the same observer and time used to center the map.
struct SkySearchView: View {
    let scene: SkyScene
    @Binding var query: String
    let onSelect: (SkyStar, AstroCore.Horizontal) -> Void
    @Environment(\.dismiss) private var dismiss

    private var results: [SkyStar] {
        let catalog = SkyScene.stars.filter { item in
            query.isEmpty ? !item.name.isEmpty : item.displayName.localizedCaseInsensitiveContains(query)
        }
        let markers = (scene.bodies + SkyScene.nebulae).filter {
            query.isEmpty || $0.displayName.localizedCaseInsensitiveContains(query)
        }
        return markers + catalog
    }

    var body: some View {
        NavigationStack {
            List(results) { item in
                let position = scene.position(item)
                Button {
                    onSelect(item, position)
                    dismiss()
                } label: {
                    HStack {
                        Text(item.displayName)
                        Spacer()
                        Text(position.alt < 0 ? "Below horizon" : "\(Int(position.alt * 180 / .pi))°")
                            .foregroundStyle(.secondary)
                    }
                }
                .disabled(position.alt <= 0)
            }
            .searchable(text: $query, prompt: "Name or HIP number")
            .navigationTitle("Find in Sky")
            .toolbar { Button("Done") { dismiss() } }
        }
    }
}
