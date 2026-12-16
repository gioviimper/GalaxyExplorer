import RealityKit
import UIKit

// Native buttons and connector lines follow the most recently displayed frame.
extension Planet3DView.Coordinator {
    func installCallouts() {
        guard cards.isEmpty, let view = renderView else { return }
        lineCanvas.isUserInteractionEnabled = false
        lineCanvas.accessibilityElementsHidden = true
        lineCanvas.backgroundColor = .clear
        view.addSubview(lineCanvas)
        for i in anchors.indices {
            let line = CAShapeLayer()
            line.strokeColor = parent.planet.cardAccent.withAlphaComponent(0.85).cgColor
            line.fillColor = UIColor.clear.cgColor
            line.lineWidth = 1
            line.opacity = 0
            lineCanvas.layer.addSublayer(line)
            lines.append(line)
            let card = UIButton(type: .system)
            var config = UIButton.Configuration.filled()
            // Content updates keep the same surface slot and scene orientation.
            let content = cardContents[i]
            config.title = NASAPlanetContentMapper.clip(content.title ?? "", limit: 48)
            config.subtitle = nil
            card.accessibilityIdentifier = content.id
            card.accessibilityLabel = content.title ?? "Information card \(i + 1)"
            card.accessibilityHint = "Opens information"
            config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attributes in
                var result = attributes
                result.font = UIFont.preferredFont(forTextStyle: .subheadline)
                return result
            }
            config.subtitleTextAttributesTransformer = UIConfigurationTextAttributesTransformer {
                attributes in
                var result = attributes
                result.font = UIFont.preferredFont(forTextStyle: .caption1)
                return result
            }
            config.contentInsets = NSDirectionalEdgeInsets(top: 12, leading: 12, bottom: 12, trailing: 12)
            // Empty slots stay blank while their content is loading.
            config.baseForegroundColor = .label
            config.baseBackgroundColor = parent.planet.cardBackground
            config.background.strokeWidth = 0.75
            config.background.strokeColor = parent.planet.cardAccent.withAlphaComponent(0.8)
            config.buttonSize = .large
            config.cornerStyle = .medium
            card.configuration = config
            card.configurationUpdateHandler = { [weak self] button in
                guard let self else { return }
                var configuration = button.configuration ?? .filled()
                let active = button.isSelected || button.isHighlighted
                let fill =
                    active
                    ? self.parent.planet.cardSelectedBackground : self.parent.planet.cardBackground
                configuration.baseBackgroundColor = fill
                configuration.background.backgroundColor = fill
                configuration.baseForegroundColor =
                    active
                    ? self.parent.planet.cardSelectedForeground : .label
                configuration.background.strokeWidth = active ? 2.5 : 0.75
                button.configuration = configuration
            }
            card.titleLabel?.numberOfLines = 2
            card.subtitleLabel?.numberOfLines = 1
            card.tag = i
            card.alpha = 0
            card.isUserInteractionEnabled = false
            card.accessibilityElementsHidden = true
            card.addTarget(self, action: #selector(openCard(_:)), for: .touchUpInside)
            view.addSubview(card)
            cards.append(card)
        }
    }

    @objc func openCard(_ sender: UIButton) {
        guard cardContents.indices.contains(sender.tag) else { return }
        stopInertia()
        pulse(0.55)
        let content = cardContents[sender.tag]
        updateSelectedCard(id: content.id)
        parent.onCardSelected?(
            PlanetInformation(
                id: content.id, planetName: parent.planet.name,
                title: content.title, summary: content.summary, detail: content.detail,
                imageURL: content.imageURL, sourceURL: content.sourceURL, credit: content.credit))
    }

