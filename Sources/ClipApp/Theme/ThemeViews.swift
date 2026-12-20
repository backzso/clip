import AppKit
import ClipCore
import SwiftUI

/// Turns the line-only SVG paths of the theme canvas (M, L, H, V, Z, absolute or relative) into a path.
enum SVGPath {
    static func path(_ data: String) -> Path {
        var path = Path()
        var current = CGPoint.zero
        var start = CGPoint.zero
        var command: Character = "M"
        var numbers: [CGFloat] = []

        func flush() {
            let relative = command.isLowercase
            switch command.uppercased() {
            case "M", "L":
                var index = 0
                while index + 1 < numbers.count {
                    let point = CGPoint(x: (relative ? current.x : 0) + numbers[index],
                                        y: (relative ? current.y : 0) + numbers[index + 1])
                    if command.uppercased() == "M" && index == 0 {
                        path.move(to: point)
                        start = point
                    } else {
                        path.addLine(to: point)
                    }
                    current = point
                    index += 2
                }
            case "H":
                for value in numbers {
                    current = CGPoint(x: (relative ? current.x : 0) + value, y: current.y)
                    path.addLine(to: current)
                }
            case "V":
                for value in numbers {
                    current = CGPoint(x: current.x, y: (relative ? current.y : 0) + value)
                    path.addLine(to: current)
                }
            default:
                break
            }
            numbers = []
        }

        let pattern = #/[MmLlHhVvZz]|-?(?:\d+\.?\d*|\.\d+)/#
        for match in data.matches(of: pattern) {
            let token = String(match.output)
            if let letter = token.first, letter.isLetter {
                flush()
                command = letter
                if letter == "Z" || letter == "z" {
                    path.closeSubpath()
                    current = start
                }
            } else if let value = Double(token) {
                numbers.append(CGFloat(value))
            }
        }
        flush()
        return path
    }
}

/// An SVG path drawn in a 24-point box, scaled to the frame it is given.
struct SVGShape: Shape {
    let data: String

    func path(in rect: CGRect) -> Path {
        let scale = min(rect.width, rect.height) / 24
        return SVGPath.path(data).applying(CGAffineTransform(scaleX: scale, y: scale)
            .concatenating(CGAffineTransform(translationX: rect.minX, y: rect.minY)))
    }
}

/// The icon for an entry kind in a theme's icon set.
struct KindIcon: View {
    let kind: ClipKind
    let set: IconSet
    let color: Color

    private static let hud = "M4 9V4h5 M15 4h5v5 M20 15v5h-5 M9 20H4v-5"
    private static let picture = "M4 5h16v14H4z M4 16l4.5-4.5 4 4 2.5-2.5L20 18"

    var body: some View {
        switch set {
        case .sfSymbols:
            symbol(kind.symbolName)
        case .glyphs:
            Text(glyph)
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .foregroundStyle(color)
        case .ubuntu where kind == .link:
            symbol("link")
        case .ubuntu where kind == .file:
            ZStack {
                Image(systemName: "folder.fill").foregroundStyle(color.opacity(0.35))
                Image(systemName: "folder").foregroundStyle(color)
            }
            .font(.system(size: 13))
        default:
            SVGShape(data: drawing)
                .stroke(color, style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
                .frame(width: 18, height: 18)
        }
    }

    private func symbol(_ name: String) -> some View {
        Image(systemName: name)
            .font(.system(size: 14))
            .foregroundStyle(color)
    }

    private var glyph: String {
        switch kind {
        case .text: ">_"
        case .link: "://"
        case .file: "./"
        case .image: "[#]"
        }
    }

    private var drawing: String {
        switch (set, kind) {
        case (.minimal, .text): "M5 7h14 M5 12h14 M5 17h8"
        case (.minimal, .link): "M8 16L16 8 M10 8h6v6"
        case (.minimal, .file): "M7 4h10v16H7z"
        case (.hud, .text): Self.hud + " M9 10h6 M9 14h4"
        case (.hud, .link): Self.hud + " M9.5 14.5l5-5 M11 9.5h3.5V13"
        case (.hud, .file): Self.hud + " M10 8.5h3l1.5 1.5v5.5H10z"
        case (.hud, .image): Self.hud + " M9 9h6v6H9z"
        case (.ubuntu, .text): "M4 5h16v14H4z M7.5 10l3 2.2-3 2.2 M12.5 15h4"
        default: Self.picture
        }
    }
}

/// What sits at the start of the search field.
struct SearchLeadView: View {
    let lead: SearchLead
    let color: Color
    let font: Font

    var body: some View {
        switch lead {
        case .magnifier:
            Image(systemName: "magnifyingglass")
                .font(.system(size: 15))
                .foregroundStyle(color)
        case .thinMagnifier:
            Image(systemName: "magnifyingglass")
                .font(.system(size: 15, weight: .light))
                .foregroundStyle(color)
        case .crosshair:
            ZStack {
                SVGShape(data: "M12 2v5 M12 17v5 M2 12h5 M17 12h5")
                    .stroke(color, style: StrokeStyle(lineWidth: 1.8, lineCap: .square))
                Circle()
                    .stroke(color, lineWidth: 1.8)
                    .frame(width: 7, height: 7)
            }
            .frame(width: 18, height: 18)
        case .prompt(let prompt):
            Text(prompt)
                .font(font)
                .foregroundStyle(color)
        }
    }
}

/// The mark behind the selected row.
struct SelectionBackground: View {
    let style: SelectionStyle

