import SwiftUI
import AppKit
import SwiftGlass

enum MixxTheme {
    static func adaptive(light: NSColor, dark: NSColor) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? dark : light
        })
    }

    static let accent = adaptive(
        light: NSColor(srgbRed: 0.03, green: 0.45, blue: 0.43, alpha: 1),
        dark: NSColor(srgbRed: 0.37, green: 0.89, blue: 0.80, alpha: 1)
    )
    static let accentSoft = adaptive(
        light: NSColor(srgbRed: 0.03, green: 0.45, blue: 0.43, alpha: 0.12),
        dark: NSColor(srgbRed: 0.37, green: 0.89, blue: 0.80, alpha: 0.14)
    )
    static let mint = adaptive(
        light: NSColor(srgbRed: 0.09, green: 0.47, blue: 0.35, alpha: 1),
        dark: NSColor(srgbRed: 0.56, green: 0.89, blue: 0.72, alpha: 1)
    )
    static let onAccent = adaptive(
        light: NSColor.white,
        dark: NSColor(srgbRed: 0.025, green: 0.07, blue: 0.085, alpha: 1)
    )
    static let onMint = adaptive(
        light: NSColor.white,
        dark: NSColor(srgbRed: 0.02, green: 0.08, blue: 0.06, alpha: 1)
    )
    static let canvas = adaptive(
        light: NSColor(srgbRed: 0.95, green: 0.965, blue: 0.973, alpha: 1),
        dark: NSColor(srgbRed: 0.039, green: 0.059, blue: 0.086, alpha: 1)
    )
    static let canvasElevated = adaptive(
        light: NSColor(srgbRed: 0.985, green: 0.992, blue: 0.996, alpha: 1),
        dark: NSColor(srgbRed: 0.059, green: 0.086, blue: 0.122, alpha: 1)
    )
    static let sidebar = adaptive(
        light: NSColor(srgbRed: 0.91, green: 0.94, blue: 0.953, alpha: 1),
        dark: NSColor(srgbRed: 0.061, green: 0.089, blue: 0.122, alpha: 1)
    )
    static let surface = adaptive(
        light: NSColor.white,
        dark: NSColor(srgbRed: 0.086, green: 0.122, blue: 0.161, alpha: 1)
    )
    static let surfaceRaised = adaptive(
        light: NSColor(srgbRed: 0.975, green: 0.985, blue: 0.99, alpha: 1),
        dark: NSColor(srgbRed: 0.112, green: 0.157, blue: 0.204, alpha: 1)
    )
    static let separator = adaptive(
        light: NSColor(srgbRed: 0.79, green: 0.835, blue: 0.865, alpha: 1),
        dark: NSColor(srgbRed: 0.145, green: 0.196, blue: 0.251, alpha: 1)
    )
    static let glassBorder = adaptive(
        light: NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.75),
        dark: NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.11)
    )
    static let controlBorder = adaptive(
        light: NSColor(srgbRed: 0, green: 0, blue: 0, alpha: 0.22),
        dark: NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.30)
    )
    static let glassFill = adaptive(
        light: NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.46),
        dark: NSColor(srgbRed: 0.13, green: 0.18, blue: 0.24, alpha: 0.50)
    )
    static let glassStrong = adaptive(
        light: NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.72),
        dark: NSColor(srgbRed: 0.11, green: 0.16, blue: 0.22, alpha: 0.76)
    )
    static let head = adaptive(
        light: NSColor(srgbRed: 0.978, green: 0.988, blue: 0.993, alpha: 0.84),
        dark: NSColor(srgbRed: 0.047, green: 0.071, blue: 0.102, alpha: 0.86)
    )
    static let footer = adaptive(
        light: NSColor(srgbRed: 0.93, green: 0.955, blue: 0.967, alpha: 0.86),
        dark: NSColor(srgbRed: 0.047, green: 0.071, blue: 0.102, alpha: 0.86)
    )
    static let routeActive = accent
    static let routeActiveBorder = adaptive(
        light: NSColor(srgbRed: 0.02, green: 0.36, blue: 0.35, alpha: 1),
        dark: NSColor(srgbRed: 0.50, green: 0.95, blue: 0.86, alpha: 1)
    )
    static let routeActiveForeground = onAccent
    static let routeInactiveForeground = adaptive(
        light: NSColor(srgbRed: 0.28, green: 0.34, blue: 0.39, alpha: 1),
        dark: NSColor(srgbRed: 0.76, green: 0.82, blue: 0.86, alpha: 1)
    )
    static let routeInactiveBorder = adaptive(
        light: NSColor(srgbRed: 0.78, green: 0.83, blue: 0.87, alpha: 1),
        dark: NSColor(srgbRed: 0.25, green: 0.34, blue: 0.40, alpha: 1)
    )
    static let routeInactiveBackground = adaptive(
        light: NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.34),
        dark: NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.025)
    )
    static let routeRowTint = adaptive(
        light: NSColor(srgbRed: 0.03, green: 0.45, blue: 0.43, alpha: 0.08),
        dark: NSColor(srgbRed: 0.37, green: 0.89, blue: 0.80, alpha: 0.10)
    )
    static let masterAccent = adaptive(
        light: NSColor(srgbRed: 0.56, green: 0.37, blue: 0.09, alpha: 1),
        dark: NSColor(srgbRed: 0.91, green: 0.72, blue: 0.42, alpha: 1)
    )
    static let masterSurface = adaptive(
        light: NSColor(srgbRed: 0.93, green: 0.95, blue: 0.97, alpha: 1),
        dark: NSColor(srgbRed: 0.06, green: 0.10, blue: 0.15, alpha: 1)
    )
    static let masterBorder = adaptive(
        light: NSColor(srgbRed: 0.70, green: 0.76, blue: 0.83, alpha: 1),
        dark: NSColor(srgbRed: 0.255, green: 0.325, blue: 0.395, alpha: 1)
    )
    static let folderParentSurface = adaptive(
        light: NSColor(srgbRed: 0.91, green: 0.955, blue: 0.94, alpha: 1),
        dark: NSColor(srgbRed: 0.055, green: 0.12, blue: 0.11, alpha: 1)
    )
    static let folderParentAccent = adaptive(
        light: NSColor(srgbRed: 0.08, green: 0.42, blue: 0.33, alpha: 1),
        dark: NSColor(srgbRed: 0.48, green: 0.87, blue: 0.75, alpha: 1)
    )
    static let warning = adaptive(
        light: NSColor(srgbRed: 0.64, green: 0.36, blue: 0.04, alpha: 1),
        dark: NSColor(srgbRed: 0.96, green: 0.73, blue: 0.40, alpha: 1)
    )
    /// Neutral treatment for “未分配” and low-confidence marks. Orange remains
    /// reserved for warnings so an unassigned file never reads as an error.
    static let unassigned = adaptive(
        light: NSColor(srgbRed: 0.38, green: 0.44, blue: 0.50, alpha: 1),
        dark: NSColor(srgbRed: 0.62, green: 0.69, blue: 0.76, alpha: 1)
    )
    static let danger = adaptive(
        light: NSColor(srgbRed: 0.69, green: 0.17, blue: 0.15, alpha: 1),
        dark: NSColor(srgbRed: 1.0, green: 0.48, blue: 0.43, alpha: 1)
    )
    static let success = adaptive(
        light: NSColor(srgbRed: 0.04, green: 0.44, blue: 0.33, alpha: 1),
        dark: NSColor(srgbRed: 0.46, green: 0.86, blue: 0.69, alpha: 1)
    )
    static let cardShadow = Color.black.opacity(0.20)
}

