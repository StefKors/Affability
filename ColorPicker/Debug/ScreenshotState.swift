//
//  ScreenshotState.swift
//  ColorPicker
//
//  Seeds a named app state for Scripts/screenshots/make_screenshots.sh.
//  Nothing in this file exists in a Release build, and nothing changes in a
//  Debug build unless AFFABILITY_SCREENSHOT_STATE is set.
//

#if DEBUG
import SwiftUI

enum ScreenshotState: String, CaseIterable {
    case warm
    case cool
    case dark
    case panel
    case compact

    static let current: ScreenshotState? = {
        guard let name = ProcessInfo.processInfo.environment["AFFABILITY_SCREENSHOT_STATE"], !name.isEmpty else { return nil }
        guard let state = ScreenshotState(rawValue: name) else {
            fatalError("Unknown AFFABILITY_SCREENSHOT_STATE '\(name)'")
        }
        return state
    }()

    static let elementsFolder = ProcessInfo.processInfo.environment["AFFABILITY_ELEMENTS"].map { URL(filePath: $0) }

    /// The picked colour first, then older ones.
    var palette: [String] {
        switch self {
        case .warm, .panel, .compact: Self.warmPalette
        case .cool: Self.coolPalette
        case .dark: Self.darkPalette
        }
    }

    static let warmPalette = ["#F2784B", "#F7B267", "#F4D35E", "#E4572E", "#D7263D", "#F28CA0", "#FFE3B3", "#C8553D", "#8C2F39", "#F9A03F"]
    static let coolPalette = ["#5FA8D3", "#3A86C8", "#7FC8A9", "#2A9D8F", "#A5D8FF", "#6C7AE0", "#264E86", "#9AE0D0", "#48BFE3", "#B8B5FF"]
    static let darkPalette = ["#22304A", "#3B1F4A", "#16404D", "#4A2E2A", "#2F5D50", "#5C4B8A", "#7A3E48", "#1B1F3B", "#6D6875", "#355070"]

    /// Puts the colours in front of the saved settings, without saving anything.
    func seed() {
        // The elements bring their own colours.
        guard Self.elementsFolder == nil else { return }
        let history = palette.enumerated().map { index, hex in
            HistoricalColor(id: "\(index)", createdAt: Date(timeIntervalSince1970: 1_780_000_000 - Double(index) * 60), value: Color(hex: hex))
        }
        UserDefaults.standard.setVolatileDomain(
            UserDefaults.standard.volatileDomain(forName: UserDefaults.argumentDomain).merging([
                "Color": Color(hex: palette[0]).rawValue,
                "ColorHistory": history.rawValue,
                "ColorStyle": ColorStyle.SwiftUI.rawValue,
                "showAlpha": false,
                // Only the two pictures about the panel show it.
                "inspector": self == .panel || self == .compact
            ]) { $1 },
            forName: UserDefaults.argumentDomain
        )
    }

    /// Shows the window for the script, or draws the single elements instead when it asked for those.
    static func present() async {
        guard current != nil else { return }
        if let elementsFolder {
            await ScreenshotElements.export(to: elementsFolder)
        } else {
            await ScreenshotWindow.present(size: current == .compact ? CGSize(width: 380, height: 720) : CGSize(width: 760, height: 720))
        }
    }
}
#endif
