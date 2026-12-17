import SwiftUI
import UIKit

/// Every colour the remote draws with, as named tokens. Views read these
/// through `@Environment(\.remoteTheme)` and never hardcode a colour, so the
/// two themes cannot drift apart and a swap repaints everything at once.
struct RemoteTheme: Equatable {
    /// Page background, behind everything and visible once artwork is gone.
    var background: Color
    /// Panels that sit above the background: the drawer, cards, sheets.
    var surface: Color
    /// Resting fill for a control tile. Deliberately translucent so artwork
    /// behind the remote reads through it.
    var tileFill: Color
    /// Fill while a tile is held.
    var tileFillPressed: Color
    /// The single non-neutral colour: D-pad chevrons, the touchpad toggle.
    var accent: Color
    /// Icons and text.
    var icon: Color
    /// The flat bar the shortcut row sits on.
    var navBarFill: Color
    /// The hairline along the top of the now-playing bar.
    var divider: Color
    /// The now-playing bar's own translucent panel.
    var barFill: Color
    /// Tint laid over the blurred artwork so icons stay readable without the
    /// artwork being blacked out.
    var artworkScrim: Color
    /// Blur radius on the artwork backdrop. Lower = the artwork stays legible
    /// behind the remote instead of reading as a coloured wash.
    var artworkBlur: CGFloat
    /// Corner radius shared by every tile.
    var tileCornerRadius: CGFloat
}

extension RemoteTheme {
    /// Saturated blue, the default.
    static let blue = RemoteTheme(
        background: Color(hex: 0x0D5FB8),
        surface: Color(hex: 0x0B4C96),
        tileFill: Color.white.opacity(0.10),
        tileFillPressed: Color.white.opacity(0.22),
        accent: Color(hex: 0x2F8CFF),
        icon: .white,
        navBarFill: Color(hex: 0x3D86D8).opacity(0.45),
        divider: Color(hex: 0x2F8CFF),
        barFill: Color(hex: 0x0D5FB8).opacity(0.45),
        artworkScrim: Color(hex: 0x0D5FB8).opacity(0.05),
        artworkBlur: 12,
        tileCornerRadius: 18
    )

    /// The original dark remote, kept selectable.
    static let dark = RemoteTheme(
        background: .black,
        surface: Color(hex: 0x1C1C1E),
        tileFill: Color.white.opacity(0.12),
        tileFillPressed: Color.white.opacity(0.24),
        accent: .orange,
        icon: .white,
        navBarFill: .clear,
        divider: Color.white.opacity(0.25),
        barFill: Color(hex: 0x111111).opacity(0.92),
        artworkScrim: Color.black.opacity(0.5),
        artworkBlur: 30,
        tileCornerRadius: 12
    )
}

/// The active theme, persisted so it survives a relaunch.
enum ThemeName: String, CaseIterable, Identifiable {
    case blue
    case dark

    var id: String { rawValue }

    var title: String {
        switch self {
        case .blue: return "Blue"
        case .dark: return "Dark"
        }
    }

    var theme: RemoteTheme {
        switch self {
        case .blue: return .blue
        case .dark: return .dark
        }
    }

    /// Shared by the root injector and the picker in Settings.
    static let storageKey = "remoteTheme"
}

private struct RemoteThemeKey: EnvironmentKey {
    static let defaultValue = RemoteTheme.blue
}

extension EnvironmentValues {
    var remoteTheme: RemoteTheme {
        get { self[RemoteThemeKey.self] }
        set { self[RemoteThemeKey.self] = newValue }
    }
}

/// Injects the selected theme. Applied once at the app root so every screen —
/// including the full-screen now-playing cover — sees the same tokens. The blue
/// theme draws every surface from these tokens, so it looks the same whatever
/// the system's light/dark setting is.
private struct ThemedRoot: ViewModifier {
    @AppStorage(ThemeName.storageKey) private var theme: ThemeName = .blue

    func body(content: Content) -> some View {
        content.environment(\.remoteTheme, theme.theme)
    }
}

extension View {
    func themedRoot() -> some View { modifier(ThemedRoot()) }
}

/// Paints one screen in the theme: page background, icon/text colour, accent
/// tint, and a navigation bar that matches instead of showing the system's own
/// material over the top. Applied to every screen, so the look is one decision
/// rather than a per-view one. `List`/`Form` keep their own background unless it
/// is hidden, which is why that is in here too.
/// The nav-bar and list-background modifiers are iOS 16; on iOS 15 the same colours
/// go through UIKit's appearance proxies, which is what those modifiers configure.
private struct ThemedScreen: ViewModifier {
    @Environment(\.remoteTheme) private var theme

    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 16.0, *) {
            content
                .scrollContentBackground(.hidden)
                .background(theme.background)
                .foregroundStyle(theme.icon)
                .tint(theme.accent)
                .toolbarBackground(theme.background, for: .navigationBar)
                .toolbarBackground(.visible, for: .navigationBar)
                .toolbarColorScheme(.dark, for: .navigationBar)
        } else {
            content
                .background(theme.background)
                .foregroundStyle(theme.icon)
                .tint(theme.accent)
                .onAppear { LegacyChrome.apply(theme) }
                .onChange(of: theme) { newTheme in LegacyChrome.apply(newTheme) }
        }
    }
}

/// The iOS 15 stand-in for `toolbarBackground` / `toolbarColorScheme` /
/// `scrollContentBackground`.
private enum LegacyChrome {
    static func apply(_ theme: RemoteTheme) {
        let bar = UINavigationBarAppearance()
        bar.configureWithOpaqueBackground()
        bar.backgroundColor = UIColor(theme.background)
        bar.titleTextAttributes = [.foregroundColor: UIColor(theme.icon)]
        bar.largeTitleTextAttributes = [.foregroundColor: UIColor(theme.icon)]
        UINavigationBar.appearance().standardAppearance = bar
        UINavigationBar.appearance().scrollEdgeAppearance = bar
        UINavigationBar.appearance().tintColor = UIColor(theme.accent)
        UITableView.appearance().backgroundColor = .clear
    }
}

extension View {
    func themedScreen() -> some View { modifier(ThemedScreen()) }
}

/// A tile that lightens while held. The theme is passed in rather than read
/// from the environment because a `ButtonStyle` is not a `View`.
struct ThemeTileButtonStyle: ButtonStyle {
    let theme: RemoteTheme

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(
                configuration.isPressed ? theme.tileFillPressed : theme.tileFill,
                in: RoundedRectangle(cornerRadius: theme.tileCornerRadius, style: .continuous)
            )
    }
}

private extension Color {
    /// The tokens above are specified as hex, so the palette stays one readable
    /// block instead of a wall of `Color(red:green:blue:)`.
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: 1
        )
    }
}
