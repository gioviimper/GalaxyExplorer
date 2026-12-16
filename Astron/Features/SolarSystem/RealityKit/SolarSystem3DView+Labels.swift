import RealityKit
import UIKit

// Keep the native label hit areas aligned with visible bodies as the system moves.
extension SolarSystem3DView.Coordinator {
    func installLabels() {
        guard let view else { return }
        for (index, planet) in SolarSystemSceneFactory.selectableBodies.enumerated() {
            let button = UIButton(type: .system)
            var config = UIButton.Configuration.plain()
            config.title = planet.name
            config.baseForegroundColor = .label
            config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer {
                attributes in
                var result = attributes
                result.font = UIFont.preferredFont(forTextStyle: .caption1)
                return result
            }
            button.configuration = config
            button.tag = index
            button.accessibilityLabel = planet.name
            button.accessibilityHint = "Opens details"
            button.accessibilityIdentifier = "solar-system-\(planet.id)"
            button.addTarget(self, action: #selector(selectLabel(_:)), for: .touchUpInside)
            view.addSubview(button)
            labels.append(button)
        }
    }

    func layoutLabels() {
        guard let view, let components else { return }
        let safe = view.safeAreaLayoutGuide.layoutFrame
        // Protect the visible disks from overlapping buttons, especially after zoom.
        let disks = components.bodies.values.compactMap { body -> CGRect? in
            let world = body.position(relativeTo: nil)
            guard let center = components.view.project(world),
                let edge = components.view.project(world + SIMD3<Float>(body.scale.x, 0, 0))
            else { return nil }
            let radius = max(3, abs(edge.x - center.x))
            return CGRect(
                x: center.x - radius, y: center.y - radius,
                width: radius * 2, height: radius * 2)
        }
        var occupied: [CGRect] = []
        for (index, planet) in SolarSystemSceneFactory.selectableBodies.enumerated() {
            guard labels.indices.contains(index), let node = components.bodies[planet.id] else {
                continue
            }
            let button = labels[index]
            // Project the same world position used to draw and select each sphere.
            let world = node.position(relativeTo: nil)
            guard let point = components.view.project(world), safe.contains(point),
                let edge = components.view.project(world + SIMD3<Float>(node.scale.x, 0, 0))
            else {
                button.isHidden = true
                continue
            }
            let size: CGSize
            if let cached = labelSizes[index] {
                size = cached
            } else {
                size = button.sizeThatFits(CGSize(width: 220, height: 200))
                labelSizes[index] = size
            }
            let width = min(safe.width, max(44, size.width))
            let height = max(44, size.height)
            // Prefer a label above the Moon to leave room for Earth's label below.
            let gap = max(6, abs(edge.x - point.x) + 2)
            let labelY = planet.kind == .moon ? point.y - height - gap : point.y + gap
            let frame = CGRect(
                x: min(max(safe.minX, point.x - width / 2), safe.maxX - width),
                y: labelY, width: width, height: height)
            let visible =
                safe.contains(frame)
                && !disks.contains { $0.intersects(frame) }
                && !occupied.contains { $0.intersects(frame.insetBy(dx: -4, dy: -2)) }
            if button.isHidden == visible { button.isHidden = !visible }
            if button.frame != frame { button.frame = frame }
            if visible { occupied.append(frame) }
        }
    }

    @objc private func selectLabel(_ sender: UIButton) {
        guard SolarSystemSceneFactory.selectableBodies.indices.contains(sender.tag) else { return }
        select(SolarSystemSceneFactory.selectableBodies[sender.tag])
    }
}
