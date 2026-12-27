import AroumaCore
import SwiftUI
import UIKit

/// Pictures that were read from files a moment ago.
@MainActor enum Shelfful {
    private static let cache: NSCache<NSString, UIImage> = { let c = NSCache<NSString, UIImage>(); c.totalCostLimit = 80 << 20; return c }()
    static func ready(_ u: URL) -> UIImage? { cache.object(forKey: NSString(string: u.path)) }
    static func load(_ u: URL) async -> UIImage? {
        if let i = ready(u) { return i }
        guard let i = await Task.detached(priority: .userInitiated, operation: { UIImage(contentsOfFile: u.path)?.preparingForDisplay() }).value else { return nil }
        cache.setObject(i, forKey: NSString(string: u.path), cost: Int(i.size.width * i.size.height * i.scale * i.scale * 4)); return i
    }
}

/// An artwork drawn with the family's own names, with a mark across it unless it was bought. Until it is ready a sample or the last picture stands in its place.
struct ArtPicture: View {
    let job: ArtJob?, sample: String?, longest: Int, lane: ArtStudio.Lane, showsProgress: Bool, label: String
    /// Told whether the drawing failed.
    let outcome: ((Bool) -> Void)?
    @Environment(AppModel.self) private var app
    @State private var image: UIImage?
    @State private var progress: Double?
    @State private var failed = false
    init(_ job: ArtJob?, sample: String? = nil, longest: Int = 760, lane: ArtStudio.Lane = .front, showsProgress: Bool = true, label: String, outcome: ((Bool) -> Void)? = nil) { self.outcome = outcome; self.job = job; self.sample = sample; self.longest = longest; self.lane = lane; self.showsProgress = showsProgress; self.label = label }
    var body: some View {
        ZStack {
            Color.paper
            if let image { Image(uiImage: image).resizable().scaledToFit() } else if let sample { Image(sample).resizable().scaledToFit() }
            if let progress, showsProgress { VStack(spacing: 6) { ProgressView(value: min(max(progress, 0), 1)).tint(Color.forest).frame(maxWidth: 120); Text(T.drawingArt[app.language]).plex(13, .bold).foregroundStyle(Color.ink) }.padding(12).background(Color.surface.opacity(0.92), in: RoundedRectangle(cornerRadius: 12)).padding(8) }
            if failed { Text(T.drawFailed[app.language]).plex(14, .bold).foregroundStyle(Color.ink).multilineTextAlignment(.center).padding(12).background(Color.surface.opacity(0.92), in: RoundedRectangle(cornerRadius: 12)).padding(8) }
        }
        .accessibilityElement(children: .ignore).accessibilityLabel(Text(label)).accessibilityAddTraits(.isImage)
        .task(id: look.map { (job?.key ?? "") + $0.tag }) { await draw() }
    }
    private var look: Look? { job.map { app.shop.look($0.art, app.language) } }
    private func draw() async {
        failed = false
        guard let job, let look else { image = nil; progress = nil; return }
        let studio = app.studio
        if let u = studio.known(job, longest: longest, look: look), let i = await Shelfful.load(u) { image = i; progress = nil; return }
        // quick changes one after the other are drawn once
        try? await Task.sleep(nanoseconds: 180_000_000); if Task.isCancelled { return }
        progress = 0
        do {
            let u = try await studio.picture(job, longest: longest, look: look, lane: lane) { p in Task { @MainActor in if progress != nil { progress = max(progress ?? 0, p) } } }
            if Task.isCancelled { return }
            let i = await Shelfful.load(u); if !Task.isCancelled { image = i ?? image; progress = nil; failed = i == nil; outcome?(failed) }
        } catch { if !Task.isCancelled { progress = nil; failed = true; outcome?(true) } }
    }
}

