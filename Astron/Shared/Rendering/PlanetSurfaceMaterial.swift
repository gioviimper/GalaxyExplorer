import Metal
import RealityKit
import UIKit

/// Keep the Metal texture slots and their resolution limits together.
@MainActor
enum PlanetSurfaceMaterial {
    private struct Map {
        let name: String
        let limit: CGFloat

        init(_ name: String, limit: CGFloat = 2048) {
            self.name = name
            self.limit = limit
        }

        func load() throws -> TextureResource? {
            guard let image = PlanetTextureStore.image(named: name, maximumDimension: limit)?.cgImage
            else { return nil }
            return try TextureResource(image: image, options: .init(semantic: .color))
        }
    }

    /// The overview keeps its smaller maps. Only the active explorer loads these layers.
    static func make(for planet: Planet, library: MTLLibrary) throws -> CustomMaterial? {
        let surface: Map
        let layer: Map?
        let shader: String
        switch planet.id {
        case "sun":
            (surface, layer, shader) = (Map(planet.textureName), nil, "solarDisk")
        case "earth":
            // Bound the decoded surface on devices with less memory.
            let limit: CGFloat = ProcessInfo.processInfo.physicalMemory >= 7_000_000_000 ? 8192 : 6144
            surface = Map("EarthSurface.jpg", limit: limit)
            layer = Map("EarthClouds.jpg", limit: 4096)
            shader = "terrestrialDisk"
        default:
            shader = "planetaryDisk"
            (surface, layer) = maps(for: planet)
        }

        guard let texture = try surface.load() else { return nil }
        var material = try CustomMaterial(
            surfaceShader: .init(named: shader, in: library), lightingModel: .unlit)
        material.custom.texture = .init(texture)
        if let layer {
            guard let texture = try layer.load() else { return nil }
            material.baseColor.texture = .init(texture)
        }
        // The city lights follow the terrain independently of the drifting cloud layer.
        if planet.id == "earth", let lights = try Map("EarthNight.jpg", limit: 4096).load() {
            material.emissiveColor.texture = .init(lights)
        }
        // Reserve the fourth component for the renderer's motion and body identifier.
        if let band = planet.rings.max(by: { $0.opacity < $1.opacity }) {
            material.custom.value = [
                Float(band.innerRadius), Float(band.outerRadius), Float(band.opacity), 0,
            ]
        }
        return material
    }

    private static func maps(for planet: Planet) -> (Map, Map?) {
        let original = Map(planet.textureName)
        switch planet.id {
        case "mercury": return (original, Map("MercuryDetail.jpg", limit: 4096))
        case "venus": return (original, Map("venus_clouds"))
        case "mars": return (Map(planet.textureName, limit: 4096), Map("mars_dust"))
        case "jupiter": return (Map("JupiterDetail.jpg", limit: 4096), nil)
        case "saturn": return (Map("SaturnDetail.jpg"), nil)
        case "uranus": return (Map("UranusDetail.jpg"), nil)
        // Reuse only the fine grayscale cloud structure as a wind-distorted detail layer.
        case "neptune": return (original, Map("EarthClouds.jpg", limit: 4096))
        default: return (original, nil)
        }
    }
}
