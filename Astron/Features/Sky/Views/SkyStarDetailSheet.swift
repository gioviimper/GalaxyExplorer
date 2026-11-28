import SwiftUI

// Keep the observation time and position fixed while the detail sheet is open.
struct SkyStarSelection: Identifiable {
    let star: SkyStar
    let position: AstroCore.Horizontal
    let date: Date
    var id: UUID { star.id }

    var displayName: String {
        if !star.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return star.name
        }
        if let hip = star.hip { return "HIP \(hip)" }
        return "Unnamed Star"
    }
}

struct SkyStarDetailSheet: View {
    let selection: SkyStarSelection
    @Environment(\.dismiss) private var dismiss
    @StateObject private var content = StarContentViewModel()
    @State private var detent: PresentationDetent = .medium
    @State private var isFullScreen = false

    private var searchName: String {
        selection.star.name.trimmingCharacters(in: .whitespacesAndNewlines)
    }
    private var scienceIdentifier: String? {
        if let hip = selection.star.hip { return "HIP \(hip)" }
        return searchName.isEmpty ? nil : searchName
    }

    var body: some View {
        details(expandable: true) { dismiss() }
            .presentationDetents([.medium, .large], selection: $detent)
            .presentationDragIndicator(.visible)
            .presentationContentInteraction(.resizes)
            .presentationCompactAdaptation(.sheet)
            .onChange(of: detent) { _, size in
                if size == .large { isFullScreen = true }
            }
            .fullScreenCover(isPresented: $isFullScreen, onDismiss: { dismiss() }) {
                details(expandable: false) { isFullScreen = false }
                    .preferredColorScheme(.dark)
            }
            .task { await loadDetails() }
    }

    private func details(expandable: Bool, done: @escaping () -> Void) -> some View {
        NavigationStack {
            GeometryReader { geometry in
                let division = DisplayDivision(in: geometry)
                let sideBySide = division?.isVertical ?? (geometry.size.width >= 620)
                let spacing = division?.isVertical == true ? division?.spacing ?? 0 : 0
                let layout = sideBySide
                    ? AnyLayout(HStackLayout(alignment: .top, spacing: spacing))
                    : AnyLayout(VStackLayout(alignment: .leading, spacing: 20))

                ScrollView {
                    layout {
                        VStack(alignment: .leading, spacing: 16) { nasaContent }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 20)
                            .frame(width: division?.isVertical == true ? division?.firstPaneLength : nil)

                        VStack(alignment: .leading, spacing: 20) {
                            lifecycle
                            catalogDetails
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 20)
                    }
                    .frame(maxWidth: division == nil ? 1000 : .infinity)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 8)
                    .padding(.bottom, 32)
                }
                .simultaneousGesture(
                    DragGesture(minimumDistance: 24).onEnded { drag in
                        let movement = drag.translation
                        if expandable, movement.height < -44,
                            -movement.height > abs(movement.width)
                        {
                            isFullScreen = true
                        }
                    },
                    isEnabled: expandable
                )
            }
            .navigationTitle(selection.displayName)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if expandable {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("Expand details", systemImage: "arrow.up.left.and.arrow.down.right") {
                            isFullScreen = true
                        }
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done", action: done)
                }
            }
            .refreshable { await loadDetails() }
        }
        .tint(.orange)
    }

    private func loadDetails() async {
        async let media: () = content.loadMedia(name: searchName)
        async let science: () = content.loadScience(identifier: scienceIdentifier)
        _ = await (media, science)
    }

    private var catalogDetails: some View {
        DisclosureGroup("Sky & Catalog Details") {
            VStack(alignment: .leading, spacing: 12) {
                LabeledContent("Apparent Magnitude",
                    value: String(format: "%.2f", selection.star.mag))
                Text("Lower magnitude values indicate brighter stars.")
                    .font(.caption).foregroundStyle(.secondary)
                LabeledContent("Altitude",
                    value: String(format: "%.1f°", selection.position.alt * 180 / .pi))
                LabeledContent("Azimuth",
                    value: String(format: "%.1f°", selection.position.az * 180 / .pi))
                LabeledContent("Map Time") {
                    Text(selection.date, format: .dateTime.month(.abbreviated).day().hour().minute())
                }
                Text("Position is calculated for the map’s location and selected time.")
                    .font(.caption).foregroundStyle(.secondary)
                if let hip = selection.star.hip {
                    LabeledContent("Hipparcos ID", value: "HIP \(hip)")
                }
                LabeledContent("Right Ascension · J2000",
                    value: String(format: "%.2f°", selection.star.raDeg))
                LabeledContent("Declination · J2000",
                    value: String(format: "%+.2f°", selection.star.decDeg))
            }
            .font(.subheadline)
            .padding(.top, 12)
        }
    }

    @ViewBuilder private var nasaContent: some View {
        if content.mediaLoading && content.cards.isEmpty {
            ProgressView("Loading NASA content…")
                .frame(maxWidth: .infinity, minHeight: 120)
        }
        if let first = content.cards.first {
            mediaArticle(first)
            if content.cards.count > 1 {
                DisclosureGroup("More from NASA") {
                    VStack(alignment: .leading, spacing: 24) {
                        ForEach(Array(content.cards.dropFirst())) { card in
                            Divider()
                            mediaArticle(card)
                        }
                    }
                    .padding(.top, 12)
                }
            }
        } else if !content.mediaLoading {
            Label("NASA Images & Stories", systemImage: "sparkles")
                .font(.title2.bold())
        }
        if let message = content.mediaMessage {
            Text(message).font(.subheadline).foregroundStyle(.secondary)
        }
    }

    private func mediaArticle(_ card: PlanetCardContent) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            if let url = card.imageURL { NASAContentImageView(url: url) }
            if let title = card.title { Text(title).font(.title2.bold()) }
            if let detail = card.detail { Text(detail).font(.body).textSelection(.enabled) }
            if let credit = card.credit {
                Text("Credit: \(credit)").font(.caption).foregroundStyle(.secondary)
            }
            if let url = card.sourceURL {
                Link("View on NASA Image and Video Library", destination: url)
            }
        }
    }

    private var lifecycle: some View {
        VStack(alignment: .leading, spacing: 12) {
            Divider()
            Text("Stellar Life Cycle").font(.title2.bold())
            if content.scienceLoading && content.science == nil {
                ProgressView("Loading star classification…")
            } else if let science = content.science {
                Text(science.stage.title).font(.headline)
                Text(science.stage.description)
                if let spectrum = science.spectralType {
                    LabeledContent("Spectral Type", value: spectrum)
                }
                LabeledContent("SIMBAD Type", value: science.objectType)
                if let distance = science.approximateDistance {
                    LabeledContent("Approx. Distance",
                        value: String(format: "%.1f light-years", distance))
                    Text("Estimated from catalog parallax; this is not a precise distance measurement.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Link("View classification on SIMBAD", destination: science.sourceURL)
                if let date = content.scienceFetchedAt {
                    Text("Retrieved \(date.formatted(date: .abbreviated, time: .omitted))")
                        .font(.caption).foregroundStyle(.secondary)
                }
            } else {
                Text("Not verified").font(.headline)
            }
            if let message = content.scienceMessage {
                Text(message).font(.subheadline).foregroundStyle(.secondary)
            }
            Text("Life stage is based on catalog classification, not live monitoring. Starlight takes time to reach Earth, so this cannot confirm what is happening at the star right now.")
                .font(.caption).foregroundStyle(.secondary)
            Link("About stellar life cycles · NASA",
                destination: URL(string: "https://science.nasa.gov/universe/stars/")!)
                .font(.caption)
        }
    }
}
