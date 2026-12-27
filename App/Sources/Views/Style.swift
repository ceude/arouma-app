import AroumaCore
import SwiftUI
import UIKit

extension Color {
    init(hex: UInt32) { self.init(.sRGB, red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255, opacity: 1) }
    static let forest = Color(hex: 0x12372A), ink = Color(hex: 0x14231D), muted = Color(hex: 0x55605A), line = Color(hex: 0xD8D6CC)
    static let surface = Color(hex: 0xFCFBF8), page = Color(hex: 0xF1F0EB), gold = Color(hex: 0xE6C987), bronze = Color(hex: 0x7A5A22), light = Color(hex: 0xF7F3E8)
    static let groove = Color(hex: 0xE1E0D7), action = Color(hex: 0xE9E8E0), calm = Color(hex: 0xE3E9E1), question = Color(hex: 0xF3E6C4)
    static let border = Color(hex: 0x8C958E), softBorder = Color(hex: 0xB9BDB3), chevron = Color(hex: 0x7C857F), danger = Color(hex: 0x8E2B26), night = Color(hex: 0x0E251D), paper = Color(hex: 0xF3E8CE), wood = Color(hex: 0x3B2716)
}

/// Text of the interface in IBM Plex Sans. Arabic and Latin letters have a family of their own.
struct Plex: ViewModifier {
    enum Weight: String { case regular = "Regular", medium = "Medium", bold = "SemiBold" }
    let size: CGFloat, weight: Weight, loose: Bool
    @Environment(AppModel.self) private var app
    func body(content: Content) -> some View {
        content.font(.custom((app.language == .ar ? "IBMPlexSansArabic-" : "IBMPlexSans-") + weight.rawValue, size: size, relativeTo: .body)).lineSpacing(loose ? size * (app.language == .ar ? 0.13 : 0.3) : 0)
    }
}
extension View {
    func plex(_ size: CGFloat, _ w: Plex.Weight = .regular, loose: Bool = false) -> some View { modifier(Plex(size: size, weight: w, loose: loose)) }
    /// Names and headings of the lists. Amiri leaves much room above and below its letters; a part of it is taken back.
    func amiri(_ size: CGFloat, bold: Bool = false, tight: Bool = true) -> some View { font(.custom(bold ? "Amiri-Bold" : "Amiri-Regular", size: size, relativeTo: .body)).padding(.vertical, tight ? -size * 0.18 : 0) }
}

