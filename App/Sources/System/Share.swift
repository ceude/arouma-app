import AVFoundation
import SwiftUI
import UIKit

/// The share sheet of the phone, shown above whatever is open.
@MainActor enum Share {
    static func show(_ items: [Any], done: @escaping (Bool) -> Void = { _ in }) {
        guard !items.isEmpty else { return }
        Task { @MainActor in
            // a small sheet that is just closing would take the share sheet away with it
            _ = await nothingAbove(within: 1.5)
            guard let top = topController() else { return }
            let c = UIActivityViewController(activityItems: items, applicationActivities: nil)
            c.completionWithItemsHandler = { _, sent, _, _ in done(sent) }
            c.popoverPresentationController?.sourceView = top.view
            c.popoverPresentationController?.sourceRect = CGRect(x: top.view.bounds.midX, y: top.view.bounds.maxY - 40, width: 1, height: 1)
            top.present(c, animated: true)
        }
    }
    /// Waits until no sheet lies above the pages any more. False when one is still there after so many seconds.
    static func nothingAbove(within seconds: Double) async -> Bool {
        let end = Date().addingTimeInterval(seconds)
        while root?.presentedViewController != nil {
            if Date() > end || Task.isCancelled { return false }
            try? await Task.sleep(nanoseconds: 50_000_000)
        }
        return !Task.isCancelled
    }
    private static var root: UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }, windows = (scenes.first { $0.activationState == .foregroundActive } ?? scenes.first)?.windows ?? []
        return (windows.first { $0.isKeyWindow } ?? windows.first)?.rootViewController
    }
    static func topController() -> UIViewController? {
        var c = root
        while let next = c?.presentedViewController, !next.isBeingDismissed { c = next }
        return c
    }
    static func openSettings() { if let u = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(u) } }
}

/// Reading direction of everything UIKit lays out by itself, such as the way a new page slides in.
@MainActor enum Direction {
    private static var now: Bool?
    static func set(rightToLeft: Bool) { guard now != rightToLeft else { return }; now = rightToLeft; UIView.appearance().semanticContentAttribute = rightToLeft ? .forceRightToLeft : .forceLeftToRight }
}

/// Lets a page be closed with a swipe from the edge although its own bar is hidden.
struct SwipeBack: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> Finder { Finder() }
    func updateUIViewController(_ c: Finder, context: Context) {}
    final class Finder: UIViewController, UIGestureRecognizerDelegate {
        override func viewDidAppear(_ animated: Bool) { super.viewDidAppear(animated); if let g = navigationController?.interactivePopGestureRecognizer { g.delegate = self; g.isEnabled = true } }
        func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool { (navigationController?.viewControllers.count ?? 0) > 1 }
        func gestureRecognizer(_ g: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { false }
    }
}

/// One photo from the camera.
struct Camera: UIViewControllerRepresentable {
    static var isThere: Bool { UIImagePickerController.isSourceTypeAvailable(.camera) }
    static var isRefused: Bool { [.denied, .restricted].contains(AVCaptureDevice.authorizationStatus(for: .video)) }
    /// The photo and the focal length of the camera as on 35 mm film.
    let taken: (UIImage?, Double?) -> Void
    func makeCoordinator() -> Keeper { Keeper(taken) }
    func makeUIViewController(context: Context) -> UIImagePickerController { let c = UIImagePickerController(); c.sourceType = .camera; c.delegate = context.coordinator; return c }
    func updateUIViewController(_ c: UIImagePickerController, context: Context) {}
    final class Keeper: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let taken: (UIImage?, Double?) -> Void; init(_ t: @escaping (UIImage?, Double?) -> Void) { taken = t }
        func imagePickerController(_ p: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) { taken(info[.originalImage] as? UIImage, (info[.mediaMetadata] as? [String: Any]).flatMap(TrueSize.lens)) }
        func imagePickerControllerDidCancel(_ p: UIImagePickerController) { taken(nil, nil) }
    }
}