enum MixxType {
    static let pageTitle = Font.system(size: 22, weight: .bold)
    static let sheetTitle = Font.system(size: 20, weight: .bold)
    static let sectionTitle = Font.system(size: 15, weight: .semibold)
    static let body = Font.system(size: 13)
    static let bodyStrong = Font.system(size: 13, weight: .semibold)
    static let caption = Font.system(size: 12)
    static let captionStrong = Font.system(size: 12, weight: .semibold)
    static let captionMedium = Font.system(size: 12, weight: .medium)
    static let captionBold = Font.system(size: 12, weight: .bold)
    static let micro = Font.system(size: 11, weight: .medium)
    static let microRegular = Font.system(size: 11)
    static let microStrong = Font.system(size: 11, weight: .semibold)
    static let microBold = Font.system(size: 11, weight: .bold)
    static let bodyMedium = Font.system(size: 13, weight: .medium)
    static let subtitle = Font.system(size: 14, weight: .semibold)
    static let button = Font.system(size: 13, weight: .semibold)

    static let helpBody = Font.system(size: 14)
    static let helpBodyStrong = Font.system(size: 14, weight: .semibold)

    /// Keeps display numerals and icon glyphs on the same font vocabulary as
    /// the rest of the interface while allowing a few sizes that have no
    /// semantic role (for example a playback icon or waveform scale mark).
    static func font(size: CGFloat, weight: Font.Weight = .regular, design: Font.Design = .default) -> Font {
        .system(size: size, weight: weight, design: design)
    }
}

