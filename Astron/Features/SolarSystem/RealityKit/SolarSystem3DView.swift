import RealityKit
import SwiftUI
import UIKit
import simd

private final class SolarSystemSceneView: UIView {
    var onLayout: (() -> Void)?
    private var previousBounds = CGRect.zero
    private var previousInsets = UIEdgeInsets.zero
    override func layoutSubviews() {
        super.layoutSubviews()
        guard bounds != previousBounds || safeAreaInsets != previousInsets else { return }
        previousBounds = bounds
        previousInsets = safeAreaInsets
        onLayout?()
    }
}

// RealityKit renders the illustration; native buttons expose the same selection to assistive input.
struct SolarSystem3DView: UIViewRepresentable {
    var isActive: Bool
    var hapticsEnabled: Bool
    var request: PlanetViewRequest?
    var onSelect: (Planet) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> UIView {
        let view = SolarSystemSceneView()
        view.backgroundColor = .black
        view.overrideUserInterfaceStyle = .dark
        let components = SolarSystemSceneFactory.makeScene()
        // Keep native controls above the 3D surface and in the accessibility tree.
        components.view.frame = view.bounds
        components.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        components.view.isUserInteractionEnabled = false
        view.addSubview(components.view)
        let coordinator = context.coordinator
        coordinator.view = view
        coordinator.components = components
        view.onLayout = { [weak coordinator] in coordinator?.layout() }
        let pan = UIPanGestureRecognizer(target: coordinator, action: #selector(Coordinator.pan(_:)))
        pan.maximumNumberOfTouches = 1
        pan.delegate = coordinator
        let pinch = UIPinchGestureRecognizer(target: coordinator, action: #selector(Coordinator.pinch(_:)))
        pinch.delegate = coordinator
        let tap = UITapGestureRecognizer(target: coordinator, action: #selector(Coordinator.tap(_:)))
        tap.delegate = coordinator
        tap.require(toFail: pan)
        tap.require(toFail: pinch)
        view.addGestureRecognizer(pan)
        view.addGestureRecognizer(pinch)
        view.addGestureRecognizer(tap)
        coordinator.installLabels()
        coordinator.observeLifecycle()
        coordinator.refreshActivity()
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        context.coordinator.parent = self
        context.coordinator.refreshActivity()
        if let request { context.coordinator.apply(request) }
    }

    static func dismantleUIView(_ uiView: UIView, coordinator: Coordinator) {
        coordinator.stop()
        coordinator.components?.view.removeFromSuperview()
        coordinator.components = nil
    }
}