/// Headings in Amiri with the line height of the design. Drawn by UIKit, so that high marks are never cut off.
struct Heading: View {
    enum Side { case start, middle }
    let text: String, size: CGFloat, color: Color, bold: Bool, lineHeight: CGFloat, side: Side, isHeader: Bool
    init(_ text: String, _ size: CGFloat, color: Color = .ink, bold: Bool = true, lineHeight: CGFloat = 1.35, side: Side = .start, header: Bool = true) {
        self.text = text; self.size = size; self.color = color; self.bold = bold; self.lineHeight = lineHeight; self.side = side; isHeader = header
    }
    @ScaledMetric(relativeTo: .title) private var scale: CGFloat = 1
    @Environment(\.layoutDirection) private var direction
    var body: some View {
        HeadingLabel(text: text, size: size * min(scale, 2), color: UIColor(color), bold: bold, lineHeight: lineHeight, alignment: side == .middle ? .center : direction == .rightToLeft ? .right : .left)
            .frame(maxWidth: .infinity, alignment: side == .middle ? .center : .leading)
            .accessibilityElement(children: .ignore).accessibilityLabel(Text(text)).accessibilityAddTraits(isHeader ? .isHeader : .isStaticText)
    }
}
private struct HeadingLabel: UIViewRepresentable {
    let text: String, size: CGFloat, color: UIColor, bold: Bool, lineHeight: CGFloat, alignment: NSTextAlignment
    func makeUIView(context: Context) -> HeadingBox { HeadingBox() }
    func updateUIView(_ v: HeadingBox, context: Context) { v.set(text, size, color, bold, lineHeight, alignment) }
    func sizeThatFits(_ proposal: ProposedViewSize, uiView v: HeadingBox, context: Context) -> CGSize? {
        v.set(text, size, color, bold, lineHeight, alignment)
        let w = proposal.width ?? .infinity, s = v.measure(w.isFinite ? w : 10_000)
        return CGSize(width: w.isFinite && alignment != .center ? max(w, 1) : s.width, height: s.height)
    }
}
final class HeadingBox: UIView {
    private final class Ink: UIView {
        var string = NSAttributedString(string: ""), pad: CGFloat = 0, shift: CGFloat = 0
        override func draw(_ rect: CGRect) { string.draw(with: CGRect(x: pad, y: pad + shift, width: bounds.width - 2 * pad, height: bounds.height), options: [.usesLineFragmentOrigin], context: nil) }
    }
    private let ink = Ink()
    override init(frame: CGRect) {
        super.init(frame: frame); backgroundColor = .clear; isUserInteractionEnabled = false; clipsToBounds = false
        ink.backgroundColor = .clear; ink.isOpaque = false; ink.contentMode = .redraw; addSubview(ink)
    }
    required init?(coder: NSCoder) { fatalError("made in code only") }
    func set(_ t: String, _ size: CGFloat, _ color: UIColor, _ bold: Bool, _ lineHeight: CGFloat, _ a: NSTextAlignment) {
        let font = UIFont(name: bold ? "Amiri-Bold" : "Amiri-Regular", size: size) ?? .systemFont(ofSize: size), p = NSMutableParagraphStyle(), h = (size * lineHeight).rounded()
        p.minimumLineHeight = h; p.maximumLineHeight = h; p.alignment = a; p.baseWritingDirection = .natural; p.lineBreakMode = .byWordWrapping
        let s = NSAttributedString(string: t, attributes: [.font: font, .foregroundColor: color, .paragraphStyle: p])
        guard s != ink.string else { return }
        // a line lower than the letters need would push them up; half of the difference brings them back to the middle
        ink.string = s; ink.pad = (size * 0.8).rounded(); ink.shift = (font.ascender - font.descender - h) / 2
        ink.setNeedsDisplay(); setNeedsLayout()
    }
    func measure(_ width: CGFloat) -> CGSize { let r = ink.string.boundingRect(with: CGSize(width: width, height: .greatestFiniteMagnitude), options: [.usesLineFragmentOrigin], context: nil); return CGSize(width: ceil(r.width) + 1, height: ceil(r.height)) }
    override func layoutSubviews() { super.layoutSubviews(); ink.frame = bounds.insetBy(dx: -ink.pad, dy: -ink.pad) }
}

/// A paragraph.
struct Para: View {
    let text: String, size: CGFloat, color: Color, weight: Plex.Weight, side: Heading.Side
    init(_ t: String, _ size: CGFloat = 15, color: Color = .muted, weight: Plex.Weight = .regular, side: Heading.Side = .start) { text = t; self.size = size; self.color = color; self.weight = weight; self.side = side }
    var body: some View { Text(text).plex(size, weight, loose: true).foregroundStyle(color).multilineTextAlignment(side == .middle ? .center : .leading).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: side == .middle ? .center : .leading) }
}

// MARK: icons
struct IconShape: Shape {
    let icon: Icon
    func path(in r: CGRect) -> Path {
        let k = min(r.width, r.height) / 24; var p = Path()
        func at(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: r.minX + x * k, y: r.minY + y * k) }
        for s in VectorPath.read(icon.rawValue) {
            switch s {
            case .move(let x, let y): p.move(to: at(x, y))
            case .line(let x, let y): p.addLine(to: at(x, y))
            case .curve(let a, let b, let c, let d, let x, let y): p.addCurve(to: at(x, y), control1: at(a, b), control2: at(c, d))
            case .close: p.closeSubpath()
            }
        }
        return p
    }
}
struct IconView: View {
    let icon: Icon, size: CGFloat, width: CGFloat
    init(_ i: Icon, _ size: CGFloat = 22, width: CGFloat = 1.7) { icon = i; self.size = size; self.width = width }
    @ScaledMetric(relativeTo: .body) private var scale: CGFloat = 1
    @Environment(\.layoutDirection) private var direction
    var body: some View {
        let s = size * min(scale, 1.5)
        IconShape(icon: icon).stroke(style: StrokeStyle(lineWidth: (icon == .more ? 3 : width) * s / 24, lineCap: .round, lineJoin: .round)).frame(width: s, height: s)
            .scaleEffect(x: icon.turns && direction == .leftToRight ? -1 : 1, y: 1).environment(\.layoutDirection, .leftToRight).accessibilityHidden(true)
    }
}