enum MixxSpace {
    static let hairline: CGFloat = 4
    static let tight: CGFloat = 8
    static let compact: CGFloat = 12
    static let regular: CGFloat = 16
    static let section: CGFloat = 24
    static let page: CGFloat = 32
}

enum MixxRadius {
    static let field: CGFloat = 8
    static let control: CGFloat = 8
    static let card: CGFloat = 14
    static let sheet: CGFloat = 22
    static let pill: CGFloat = 999
}

enum MixxControlSize {
    static let compact: CGFloat = 28
    static let regular: CGFloat = 32
    static let prominent: CGFloat = 36
    static let hit: CGFloat = 44
}

enum MixxMotion {
    static let quick = Animation.easeOut(duration: 0.16)
    static let standard = Animation.easeInOut(duration: 0.22)
}

struct MixxSceneBackground: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            ZStack {
                LinearGradient(
                    colors: [
                        MixxTheme.canvasElevated,
                        MixxTheme.canvas,
                        MixxTheme.canvas
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                Circle()
                    .fill(MixxTheme.accent.opacity(colorScheme == .dark ? 0.25 : 0.19))
                    .opacity(reduceTransparency ? 0 : 1)
                    .frame(width: max(360, size.width * 0.46), height: max(360, size.width * 0.46))
                    .blur(radius: 120)
                    .offset(x: size.width * 0.36, y: -size.height * 0.42)
                Circle()
                    .fill(MixxTheme.mint.opacity(colorScheme == .dark ? 0.15 : 0.12))
                    .opacity(reduceTransparency ? 0 : 1)
                    .frame(width: max(280, size.width * 0.34), height: max(280, size.width * 0.34))
                    .blur(radius: 110)
                    .offset(x: -size.width * 0.42, y: size.height * 0.35)
                Circle()
                    .fill(MixxTheme.masterAccent.opacity(colorScheme == .dark ? 0.10 : 0.07))
                    .opacity(reduceTransparency ? 0 : 1)
                    .frame(width: max(240, size.width * 0.26), height: max(240, size.width * 0.26))
                    .blur(radius: 100)
                    .offset(x: -size.width * 0.05, y: size.height * 0.48)
                LinearGradient(
                    colors: [.white.opacity(colorScheme == .dark ? 0.035 : 0.18), .clear],
                    startPoint: .top,
                    endPoint: .center
                )
            }
            .frame(width: size.width, height: size.height)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct MixxGlassModifier: ViewModifier {
    let radius: CGFloat
    let tint: Color?
    let elevated: Bool
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        Group {
            if reduceTransparency {
                content
                    .background(
                        RoundedRectangle(cornerRadius: radius, style: .continuous)
                            .fill(elevated ? MixxTheme.surfaceRaised : MixxTheme.surface)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: radius, style: .continuous)
                            .strokeBorder(MixxTheme.glassBorder, lineWidth: 0.8)
                    )
                    .shadow(color: MixxTheme.cardShadow.opacity(elevated ? 0.35 : 0.18),
                            radius: elevated ? 12 : 6, x: 0, y: elevated ? 6 : 3)
            } else if reduceMotion {
                content
                    .background {
                        ZStack {
                            RoundedRectangle(cornerRadius: radius, style: .continuous)
                                .fill(.ultraThinMaterial)
                            RoundedRectangle(cornerRadius: radius, style: .continuous)
                                .fill(tint ?? (elevated ? MixxTheme.glassStrong : MixxTheme.glassFill))
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: radius, style: .continuous)
                            .strokeBorder(MixxTheme.glassBorder, lineWidth: 0.8)
                    )
                    .shadow(color: MixxTheme.cardShadow.opacity(elevated ? 0.3 : 0.16),
                            radius: elevated ? 12 : 6, x: 0, y: elevated ? 6 : 3)
            } else {
                content.glass(
                    displayMode: .always,
                    radius: radius,
                    shape: .roundedRectangle(radius: radius),
                    color: tint ?? (elevated ? MixxTheme.glassStrong : MixxTheme.glassFill),
                    colorOpacity: tint == nil ? (elevated ? 0.72 : 0.52) : 0.62,
                    material: .ultraThinMaterial,
                    gradientOpacity: elevated ? 0.32 : 0.2,
                    strokeWidth: 0.8,
                    shadowColor: .black,
                    shadowOpacity: elevated ? 0.34 : 0.16,
                    shadowRadius: elevated ? 18 : 9,
                    shadowY: elevated ? 8 : 4
                )
            }
        }
    }
}

