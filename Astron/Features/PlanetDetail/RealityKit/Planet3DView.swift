import RealityKit
import SwiftUI
import UIKit

/// The same offline scene and gesture handling can display any configured planet.
/// The tap callback receives texture UV coordinates (0...1).
struct Planet3DView: UIViewRepresentable {
    var planet: Planet = .mars
    var showsCallouts = true
    var cardContents: [PlanetCardContent] = []
    var selectedCardID: String? = nil
    var hapticsEnabled = true
    var isInteractionEnabled = true
    var request: PlanetViewRequest? = nil
    var onCardSelected: ((PlanetInformation) -> Void)? = nil
    var onSurfaceTapped: ((CGPoint) -> Void)? = nil
    var onRotationCompleted: (() -> Void)? = nil

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> UIView {
        let coordinator = context.coordinator
        // Keep UIKit controls outside the Metal-backed view so card layout never
        // changes RealityKit's rendering hierarchy or intercepts rotation gestures.
        let view = UIView()
        view.backgroundColor = .black
        guard let renderer = OrbitalRenderer(planet: planet) else {
            let message = UILabel()
            message.text = String(localized: "3D model unavailable")
            message.textAlignment = .center
            message.textColor = .white
            message.frame = view.bounds
            message.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            view.addSubview(message)
            return view
        }
        coordinator.orbital = renderer
        renderer.view.frame = view.bounds
        renderer.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        renderer.view.isUserInteractionEnabled = false
        view.addSubview(renderer.view)
        view.accessibilityLabel = planet.name
        coordinator.renderView = view

        // Custom gestures keep rotation and zoom within the intended limits.
        let pan = UIPanGestureRecognizer(target: coordinator, action: #selector(Coordinator.handlePan(_:)))
        pan.maximumNumberOfTouches = 1
        pan.delegate = coordinator
        view.addGestureRecognizer(pan)

        let pinch = UIPinchGestureRecognizer(
            target: coordinator, action: #selector(Coordinator.handlePinch(_:)))
        pinch.delegate = coordinator
        view.addGestureRecognizer(pinch)

        let tap = UITapGestureRecognizer(target: coordinator, action: #selector(Coordinator.handleTap(_:)))
        tap.delegate = coordinator
        // A drag or pinch must not also trigger the surface callback.
        tap.require(toFail: pan)
        tap.require(toFail: pinch)
        view.addGestureRecognizer(tap)

        if isInteractionEnabled { coordinator.startImmersion() }
        coordinator.updateContent(cardContents)
        coordinator.updateSelectedCard(id: selectedCardID)
        view.setNeedsDisplay()
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        // SwiftUI may replace the callback without recreating the rendering view.
        let coordinator = context.coordinator
        let wasEnabled = coordinator.parent.isInteractionEnabled
        coordinator.parent = self
        coordinator.updateContent(cardContents)
        coordinator.updateSelectedCard(id: selectedCardID)
        if !hapticsEnabled { coordinator.stopHaptics() }
        if wasEnabled != isInteractionEnabled {
            if isInteractionEnabled { coordinator.startImmersion() } else { coordinator.stopImmersion() }
        }
        if let request { coordinator.apply(request) }
    }

    static func dismantleUIView(_ uiView: UIView, coordinator: Coordinator) {
        // Stop frame callbacks when SwiftUI removes this view.
        coordinator.stopImmersion()
        coordinator.stopInertia()
        coordinator.orbital?.view.removeFromSuperview()
        coordinator.orbital = nil
    }
}
