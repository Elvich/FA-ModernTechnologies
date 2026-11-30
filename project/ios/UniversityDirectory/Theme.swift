import SwiftUI

enum DirectoryTheme {
    static let navy = Color(uiColor: rgb(0x233E76))
    static let deepNavy = Color(uiColor: rgb(0x193D57))
    static let teal = Color(uiColor: rgb(0x0198AF))
    static let lightTeal = Color(uiColor: rgb(0x4DC6C5))
    static let actionTint = Color(uiColor: rgb(0x006B80))

    static let accent = adaptive(light: rgb(0x006B80), dark: rgb(0x4DC6C5))
    static let heading = adaptive(light: rgb(0x233E76), dark: rgb(0xE7EFFC))
    static let background = adaptive(light: rgb(0xF3F3F3), dark: rgb(0x0E1725))
    static let surface = adaptive(light: .white, dark: rgb(0x192638))
    static let field = adaptive(light: rgb(0xEEF2F6), dark: rgb(0x233247))
    static let backdropBlue = adaptive(light: rgb(0xD8E3F4), dark: rgb(0x192C48))
    static let backdropTeal = adaptive(light: rgb(0xD5EFEE), dark: rgb(0x10323D))
    static let rim = adaptive(light: UIColor.white, dark: rgb(0x4C667F))
    static let indigo = Color(uiColor: rgb(0x162743))
    static let cobalt = Color(uiColor: rgb(0x275E9F))
    static let onBrand = Color(uiColor: rgb(0xEAF5F8))

    static let heroTitle = Font.system(.largeTitle, design: .serif).weight(.semibold)
    static let entryTitle = Font.system(.title2, design: .serif).weight(.semibold)
    static let body = Font.custom("OpenSans-Regular", size: 17, relativeTo: .body)
    static let headline = Font.custom("OpenSansRoman-SemiBold", size: 16, relativeTo: .headline)
    static let subheadline = Font.custom("OpenSans-Regular", size: 15, relativeTo: .subheadline)
    static let caption = Font.custom("OpenSansRoman-SemiBold", size: 12, relativeTo: .caption)

    private static func adaptive(light: UIColor, dark: UIColor) -> Color {
        Color(uiColor: UIColor { traits in
            let color = traits.userInterfaceStyle == .dark ? dark : light
            return color.resolvedColor(with: traits)
        })
    }

    private static func rgb(_ hex: UInt32) -> UIColor {
        UIColor(
            red: CGFloat((hex >> 16) & 255) / 255,
            green: CGFloat((hex >> 8) & 255) / 255,
            blue: CGFloat(hex & 255) / 255,
            alpha: 1
        )
    }
}

