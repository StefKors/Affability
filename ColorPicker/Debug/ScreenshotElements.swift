//
//  ScreenshotElements.swift
//  ColorPicker
//
//  Draws single parts of the app on a transparent background for
//  Scripts/screenshots/make_elements.sh. Every part is the app's own view.
//  Nothing in this file exists in a Release build.
//

#if DEBUG
import ImageIO
import SwiftUI
import UniformTypeIdentifiers

@MainActor
enum ScreenshotElements {
    static func export(to folder: URL) async {
        do {
            try await ElementExporter.export(elements, to: folder)
        } catch {
            fatalError("Could not export the elements: \(error)")
        }
    }

    private static let palettes = ["warm": ScreenshotState.warmPalette, "cool": ScreenshotState.coolPalette, "dark": ScreenshotState.darkPalette]

    private static var elements: [Element] {
        palettes.sorted { $0.key < $1.key }.flatMap { name, palette -> [Element] in
            [
                Element("color-card-\(name)") { card(palette[0]) },
                Element("color-cards-\(name)", pixels: 2000) { list(palette) },
                Element("color-cards-fan-\(name)", pixels: 2200) { fan(palette) },
                Element("swatch-\(name)", pixels: 1600) { swatch(palette[0], zoom: 80) },
                Element("app-icon-\(name)", pixels: 1200) { icon(palette[0]) },
                Element("code-panel-\(name)", pixels: 2000) { panel(palette[0]) }
            ]
        }
        + ColorStyle.allCases.map { style in
            Element("code-\(style.rawValue.lowercased())", pixels: 2000) { code(style, ScreenshotState.warmPalette[0]) }
        }
        + [
            Element("swatches", pixels: 2400) {
                HStack(spacing: 0) { ForEach(mixed, id: \.self) { swatch($0) } }
            },
            Element("app-icons-row", pixels: 2400) {
                HStack(spacing: 12) { ForEach(mixed.prefix(5), id: \.self) { icon($0) } }
            },
            Element("app-icons-fan", pixels: 2400) {
                HStack(spacing: -34) {
                    ForEach(Array(mixed.prefix(5).enumerated()), id: \.offset) { index, hex in
                        let step = Double(index) - 2
                        icon(hex).rotationEffect(.degrees(step * 9)).offset(y: step * step * 6)
                    }
                }
                .padding(.vertical, 40)
            }
        ]
    }

    /// Colours from all three palettes, for a row that shows how much the app changes.
    private static let mixed = ["#F2784B", "#F4D35E", "#7FC8A9", "#5FA8D3", "#5C4B8A", "#D7263D", "#2A9D8F"]

    private static func card(_ hex: String, width: CGFloat = 320) -> some View {
        HistoryColorView(color: HistoricalColor(id: hex, createdAt: .distantPast, value: Color(hex: hex)))
            .environmentObject(delegate)
            .environment(\.colorScheme, .light)
            .frame(width: width)
    }

    private static let delegate = MyAppDelegate()

    private static func list(_ palette: [String]) -> some View {
        VStack(spacing: 8) { ForEach(palette.prefix(7), id: \.self) { card($0) } }
    }

    /// Cards held together at one end, like a paint sample.
    private static func fan(_ palette: [String]) -> some View {
        ZStack {
            ForEach(Array(palette.prefix(7).enumerated().reversed()), id: \.offset) { index, hex in
                card(hex).rotationEffect(.degrees(Double(index) * -13), anchor: UnitPoint(x: -0.3, y: 0.5))
            }
        }
        .padding(.top, 460)
        .padding(.leading, 140)
        .padding(.bottom, 20)
    }

    /// 20 points in the menu bar, too small for the renderer to enlarge, so it is drawn larger.
    private static func swatch(_ hex: String, zoom: CGFloat = 5) -> some View {
        MenubarLabelView()
            .environment(\.colorScheme, .light)
            .defaultAppStorage(store(hex))
            .scaleEffect(zoom)
            .frame(width: 20 * zoom, height: 20 * zoom)
    }

    private static func icon(_ hex: String) -> some View {
        AppIcon().iconStyle(.macOS).frame(width: 128, height: 128).defaultAppStorage(store(hex))
    }