// MARK: buttons
struct Pressed: ButtonStyle { func makeBody(configuration c: Configuration) -> some View { c.label.opacity(c.isPressed ? 0.65 : 1).animation(.easeOut(duration: 0.12), value: c.isPressed) } }

struct BigButton: View {
    enum Kind { case green, gold, outline, plain }
    let title: String, kind: Kind, icon: Icon?, size: CGFloat, height: CGFloat, color: Color?, enabled: Bool, busy: Bool, action: () -> Void
    init(_ t: String, _ kind: Kind = .green, icon: Icon? = nil, size: CGFloat = 17, height: CGFloat = 54, color: Color? = nil, enabled: Bool = true, busy: Bool = false, action: @escaping () -> Void) {
        title = t; self.kind = kind; self.icon = icon; self.size = size; self.height = height; self.color = color; self.enabled = enabled; self.busy = busy; self.action = action
    }
    private var ground: Color { !enabled ? Color(hex: 0xD3D4CB) : kind == .green ? .forest : kind == .gold ? .gold : .clear }
    private var letters: Color { !enabled ? Color(hex: 0x4E5852) : color ?? (kind == .green ? .light : kind == .gold ? .ink : .forest) }
    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                if busy { ProgressView().tint(letters) } else if let icon { IconView(icon, 20) }
                Text(title).plex(size, .bold).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(letters).padding(.horizontal, 20).padding(.vertical, 6).frame(maxWidth: .infinity, minHeight: height)
            .background(ground, in: RoundedRectangle(cornerRadius: 14))
            .overlay { if kind == .outline && enabled { RoundedRectangle(cornerRadius: 14).strokeBorder(color ?? .forest, lineWidth: 1.5) } }
            .contentShape(RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(Pressed()).disabled(!enabled || busy)
    }
}
extension View {
    /// While the store answers nothing else can be bought; what was pressed shows it, the others stand back.
    func waiting(_ shop: Shopping, _ product: String) -> some View { disabled(shop.busy).opacity(shop.busy && shop.buying != product ? 0.45 : 1) }
}
/// A line of text that can be pressed.
struct LinkButton: View {
    let title: String, icon: Icon?, size: CGFloat, height: CGFloat, color: Color, action: () -> Void
    init(_ t: String, icon: Icon? = nil, size: CGFloat = 15.5, height: CGFloat = 48, color: Color = .forest, action: @escaping () -> Void) { title = t; self.icon = icon; self.size = size; self.height = height; self.color = color; self.action = action }
    var body: some View {
        Button(action: action) { HStack(spacing: 8) { if let icon { IconView(icon, 20) }; Text(title).plex(size, .bold).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true) }.foregroundStyle(color).frame(maxWidth: .infinity, minHeight: height).contentShape(Rectangle()) }.buttonStyle(Pressed())
    }
}
struct IconButton: View {
    let icon: Icon, label: String, size: CGFloat, color: Color, action: () -> Void
    init(_ i: Icon, _ label: String, size: CGFloat = 22, color: Color = .forest, action: @escaping () -> Void) { icon = i; self.label = label; self.size = size; self.color = color; self.action = action }
    var body: some View { Button(action: action) { IconView(icon, size).foregroundStyle(color).frame(minWidth: 48, minHeight: 48).contentShape(Rectangle()) }.buttonStyle(Pressed()).accessibilityLabel(Text(label)) }
}
struct Chip<Label: View>: View {
    let on: Bool, wide: Bool, pad: CGFloat, action: () -> Void; @ViewBuilder let label: Label
    init(on: Bool = false, wide: Bool = false, pad: CGFloat = 14, action: @escaping () -> Void, @ViewBuilder label: () -> Label) { self.on = on; self.wide = wide; self.pad = pad; self.action = action; self.label = label() }
    var body: some View {
        Button(action: action) { label.foregroundStyle(on ? Color.light : Color.forest).padding(.horizontal, pad).padding(.vertical, 4).frame(minWidth: 44, maxWidth: wide ? .infinity : nil, minHeight: 44).background(on ? Color.forest : Color.white, in: RoundedRectangle(cornerRadius: 22)).overlay { RoundedRectangle(cornerRadius: 22).strokeBorder(Color.forest, lineWidth: 1.5) } }
            .buttonStyle(Pressed()).accessibilityAddTraits(on ? .isSelected : [])
    }
}
extension Chip where Label == TextChip { init(_ t: String, on: Bool = false, pad: CGFloat = 14, action: @escaping () -> Void) { self.init(on: on, pad: pad, action: action) { TextChip(text: t) } } }
struct TextChip: View { let text: String; var body: some View { Text(text).plex(15, .bold).multilineTextAlignment(.center) } }

