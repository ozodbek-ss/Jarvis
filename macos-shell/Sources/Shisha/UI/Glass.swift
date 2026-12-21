import AppKit
import SwiftUI

/// NSVisualEffectView — oyna ortini xiralashtiradi.
struct VisualEffect: NSViewRepresentable {
    var material: NSVisualEffectView.Material = .popover
    var blending: NSVisualEffectView.BlendingMode = .behindWindow

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blending
        view.state = .active
        view.isEmphasized = false
        return view
    }

    func updateNSView(_ view: NSVisualEffectView, context: Context) {
        view.material = material
        view.blendingMode = blending
    }
}

/// Tahoe 26 "Liquid Glass" taqlidi: xiralashgan fon, yuqoridan tushgan yorug'lik,
/// qirradagi oq "specular" chiziq, yumshoq soya va katta uzluksiz burchaklar.
struct LiquidGlass: ViewModifier {
    var cornerRadius: CGFloat
    var material: NSVisualEffectView.Material = .popover
    var shadow = true

    @ObservedObject private var settings = ShellSettings.shared
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        let dark = scheme == .dark
        return content
            .background {
                ZStack {
                    if settings.reduceEffects {
                        shape.fill(dark ? Color(white: 0.15).opacity(0.94) : Color(white: 0.97).opacity(0.94))
                    } else {
                        VisualEffect(material: material)
                        shape.fill(dark ? Color.white.opacity(0.02) : Color.white.opacity(0.12))
                    }
                    if settings.glassTint == "tinted" {
                        shape.fill(Color.accentColor.opacity(0.14))
                    }
                    // Yuqoridan tushgan yorug'lik
                    shape.fill(
                        LinearGradient(
                            colors: [Color.white.opacity(dark ? 0.06 : 0.16), Color.white.opacity(0)],
                            startPoint: .top, endPoint: UnitPoint(x: 0.5, y: 0.45)
                        )
                    )
                }
                .clipShape(shape)
            }
            .overlay {
                ZStack {
                    // Specular qirra
                    shape.strokeBorder(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(dark ? 0.42 : 0.70),
                                Color.white.opacity(dark ? 0.06 : 0.18),
                                Color.white.opacity(dark ? 0.02 : 0.08),
                                Color.white.opacity(dark ? 0.22 : 0.40),
                            ],
                            startPoint: .topLeading, endPoint: .bottomTrailing
                        ),
                        lineWidth: 0.7
                    )
                    // Tashqi ingichka chiziq
                    shape.stroke(Color.black.opacity(dark ? 0.30 : 0.06), lineWidth: 0.5)
                }
                .allowsHitTesting(false)
            }
            .shadow(color: .black.opacity(shadow ? (dark ? 0.28 : 0.12) : 0), radius: 26, x: 0, y: 12)
    }
}

extension View {
    func liquidGlass(cornerRadius: CGFloat = 26,
                     material: NSVisualEffectView.Material = .popover,
                     shadow: Bool = true) -> some View {
        modifier(LiquidGlass(cornerRadius: cornerRadius, material: material, shadow: shadow))
    }
}

/// Shisha ichidagi kichik "plitka" (Boshqaruv markazi modullari uchun).
struct GlassTile<Content: View>: View {
    var cornerRadius: CGFloat = 20
    @ViewBuilder var content: Content
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        content
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(scheme == .dark ? Color.white.opacity(0.08) : Color.white.opacity(0.45))
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(Color.white.opacity(scheme == .dark ? 0.12 : 0.6), lineWidth: 0.8)
            )
    }
}

/// Tahoe uslubidagi dumaloq shisha tugma.
struct GlassCircleButtonStyle: ButtonStyle {
    var active = false
    var size: CGFloat = 34

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: size * 0.42, weight: .semibold))
            .foregroundStyle(active ? Color.white : Color.primary)
            .frame(width: size, height: size)
            .background(
                Circle().fill(active ? Color.accentColor : Color.primary.opacity(0.10))
            )
            .overlay(Circle().strokeBorder(Color.white.opacity(active ? 0.35 : 0.18), lineWidth: 0.8))
            .scaleEffect(configuration.isPressed ? 0.92 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

/// Bosilganda "suyuq" kichrayadigan oddiy tugma uslubi.
struct SquishButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .animation(.spring(response: 0.22, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

/// Tahoe slayderi: qalin kapsula, chap tomonda ikonka.
struct GlassSlider: View {
    @Binding var value: Double
    var symbol: String
    var onEditingEnded: () -> Void = {}

    @State private var dragging = false

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            ZStack(alignment: .leading) {
                Capsule().fill(Color.primary.opacity(0.12))
                Capsule()
                    .fill(Color.white)
                    .frame(width: max(h, w * value))
                    .shadow(color: .black.opacity(0.15), radius: 2, y: 1)
                Image(systemName: symbol)
                    .font(.system(size: h * 0.45, weight: .semibold))
                    .foregroundStyle(Color.black.opacity(0.6))
                    .frame(width: h, height: h)
            }
            .contentShape(Capsule())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { g in
                        dragging = true
                        value = min(1, max(0, g.location.x / w))
                    }
                    .onEnded { _ in
                        dragging = false
                        onEditingEnded()
                    }
            )
            .scaleEffect(y: dragging ? 1.08 : 1, anchor: .center)
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: dragging)
        }
    }
}