private struct MixxBarGlassModifier: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        content
            .background(reduceTransparency ? AnyShapeStyle(MixxTheme.canvasElevated) : AnyShapeStyle(.ultraThinMaterial))
            .overlay(alignment: .bottom) {
                Rectangle().fill(MixxTheme.glassBorder.opacity(0.9)).frame(height: 1)
            }
    }
}

private struct MixxPaneGlassModifier: ViewModifier {
    let tint: Color
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        content.background {
            ZStack {
                Rectangle().fill(reduceTransparency ? AnyShapeStyle(MixxTheme.canvasElevated) : AnyShapeStyle(.ultraThinMaterial))
                Rectangle().fill(tint)
            }
        }
    }
}

struct MixxSheetBackground: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [MixxTheme.canvasElevated, MixxTheme.canvas],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            if !reduceTransparency {
                Circle()
                    .fill(MixxTheme.accent.opacity(colorScheme == .dark ? 0.18 : 0.11))
                    .frame(width: 360, height: 360)
                    .blur(radius: 90)
                    .offset(x: 170, y: -180)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct MixxSheetFooterBar: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        content
            .background(
                ZStack {
                    Rectangle().fill(reduceTransparency ? AnyShapeStyle(MixxTheme.canvasElevated) : AnyShapeStyle(.ultraThinMaterial))
                    Rectangle().fill(MixxTheme.footer.opacity(0.72))
                }
            )
            .overlay(alignment: .top) {
                Rectangle().fill(MixxTheme.glassBorder.opacity(0.9)).frame(height: 1)
            }
    }
}

/// Shared visual frame for application sheets: a fixed header, a content
/// area, and a fixed action bar. Content keeps its own scrolling behaviour
/// when `scrolls` is false (for example lists, palettes, and log tables).
struct MixxSheetShell<Content: View, Footer: View>: View {
    let title: String
    let subtitle: String
    let icon: String?
    let tint: Color
    let width: CGFloat
    let height: CGFloat?
    let scrolls: Bool
    let accessory: AnyView?
    let onClose: () -> Void
    let closeLabel: String
    private let content: Content
    private let footer: Footer