/// Two or three choices side by side in a groove.
struct Segments<ID: Hashable>: View {
    let items: [(ID, String)], label: String, size: CGFloat, height: CGFloat, light: Bool
    @Binding var pick: ID
    init(_ items: [(ID, String)], _ pick: Binding<ID>, label: String, size: CGFloat = 15, height: CGFloat = 44, light: Bool = false) { self.items = items; _pick = pick; self.label = label; self.size = size; self.height = height; self.light = light }
    var body: some View {
        HStack(spacing: 4) {
            ForEach(items, id: \.0) { i in
                let on = i.0 == pick
                Button { pick = i.0 } label: { Text(i.1).plex(size, on || !light ? .bold : .medium).minimumScaleFactor(0.7).foregroundStyle(Color.ink).padding(.horizontal, 4).frame(maxWidth: .infinity, minHeight: height).background(on ? Color.white : Color.clear, in: RoundedRectangle(cornerRadius: 11)).contentShape(Rectangle()) }
                    .buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(3).background(Color.groove, in: RoundedRectangle(cornerRadius: 14)).accessibilityElement(children: .contain).accessibilityLabel(Text(label))
    }
}
/// The switch of the design. Like every switch of the phone it moves with the direction of the page.
struct Knob: View {
    let on: Bool, width: CGFloat
    var body: some View {
        let h = width == 40 ? 24.0 : 32.0
        ZStack(alignment: on ? .trailing : .leading) { Capsule().fill(on ? Color.forest : Color.border); Circle().fill(Color.white).padding(width == 40 ? 2 : 3) }.frame(width: width, height: h).animation(.easeOut(duration: 0.15), value: on).accessibilityHidden(true)
    }
}
struct SwitchRow: View {
    let title: String, size: CGFloat, knob: CGFloat, height: CGFloat
    @Binding var on: Bool
    @Environment(AppModel.self) private var app
    init(_ t: String, _ on: Binding<Bool>, size: CGFloat = 16, knob: CGFloat = 52, height: CGFloat = 52) { title = t; _on = on; self.size = size; self.knob = knob; self.height = height }
    var body: some View {
        Button { on.toggle() } label: { HStack(spacing: 6) { Text(title).plex(size, knob == 40 ? .medium : .bold).multilineTextAlignment(.leading).foregroundStyle(Color.ink); Spacer(minLength: 4); Knob(on: on, width: knob) }.frame(minHeight: height).contentShape(Rectangle()) }
            .buttonStyle(.plain).accessibilityElement(children: .ignore).accessibilityLabel(Text(title)).accessibilityValue(Text((on ? T.on : T.off)[app.language])).accessibilityAddTraits(.isToggle)
    }
}
struct Radio: View {
    let on: Bool, size: CGFloat
    var body: some View { Circle().fill(Color.white).overlay { Circle().strokeBorder(on ? Color.forest : Color.chevron, lineWidth: on ? size * 0.29 : 1.8) }.frame(width: size, height: size).accessibilityHidden(true) }
}

// MARK: fields and rows
struct Field: View {
    let label: String, hint: String?, sample: String, height: CGFloat, ground: Color
    @Binding var text: String
    init(_ label: String, _ text: Binding<String>, sample: String = "", hint: String? = nil, height: CGFloat = 52, ground: Color = .white) { self.label = label; _text = text; self.sample = sample; self.hint = hint; self.height = height; self.ground = ground }
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label).plex(15, .bold).foregroundStyle(Color.ink)
            NameField(sample, $text, label: label, size: 19, height: height, ground: ground)
            if let hint { Para(hint, 13.5) }
        }
    }
}
struct NameField: View {
    let sample: String, label: String, size: CGFloat, height: CGFloat, ground: Color, strong: Bool, onSubmit: (() -> Void)?
    @Binding var text: String
    init(_ sample: String, _ text: Binding<String>, label: String, size: CGFloat = 20, height: CGFloat = 54, ground: Color = .white, strong: Bool = false, onSubmit: (() -> Void)? = nil) { self.sample = sample; _text = text; self.label = label; self.size = size; self.height = height; self.ground = ground; self.strong = strong; self.onSubmit = onSubmit }
    var body: some View {
        TextField(text: $text, prompt: Text(verbatim: "")) { Text(label) }.example(sample, shown: text.isEmpty)
            .font(.custom("Amiri-Regular", size: size, relativeTo: .body)).foregroundStyle(Color.ink).autocorrectionDisabled().textInputAutocapitalization(.words).onSubmit { onSubmit?() }
            .padding(.horizontal, 16).frame(minHeight: height).background(ground, in: RoundedRectangle(cornerRadius: 14)).overlay { RoundedRectangle(cornerRadius: 14).strokeBorder(strong ? Color.forest : Color.border, lineWidth: strong ? 2 : 1.5) }
            .accessibilityLabel(Text(label))
    }
}
struct Rule: View { var body: some View { Rectangle().fill(Color.line).frame(height: 1).accessibilityHidden(true) } }