struct DirectoryBackdrop: View {
    var body: some View {
        ZStack {
            DirectoryTheme.background
            RadialGradient(
                colors: [DirectoryTheme.backdropBlue, .clear],
                center: .topLeading, startRadius: 24, endRadius: 540
            )
            RadialGradient(
                colors: [DirectoryTheme.backdropTeal, .clear],
                center: .bottomTrailing, startRadius: 30, endRadius: 540
            )
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

struct BrandPanel: View {
    var cornerRadius: CGFloat = 24
    var showsLens = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius)
        shape
            .fill(LinearGradient(
                colors: [DirectoryTheme.navy, DirectoryTheme.indigo, DirectoryTheme.deepNavy],
                startPoint: .topLeading, endPoint: .bottomTrailing
            ))
            .overlay {
                RadialGradient(
                    colors: [DirectoryTheme.teal.opacity(0.55), .clear],
                    center: .bottomTrailing, startRadius: 4, endRadius: 220
                )
            }
            .overlay { RibbonReflections() }
            .overlay(alignment: .topTrailing) {
                if showsLens {
                    ReflectedLens()
                        .frame(width: 118, height: 118)
                        .offset(x: 19, y: -33)
                }
            }
            .clipShape(shape)
            .overlay {
                shape.strokeBorder(
                    LinearGradient(
                        colors: [.white.opacity(0.34), .clear, DirectoryTheme.lightTeal.opacity(0.42)],
                        startPoint: .topLeading, endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )
            }
            .accessibilityHidden(true)
            .allowsHitTesting(false)
    }
}

private struct ReflectedLens: View {
    var body: some View {
        Circle()
            .fill(RadialGradient(
                colors: [.white.opacity(0.32), DirectoryTheme.teal.opacity(0.26), DirectoryTheme.navy.opacity(0.10)],
                center: UnitPoint(x: 0.34, y: 0.27), startRadius: 0, endRadius: 91
            ))
            .overlay {
                Circle().strokeBorder(
                    LinearGradient(
                        colors: [.white.opacity(0.52), .clear, DirectoryTheme.lightTeal.opacity(0.50)],
                        startPoint: .topLeading, endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )
            }
            .overlay(alignment: .bottomTrailing) {
                Capsule()
                    .fill(.white.opacity(0.36))
                    .frame(width: 26, height: 3)
                    .blur(radius: 1.5)
                    .rotationEffect(.degrees(-35))
                    .offset(x: -14, y: -19)
            }
    }
}

private struct RibbonReflections: View {
    var body: some View {
        Canvas { context, size in
            let w = size.width
            let h = size.height
            for index in 0..<3 {
                let shift = CGFloat(index) * w * 0.18
                let start = CGPoint(x: w * 0.27 + shift, y: h * 1.13)
                let tip = CGPoint(x: w * 1.13 + shift, y: -h * 0.20)
                let bend = CGPoint(x: w * 0.80 + shift, y: h * 0.62)
                let fold = CGPoint(x: w * 0.91 + shift, y: h * 0.49)
                let sweep = Path { path in
                    path.move(to: start)
                    path.addQuadCurve(to: bend, control: CGPoint(x: w * 0.61 + shift, y: h * 0.90))
                    path.addQuadCurve(to: tip, control: CGPoint(x: w * 0.94 + shift, y: h * 0.33))
                    path.addQuadCurve(to: fold, control: CGPoint(x: w * 1.05 + shift, y: h * 0.33))
                    path.addQuadCurve(
                        to: CGPoint(x: start.x + w * 0.31, y: start.y),
                        control: CGPoint(x: w * 0.82 + shift, y: h * 0.84)
                    )
                    path.closeSubpath()
                }
                context.fill(sweep, with: .linearGradient(
                    Gradient(colors: [
                        DirectoryTheme.cobalt.opacity(0.06),
                        DirectoryTheme.lightTeal.opacity(0.35),
                        DirectoryTheme.teal.opacity(0.10)
                    ]),
                    startPoint: CGPoint(x: start.x, y: h),
                    endPoint: CGPoint(x: tip.x, y: 0)
                ))
                let edge = Path { path in
                    path.move(to: start)
                    path.addQuadCurve(to: bend, control: CGPoint(x: w * 0.61 + shift, y: h * 0.90))
                    path.addQuadCurve(to: tip, control: CGPoint(x: w * 0.94 + shift, y: h * 0.33))
                }
                context.stroke(edge, with: .linearGradient(
                    Gradient(colors: [.clear, DirectoryTheme.lightTeal.opacity(0.63), .clear]),
                    startPoint: CGPoint(x: start.x, y: h),
                    endPoint: CGPoint(x: tip.x, y: 0)
                ), lineWidth: 1.2)
            }
        }
    }
}

extension View {
    func directoryListBackground() -> some View {
        scrollContentBackground(.hidden)
            .background { DirectoryBackdrop() }
    }

    @ViewBuilder
    func universityPrimaryAction() -> some View {
        if #available(iOS 26.0, *) {
            buttonStyle(.glassProminent).tint(DirectoryTheme.actionTint)
        } else {
            buttonStyle(.borderedProminent).tint(DirectoryTheme.actionTint)
        }
    }
}

extension EntryCategory {
    var symbol: String {
        switch self {
        case .admissions: "door.left.hand.open"
        case .academic: "graduationcap"
        case .library: "books.vertical"
        case .studentServices: "person.2"
        case .campus: "map"
        case .other: "square.grid.2x2"
        }
    }
}

struct CategoryGlyph: View {
    let symbol: String

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 16, weight: .medium))
            .foregroundStyle(DirectoryTheme.accent)
            .frame(width: 37, height: 37)
            .background {
                RoundedRectangle(cornerRadius: 11)
                    .fill(LinearGradient(
                        colors: [DirectoryTheme.teal.opacity(0.17), DirectoryTheme.cobalt.opacity(0.09)],
                        startPoint: .topLeading, endPoint: .bottomTrailing
                    ))
            }
            .accessibilityHidden(true)
    }
}

extension EntryStatus {
    var color: Color {
        switch self {
        case .draft: .blue
        case .inReview: .orange
        case .published: DirectoryTheme.accent
        }
    }

    var symbol: String {
        switch self {
        case .draft: "pencil.circle"
        case .inReview: "clock"
        case .published: "checkmark.circle"
        }
    }
}

struct StatusBadge: View {
    let status: EntryStatus

    var body: some View {
        Label(status.label, systemImage: status.symbol)
            .font(DirectoryTheme.caption)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(status.color.opacity(0.13), in: Capsule())
    }
}

struct ErrorPanel: View {
    let message: String
    let retry: (() -> Void)?

    init(_ message: String, retry: (() -> Void)? = nil) {
        self.message = message
        self.retry = retry
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(message, systemImage: "exclamationmark.circle")
                .font(DirectoryTheme.subheadline)
                .accessibilityIdentifier("server.error")
            if let retry {
                Button("Повторить", action: retry).buttonStyle(.borderless)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
    }
}