    var body: some View {
        switch style {
        case .fill(let color, let radius):
            RoundedRectangle(cornerRadius: radius, style: .continuous).fill(color.color)
        case .outline(let color, let radius):
            RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(color.color, lineWidth: 1)
        case .brackets(let color, let fill):
            ZStack {
                Rectangle().fill(fill.color)
                CornerBrackets().stroke(color.color, style: StrokeStyle(lineWidth: 1.5, lineCap: .square))
            }
        case .leftBar(let color, let fill):
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 2, style: .continuous).fill(fill.color)
                Rectangle().fill(color.color).frame(width: 2)
            }
        }
    }
}

/// Short lines at the four corners of a rectangle.
struct CornerBrackets: Shape {
    var arm: CGFloat = 9

    func path(in rect: CGRect) -> Path {
        let r = rect.insetBy(dx: 0.75, dy: 0.75)
        var path = Path()
        path.addLines([CGPoint(x: r.minX, y: r.minY + arm), CGPoint(x: r.minX, y: r.minY), CGPoint(x: r.minX + arm, y: r.minY)])
        path.addLines([CGPoint(x: r.maxX - arm, y: r.minY), CGPoint(x: r.maxX, y: r.minY), CGPoint(x: r.maxX, y: r.minY + arm)])
        path.addLines([CGPoint(x: r.maxX, y: r.maxY - arm), CGPoint(x: r.maxX, y: r.maxY), CGPoint(x: r.maxX - arm, y: r.maxY)])
        path.addLines([CGPoint(x: r.minX + arm, y: r.maxY), CGPoint(x: r.minX, y: r.maxY), CGPoint(x: r.minX, y: r.maxY - arm)])
        return path
    }
}

/// A row title with the theme's effect for the selected row.
struct ThemedTitle: View {
    let text: String
    let font: Font
    let color: Color
    let effect: TitleEffect

    var body: some View {
        let title = Text(text).font(font).foregroundStyle(color)
        switch effect {
        case .none:
            title
        case .glitch(let left, let right):
            title
                .shadow(color: left.color, radius: 0, x: -1, y: 0)
                .shadow(color: right.color, radius: 0, x: 1, y: 0)
        case .glow(let glow):
            title.shadow(color: glow.color, radius: 4)
        }
    }
}

/// The panel-wide decorations of a theme, drawn over the content without taking clicks.
struct ThemeOverlay: View, Equatable {
    let decorations: Set<Decoration>
    let tick: Color

    static func == (lhs: ThemeOverlay, rhs: ThemeOverlay) -> Bool {
        lhs.decorations == rhs.decorations
    }

    var body: some View {
        ZStack {
            if decorations.contains(.scanlines) {
                Canvas { context, size in
                    var y: CGFloat = 0
                    while y < size.height {
                        context.fill(Path(CGRect(x: 0, y: y, width: size.width, height: 1)), with: .color(.white.opacity(0.03)))
                        y += 3
                    }
                }
            }
            if decorations.contains(.chamferFrame) {
                Canvas { context, size in
                    var ticks = Path()
                    ticks.move(to: CGPoint(x: 24, y: 7))
                    ticks.addLine(to: CGPoint(x: 64, y: 7))
                    ticks.move(to: CGPoint(x: size.width - 64, y: size.height - 7))
                    ticks.addLine(to: CGPoint(x: size.width - 24, y: size.height - 7))
                    context.stroke(ticks, with: .color(tick), lineWidth: 2)
                }
            }
        }
        .allowsHitTesting(false)
    }
}

/// Faint, still columns of katakana and digits behind the preview, drawn once.
enum RainImage {
    static let image: NSImage = NSImage(size: NSSize(width: 480, height: 480), flipped: true) { _ in
        var random = SeededRandom(seed: 7)
        let glyphs = Array("ｱｲｳｴｵｶｷｸｹｺｻｼｽｾｿﾀﾁﾂﾃﾄﾅﾆﾇﾈﾉﾊﾋﾌﾍﾎﾏﾐﾑﾒﾓﾔﾕﾖﾗﾘﾙﾚﾛﾜﾝ0123456789Z:.")
        let font = NSFont.monospacedSystemFont(ofSize: 12, weight: .regular)
        for column in 0..<30 {
            let x = 17 + column * 15 + Int.random(in: -3...3, using: &random)
            let top = Int.random(in: -200...260, using: &random)
            let length = Int.random(in: 8...22, using: &random)
            let alpha = [0.10, 0.14, 0.18, 0.22][Int.random(in: 0...3, using: &random)]
            for row in 0..<length {
                let glyph = String(glyphs[Int.random(in: 0..<glyphs.count, using: &random)])
                let y = top + row * 15
                guard y > -15, y < 480 else { continue }
                // Fades toward the bottom, as on the canvas.
                let fade = 1 - 0.55 * Double(max(y, 0)) / 480
                let color = NSColor(srgbRed: 0, green: 1, blue: 0.255, alpha: alpha * fade)
                glyph.draw(at: NSPoint(x: x, y: y), withAttributes: [.font: font, .foregroundColor: color])
            }
        }
        return true
    }
}

/// A small, repeatable random number generator (SplitMix64), so the rain looks the same every time.
struct SeededRandom: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed
    }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var value = state
        value = (value ^ (value >> 30)) &* 0xBF58_476D_1CE4_E5B9
        value = (value ^ (value >> 27)) &* 0x94D0_49BB_1331_11EB
        return value ^ (value >> 31)
    }
}