/// A white card. Rows inside are divided by thin lines.
struct Card<Content: View>: View {
    let pad: CGFloat, ground: Color; @ViewBuilder let content: Content
    init(pad: CGFloat = 2, ground: Color = .surface, @ViewBuilder content: () -> Content) { self.pad = pad; self.ground = ground; self.content = content() }
    var body: some View { VStack(alignment: .leading, spacing: 0) { content }.padding(.horizontal, 18).padding(.vertical, pad).frame(maxWidth: .infinity, alignment: .leading).background(ground, in: RoundedRectangle(cornerRadius: 18)) }
}
struct RowButton: View {
    let title: String, sub: String?, icon: Icon?, end: Icon, height: CGFloat, last: Bool, tint: Color, action: () -> Void
    init(_ t: String, _ sub: String? = nil, icon: Icon? = nil, end: Icon = .fwd, height: CGFloat = 52, last: Bool = false, tint: Color = .chevron, action: @escaping () -> Void) { title = t; self.sub = sub; self.icon = icon; self.end = end; self.height = height; self.last = last; self.tint = tint; self.action = action }
    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                if let icon { IconView(icon, 24).foregroundStyle(Color.forest) }
                VStack(alignment: .leading, spacing: 1) { Text(title).plex(16, .bold).foregroundStyle(Color.ink); if let sub, !sub.isEmpty { Text(sub).plex(14).foregroundStyle(Color.muted) } }.multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 4); IconView(end, end == .fwd ? 18 : 20).foregroundStyle(tint)
            }
            .padding(.vertical, 6).frame(minHeight: height).contentShape(Rectangle())
        }
        .buttonStyle(Pressed()).overlay(alignment: .bottom) { if !last { Rule() } }.accessibilityElement(children: .combine)
    }
}
/// A sentence with a check mark in a green circle.
struct CheckLine: View {
    let text: String, size: CGFloat; init(_ t: String, size: CGFloat = 16) { text = t; self.size = size }
    var body: some View {
        HStack(alignment: .top, spacing: 12) { IconView(.check, 14, width: 2.4).foregroundStyle(Color.light).frame(width: 24, height: 24).background(Color.forest, in: Circle()); Text(text).plex(size).foregroundStyle(Color.ink).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true); Spacer(minLength: 0) }.padding(.vertical, 4).accessibilityElement(children: .combine)
    }
}
/// Side by side, or one below the other when the letters are very large.
struct Beside<Content: View>: View {
    let spacing: CGFloat, alignment: VerticalAlignment; @ViewBuilder let content: Content
    init(spacing: CGFloat = 8, alignment: VerticalAlignment = .center, @ViewBuilder content: () -> Content) { self.spacing = spacing; self.alignment = alignment; self.content = content() }
    @Environment(\.dynamicTypeSize) private var type
    var body: some View { if type.isAccessibilitySize { VStack(alignment: .leading, spacing: spacing) { content } } else { HStack(alignment: alignment, spacing: spacing) { content } } }
}
/// Puts its views one after the other and begins a new line when a line is full.
struct Flow: Layout {
    var spacing: CGFloat = 8
    private func lines(_ width: CGFloat, _ v: Subviews) -> (rows: [(items: [(Int, CGSize)], height: CGFloat)], width: CGFloat) {
        var rows: [(items: [(Int, CGSize)], height: CGFloat)] = [], x: CGFloat = 0, widest: CGFloat = 0
        for i in v.indices {
            var s = v[i].sizeThatFits(.unspecified); if s.width > width { s = v[i].sizeThatFits(ProposedViewSize(width: width, height: nil)) }
            if rows.isEmpty || x + s.width > width + 0.5 { rows.append(([], 0)); x = 0 }
            rows[rows.count - 1].items.append((i, s)); rows[rows.count - 1].height = max(rows[rows.count - 1].height, s.height); x += s.width + spacing; widest = max(widest, x - spacing)
        }
        return (rows, widest)
    }
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let w = proposal.width ?? .infinity, r = lines(w, subviews); return CGSize(width: w.isFinite ? w : r.width, height: r.rows.reduce(0) { $0 + $1.height } + spacing * CGFloat(max(r.rows.count - 1, 0)))
    }
    func placeSubviews(in b: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = b.minY
        for r in lines(b.width, subviews).rows { var x = b.minX; for (i, s) in r.items { subviews[i].place(at: CGPoint(x: x, y: y), anchor: .topLeading, proposal: ProposedViewSize(s)); x += s.width + spacing }; y += r.height + spacing }
    }
}

