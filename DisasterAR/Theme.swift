import SwiftUI

/// Central design tokens so the whole app reads as one system.
enum Theme {
    static let danger    = Color(red: 0.90, green: 0.16, blue: 0.22)
    static let dangerDim = Color(red: 0.55, green: 0.10, blue: 0.14)
    static let safe      = Color(red: 0.13, green: 0.77, blue: 0.42)
    static let warn      = Color(red: 1.00, green: 0.58, blue: 0.00)
    static let ink       = Color.white
    static let glassTint = Color.black.opacity(0.35)

    static let corner: CGFloat = 18
}

/// Frosted card used for every floating panel.
struct GlassCard<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        content
            .padding(16)
            .background(.ultraThinMaterial)
            .background(Theme.glassTint)
            .clipShape(RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Theme.corner, style: .continuous)
                    .strokeBorder(.white.opacity(0.12), lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.3), radius: 12, y: 6)
    }
}

/// Big pill action button.
struct ActionButton: View {
    let title: String
    let systemImage: String
    let tint: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
                .font(.system(.headline, design: .rounded).weight(.bold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(tint.gradient)
                .foregroundStyle(.white)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .shadow(color: tint.opacity(0.4), radius: 10, y: 4)
        }
    }
}