/// The artwork as large as the screen, to be moved and enlarged with the fingers.
struct FullPicture: View {
    let job: ArtJob, title: String
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var image: UIImage?
    @State private var progress = 0.0
    @State private var failed = false
    var body: some View {
        ZStack(alignment: .topLeading) {
            Color(hex: 0x0B1D16).ignoresSafeArea()
            if let image { ZoomPicture(image: image, label: title).ignoresSafeArea() } else if failed { Text(T.drawFailed[app.language]).plex(16, .bold).foregroundStyle(Color.light).multilineTextAlignment(.center).padding(40).frame(maxWidth: .infinity, maxHeight: .infinity) } else { VStack(spacing: 12) { ProgressView(value: min(progress, 1)).tint(Color.gold).frame(width: 180); Text(T.drawingPercent(T.drawingArt[app.language], progress)).plex(15).foregroundStyle(Color.light) }.frame(maxWidth: .infinity, maxHeight: .infinity) }
            Button { dismiss() } label: { IconView(.close, 22).foregroundStyle(Color.ink).frame(width: 48, height: 48).background(Color.surface, in: Circle()) }.padding(12).accessibilityLabel(Text(T.close[app.language])).accessibilityIdentifier("close")
        }
        .task {
            let look = app.shop.look(job.art, app.language)
            if let u = try? await app.studio.picture(job, longest: look == .clean ? 1800 : 1400, look: look, progress: { p in Task { @MainActor in progress = max(progress, p) } }) { image = await Shelfful.load(u) }
            if !Task.isCancelled { failed = image == nil }
        }
    }
}
/// The sample of an artwork, as long as the family has too few names for a picture of its own.
struct FullSample: View {
    let name: String, title: String
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        ZStack(alignment: .topLeading) {
            Color(hex: 0x0B1D16).ignoresSafeArea()
            if let i = UIImage(named: name) { ZoomPicture(image: i, label: title).ignoresSafeArea() }
            Button { dismiss() } label: { IconView(.close, 22).foregroundStyle(Color.ink).frame(width: 48, height: 48).background(Color.surface, in: Circle()) }.padding(12).accessibilityLabel(Text(T.close[app.language])).accessibilityIdentifier("close")
            Text(T.sampleNames[app.language]).plex(14.5).foregroundStyle(Color.light).multilineTextAlignment(.center).padding(.horizontal, 28).padding(.bottom, 20).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        }
    }
}
struct ZoomPicture: UIViewRepresentable {
    let image: UIImage, label: String
    func makeUIView(context: Context) -> Box { Box() }
    func updateUIView(_ v: Box, context: Context) { v.picture.accessibilityLabel = label; if v.picture.image !== image { v.picture.image = image; v.setNeedsLayout() } }
    final class Box: UIScrollView, UIScrollViewDelegate {
        let picture = UIImageView(); private var fitted = CGSize.zero
        init() {
            super.init(frame: .zero); delegate = self; maximumZoomScale = 5; showsVerticalScrollIndicator = false; showsHorizontalScrollIndicator = false; contentInsetAdjustmentBehavior = .never; backgroundColor = .clear
            picture.contentMode = .scaleAspectFit; picture.isAccessibilityElement = true; picture.accessibilityTraits = .image; addSubview(picture)
            let t = UITapGestureRecognizer(target: self, action: #selector(twice(_:))); t.numberOfTapsRequired = 2; addGestureRecognizer(t)
        }
        required init?(coder: NSCoder) { fatalError("made in code only") }
        @objc private func twice(_ g: UITapGestureRecognizer) { if zoomScale > 1.1 { setZoomScale(1, animated: true) } else { let p = g.location(in: picture), w = bounds.width / 2.5, h = bounds.height / 2.5; zoom(to: CGRect(x: p.x - w / 2, y: p.y - h / 2, width: w, height: h), animated: true) } }
        func viewForZooming(in s: UIScrollView) -> UIView? { picture }
        override func layoutSubviews() {
            super.layoutSubviews()
            if fitted != bounds.size, let i = picture.image, bounds.width > 0 {
                fitted = bounds.size; zoomScale = 1; let k = min(bounds.width / i.size.width, bounds.height / i.size.height)
                picture.frame = CGRect(x: 0, y: 0, width: i.size.width * k, height: i.size.height * k); contentSize = picture.frame.size
            }
            contentInset = UIEdgeInsets(top: max(0, (bounds.height - contentSize.height) / 2), left: max(0, (bounds.width - contentSize.width) / 2), bottom: 0, right: 0)
        }
    }
}
