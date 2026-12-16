import SwiftUI

/// Sources and redistribution licenses for the sky and planetary textures.
struct SkyCreditsView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                if let url = URL(string: "https://svs.gsfc.nasa.gov/4720/") {
                    Link("Moon · NASA GSFC / Arizona State University / Ernie Wright", destination: url)
                }
                if let url = URL(string: "https://svs.gsfc.nasa.gov/4851/") {
                    Link(
                        "Deep Star Maps 2020 · NASA SVS / Ernie Wright · converted to JPEG",
                        destination: url)
                }
                if let url = URL(string: "https://github.com/astronexus/HYG-Database") {
                    Link("StarColors.csv · B−V subset of HYG v4.1 · David Nash", destination: url)
                }
                if let url = URL(string: "https://creativecommons.org/licenses/by-sa/4.0/") {
                    Link("StarColors.csv license · CC BY-SA 4.0", destination: url)
                }
                if let url = URL(string: "https://www.solarsystemscope.com/textures/") {
                    Link("Earth surface, clouds and night lights, Mercury, Jupiter, Saturn and Uranus maps (resized for display) · Solar System Scope", destination: url)
                }
                if let url = URL(string: "https://creativecommons.org/licenses/by/4.0/") {
                    Link("Planet maps license · CC BY 4.0", destination: url)
                }
            }
            .navigationTitle("Sky Credits")
            .toolbar { Button("Done") { dismiss() } }
        }
    }
}