    // Anchor slots are illustrative. NASA articles have no surveyed surface coordinates.
    @objc func layoutCallouts() {
        guard let view = renderView, let pose = orbital?.displayedPose, view.window != nil,
            view.bounds.width > 0, cards.count == anchors.count,
            let centerPoint = pose.project(.zero),
            let edge = pose.project([1, 0, 0])
        else { return }
        lineCanvas.frame = view.bounds
        let radius = abs(edge.x - centerPoint.x)
        // Sample the visible RealityKit entity once per frame. Use the same
        // projected point for visibility, card placement and the connector tip.
        let cameraPosition = pose.eye
        let worldPoints = anchors.map { pose.rotation.act($0) }
        let projections = worldPoints.map { pose.project($0) }
        // Use the local safe rectangle. Side insets can change independently on resize.
        let safe = view.bounds.inset(by: view.safeAreaInsets)
        let top = safe.minY + 16
        let cardWidth = max(1, min(158, (safe.width - 56) / 2))
        if cachedCardWidth != cardWidth || cachedCardHeights.count != cards.count {
            cachedCardWidth = cardWidth
            cachedCardHeights = cards.map {
                max(64, $0.sizeThatFits(CGSize(width: cardWidth, height: 1000)).height)
            }
        }
        let cardHeights = cachedCardHeights
        // Choose the most front-facing slots; show at most three at a time.
        // A small score bias keeps existing cards stable during slow rotation.
        let ranked = anchors.indices.compactMap { i -> (Int, Float, Bool)? in
            let world = worldPoints[i]
            let facing = simd_dot(simd_normalize(world), simd_normalize(cameraPosition - world))
            guard let point = projections[i], view.bounds.contains(point),
                facing > (visible[i] ? 0.04 : 0.12)
            else { return nil }
            return (i, facing + (visible[i] ? 0.08 : 0), point.x < safe.midX)
        }.sorted { $0.1 > $1.1 }
        let tallest = cardHeights.max() ?? 64
        let bottom = safe.maxY - tallest - 16
        let capacity = safe.width < 144 || bottom < top ? 0 : (bottom - top >= tallest + 12 ? 2 : 1)
        var allowed = Set<Int>()
        var leftCount = 0
        var rightCount = 0
        for item in ranked where allowed.count < 3 {
            if item.2 && leftCount < capacity {
                allowed.insert(item.0)
                leftCount += 1
            }
            if !item.2 && rightCount < capacity {
                allowed.insert(item.0)
                rightCount += 1
            }
        }
        var items: [(Int, CGPoint, Bool)] = []
        for i in anchors.indices {
            let point = projections[i] ?? .zero
            let showing = allowed.contains(i)
            if showing != visible[i] {
                visible[i] = showing
                cards[i].isUserInteractionEnabled = showing
                cards[i].accessibilityElementsHidden = !showing
                UIView.animate(withDuration: UIAccessibility.isReduceMotionEnabled ? 0 : 0.18) {
                    self.cards[i].alpha = showing ? 1 : 0
                }
            }
            if showing {
                if point.x < safe.midX - 20 { leftSide[i] = true }
                if point.x > safe.midX + 20 { leftSide[i] = false }
                items.append((i, point, leftSide[i]))
            } else {
                CATransaction.begin()
                CATransaction.setDisableActions(true)
                lines[i].opacity = 0
                CATransaction.commit()
            }
        }
        for left in [true, false] {
            let group = items.filter { $0.2 == left }.sorted { $0.1.y < $1.1.y }
            let largest = group.map { cardHeights[$0.0] }.max() ?? 64
            let gap = max(largest + 12, 80)
            var previous = top - gap
            for (rank, item) in group.enumerated() {
                let (i, point, _) = item
                let remaining = CGFloat(group.count - rank - 1)
                let outerY =
                    point.y < CGFloat(centerPoint.y)
                    ? CGFloat(centerPoint.y) - radius - 100 : CGFloat(centerPoint.y) + radius + 24
                let y = max(previous + gap, min(bottom - remaining * gap, max(top, outerY)))
                previous = y
                let frame = CGRect(
                    x: left ? safe.minX + 20 : safe.maxX - cardWidth - 20,
                    y: min(y, safe.maxY - cardHeights[i] - 16),
                    width: cardWidth, height: cardHeights[i])
                if cards[i].frame != frame { cards[i].frame = frame }
                let path = UIBezierPath()
                path.move(to: point)
                path.addLine(to: CGPoint(x: left ? frame.maxX : frame.minX, y: frame.midY))
                path.move(to: CGPoint(x: point.x + 3, y: point.y))
                path.addArc(withCenter: point, radius: 3, startAngle: 0, endAngle: .pi * 2, clockwise: true)
                CATransaction.begin()
                CATransaction.setDisableActions(true)
                lines[i].strokeColor =
                    parent.planet.cardAccent
                    .resolvedColor(with: view.traitCollection).withAlphaComponent(0.85).cgColor
                lines[i].path = path.cgPath
                lines[i].opacity = 1
                CATransaction.commit()
            }
        }
    }

    @objc func refreshCalloutAppearance() {
        cachedCardHeights.removeAll()
        for card in cards { card.setNeedsUpdateConfiguration() }
        layoutCallouts()
    }
}