// MARK: pages
struct Header<Right: View>: View {
    let title: String, sub: String?, back: (() -> Void)?; @ViewBuilder let right: Right
    @Environment(AppModel.self) private var app
    init(_ title: String = "", sub: String? = nil, back: (() -> Void)? = nil, @ViewBuilder right: () -> Right) { self.title = title; self.sub = sub; self.back = back; self.right = right() }
    var body: some View {
        HStack(spacing: 4) {
            IconButton(.back, T.back[app.language], size: 24, color: .ink) { if let back { back() } else { app.back() } }.accessibilityIdentifier("back")
            VStack(spacing: 0) {
                if let sub { Heading(title, 22, lineHeight: 1.25, side: .middle); Text(sub).plex(14).foregroundStyle(Color.ink) } else if !title.isEmpty { Text(title).plex(16, .bold).foregroundStyle(Color.ink).multilineTextAlignment(.center).accessibilityAddTraits(.isHeader) }
            }
            .frame(maxWidth: .infinity)
            right.frame(minWidth: 48, minHeight: 48)
        }
        .padding(.horizontal, 12).padding(.top, 6).padding(.bottom, 4)
    }
}
extension Header where Right == NoButton { init(_ title: String = "", sub: String? = nil, back: (() -> Void)? = nil) { self.init(title, sub: sub, back: back) { NoButton() } } }
/// As wide as the button on the other side, so that the title stands in the middle.
struct NoButton: View { var body: some View { Color.clear.frame(width: 48, height: 48).accessibilityHidden(true) } }