    init(title: String,
         subtitle: String,
         icon: String? = nil,
         tint: Color = MixxTheme.accent,
         width: CGFloat,
         height: CGFloat? = nil,
         scrolls: Bool = true,
         accessory: AnyView? = nil,
         onClose: @escaping () -> Void,
         closeLabel: String? = nil,
         @ViewBuilder content: @escaping () -> Content,
         @ViewBuilder footer: @escaping () -> Footer) {
        self.title = title
        self.subtitle = subtitle
        self.icon = icon
        self.tint = tint
        self.width = width
        self.height = height
        self.scrolls = scrolls
        self.accessory = accessory
        self.onClose = onClose
        self.closeLabel = closeLabel ?? "关闭\(title)"
        self.content = content()
        self.footer = footer()
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .top, spacing: 12) {
                if let icon {
                    Image(systemName: icon)
                        .font(MixxType.font(size: 18, weight: .semibold))
                        .foregroundStyle(tint)
                        .frame(width: 38, height: 38)
                        .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(tint.opacity(0.13)))
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(MixxType.sheetTitle)
                    Text(subtitle)
                        .font(MixxType.body)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 12)
                if let accessory { accessory }
                Button { onClose() } label: {
                    Image(systemName: "xmark")
                        .font(MixxType.captionBold)
                        .foregroundStyle(.secondary)
                        .frame(width: 30, height: 30)
                        .background(Circle().fill(MixxTheme.glassFill))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(closeLabel)
                .mixtooltip(title: closeLabel, detail: "关闭当前面板，返回上一个界面。", priority: .none)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 16)
            .mixxWindowGlassBar()

            Group {
                if scrolls {
                    ScrollView {
                        content
                            .padding(.horizontal, 24)
                            .padding(.vertical, 18)
                    }
                    .scrollIndicators(.visible)
                } else {
                    content
                        .padding(.horizontal, 24)
                        .padding(.vertical, 18)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: height == nil ? nil : .infinity, alignment: .topLeading)

            footer
                .padding(.horizontal, 24)
                .padding(.vertical, 12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .mixxSheetFooterBar()
        }
        .frame(width: width, height: height)
        .background(MixxSheetBackground())
        .onExitCommand { onClose() }
    }
}

extension View {
    func mixxGlass(radius: CGFloat = 14, tint: Color? = nil, elevated: Bool = false) -> some View {
        modifier(MixxGlassModifier(radius: radius, tint: tint, elevated: elevated))
    }

    func mixxWindowGlassBar() -> some View {
        modifier(MixxBarGlassModifier())
    }

    func mixxSheetFooterBar() -> some View {
        modifier(MixxSheetFooterBar())
    }

    func mixxGlassPane(tint: Color = MixxTheme.glassFill) -> some View {
        modifier(MixxPaneGlassModifier(tint: tint))
    }
}

struct MixxGlassFieldBackground: ViewModifier {
    let radius: CGFloat
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        content
            .background {
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(reduceTransparency ? MixxTheme.surface : MixxTheme.glassFill)
                    .overlay {
                        RoundedRectangle(cornerRadius: radius, style: .continuous)
                            .strokeBorder(MixxTheme.glassBorder, lineWidth: 0.75)
                    }
            }
    }
}

extension View {
    func mixxFieldBackground(radius: CGFloat = 10) -> some View {
        modifier(MixxGlassFieldBackground(radius: radius))
    }
}

struct MixxFieldStyle: TextFieldStyle {
    @Environment(\.isFocused) private var isFocused

    func _body(configuration: TextField<Self._Label>) -> some View {
        configuration
            .padding(.horizontal, 10)
            .frame(minHeight: MixxControlSize.regular)
            .background {
                RoundedRectangle(cornerRadius: MixxRadius.field, style: .continuous)
                    .fill(MixxTheme.glassFill)
                    .overlay {
                        RoundedRectangle(cornerRadius: MixxRadius.field, style: .continuous)
                            .strokeBorder(MixxTheme.glassBorder, lineWidth: 0.75)
                    }
            }
            .overlay {
                if isFocused {
                    RoundedRectangle(cornerRadius: MixxRadius.field, style: .continuous)
                        .strokeBorder(MixxTheme.accent, lineWidth: 2)
                }
            }
    }
}

extension TextFieldStyle where Self == MixxFieldStyle {
    static var mixx: MixxFieldStyle { MixxFieldStyle() }
}

