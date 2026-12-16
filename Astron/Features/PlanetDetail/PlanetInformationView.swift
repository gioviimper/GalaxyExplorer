import SwiftUI

// Content stays separate from presentation so the planet scene is never replaced.
struct PlanetInformationView: View {
    let information: PlanetInformation

    var body: some View {
        GeometryReader { geometry in
            let division = DisplayDivision(in: geometry)
            if let division, let url = information.imageURL {
                DividedContent(division: division) {
                    NASAContentImageView(url: url)
                } second: {
                    article
                }
            } else {
                let hasImage = information.imageURL != nil
                let sideBySide = hasImage && geometry.size.width >= 620
                let layout =
                    sideBySide
                    ? AnyLayout(HStackLayout(alignment: .top, spacing: 0))
                    : AnyLayout(VStackLayout(alignment: .leading, spacing: 16))

                ScrollView {
                    layout {
                        if let url = information.imageURL {
                            NASAContentImageView(url: url)
                                .frame(maxWidth: .infinity)
                                .padding(.horizontal, 20)
                        }
                        article
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 20)
                    }
                    .frame(maxWidth: sideBySide ? 1000 : 700)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 8)
                    .padding(.bottom, 32)
                }
                .scrollContentBackground(.hidden)
            }
        }
    }

    private var article: some View {
        VStack(alignment: .leading, spacing: 16) {
            if let title = information.title {
                Text(title).font(.title2.bold()).accessibilityAddTraits(.isHeader)
            }
            if information.detail == nil, let summary = information.summary {
                Text(summary).font(.headline)
            }
            if let detail = information.detail {
                Text(detail).font(.body)
            }
            if let credit = information.credit {
                Text("Credit: \(credit)").font(.caption).foregroundStyle(.secondary)
            }
            if let source = information.sourceURL {
                Link("View on NASA Image and Video Library", destination: source)
                Text("Library content is not mapped to the surface points shown in the 3D view.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}