/// A page that fills the screen: what stands after a `Spacer` stays at the bottom, and everything scrolls when the letters are large.
/// The `foot` (the button that leads on) stays in sight below them, also on a small phone; while something is typed, or with very large letters, it goes to the end of the page and leaves the room to the rest.
struct Page<Top: View, Content: View, Foot: View>: View {
    let ground: Color, spacing: CGFloat, side: CGFloat, bottom: CGFloat; @ViewBuilder let top: Top; @ViewBuilder let content: Content; @ViewBuilder let foot: Foot
    @Environment(\.dynamicTypeSize) private var type
    @State private var typing = false
    init(ground: Color = .page, spacing: CGFloat = 14, side: CGFloat = 22, bottom: CGFloat = 12, @ViewBuilder top: () -> Top, @ViewBuilder content: () -> Content, @ViewBuilder foot: () -> Foot) { self.ground = ground; self.spacing = spacing; self.side = side; self.bottom = bottom; self.top = top(); self.content = content(); self.foot = foot() }
    var body: some View {
        let has = Foot.self != EmptyView.self, still = has && !typing && !type.isAccessibilitySize
        VStack(spacing: 0) {
            top
            GeometryReader { g in
                ScrollView {
                    VStack(alignment: .leading, spacing: spacing) { content; if has && !still { Spacer(minLength: 4); foot } }
                        .padding(.horizontal, side).padding(.bottom, still ? 14 : bottom).frame(maxWidth: .infinity, minHeight: g.size.height, alignment: .top)
                }
                .scrollBounceBehavior(.basedOnSize).scrollDismissesKeyboard(.interactively)
            }
            // what is scrolled fades out above the button
            .overlay(alignment: .bottom) { if still { LinearGradient(colors: [ground.opacity(0), ground], startPoint: .top, endPoint: .bottom).frame(height: 14).allowsHitTesting(false) } }
            if still { foot.padding(.horizontal, side).padding(.top, 4).padding(.bottom, bottom) }
        }
        .background(ground.ignoresSafeArea()).toolbar(.hidden, for: .navigationBar)
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in typing = true }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in typing = false }
    }
}
extension Page where Foot == EmptyView {
    init(ground: Color = .page, spacing: CGFloat = 14, side: CGFloat = 22, bottom: CGFloat = 12, @ViewBuilder top: () -> Top, @ViewBuilder content: () -> Content) { self.init(ground: ground, spacing: spacing, side: side, bottom: bottom, top: top, content: content) { EmptyView() } }
}
/// The white sheet that covers the lower part of a page.
struct Shelf<Content: View>: View {
    let ground: Color, radius: CGFloat; @ViewBuilder let content: Content
    init(ground: Color = .surface, radius: CGFloat = 24, @ViewBuilder content: () -> Content) { self.ground = ground; self.radius = radius; self.content = content() }
    var body: some View { content.frame(maxWidth: .infinity, alignment: .leading).background { UnevenRoundedRectangle(topLeadingRadius: radius, topTrailingRadius: radius).fill(ground).shadow(color: Color.ink.opacity(0.2), radius: 15, y: -8).ignoresSafeArea(edges: .bottom) } }
}
extension View {
    /// The example in an empty field. The one of the system goes by the language of the phone and stands on the wrong side when the app speaks another one.
    func example(_ t: String, shown: Bool) -> some View { overlay(alignment: .leading) { if shown { Text(t).foregroundStyle(Color.chevron).lineLimit(1).minimumScaleFactor(0.7).allowsHitTesting(false).accessibilityHidden(true) } } }
    func lifted() -> some View { shadow(color: Color.ink.opacity(0.18), radius: 10, y: 6) }
    func hung() -> some View { shadow(color: Color.ink.opacity(0.22), radius: 9, y: 8) }
    /// Questions and small choices on a sheet from below, in the colours of the app.
    func lowSheet<S: View>(_ shown: Binding<Bool>, @ViewBuilder _ s: @escaping () -> S) -> some View { sheet(isPresented: shown) { LowSheet { s() } } }
}
/// The content of a shelf. With very large letters it becomes taller than the screen and is scrolled.
struct Fitting<Content: View>: View {
    @ViewBuilder let content: Content
    init(@ViewBuilder content: () -> Content) { self.content = content() }
    var body: some View { ViewThatFits(in: .vertical) { content; ScrollView { content }.scrollBounceBehavior(.basedOnSize) } }
}
struct LowSheet<Content: View>: View {
    @ViewBuilder let content: Content
    @State private var height: CGFloat = 360
    init(@ViewBuilder content: () -> Content) { self.content = content() }
    var body: some View {
        ScrollView { VStack(alignment: .leading, spacing: 12) { content }.padding(.horizontal, 22).padding(.top, 26).padding(.bottom, 12).background { GeometryReader { g in Color.clear.onAppear { height = g.size.height }.onChange(of: g.size.height) { _, h in if abs(h - height) > 0.5 { height = h } } } } }
            .scrollBounceBehavior(.basedOnSize).background(Color.surface.ignoresSafeArea()).presentationDetents([.height(min(max(height, 160), 700)), .large]).presentationCornerRadius(26).presentationDragIndicator(.visible)
    }
}