    private static func code(_ style: ColorStyle, _ hex: String) -> some View {
        ColorCodeView(code: style.code(for: Color(hex: hex)))
            .padding(.vertical, 8)
            .padding(.horizontal, 10)
            .background(.background, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
    }

    private static func panel(_ hex: String) -> some View {
        ColorCodeList(color: Color(hex: hex), alwaysAlpha: false)
            .padding(20)
            .frame(width: 300)
            .background(Color(hex: hex), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .compositingGroup()
            .shadow(color: .black.opacity(0.25), radius: 12, y: 5)
            // Like the app, which is light or dark depending on the colour.
            .environment(\.colorScheme, Color(hex: hex).windowTheme)
            .defaultAppStorage(store(hex))
    }

    private static func store(_ hex: String) -> UserDefaults { OneColorStore(hex: hex) }
}

/// Settings with one colour that are never saved. Registered defaults would be shared by all stores.
private final class OneColorStore: UserDefaults, @unchecked Sendable {
    private let values: [String: Any]

    init(hex: String) {
        values = ["Color": Color(hex: hex).rawValue, "showAlpha": false]
        super.init(suiteName: "screenshot-\(hex)")!
    }

    override func object(forKey key: String) -> Any? { values[key] }
}

// MARK: - Exporter

/// One object to draw by itself on a transparent background.
struct Element {
    let name: String
    /// Longest side of the object in pixels. Shadows come on top of that.
    var pixels: CGFloat = 1600
    /// Room for shadows. The script trims what is left over. A tiny object needs a small one, or the
    /// drawing gets too large.
    var padding: CGFloat = 72
    /// Also save a PDF, for shapes that are pure vectors.
    var vector = false
    /// For views with a material, glass or an AppKit control, which only a window can draw. These are at the
    /// scale of the screen, so `pixels` does not apply.
    var inWindow = false
    let view: AnyView

    init(_ name: String, pixels: CGFloat = 1600, padding: CGFloat = 72, vector: Bool = false, inWindow: Bool = false, @ViewBuilder view: () -> some View) {
        self.name = name
        self.pixels = pixels
        self.padding = padding
        self.vector = vector
        self.inWindow = inWindow
        self.view = AnyView(view())
    }
}

@MainActor
enum ElementExporter {
    /// Writes every element in light and dark to `folder`, then a file called `done`.
    static func export(_ elements: [Element], to folder: URL) async throws {
        for scheme in [ColorScheme.light, .dark] {
            let target = folder.appending(path: scheme == .light ? "light" : "dark")
            try FileManager.default.createDirectory(at: target, withIntermediateDirectories: true)
            for element in elements {
                if element.inWindow {
                    try await show(element, scheme: scheme, target: target.appending(path: "\(element.name).png"))
                    continue
                }
                let view = element.view.fixedSize().padding(element.padding)
                    .environment(\.colorScheme, scheme)
                let renderer = ImageRenderer(content: view)
                renderer.isOpaque = false
                // The first pass runs onAppear, the second one draws the result.
                _ = renderer.cgImage
                try await Task.sleep(for: .milliseconds(50))
                guard let size = renderer.cgImage.map({ CGSize(width: $0.width, height: $0.height) }) else {
                    throw CocoaError(.fileWriteUnknown, userInfo: [NSLocalizedDescriptionKey: "\(element.name) drew nothing"])
                }
                renderer.scale = element.pixels / (max(size.width, size.height) - 2 * element.padding)
                guard let image = renderer.cgImage.flatMap(sRGB) else {
                    throw CocoaError(.fileWriteUnknown, userInfo: [NSLocalizedDescriptionKey: "\(element.name) drew nothing"])
                }
                try write(image, to: target.appending(path: "\(element.name).png"))
                if element.vector {
                    writePDF(renderer, padding: element.padding, to: target.appending(path: "\(element.name).pdf"))
                }
            }
        }
        try Data().write(to: folder.appending(path: "done"))
    }

    /// Shows a view in a clear window of its own and waits for the script to capture it.
    private static func show(_ element: Element, scheme: ColorScheme, target: URL) async throws {
        let host = NSHostingView(rootView: element.view.fixedSize().padding(element.padding).ignoresSafeArea())
        host.frame.size = host.fittingSize
        let window = NSWindow(contentRect: CGRect(origin: .zero, size: host.fittingSize), styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: scheme == .dark ? .darkAqua : .aqua)
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.contentView = host
        await ScreenshotWindow.showOnBackdrop(window)
        print("SCREENSHOT_ELEMENT \(window.windowNumber) \(target.path)")
        fflush(stdout)
        while !FileManager.default.fileExists(atPath: target.path) {
            try await Task.sleep(for: .milliseconds(50))
        }
        window.orderOut(nil)
    }

    /// SwiftUI may draw in another colour space. Every file is plain sRGB, so colours match everywhere.
    private static func sRGB(_ image: CGImage) -> CGImage? {
        guard let context = CGContext(
            data: nil, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        return context.makeImage()
    }

    private static func write(_ image: CGImage, to url: URL) throws {
        guard let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
            throw CocoaError(.fileWriteUnknown)
        }
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination) else { throw CocoaError(.fileWriteUnknown) }
    }

    private static func writePDF(_ renderer: ImageRenderer<some View>, padding: CGFloat, to url: URL) {
        renderer.render { size, draw in
            // Without most of the padding, which is only there for shadows.
            var box = CGRect(x: 0, y: 0, width: size.width - 2 * padding + 8, height: size.height - 2 * padding + 8)
            guard let context = CGContext(url as CFURL, mediaBox: &box, nil) else { return }
            context.beginPDFPage(nil)
            context.translateBy(x: 4 - padding, y: 4 - padding)
            draw(context)
            context.endPDFPage()
            context.closePDF()
        }
    }
}
#endif