struct MixxPrimaryButtonStyle: ButtonStyle {
    let tint: Color
    let height: CGFloat?
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.controlSize) private var controlSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(tint: Color = MixxTheme.accent, height: CGFloat? = nil) {
        self.tint = tint
        self.height = height
    }

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: MixxRadius.control, style: .continuous)
        return configuration.label
            .font(MixxType.button)
            .foregroundStyle(MixxTheme.onAccent)
            .padding(.horizontal, 14)
            .frame(minHeight: resolvedHeight)
            .background(shape.fill(tint))
            .overlay(shape.fill(Color.black.opacity(configuration.isPressed ? 0.16 : 0)))
            .contentShape(shape)
            .opacity(isEnabled ? 1 : 0.42)
            .animation(reduceMotion ? nil : MixxMotion.quick, value: configuration.isPressed)
    }

    private var resolvedHeight: CGFloat {
        if let height { return height }
        switch controlSize {
        case .mini: return 28
        case .small: return 32
        case .large: return 40
        default: return MixxControlSize.prominent
        }
    }
}

struct MixxSegmentedOption<Value: Hashable>: Identifiable {
    let value: Value
    let title: String

    var id: Value { value }

    init(_ value: Value, _ title: String) {
        self.value = value
        self.title = title
    }
}

struct MixxSegmentedControl<Value: Hashable>: View {
    @Binding var selection: Value
    let options: [MixxSegmentedOption<Value>]
    var height: CGFloat = 30
    var compact: Bool = false

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @FocusState private var focusedValue: Value?

    var body: some View {
        HStack(spacing: 2) {
            ForEach(options) { option in
                let isSelected = option.value == selection
                Button {
                    withAnimation(reduceMotion ? nil : MixxMotion.quick) {
                        selection = option.value
                    }
                } label: {
                    Text(option.title)
                        .font(compact ? MixxType.captionMedium : MixxType.captionStrong)
                        .foregroundStyle(isSelected ? MixxTheme.onAccent : .secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                        .frame(maxWidth: .infinity, minHeight: height)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .frame(maxWidth: .infinity, minHeight: height)
                .contentShape(Rectangle())
                .background {
                    RoundedRectangle(cornerRadius: max(4, MixxRadius.control - 2), style: .continuous)
                        .fill(isSelected ? MixxTheme.accent : Color.clear)
                }
                .focused($focusedValue, equals: option.value)
                .overlay {
                    if focusedValue == option.value {
                        RoundedRectangle(cornerRadius: max(4, MixxRadius.control - 2), style: .continuous)
                            .strokeBorder(MixxTheme.accent, lineWidth: 2)
                    }
                }
                .accessibilityLabel(option.title)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(3)
        .background(
            RoundedRectangle(cornerRadius: MixxRadius.control + 2, style: .continuous)
                .fill(reduceTransparency ? MixxTheme.surfaceRaised : MixxTheme.glassFill)
        )
        .overlay {
            RoundedRectangle(cornerRadius: MixxRadius.control + 2, style: .continuous)
                .strokeBorder(MixxTheme.glassBorder, lineWidth: 0.75)
        }
        .animation(reduceMotion ? nil : MixxMotion.quick, value: selection)
    }
}

struct MixxSecondaryButtonStyle: ButtonStyle {
    let height: CGFloat?
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.controlSize) private var controlSize

    init(height: CGFloat? = nil) {
        self.height = height
    }

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(MixxType.button)
            .foregroundStyle(.primary)
            .padding(.horizontal, horizontalPadding)
            .frame(minHeight: resolvedHeight)
            .background(
                RoundedRectangle(cornerRadius: MixxRadius.control, style: .continuous)
                    .fill(reduceTransparency ? MixxTheme.surfaceRaised : MixxTheme.glassFill)
            )
            .overlay(
                RoundedRectangle(cornerRadius: MixxRadius.control, style: .continuous)
                    .strokeBorder(MixxTheme.glassBorder, lineWidth: 0.75)
            )
            .opacity(isEnabled ? (configuration.isPressed ? 0.76 : 1) : 0.42)
            .animation(reduceMotion ? nil : MixxMotion.quick, value: configuration.isPressed)
    }

    private var resolvedHeight: CGFloat {
        if let height { return height }
        switch controlSize {
        case .mini: return 28
        case .small: return 30
        case .large: return 38
        default: return MixxControlSize.regular
        }
    }

    private var horizontalPadding: CGFloat {
        switch controlSize {
        case .mini: return 7
        case .small: return 9
        default: return 12
        }
    }
}
